extends CanvasLayer
## Asistencia de IA para llegar a la nuca de un titán.
##
## - Dibuja marcadores en pantalla sobre la nuca (rombo rojo) y sobre los
##   puntos de anclaje del gancho: pecho, cuello y hombros (círculos cian).
## - Auto-apunta los ganchos al mejor punto visible del titán.
## - Corrige el vuelo hacia la nuca mientras el jugador va enganchado.
## - Ataca automáticamente al llegar a la nuca (solo si está detrás del titán).
##
## Se activa y desactiva con la acción "assist" (tecla F).

@export_group("Objetivo")
## Distancia máxima a la que se busca un titán para asistir.
@export var max_target_distance: float = 90.0
## Cada cuánto se vuelve a elegir el titán objetivo.
@export var retarget_interval: float = 0.4

@export_group("Auto-apuntado")
## Hace que los ganchos apunten solos al mejor punto visible del titán.
@export var auto_aim: bool = true
## Distancia máxima a la que el auto-apuntado elige un ancla.
@export var auto_aim_max_distance: float = 58.0

@export_group("Marcadores")
@export var show_markers: bool = true
@export var nape_color: Color = Color(1.0, 0.26, 0.26)
@export var anchor_color: Color = Color(0.25, 0.9, 1.0)
@export var active_anchor_color: Color = Color(1.0, 0.88, 0.25)
@export var marker_radius: float = 13.0
@export var show_labels: bool = true
## Margen (px) de la flecha que indica la nuca cuando queda fuera de pantalla.
@export var edge_margin: float = 64.0

@export_group("Marcador de gancho")
## Dibuja en pantalla el punto exacto donde se clavará el gancho (árboles,
## muros, terreno o titanes), para apuntar sin adivinar.
@export var show_hook_aim: bool = true
## Color del marcador cuando el gancho caerá sobre el mundo (árbol, muro…).
@export var hook_aim_world_color: Color = Color(0.5, 1.0, 0.45)
## Color del marcador cuando el gancho caerá sobre un titán.
@export var hook_aim_titan_color: Color = Color(1.0, 0.62, 0.22)
## Color del marcador cuando no hay nada al alcance del gancho.
@export var hook_aim_miss_color: Color = Color(0.78, 0.82, 0.88)
@export var hook_aim_radius: float = 11.0

@export_group("Asistencia de vuelo")
## Empuja suavemente al jugador hacia la nuca mientras está enganchado.
@export var flight_assist: bool = true
## Distancia a la que se considera que ya se llegó a la nuca.
@export var nape_arrival_distance: float = 1.6
## Distancia máxima a la que se corrige el vuelo.
@export var flight_assist_max_distance: float = 45.0

@export_group("Auto-ataque")
## Ataca solo al llegar a la nuca por detrás (el insta-kill exige estar detrás).
@export var auto_attack: bool = true
@export var auto_attack_reach: float = 2.8

## El overlay y el texto no necesitan 60 Hz: el retarget ya va a 0.4 s y el
## preview de gancho a ~80-120 ms. 30 Hz y 10 Hz se ven igual y ahorran draw.
const OVERLAY_INTERVAL: float = 1.0 / 30.0
const HUD_INTERVAL: float = 0.1

var enabled: bool = true

var _player: Node3D = null
var _overlay: Control = null
var _hud_label: Label = null
var _target: Node3D = null
var _retarget_left: float = 0.0
var _overlay_left: float = 0.0
var _hud_left: float = 0.0
var _anchor_areas: Dictionary = {}
var _anchor_names: Array[String] = ["Nape", "Neck", "Chest", "UpperArmL", "UpperArmR"]
var _aim_cache_ms: int = 0
var _aim_cache_point: Vector3 = Vector3.ZERO
## Último resultado del marcador de gancho (se refresca cada ~80 ms).
var _hook_preview: Dictionary = {}
var _hook_preview_ms: int = 0


func _ready() -> void:
	_player = get_parent() as Node3D
	layer = maxi(layer, 5)
	_create_overlay()
	_create_hud()
	_retarget()
	_retarget_left = retarget_interval


func _process(delta: float) -> void:
	# Eren transformado usa F para la guardia, no para la asistencia.
	var titan_form := _player != null and _player.has_method("get_form") \
		and String(_player.call("get_form")) == "titan"
	if Input.is_action_just_pressed("assist") and not titan_form:
		enabled = not enabled
		print("Asistencia de nuca: ", "ACTIVADA" if enabled else "DESACTIVADA")
		_hud_left = 0.0
		_overlay_left = 0.0

	_retarget_left -= delta
	if _retarget_left <= 0.0:
		_retarget_left = retarget_interval
		_retarget()

	_hud_left -= delta
	if _hud_left <= 0.0:
		_hud_left = HUD_INTERVAL
		_update_hud()

	_overlay_left -= delta
	if _overlay_left <= 0.0:
		_overlay_left = OVERLAY_INTERVAL
		if _overlay != null and (show_hook_aim or (enabled and show_markers)):
			_overlay.queue_redraw()


# ==========================================
# CONSULTAS (las usa el jugador)
# ==========================================

func is_enabled() -> bool:
	return enabled


func is_auto_attack_enabled() -> bool:
	return enabled and auto_attack


## Punto de la nuca del titán objetivo (Vector3.ZERO si no hay objetivo).
func get_nape_point() -> Vector3:
	_ensure_target()
	var area := _anchor_area("Nape")
	if area == null:
		return Vector3.ZERO
	return area.global_position


## Mejor punto al que lanzar un gancho desde `from`. Devuelve Vector3.ZERO si
## la asistencia está apagada, no hay titán o ningún ancla es visible.
func get_hook_aim_point(from: Vector3) -> Vector3:
	if not enabled or not auto_aim:
		return Vector3.ZERO

	_ensure_target()
	if _target == null:
		return Vector3.ZERO
	if from.distance_to(_target.global_position) > auto_aim_max_distance:
		return Vector3.ZERO

	var nape := get_nape_point()
	var chest := _anchor_point("Chest")
	var neck := _anchor_point("Neck")
	var shoulder_l := _anchor_point("UpperArmL")
	var shoulder_r := _anchor_point("UpperArmR")

	# Si el jugador ya está a la altura del pecho, se prioriza la nuca.
	var above_chest := chest != Vector3.ZERO and from.y >= chest.y + 0.5

	var candidates: Array[Vector3] = []
	if nape != Vector3.ZERO and above_chest:
		candidates.append(nape)
	for point in [chest, neck, shoulder_l, shoulder_r]:
		if point != Vector3.ZERO:
			candidates.append(point)
	if nape != Vector3.ZERO and not above_chest:
		candidates.append(nape)

	for point in candidates:
		if from.distance_to(point) > auto_aim_max_distance:
			continue
		if _has_line_of_sight(from, point):
			return point

	return Vector3.ZERO


## Devuelve true si `position` está pegado a la nuca y detrás del titán.
func is_at_nape(position: Vector3, reach: float) -> bool:
	_ensure_target()
	if _target == null:
		return false

	var nape := get_nape_point()
	if nape == Vector3.ZERO or position.distance_to(nape) > reach:
		return false

	# Se mide desde la nuca: en titanes con la cabeza adelantada, estar detrás
	# de la nuca no implica estar detrás del origen del cuerpo.
	var to_player := position - nape
	to_player.y = 0.0
	var titan_forward := _target.global_transform.basis.z
	titan_forward.y = 0.0

	if to_player.length_squared() < 0.0001 or titan_forward.length_squared() < 0.0001:
		return false

	# El titán mira hacia +Z: estar detrás es estar en el lado contrario.
	return to_player.normalized().dot(titan_forward.normalized()) <= -0.1


## Nodo del titán que se está asistiendo (puede ser null).
func get_target_titan() -> Node3D:
	_ensure_target()
	return _target


# ==========================================
# SELECCIÓN DE OBJETIVO
# ==========================================

func _ensure_target() -> void:
	if _target != null and (not is_instance_valid(_target) or _is_dead(_target)):
		_target = null
	if _target == null:
		_retarget()


func _retarget() -> void:
	if _player == null or not is_instance_valid(_player):
		return

	var best: Node3D = null
	var best_distance := INF

	for node in get_tree().get_nodes_in_group("titan"):
		var titan := node as Node3D
		if titan == null or not is_instance_valid(titan) or _is_dead(titan):
			continue
		if titan.get_node_or_null(^"Hitboxes") == null:
			continue

		var distance := _player.global_position.distance_to(titan.global_position)
		if distance > max_target_distance:
			continue
		# Histéresis: el objetivo actual "cuenta" un 15 % más cerca. Con dos
		# titanes a distancia parecida el objetivo saltaba de uno a otro cada
		# 0,4 s (y llenaba la consola de mensajes).
		if titan == _target:
			distance *= 0.85
		if distance < best_distance:
			best_distance = distance
			best = titan

	if best != _target:
		_target = best
		_anchor_areas.clear()
		if _target != null:
			print("Asistencia de nuca: objetivo ", _target.name)

	if _target != null and _anchor_areas.is_empty():
		_cache_anchor_areas()


func _is_dead(titan: Node3D) -> bool:
	var value: Variant = titan.get("is_dead")
	return value is bool and bool(value)


func _cache_anchor_areas() -> void:
	_anchor_areas.clear()
	if _target == null:
		return

	var hitboxes := _target.get_node_or_null(^"Hitboxes")
	if hitboxes == null:
		return

	for anchor_name in _anchor_names:
		var area := hitboxes.get_node_or_null(NodePath(anchor_name)) as Area3D
		if area != null:
			_anchor_areas[anchor_name] = area


func _anchor_area(anchor_name: String) -> Area3D:
	if _target == null:
		return null
	if _anchor_areas.is_empty():
		_cache_anchor_areas()
	var area := _anchor_areas.get(anchor_name) as Area3D
	if area != null and is_instance_valid(area):
		return area
	# Las hitboxes pueden haberse recreado: se refresca una vez.
	_anchor_areas.clear()
	_cache_anchor_areas()
	area = _anchor_areas.get(anchor_name) as Area3D
	return area if area != null and is_instance_valid(area) else null


func _anchor_point(anchor_name: String) -> Vector3:
	var area := _anchor_area(anchor_name)
	return area.global_position if area != null else Vector3.ZERO


func _has_line_of_sight(from: Vector3, point: Vector3) -> bool:
	if _player == null or not is_instance_valid(_player):
		return false

	var world := _player.get_world_3d()
	if world == null:
		return false

	var query := PhysicsRayQueryParameters3D.create(from, point)
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = [_player.get_rid()]

	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	# Tolerancia: la superficie del árbol puede estar a pocos centímetros.
	return from.distance_to(hit.get("position", point)) >= from.distance_to(point) - 0.75


# ==========================================
# INTERFAZ EN PANTALLA
# ==========================================

func _create_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)


func _create_hud() -> void:
	_hud_label = Label.new()
	_hud_label.name = "AssistStatus"
	_hud_label.anchor_top = 1.0
	_hud_label.anchor_bottom = 1.0
	_hud_label.offset_left = 24.0
	_hud_label.offset_top = -58.0
	_hud_label.offset_right = 620.0
	_hud_label.offset_bottom = -26.0
	_hud_label.add_theme_font_size_override("font_size", 17)
	_hud_label.add_theme_color_override("font_color", Color(0.8, 1.0, 0.95))
	_hud_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_hud_label.add_theme_constant_override("outline_size", 5)
	add_child(_hud_label)


func _update_hud() -> void:
	if _hud_label == null:
		return

	if not enabled:
		_hud_label.text = "ASISTENCIA DE NUCA [F]: DESACTIVADA"
		return

	# BUG corregido: get_nape_point() llama a _ensure_target(), que pone
	# _target a null cuando el titán acaba de morir. Después se leía
	# `_target.name` sobre null y el juego se cortaba (línea 360, llamada desde
	# _process en la 106). Ahora se valida el objetivo ANTES y se guarda en local.
	_ensure_target()
	var target := _target
	if target == null or not is_instance_valid(target) or _player == null or not is_instance_valid(_player):
		_hud_label.text = "ASISTENCIA DE NUCA [F]: ACTIVADA — buscando titán…"
		return

	var nape := get_nape_point()
	var distance := _player.global_position.distance_to(nape) if nape != Vector3.ZERO else 0.0

	# Aviso del atajo: con un gancho en la nuca, doble espacio lanza al insta-kill.
	var burst_hint := ""
	if _player.has_method("is_hooked_to_nape") and bool(_player.call("is_hooked_to_nape")):
		burst_hint = " · ¡DOBLE ESPACIO → NUCA!"

	var text := "ASISTENCIA DE NUCA [F]: ACTIVADA — %s · nuca a %.0f m · ganchos Q/E%s" % [
		String(target.name), distance, burst_hint]
	# Asignar el mismo texto cada 0,1 s fuerza a recalcular el layout del Label.
	if _hud_label.text != text:
		_hud_label.text = text


func _get_camera() -> Camera3D:
	if _player != null and is_instance_valid(_player):
		var cam: Variant = _player.get("camera")
		if cam is Camera3D and is_instance_valid(cam):
			return cam
	return get_viewport().get_camera_3d()


func _draw_overlay() -> void:
	if _overlay == null:
		return

	# El marcador de gancho se dibuja siempre, también con la asistencia de nuca
	# apagada: sirve para saber dónde engancharse a árboles, muros y terreno.
	if show_hook_aim:
		_draw_hook_aim()

	if not enabled or not show_markers:
		return

	_ensure_target()
	if _target == null or not is_instance_valid(_target):
		return

	var camera := _get_camera()
	if camera == null:
		return

	var active_point := _aim_cache_point
	var now := Time.get_ticks_msec()
	if now - _aim_cache_ms > 120:
		_aim_cache_ms = now
		_aim_cache_point = get_hook_aim_point(camera.global_position)
		active_point = _aim_cache_point
	var nape := get_nape_point()
	if nape != Vector3.ZERO:
		_draw_world_marker(camera, nape, "NUCA", nape_color, true, nape.distance_to(active_point) < 0.5)

	for anchor_name in ["UpperArmL", "UpperArmR", "Chest", "Neck"]:
		var point := _anchor_point(anchor_name)
		if point == Vector3.ZERO:
			continue
		var is_active := point.distance_to(active_point) < 0.5
		_draw_world_marker(
			camera, point, _anchor_label(anchor_name), anchor_color, false, is_active)


## Último resultado del marcador de gancho (refresco limitado a ~80 ms).
func _get_hook_preview() -> Dictionary:
	var now := Time.get_ticks_msec()
	if now - _hook_preview_ms >= 80:
		_hook_preview_ms = now
		if (_player != null and is_instance_valid(_player)
				and _player.has_method("get_hook_aim_preview")):
			_hook_preview = _player.call("get_hook_aim_preview", false)
		else:
			_hook_preview = {}
	return _hook_preview


## Mira donde caerá el gancho: verde sobre el mundo, naranja sobre un titán.
func _draw_hook_aim() -> void:
	var camera := _get_camera()
	if camera == null:
		return

	var info := _get_hook_preview()
	if info.is_empty():
		return

	var hit := bool(info.get("hit", false))
	var is_titan := bool(info.get("is_titan", false))
	var point: Vector3 = info.get("position", Vector3.ZERO)
	var distance := float(info.get("distance", 0.0))

	var color := hook_aim_miss_color
	if hit:
		color = hook_aim_titan_color if is_titan else hook_aim_world_color

	# Sin impacto se marca el centro de la pantalla; con impacto, el punto real.
	var center := _overlay.size * 0.5
	var screen := center
	if hit and not camera.is_position_behind(point):
		screen = camera.unproject_position(point)

	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	var radius := hook_aim_radius + pulse * 2.0

	# Hilo tenue desde el centro para que se vea hacia dónde va el gancho.
	if screen.distance_to(center) > 8.0:
		_overlay.draw_line(center, screen, Color(color, 0.16), 1.0, true)

	_overlay.draw_arc(screen, radius, 0.0, TAU, 28, Color(color, 0.95), 2.0, true)
	_overlay.draw_circle(screen, 2.0, color)
	for i in 4:
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / 4.0)
		_overlay.draw_line(
			screen + dir * (radius + 2.0), screen + dir * (radius + 7.0), color, 2.0, true)

	if not show_labels:
		return

	var text := "SIN ENGANCHE"
	if hit:
		text = ("TITÁN · %.0f m" if is_titan else "ENGANCHE · %.0f m") % distance
	_draw_text(screen + Vector2(radius + 8.0, -radius - 4.0), text, color, 14)


func _anchor_label(anchor_name: String) -> String:
	match anchor_name:
		"UpperArmL":
			return "HOMBRO IZQ."
		"UpperArmR":
			return "HOMBRO DER."
		"Chest":
			return "PECHO"
		"Neck":
			return "CUELLO"
		_:
			return anchor_name.to_upper()


func _draw_world_marker(
	camera: Camera3D,
	world_point: Vector3,
	label: String,
	color: Color,
	is_nape: bool,
	is_active: bool
) -> void:
	if camera.is_position_behind(world_point):
		# Solo la nuca marca la dirección cuando queda fuera de pantalla; si no,
		# las cinco anclas se amontonan en el borde.
		if is_nape:
			_draw_edge_arrow(camera, world_point, label, color, is_nape)
		return

	var screen := camera.unproject_position(world_point)
	var distance := camera.global_position.distance_to(world_point)
	var radius := marker_radius
	if is_active:
		color = active_anchor_color
		radius += 3.0

	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)

	if is_nape:
		# Rombo relleno + borde + pulso.
		var diamond := PackedVector2Array([
			screen + Vector2(0.0, -radius),
			screen + Vector2(radius, 0.0),
			screen + Vector2(0.0, radius),
			screen + Vector2(-radius, 0.0),
		])
		# draw_primitive no triangula: no falla con rombos degenerados (radio 0).
		_overlay.draw_primitive(diamond, PackedColorArray([Color(color, 0.28)]), PackedVector2Array())
		var outline := diamond.duplicate()
		outline.append(diamond[0])
		_overlay.draw_polyline(outline, color, 2.5, true)
		_overlay.draw_circle(screen, 3.0, color)
		_overlay.draw_arc(screen, radius + 6.0 + pulse * 4.0, 0.0, TAU, 32,
			Color(color, 0.55 - pulse * 0.35), 1.5, true)
	else:
		_overlay.draw_circle(screen, 3.0, color)
		_overlay.draw_arc(screen, radius, 0.0, TAU, 28, Color(color, 0.9), 2.0, true)
		if is_active:
			_overlay.draw_arc(screen, radius + 5.0, 0.0, TAU, 28, Color(color, 0.55), 1.5, true)

	# Con el titán cerca las anclas se proyectan casi encima: solo se etiqueta
	# la nuca y el ancla activa para que el texto no se solape.
	if show_labels and (is_nape or is_active):
		var text := "%s · %.0f m" % [label, distance]
		_draw_text(screen + Vector2(radius + 8.0, -radius - 2.0), text, color, 15)


func _draw_edge_arrow(
	camera: Camera3D,
	world_point: Vector3,
	label: String,
	color: Color,
	is_nape: bool
) -> void:
	var local := camera.global_transform.affine_inverse() * world_point
	var direction := Vector2(local.x, -local.y)
	if direction.length_squared() < 0.0001:
		direction = Vector2.UP
	direction = direction.normalized()

	var size := _overlay.size
	var center := size * 0.5
	var half := Vector2(
		maxf(center.x - edge_margin, 1.0),
		maxf(center.y - edge_margin, 1.0))
	var scale := minf(
		half.x / maxf(absf(direction.x), 0.001),
		half.y / maxf(absf(direction.y), 0.001))
	var edge := center + direction * scale

	var side := Vector2(-direction.y, direction.x)
	var arrow_size := 18.0 if is_nape else 13.0
	var tip := edge + direction * arrow_size
	var base := edge - direction * arrow_size * 0.35
	var points := PackedVector2Array([
		tip,
		base + side * arrow_size * 0.6,
		base - side * arrow_size * 0.6,
	])
	_overlay.draw_primitive(points, PackedColorArray([Color(color, 0.92)]), PackedVector2Array())

	if show_labels:
		_draw_text(edge - direction * (arrow_size + 10.0) - Vector2(28.0, 8.0), label, color, 14)


func _draw_text(position: Vector2, text: String, color: Color, font_size: int) -> void:
	if _overlay == null:
		return
	var font := ThemeDB.fallback_font
	_overlay.draw_string(font, position + Vector2(1.0, 1.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.0, 0.0, 0.0, 0.85))
	_overlay.draw_string(font, position, text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

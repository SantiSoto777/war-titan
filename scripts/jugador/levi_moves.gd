extends Node
## Movimientos de Levi al estilo del anime, encima de sus clips de Mixamo:
##
## - GIRO TALADRO: atacando en el aire a alta velocidad (o en el impulso a la
##   nuca), Levi gira como una peonza alrededor de su dirección de vuelo.
## - VOLTERETA + CÁMARA LENTA: al cortar una nuca cercana, salto mortal
##   hacia delante con un instante a cámara lenta.
## - TONEL: con el impulso en el aire (doble espacio) rueda de lado.
## - ESTELAS de las hojas mientras ataca o gira.
##
## Todo se aplica como una rotación extra del nodo Visual alrededor del
## centro del cuerpo, que se deshace antes de que player.gd calcule su pose
## en cada frame de física (así no interfiere con su inclinación/balanceo).
##
## world_character_selector.gd lo añade a Levi al empezar la partida.

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

@export var spin_min_speed: float = 9.0
@export var spin_turns: float = 2.0
@export var spin_time: float = 0.5
@export var flip_time: float = 0.6
@export var roll_time: float = 0.42
## Cámara lenta al cortar una nuca (estilo anime). 1 = desactivada.
@export_range(0.1, 1.0) var nape_slowmo_scale: float = 0.35
@export var nape_slowmo_time: float = 0.32
@export var trail_color: Color = Color(0.75, 0.9, 1.0, 0.45)
@export var trail_length: int = 7

var _player: CharacterBody3D = null
var _visual: Node3D = null

# Movimiento activo: "spin" | "flip" | "roll" | ""
var _move: String = ""
var _move_t: float = 0.0
var _move_len: float = 0.0
var _move_axis: Vector3 = Vector3.UP
var _move_angle: float = 0.0

var _clean: Transform3D = Transform3D.IDENTITY
var _applied: bool = false
var _dead_titans: Dictionary = {}
var _poll_left: float = 0.0

var _blades: Array = []          # CollisionShape3D de las hojas
var _trails: Array = []          # por hoja: Array de [a, b]
var _trail_mesh: ImmediateMesh = null
var _trail_instance: MeshInstance3D = null

const PIVOT := Vector3(0.0, 1.0, 0.0)


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	# Se ejecuta antes que player.gd en la física para deshacer la rotación.
	if "process_physics_priority" in self:
		set("process_physics_priority", -100)
	process_priority = 100
	_build_trail_mesh()
	for titan in get_tree().get_nodes_in_group("titan"):
		if bool(titan.get("is_dead")):
			_dead_titans[titan.get_instance_id()] = true


func _get_visual() -> Node3D:
	if _visual == null or not is_instance_valid(_visual):
		_visual = null
		if _player != null:
			_visual = _player.get("visual") as Node3D
	return _visual


func _physics_process(delta: float) -> void:
	_restore()
	if _player == null or bool(_player.get("dead")):
		_move = ""
		return

	if _executing:
		_tick_execution(delta)
		return

	var vel := _player.velocity
	var flat := Vector2(vel.x, vel.z).length()
	var airborne := not _player.is_on_floor()
	var pressed := Input.is_action_just_pressed("attack")

	_combo_left = maxf(_combo_left - delta, 0.0)
	if _combo_left <= 0.0 and _combo_step > 0 and float(_player.get("attack_timer")) <= 0.0:
		_reset_combo()

	# Ejecución de nuca: atacar pegado a la nuca y por detrás.
	if pressed and _try_start_execution():
		return

	if pressed and airborne and (flat >= spin_min_speed or _nape_burst()):
		_start("spin", spin_time, _local_dir(vel), -TAU * spin_turns)
	elif pressed:
		_combo_input()
	elif _combo_buffered and float(_player.get("attack_timer")) <= 0.05:
		# Golpe encadenado pulsado durante el anterior: sale en cuanto acaba.
		_combo_buffered = false
		_player.set("attack_timer", 0.0)
		_next_combo_step()
		_player.call("attack")

	if _nape_burst() and _move == "":
		_start("spin", spin_time, _local_dir(vel), -TAU * spin_turns)
	elif Input.is_action_just_pressed("jump") and airborne and _move == "" and flat > 4.0:
		# Tonel hacia el lado al que se mueve.
		var side := signf(Input.get_axis("move_left", "move_right"))
		_start("roll", roll_time, _local_dir(vel), TAU * (side if side != 0.0 else 1.0))

	_poll_left -= delta
	if _poll_left <= 0.0:
		_poll_left = 0.1
		var victim := _titan_just_died_near()
		if victim != null:
			_nape_finisher(vel)

	if _move != "":
		_move_t += delta
		if _move_t >= _move_len:
			_move = ""


func _process(_delta: float) -> void:
	_restore()
	var visual := _get_visual()
	if visual == null:
		return
	_clean = visual.transform
	if _move != "":
		var k := clampf(_move_t / maxf(_move_len, 0.001), 0.0, 1.0)
		# Arranque y frenada suaves, como en los planos del anime.
		var eased := k * k * (3.0 - 2.0 * k)
		var r := Basis(_move_axis, _move_angle * eased)
		visual.transform = Transform3D(r, PIVOT - r * PIVOT) * _clean
		_applied = true
	_update_trails()


func _restore() -> void:
	if _applied and _visual != null and is_instance_valid(_visual):
		_visual.transform = _clean
	_applied = false


func _start(kind: String, length: float, axis: Vector3, angle: float) -> void:
	if axis.length_squared() < 0.0001:
		axis = Vector3.FORWARD
	_move = kind
	_move_t = 0.0
	_move_len = length
	_move_axis = axis.normalized()
	_move_angle = angle
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "sword_swing" if kind != "roll" else "gasburst", -6.0, 1.15, 0.05)


## Dirección (en el espacio local del jugador) en la que vuela.
func _local_dir(v: Vector3) -> Vector3:
	var dir := v
	if dir.length_squared() < 0.01:
		dir = -_player.global_transform.basis.z
	return (_player.global_transform.basis.inverse() * dir).normalized()


func _nape_burst() -> bool:
	return float(_player.get("_nape_burst_left")) > 0.0


func _titan_just_died_near() -> Node3D:
	var found: Node3D = null
	for titan in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(titan):
			continue
		var id := titan.get_instance_id()
		if bool(titan.get("is_dead")) and not _dead_titans.has(id):
			_dead_titans[id] = true
			var nape := titan.get_node_or_null(^"Hitboxes/Nape") as Node3D
			var p: Vector3 = nape.global_position if nape != null else (titan as Node3D).global_position
			if p.distance_to(_player.global_position) < 25.0:
				found = titan
	return found


## Corte de nuca: voltereta hacia delante + cámara lenta breve.
func _nape_finisher(vel: Vector3) -> void:
	var fwd := _local_dir(vel)
	var right := Vector3.UP.cross(fwd)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	_start("flip", flip_time, right.normalized(), -TAU)
	if nape_slowmo_scale < 0.999 and Engine.time_scale >= 0.999:
		Engine.time_scale = nape_slowmo_scale
		# Temporizador en tiempo real (ignora la cámara lenta y la pausa).
		get_tree().create_timer(nape_slowmo_time, true, false, true).timeout.connect(func() -> void:
			Engine.time_scale = 1.0)


# ==========================================
# COMBOS DE ESPADAS
# ==========================================

## Por golpe: velocidad del clip, daño fijo (0 = daño por zona), duración de
## la hitbox y movimiento visual.
const COMBO := [
	{"speed": 2.3, "damage": 0.0, "hit_time": 0.35, "name": "Tajo"},
	{"speed": 2.5, "damage": 0.0, "hit_time": 0.35, "name": "Revés"},
	{"speed": 2.0, "damage": 16.0, "hit_time": 0.6, "name": "Torbellino"},
	{"speed": 1.8, "damage": 26.0, "hit_time": 0.7, "name": "Remate"},
]
## Tiempo para encadenar el siguiente golpe tras acabar uno.
@export var combo_window: float = 0.7

var _combo_step: int = 0
var _combo_left: float = 0.0
var _combo_buffered: bool = false
var _base_anim_speed: float = -1.0
var _hud_layer: CanvasLayer = null
var _hud_label: Label = null
var _hud_tween: Tween = null


func _combo_input() -> void:
	var timer := float(_player.get("attack_timer"))
	if timer > 0.05:
		# Se está golpeando: guarda la pulsación para encadenar.
		if _combo_step > 0 and _combo_step < COMBO.size():
			_combo_buffered = true
		return
	# player.gd llamará a attack() este mismo frame (va después de este nodo):
	# basta con preparar el golpe.
	_next_combo_step()


func _next_combo_step() -> void:
	if _base_anim_speed < 0.0:
		_base_anim_speed = float(_player.get("attack_animation_speed"))
	_combo_step = _combo_step + 1 if (_combo_left > 0.0 and _combo_step < COMBO.size()) else 1
	var step: Dictionary = COMBO[_combo_step - 1]
	_player.set("attack_animation_speed", float(step["speed"]))
	for area in _player.find_children("*", "Area3D", true, false):
		if area.is_in_group("sword_hitbox"):
			area.set("damage_override", float(step["damage"]))
			area.set("attack_duration", float(step["hit_time"]))
	var clip_len := 1.8
	_combo_left = clip_len / float(step["speed"]) + combo_window

	var fwd := _local_dir(-_player.global_transform.basis.z if _player.velocity.length() < 1.0 else _player.velocity)
	match _combo_step:
		2:
			# Revés: giro rápido sobre sí mismo (vuelta entera para no
			# "saltar" de orientación al terminar).
			_start("twirl", 0.4, Vector3.UP, TAU)
		3:
			# Torbellino: vuelta completa con las dos hojas fuera.
			_start("whirl", 0.55, Vector3.UP, -TAU)
		4:
			# Remate: salto con voltereta hacia delante.
			var world_fwd := _player.global_transform.basis * fwd
			_player.velocity = Vector3(world_fwd.x * 6.0, 8.5, world_fwd.z * 6.0)
			var right := Vector3.UP.cross(fwd)
			_start("flip", 0.7, right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT, -TAU)
	if _combo_step >= 2:
		_show_banner("COMBO x%d  ·  %s" % [_combo_step, String(step["name"]).to_upper()], Color(0.95, 0.8, 0.45))


func _reset_combo() -> void:
	_combo_step = 0
	_combo_buffered = false
	if _base_anim_speed >= 0.0:
		_player.set("attack_animation_speed", _base_anim_speed)
	for area in _player.find_children("*", "Area3D", true, false):
		if area.is_in_group("sword_hitbox"):
			area.set("damage_override", 0.0)
			area.set("attack_duration", 0.35)


## Rótulo grande estilo AoT (combo / ejecución) en el centro de la pantalla.
func _show_banner(text: String, color: Color) -> void:
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.layer = 15
		_hud_label = Label.new()
		_hud_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_hud_label.anchor_left = 0.5
		_hud_label.anchor_right = 0.5
		_hud_label.offset_left = -400
		_hud_label.offset_right = 400
		_hud_label.offset_top = 150
		_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
		font.font_weight = 700
		_hud_label.add_theme_font_override("font", font)
		_hud_label.add_theme_font_size_override("font_size", 34)
		_hud_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.04))
		_hud_label.add_theme_constant_override("outline_size", 10)
		_hud_layer.add_child(_hud_label)
		add_child(_hud_layer)
	_hud_label.text = text
	_hud_label.add_theme_color_override("font_color", color)
	_hud_label.modulate.a = 1.0
	_hud_label.scale = Vector2(1.25, 1.25)
	_hud_label.pivot_offset = Vector2(400, 20)
	if _hud_tween != null and _hud_tween.is_valid():
		_hud_tween.kill()
	_hud_tween = create_tween()
	_hud_tween.tween_property(_hud_label, "scale", Vector2.ONE, 0.15)
	_hud_tween.tween_interval(0.9)
	_hud_tween.tween_property(_hud_label, "modulate:a", 0.0, 0.4)


# ==========================================
# EJECUCIÓN DE NUCA
# ==========================================

## Distancia a la nuca desde la que se puede lanzar la ejecución.
@export var execution_reach: float = 9.0
@export var execution_time: float = 0.5

var _executing: bool = false
var _exec_t: float = 0.0
var _exec_victim: Node3D = null
var _exec_p0: Vector3 = Vector3.ZERO
var _exec_p1: Vector3 = Vector3.ZERO
var _exec_p2: Vector3 = Vector3.ZERO
var _exec_exit: Vector3 = Vector3.ZERO
var _exec_cut_done: bool = false


func _try_start_execution() -> bool:
	var assist := _player.get_node_or_null(^"NapeAssist")
	if assist == null or not assist.has_method("is_at_nape"):
		return false
	if not bool(assist.call("is_at_nape", _player.global_position, execution_reach)):
		return false
	var victim := assist.call("get_target_titan") as Node3D
	if victim == null or bool(victim.get("is_dead")):
		return false
	var nape: Vector3 = assist.call("get_nape_point")
	_executing = true
	_exec_t = 0.0
	_exec_cut_done = false
	_exec_victim = victim
	_dead_titans[victim.get_instance_id()] = true  # la voltereta la hace la ejecución
	var back := -victim.global_transform.basis.z
	back.y = 0.0
	back = back.normalized()
	# Arco: sube por encima de la nuca y baja cortando, luego sale despedido.
	_exec_p0 = _player.global_position
	_exec_p2 = nape + back * 0.8 - Vector3.UP * 1.0
	_exec_p1 = (_exec_p0 + _exec_p2) * 0.5 + Vector3.UP * 4.0
	_exec_exit = nape + back * 7.0 + Vector3.UP * 2.5
	# El jugador queda en manos de la ejecución (sin gravedad ni ganchos).
	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	for left in [true, false]:
		if _player.has_method("_retract_addon_hook"):
			_player.call("_retract_addon_hook", left)
	var dir := _local_dir(_exec_p2 - _exec_p0)
	_start("spin", execution_time, dir, -TAU * 3.0)
	_show_banner("¡EJECUCIÓN!", Color(1.0, 0.35, 0.25))
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "gasburst", -4.0, 1.1, 0.05)
	if _player.has_method("_play_clip"):
		_player.call("_play_clip", _player.get("attack_release_high_animation"), false, 2.2, true)
	return true


func _tick_execution(delta: float) -> void:
	# Corre aunque el jugador tenga la física parada (este nodo es aparte).
	_exec_t += delta
	if _move != "":
		_move_t += delta
		if _move_t >= _move_len:
			_move = ""
	if not _exec_cut_done:
		var k := clampf(_exec_t / execution_time, 0.0, 1.0)
		var a := _exec_p0.lerp(_exec_p1, k)
		var b := _exec_p1.lerp(_exec_p2, k)
		_player.global_position = a.lerp(b, k)
		if k >= 1.0:
			_execution_cut()
		return
	# Salida: voltereta hacia atrás alejándose de la nuca.
	var k2 := clampf((_exec_t - execution_time) / 0.4, 0.0, 1.0)
	_player.global_position = _exec_p2.lerp(_exec_exit, 1.0 - pow(1.0 - k2, 2.0))
	if k2 >= 1.0:
		_end_execution()


func _execution_cut() -> void:
	_exec_cut_done = true
	if _exec_victim != null and is_instance_valid(_exec_victim) and not bool(_exec_victim.get("is_dead")):
		var nape := _exec_victim.get_node_or_null(^"Hitboxes/Nape") as Node3D
		var p: Vector3 = nape.global_position if nape != null else _exec_p2
		_exec_victim.call("receive_zone_hit", 0.0, true, p, _player)
		# Dos tajos más: el corte en X característico de Levi.
		var s := float(_exec_victim.call("_health_world_scale")) if _exec_victim.has_method("_health_world_scale") else 10.0
		for i in 2:
			TitanFX.blood(get_tree(), p + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)),
				Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), s, true)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "sword_hit", -2.0, 0.9, 0.05)
		snd.call("play", "blood_hit", -2.0, 1.0, 0.05)
	var right := Vector3.UP.cross(_local_dir(_exec_exit - _exec_p2))
	_start("flip", 0.45, right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT, TAU)
	if nape_slowmo_scale < 0.999 and Engine.time_scale >= 0.999:
		Engine.time_scale = nape_slowmo_scale * 0.85
		get_tree().create_timer(nape_slowmo_time * 1.4, true, false, true).timeout.connect(func() -> void:
			Engine.time_scale = 1.0)


func _end_execution() -> void:
	_executing = false
	_player.set_physics_process(true)
	var away := (_exec_exit - _exec_p2)
	away.y = 0.0
	_player.velocity = away.normalized() * 8.0 + Vector3.UP * 3.0
	_exec_victim = null


func is_executing() -> bool:
	return _executing


# ==========================================
# ESTELAS DE LAS HOJAS
# ==========================================

func _build_trail_mesh() -> void:
	_trail_mesh = ImmediateMesh.new()
	_trail_instance = MeshInstance3D.new()
	_trail_instance.name = "BladeTrails"
	_trail_instance.mesh = _trail_mesh
	_trail_instance.top_level = true
	_trail_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	_trail_instance.material_override = mat
	add_child(_trail_instance)
	_trail_instance.global_transform = Transform3D.IDENTITY


func _find_blades() -> void:
	_blades.clear()
	_trails.clear()
	if _player == null:
		return
	for area in _player.find_children("*", "Area3D", true, false):
		if not area.is_in_group("sword_hitbox"):
			continue
		var shape := area.get_node_or_null(^"Shape") as CollisionShape3D
		if shape != null and shape.shape is CapsuleShape3D:
			_blades.append(shape)
			_trails.append([])


func _trail_active() -> bool:
	return _move != "" or float(_player.get("attack_timer")) > 0.0


func _update_trails() -> void:
	if _trail_mesh == null or _player == null:
		return
	if _blades.is_empty() or not is_instance_valid(_blades[0]):
		_find_blades()
	var active := _trail_active()
	for i in _blades.size():
		var shape: CollisionShape3D = _blades[i]
		var points: Array = _trails[i]
		if active and is_instance_valid(shape):
			var half := (shape.shape as CapsuleShape3D).height * 0.5
			var xf := shape.global_transform
			points.push_back([xf * Vector3(0, -half, 0), xf * Vector3(0, half, 0)])
		elif not points.is_empty():
			points.pop_front()  # la estela se apaga poco a poco
		while points.size() > trail_length:
			points.pop_front()

	_trail_mesh.clear_surfaces()
	for points: Array in _trails:
		if points.size() < 2:
			continue
		_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in points.size():
			var fade: float = float(j + 1) / float(points.size())
			var c := Color(trail_color, trail_color.a * fade * fade)
			_trail_mesh.surface_set_color(c)
			_trail_mesh.surface_add_vertex(points[j][0])
			_trail_mesh.surface_set_color(c)
			_trail_mesh.surface_add_vertex(points[j][1])
		_trail_mesh.surface_end()

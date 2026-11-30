extends Node
## Cinemática del golpe final (estilo Wings of Freedom): al cortar la nuca de
## un titán con las espadas, cámara lenta + plano que gira alrededor de la nuca
## con el chorro de sangre y el vapor, franjas de cine y rótulo «¡NUCA!».
## Dura ~1,5 s reales y devuelve la cámara del jugador.
##
## Uso: KillCam.play(get_tree(), titan, player)

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

const REAL_DURATION := 1.5
const SLOW_SCALE := 0.18

var _titan: Node3D
var _player: Node3D
var _cam: Camera3D
var _prev_cam: Camera3D
var _prev_scale: float = 1.0
var _t: float = 0.0
var _nape: Vector3
var _side: Vector3
var _ui: CanvasLayer
var _label: Label
var _hidden: Array = []


static func play(tree: SceneTree, titan: Node3D, player: Node3D) -> void:
	if tree == null or titan == null or player == null:
		return
	var scene := tree.current_scene
	if scene == null:
		return
	# Una sola a la vez; y no durante las cinemáticas del modo historia (allí la
	# cámara activa no es la del jugador).
	if scene.get_node_or_null(^"KillCam") != null:
		return
	# La pantalla de muerte ya controla cámara y time_scale: una KillCam encima
	# se los pisaría al terminar.
	if tree.get_first_node_in_group("death_screen") != null:
		return
	var viewport_cam := scene.get_viewport().get_camera_3d()
	var player_cam := player.get("camera") as Camera3D
	if viewport_cam == null or player_cam == null or viewport_cam != player_cam:
		return
	var kc: Node = (load("res://scripts/efectos/kill_cam.gd") as GDScript).new()
	kc.name = "KillCam"
	kc.set("_titan", titan)
	kc.set("_player", player)
	kc.set("_prev_cam", viewport_cam)
	scene.add_child(kc)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var nape_node: Node3D = null
	var hb := _titan.get("hitboxes") as Node
	if hb != null:
		nape_node = hb.get_node_or_null(^"Nape") as Node3D
	_nape = nape_node.global_position if nape_node != null else _titan.global_position + Vector3.UP * 12.0
	var fwd := _titan.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	_side = fwd.cross(Vector3.UP).normalized()
	var size := float(_titan.call("_health_world_scale")) if _titan.has_method("_health_world_scale") else 9.0

	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.far = 1500.0
	get_parent().add_child(_cam)
	_place_camera(0.0, size)
	_cam.current = true

	_prev_scale = Engine.time_scale
	Engine.time_scale = SLOW_SCALE
	# Plano limpio: sin HUD, mira ni indicador de nuca durante la toma.
	for n: String in ["HUD", "NapeAssist"]:
		var ov := _player.get_node_or_null(NodePath(n))
		if ov != null and bool(ov.get("visible")):
			ov.set("visible", false)
			_hidden.append(ov)
	_build_ui()
	# Sangre a chorro y vapor en la nuca.
	# Chorro hacia atrás y arriba (lejos de la cámara, que está a un lado).
	TitanFX.blood(get_tree(), _nape, -fwd * 0.6 + Vector3.UP, size * 0.55, true)
	TitanFX.steam(get_tree(), _nape + Vector3.UP * size * 0.1, size * 0.7, 1.6)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "blood_hit", 4.0, 0.7, 0.0)
		snd.call("play", "sword_slash", 2.0, 0.8, 0.0)


## Plano: detrás y a un lado de la nuca, girando 50° durante la toma.
func _place_camera(k: float, size: float) -> void:
	var back := -(_titan.global_transform.basis.z)
	back.y = 0.0
	back = back.normalized() if back.length_squared() > 0.001 else Vector3.BACK
	var ang := lerpf(-1.25, -0.45, k)
	var dir := (back * cos(ang) + _side * sin(ang)).normalized()
	var dist := size * 1.35
	_cam.global_position = _nape + dir * dist + Vector3.UP * size * lerpf(0.12, 0.3, k)
	_cam.look_at(_nape + Vector3.DOWN * size * 0.05, Vector3.UP)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		if top:
			bar.anchor_bottom = 0.0
			bar.offset_bottom = 70
		else:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
			bar.offset_top = -70
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(bar)
	# Destello rojo del corte.
	var flash := ColorRect.new()
	flash.color = Color(0.7, 0.0, 0.0, 0.35)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(flash)
	# El juego va a cámara lenta: el tween se acelera para durar lo mismo en tiempo real.
	var tw: Tween = create_tween().set_speed_scale(1.0 / maxf(Engine.time_scale, 0.01))
	tw.tween_property(flash, "color:a", 0.0, 0.5)
	_label = Label.new()
	_label.text = "¡NUCA!"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.offset_left = -300
	_label.offset_right = 300
	_label.offset_top = -150
	_label.offset_bottom = -90
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	font.font_weight = 800
	_label.add_theme_font_override("font", font)
	_label.add_theme_font_size_override("font_size", 46)
	_label.add_theme_color_override("font_color", Color(0.98, 0.85, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0.25, 0.0, 0.0))
	_label.add_theme_constant_override("outline_size", 10)
	_label.pivot_offset = Vector2(300, 30)
	_label.scale = Vector2(1.6, 1.6)
	_ui.add_child(_label)
	var lt: Tween = create_tween().set_speed_scale(1.0 / maxf(Engine.time_scale, 0.01))
	lt.tween_property(_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	# Tiempo real (el juego va a cámara lenta).
	_t += get_process_delta_time() / maxf(Engine.time_scale, 0.01)
	var k := clampf(_t / REAL_DURATION, 0.0, 1.0)
	if is_instance_valid(_titan) and is_instance_valid(_cam):
		var size := float(_titan.call("_health_world_scale")) if _titan.has_method("_health_world_scale") else 9.0
		_place_camera(smoothstep(0.0, 1.0, k), size)
	if k >= 1.0:
		_finish()


func _finish() -> void:
	set_process(false)
	# Si apareció la pantalla de muerte durante la toma, ella es la dueña del
	# time_scale, la cámara y los overlays hasta que el jugador elija.
	var death_active := get_tree().get_first_node_in_group("death_screen") != null
	if not death_active:
		Engine.time_scale = _prev_scale if _prev_scale > 0.05 else 1.0
		for ov in _hidden:
			if is_instance_valid(ov):
				ov.set("visible", true)
		if is_instance_valid(_prev_cam):
			_prev_cam.current = true
	if is_instance_valid(_cam):
		_cam.queue_free()
	queue_free()


func _exit_tree() -> void:
	if get_tree().get_first_node_in_group("death_screen") != null:
		return
	if Engine.time_scale < 0.5:
		Engine.time_scale = 1.0

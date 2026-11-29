extends CanvasLayer
## Escape del agarre de un titán (como el GrabEscapeSequence de RAoTFG):
## secuencia de teclas W/A/S/D que hay que pulsar en orden antes de que se
## acabe el tiempo. Cada fallo resta tiempo. Al acabar emite `finished(true)`
## si escapaste o `finished(false)` si te devoró.
##
## Mientras dura, una cámara se acerca a la mano del titán (GrabZoom).

signal finished(escaped: bool)

const KEYS := ["move_forward", "move_left", "move_back", "move_right"]
const KEY_TEXT := {"move_forward": "W", "move_left": "A", "move_back": "S", "move_right": "D"}

@export var length: int = 5
@export var time_limit: float = 3.4
@export var wrong_penalty: float = 0.45

var titan: Node3D
var victim: Node3D

var _seq: Array = []
var _index: int = 0
var _time: float = 0.0
var _done := false
var _boxes: Array = []
var _timer_bar: ProgressBar
var _cam: Camera3D
var _prev_cam: Camera3D


func _ready() -> void:
	layer = 70
	add_to_group("grab_escape")
	for i in length:
		_seq.append(KEYS[randi() % KEYS.size()])
	_time = time_limit
	_build_ui()
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.far = 1500.0
	titan.get_parent().add_child(_cam)
	_cam.current = true
	_update_cam()


func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.3, 0.0, 0.0, 0.18)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var title := Label.new()
	title.text = "¡TE HA ATRAPADO!  ·  PULSA LAS TECLAS EN ORDEN"
	_style(title, 26, Color(1.0, 0.82, 0.55))
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_left = -500
	title.offset_right = 500
	title.offset_top = 190
	title.offset_bottom = 230
	add_child(title)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.offset_left = -220
	row.offset_right = 220
	row.offset_top = 60
	row.offset_bottom = 140
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	add_child(row)
	for k in _seq:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.08, 0.06, 0.92)
		sb.border_color = Color(0.74, 0.58, 0.32)
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(6)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(72, 72)
		var l := Label.new()
		l.text = String(KEY_TEXT[k])
		_style(l, 40, Color(0.98, 0.9, 0.7))
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		row.add_child(p)
		_boxes.append(p)
	_timer_bar = ProgressBar.new()
	_timer_bar.set_anchors_preset(Control.PRESET_CENTER)
	_timer_bar.offset_left = -220
	_timer_bar.offset_right = 220
	_timer_bar.offset_top = 150
	_timer_bar.offset_bottom = 162
	_timer_bar.show_percentage = false
	_timer_bar.max_value = time_limit
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.12)
	_timer_bar.add_theme_stylebox_override("fill", fill)
	add_child(_timer_bar)
	_highlight()


func _style(l: Label, size: int, color: Color) -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	f.font_weight = 800
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 7)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _highlight() -> void:
	for i in _boxes.size():
		var sb := (_boxes[i] as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		if i < _index:
			sb.bg_color = Color(0.15, 0.45, 0.2, 0.95)
		elif i == _index:
			sb.bg_color = Color(0.5, 0.36, 0.12, 0.95)
		else:
			sb.bg_color = Color(0.1, 0.08, 0.06, 0.92)


func _unhandled_input(event: InputEvent) -> void:
	if _done or not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	var pressed := ""
	for k in KEYS:
		if event.is_action(k):
			pressed = k
	if pressed == "":
		return
	get_viewport().set_input_as_handled()
	press(pressed)


## Pulsación de una dirección (también la usan las pruebas automáticas).
func press(action: String) -> void:
	if _done:
		return
	if action == String(_seq[_index]):
		_index += 1
		_highlight()
		var snd := get_node_or_null("/root/AotSound")
		if snd != null:
			snd.call("play", "sword_swing", -4.0, 1.3, 0.0)
		if _index >= _seq.size():
			_finish(true)
	else:
		_time -= wrong_penalty
		var box := _boxes[_index] as PanelContainer
		var tw := box.create_tween()
		tw.tween_property(box, "modulate", Color(1, 0.3, 0.3), 0.05)
		tw.tween_property(box, "modulate", Color.WHITE, 0.2)


func _process(delta: float) -> void:
	if _done:
		return
	_time -= delta
	_timer_bar.value = maxf(_time, 0.0)
	_update_cam()
	if _time <= 0.0:
		_finish(false)


func _update_cam() -> void:
	if not is_instance_valid(_cam) or not is_instance_valid(victim) or not is_instance_valid(titan):
		return
	var fwd := titan.global_transform.basis.z.normalized()
	var side := titan.global_transform.basis.x.normalized()
	var size := float(titan.call("_health_world_scale")) if titan.has_method("_health_world_scale") else 9.0
	_cam.global_position = victim.global_position + fwd * size * 0.55 + side * size * 0.25 + Vector3.UP * size * 0.12
	_cam.look_at(victim.global_position + Vector3.UP * 0.4, Vector3.UP)


func _finish(escaped: bool) -> void:
	_done = true
	if is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if is_instance_valid(_cam):
		_cam.queue_free()
	finished.emit(escaped)
	queue_free()

extends CanvasLayer
## Pantalla de muerte del ARCADE (al estilo de la cámara de muerte de GTA V):
## cámara lenta, la imagen pierde el color, la cámara se aleja del cuerpo
## girando, viñeta oscura y un rótulo grande «HAS CAÍDO». Después aparecen:
##   · REVIVIR          — una oportunidad más donde caíste, con el 50 % de vida.
##   · VOLVER A INTENTAR — reinicia la partida desde la oleada 1.
##   · MENÚ PRINCIPAL
##
## La crean arcade_waves.gd (arcade) y story_director.gd (historia, con
## «REINTENTAR MISIÓN» en lugar de reiniciar la partida).

signal choice_made(choice: String)

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SLOW := 0.3
const INTRO_REAL := 2.6

var player: Node3D
var revives_left: int = 1
var subtitle: String = ""
## "arcade" o "story": en historia «reintentar» lo resuelve el director.
var mode: String = "arcade"

const AOT := preload("res://scripts/ui/aot_theme.gd")

var _cam: Camera3D
var _prev_cam: Camera3D
var _env: Environment
var _env_saved: Dictionary = {}
var _t: float = 0.0
var _buttons_shown := false
var _title: Label
var _sub: Label
var _box: VBoxContainer
var _from: Vector3
var _yaw0: float = 0.0
var _hidden: Array = []


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("death_screen")
	_prev_cam = get_viewport().get_camera_3d()
	# Si la KillCam seguía activa, no la devolvamos como cámara del jugador al
	# revivir: se libera al terminar y dejaría la escena sin cámara.
	if _prev_cam != null and _prev_cam.get_parent() != null \
			and _prev_cam.get_parent().name == "KillCam":
		_prev_cam = player.get("camera") as Camera3D
	_from = _prev_cam.global_position if _prev_cam != null else player.global_position + Vector3(0, 3, 5)
	var d := _from - player.global_position
	_yaw0 = atan2(d.x, d.z)
	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.far = 1500.0
	player.get_parent().add_child(_cam)
	_cam.global_position = _from
	_cam.look_at(player.global_position + Vector3.UP, Vector3.UP)
	_cam.current = true
	Engine.time_scale = SLOW
	_desaturate()
	# Plano limpio: fuera HUD (y su letrero de muerte antiguo), burbuja y mira.
	for n: String in ["HUD", "NapeAssist", "CharacterQuips"]:
		var ov := player.get_node_or_null(NodePath(n))
		if ov == null:
			continue
		# Puede que la KillCam ya los ocultara: hay que registrarlos igual
		# para devolverlos al revivir.
		ov.set("visible", false)
		_hidden.append(ov)
	_build_ui()
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "stomp", 0.0, 0.35, 0.0)


func _desaturate() -> void:
	var we := get_tree().current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we == null or we.environment == null:
		return
	_env = we.environment
	_env_saved = {
		"on": _env.adjustment_enabled, "sat": _env.adjustment_saturation,
		"con": _env.adjustment_contrast, "bri": _env.adjustment_brightness,
	}
	_env.adjustment_enabled = true


func _restore_env() -> void:
	if _env == null or _env_saved.is_empty():
		return
	_env.adjustment_enabled = bool(_env_saved["on"])
	_env.adjustment_saturation = float(_env_saved["sat"])
	_env.adjustment_contrast = float(_env_saved["con"])
	_env.adjustment_brightness = float(_env_saved["bri"])


func _serif(size: int, color: Color) -> Label:
	var l := Label.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	font.font_weight = 800
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_ui() -> void:
	# Viñeta: bordes oscuros que se cierran poco a poco.
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.85))
	g.add_point(0.55, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 0.5)
	gt.width = 256
	gt.height = 256
	var vig := TextureRect.new()
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.modulate.a = 0.0
	vig.name = "Vineta"
	add_child(vig)
	_title = _serif(96, Color(0.78, 0.08, 0.06))
	_title.text = "HAS CAÍDO"
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.offset_left = -600
	_title.offset_right = 600
	_title.offset_top = -150
	_title.offset_bottom = -40
	_title.pivot_offset = Vector2(600, 55)
	_title.modulate.a = 0.0
	add_child(_title)
	_sub = _serif(24, Color(0.9, 0.88, 0.82))
	_sub.text = subtitle
	_sub.set_anchors_preset(Control.PRESET_CENTER)
	_sub.offset_left = -600
	_sub.offset_right = 600
	_sub.offset_top = -38
	_sub.offset_bottom = -4
	_sub.modulate.a = 0.0
	add_child(_sub)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_CENTER)
	_box.offset_left = -220
	_box.offset_right = 220
	_box.offset_top = 20
	_box.offset_bottom = 240
	_box.add_theme_constant_override("separation", 12)
	_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_box.visible = false
	add_child(_box)
	_box.add_child(AOT.divider(440))
	var revive := _button("REVIVIR  (%d)" % revives_left if revives_left > 0 else "REVIVIR  (agotado)", "revive")
	revive.disabled = revives_left <= 0
	_box.add_child(revive)
	_box.add_child(_button("REINTENTAR MISIÓN" if mode == "story" else "VOLVER A INTENTAR", "retry"))
	_box.add_child(_button("MENÚ PRINCIPAL", "menu"))


func _button(text: String, choice: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(440, 54)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.theme = AOT.theme()
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(_choose.bind(choice))
	return b


func _process(_delta: float) -> void:
	var real := get_process_delta_time() / maxf(Engine.time_scale, 0.01) if not get_tree().paused else get_process_delta_time()
	_t += real
	var k := clampf(_t / INTRO_REAL, 0.0, 1.0)
	# Color fuera, contraste arriba (el «blanco y negro» de la muerte).
	if _env != null:
		_env.adjustment_saturation = lerpf(float(_env_saved.get("sat", 1.0)), 0.05, k)
		_env.adjustment_contrast = lerpf(float(_env_saved.get("con", 1.0)), 1.25, k)
		_env.adjustment_brightness = lerpf(float(_env_saved.get("bri", 1.0)), 0.85, k)
	(get_node("Vineta") as Control).modulate.a = k
	# Cámara: se aleja y sube mientras gira lentamente alrededor del cuerpo.
	if is_instance_valid(player) and is_instance_valid(_cam):
		var e := smoothstep(0.0, 1.0, k)
		var yaw := _yaw0 + e * 0.9
		var dist := lerpf(4.0, 14.0, e)
		var height := lerpf(2.5, 11.0, e)
		var target := player.global_position + Vector3(sin(yaw) * dist, height, cos(yaw) * dist)
		_cam.global_position = _from.lerp(target, minf(1.0, e * 1.4))
		_cam.look_at(player.global_position + Vector3.UP * 0.8, Vector3.UP)
	if _t > 0.6:
		var a := clampf((_t - 0.6) / 0.4, 0.0, 1.0)
		_title.modulate.a = a
		_sub.modulate.a = a
		_title.scale = Vector2.ONE * lerpf(1.25, 1.0, a)
	if k >= 1.0 and not _buttons_shown:
		_buttons_shown = true
		_box.visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var first := _box.get_child(1) as Button
		(first if not first.disabled else _box.get_child(2) as Button).grab_focus()


func _choose(choice: String) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_restore_env()
	for ov in _hidden:
		if is_instance_valid(ov):
			ov.set("visible", true)
	var death_label := player.get_node_or_null(^"HUD/DeathLabel") as CanvasItem if is_instance_valid(player) else null
	if death_label != null:
		death_label.visible = false
	match choice:
		"revive":
			if is_instance_valid(_prev_cam):
				_prev_cam.current = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		"retry":
			if mode == "story":
				if is_instance_valid(_prev_cam):
					_prev_cam.current = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				get_tree().reload_current_scene()
		"menu":
			get_tree().root.set_meta("game_mode", mode)
			get_tree().change_scene_to_file(MENU_SCENE)
	choice_made.emit(choice)
	if is_instance_valid(_cam):
		_cam.queue_free()
	queue_free()


func _exit_tree() -> void:
	if Engine.time_scale < 0.9:
		Engine.time_scale = 1.0
	_restore_env()

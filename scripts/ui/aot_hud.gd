extends CanvasLayer
## HUD estilo Attack on Titan: placa de acero con filo dorado, retrato en
## marco remachado, emblema de las Alas de la Libertad, barra de vida con forma
## de hoja y barra de gas de acero. Reutiliza los nodos de player_hud.tscn
## (Portrait, NameLabel, HealthBar, GasBar...) para no romper a los jugadores.

const AOT := preload("res://scripts/ui/aot_theme.gd")

const PLATE := Rect2(14, 14, 404, 150)


func _ready() -> void:
	# Diseño ya guardado en player_hud.tscn (tools/bake_ui_scenes.gd): se
	# respeta lo que haya en la escena, editable desde el editor.
	if has_meta("aot_baked"):
		return
	var old_frame := get_node_or_null("TextureRect") as TextureRect
	if old_frame != null:
		old_frame.visible = false
	var plate := NinePatchRect.new()
	plate.name = "AotPlate"
	plate.texture = AOT.tex("hud_plate")
	plate.patch_margin_left = 30
	plate.patch_margin_right = 30
	plate.patch_margin_top = 30
	plate.patch_margin_bottom = 30
	plate.position = PLATE.position
	plate.size = PLATE.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	move_child(plate, 0)

	var portrait := get_node_or_null("Portrait") as TextureRect
	if portrait != null:
		portrait.position = PLATE.position + Vector2(20, 22)
		portrait.size = Vector2(104, 104)
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var frame := TextureRect.new()
		frame.name = "PortraitFrame"
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.texture = AOT.tex("portrait_frame")
		frame.position = portrait.position - Vector2(10, 10)
		frame.size = portrait.size + Vector2(20, 20)
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(frame)
		move_child(frame, portrait.get_index() + 1)

	var emblem := AOT.emblem(40)
	emblem.name = "AotEmblem"
	emblem.position = PLATE.position + Vector2(PLATE.size.x - 54, PLATE.size.y - 52)
	emblem.size = Vector2(40, 40)
	add_child(emblem)

	var x0 := PLATE.position.x + 146
	_label("NameLabel", Vector2(x0, PLATE.position.y + 16), 19, AOT.GOLD, true)
	_label("HealthLabel", Vector2(x0, PLATE.position.y + 48), 13, AOT.TEXT, false)
	_label("GasLabel", Vector2(x0, PLATE.position.y + 96), 13, AOT.TEXT, false)

	var hp := get_node_or_null("HealthBar") as ProgressBar
	if hp != null:
		hp.position = Vector2(x0 - 2, PLATE.position.y + 68)
		hp.size = Vector2(240, 22)
		hp.add_theme_stylebox_override("background", AOT.box("bar_frame", 16, 0, 0, 0))
		hp.add_theme_stylebox_override("fill", AOT.box("bar_health", 16, 0, 0, 0))
		if hp.has_method("refresh_style"):
			hp.call("refresh_style")
	var gas := get_node_or_null("GasBar") as ProgressBar
	if gas != null:
		gas.position = Vector2(x0 - 2, PLATE.position.y + 116)
		gas.size = Vector2(196, 18)
		gas.add_theme_stylebox_override("background", AOT.box("bar_frame", 14, 0, 0, 0))
		gas.add_theme_stylebox_override("fill", AOT.box("bar_gas", 14, 0, 0, 0))
		if gas.has_method("refresh_style"):
			gas.call("refresh_style")

	var death := get_node_or_null("DeathLabel") as Label
	if death != null:
		death.add_theme_font_override("font", AOT.font())
		death.add_theme_color_override("font_color", Color(0.8, 0.1, 0.07))
		death.add_theme_color_override("font_outline_color", Color.BLACK)
		death.add_theme_constant_override("outline_size", 10)


func _label(node_name: String, pos: Vector2, font_size: int, color: Color, serif: bool) -> void:
	var l := get_node_or_null(node_name) as Label
	if l == null:
		return
	l.position = pos
	l.size = Vector2(PLATE.end.x - pos.x - 14, font_size + 10)
	if serif:
		l.add_theme_font_override("font", AOT.font())
	else:
		l.add_theme_font_override("font", AOT.font(false))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.clip_text = true

extends RefCounted
## Tema visual común estilo Attack on Titan: botones de acero con filo dorado,
## paneles con ornamentos, estandarte para títulos y el emblema de las Alas de
## la Libertad. Las imágenes salen de tools/generate_ui_art.gd.

const DIR := "res://assets/ui/aot/"
const GOLD := Color(0.96, 0.84, 0.55)
const GOLD_HI := Color(1.0, 0.95, 0.78)
const TEXT := Color(0.93, 0.89, 0.80)

static var _theme: Theme = null
static var _fonts: Dictionary = {}


static func tex(name: String) -> Texture2D:
	var path := DIR + name + ".png"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func font(bold: bool = true) -> Font:
	var key := "b" if bold else "r"
	if not _fonts.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman"])
		f.font_weight = 700 if bold else 400
		_fonts[key] = f
	return _fonts[key]


## StyleBox de 9 partes a partir de una imagen generada.
static func box(name: String, margin: float, content_h: float, content_v: float, margin_v: float = -1.0) -> StyleBox:
	var t := tex(name)
	if t == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(0.1, 0.09, 0.07, 0.92)
		flat.border_color = GOLD
		flat.set_border_width_all(2)
		return flat
	var s := StyleBoxTexture.new()
	s.texture = t
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	var mv := margin_v if margin_v >= 0.0 else minf(margin, t.get_height() * 0.45)
	s.texture_margin_top = mv
	s.texture_margin_bottom = mv
	s.content_margin_left = content_h
	s.content_margin_right = content_h
	s.content_margin_top = content_v
	s.content_margin_bottom = content_v
	return s


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, box("btn_normal", 34, 30, 8))
		t.set_stylebox("hover", type, box("btn_hover", 34, 30, 8))
		t.set_stylebox("pressed", type, box("btn_pressed", 34, 30, 8))
		t.set_stylebox("disabled", type, box("btn_disabled", 34, 30, 8))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, GOLD)
		t.set_color("font_hover_color", type, GOLD_HI)
		t.set_color("font_focus_color", type, GOLD_HI)
		t.set_color("font_pressed_color", type, Color(0.85, 0.72, 0.45))
		t.set_color("font_disabled_color", type, Color(0.5, 0.48, 0.44))
		t.set_color("font_outline_color", type, Color(0, 0, 0, 0.9))
		t.set_constant("outline_size", type, 4)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	t.set_constant("outline_size", "Label", 3)
	for type2: String in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", type2, box("panel", 44, 34, 30))
	t.set_stylebox("panel", "PopupMenu", box("panel", 44, 16, 16))
	t.set_color("font_color", "PopupMenu", GOLD)
	t.set_color("font_hover_color", "PopupMenu", GOLD_HI)
	t.set_stylebox("hover", "PopupMenu", box("btn_hover", 34, 10, 4))
	# Deslizadores.
	t.set_stylebox("slider", "HSlider", box("slider_track", 10, 0, 6))
	var area := StyleBoxFlat.new()
	area.bg_color = Color(0.80, 0.64, 0.34, 0.85)
	area.content_margin_top = 4
	area.content_margin_bottom = 4
	t.set_stylebox("grabber_area", "HSlider", area)
	t.set_stylebox("grabber_area_highlight", "HSlider", area)
	if tex("grabber") != null:
		t.set_icon("grabber", "HSlider", tex("grabber"))
		t.set_icon("grabber_highlight", "HSlider", tex("grabber_hi"))
	# Barras.
	t.set_stylebox("background", "ProgressBar", box("bar_frame", 18, 0, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box("bar_health", 18, 0, 0, 0))
	# Scroll.
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.80, 0.64, 0.34, 0.8)
	grab.set_corner_radius_all(3)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.45)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", track)
	_theme = t
	return t


## Aplica el tema a un árbol de UI y quita los estilos planos antiguos de los
## botones y paneles para que se vean las texturas nuevas.
static func apply(root: Control, strip: bool = true) -> void:
	root.theme = theme()
	if strip:
		_strip(root)


static func _strip(n: Node) -> void:
	if n is Button:
		for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			(n as Control).remove_theme_stylebox_override(st)
		(n as Control).remove_theme_color_override("font_color")
		(n as Control).remove_theme_color_override("font_hover_color")
	elif n is PanelContainer or n is Panel:
		(n as Control).remove_theme_stylebox_override("panel")
	elif n is HSlider:
		for st2: String in ["slider", "grabber_area", "grabber_area_highlight"]:
			(n as Control).remove_theme_stylebox_override(st2)
	for c in n.get_children():
		_strip(c)


static func button(text: String, min_size: Vector2 = Vector2(420, 58), font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.theme = theme()
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_ALL
	return b


## Título dentro de un estandarte rojo con puntas de hoja.
static func banner(text: String, font_size: int = 40, width: float = 640.0) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, font_size * 2.1)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := NinePatchRect.new()
	bg.name = "BannerArt"
	bg.texture = tex("banner")
	bg.patch_margin_left = 120
	bg.patch_margin_right = 120
	bg.patch_margin_top = 20
	bg.patch_margin_bottom = 20
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	var l := Label.new()
	l.name = "Text"
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.01, 0.01))
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 3)
	holder.add_child(l)
	return holder


static func emblem(side: float = 96.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("emblem")
	r.custom_minimum_size = Vector2(side, side)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func divider(width: float = 420.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex("divider")
	r.custom_minimum_size = Vector2(width, 22)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Viñeta oscura en los bordes para dar profundidad a los fondos.
static func vignette() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.75))
	g.add_point(0.55, Color(0, 0, 0, 0.05))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	gt.width = 256
	gt.height = 256
	var r := TextureRect.new()
	r.texture = gt
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

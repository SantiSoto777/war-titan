extends CanvasLayer
## Interfaz del modo historia (estilo AoT):
## - franjas negras de cine, fundidos y destello de relámpago;
## - rótulo de capítulo ("CAPÍTULO 1 — ...");
## - subtítulos del narrador con texto que se escribe solo;
## - panel de objetivo de misión con progreso y cronómetro;
## - tarjeta de resultados con rango (S/A/B/C).

signal advance_pressed

const BRONZE := Color(0.74, 0.58, 0.32)
const LEATHER := Color(0.1, 0.08, 0.065, 0.92)
const CLOAK := Color(0.17, 0.28, 0.21, 0.97)
const AOT := preload("res://scripts/ui/aot_theme.gd")

var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _fade: ColorRect
var _flash: ColorRect
var _card: Label
var _card_sub: Label
var _narr_panel: PanelContainer
var _narr_label: Label
var _narr_hint: Label
var _narr_ja: Label
var _obj_panel: PanelContainer
var _obj_title: Label
var _obj_text: Label
var _obj_timer: Label
var _results: PanelContainer
var _results_label: Label
var _serif: SystemFont
var _serif_italic: SystemFont
var _letterbox_on := false
var _card_div: Control
var _card_emblem: Control


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("hide_on_pause")
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman"])
	_serif.font_weight = 700
	_serif_italic = SystemFont.new()
	_serif_italic.font_names = _serif.font_names
	_serif_italic.font_italic = true

	_top_bar = _bar(true)
	_bottom_bar = _bar(false)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 0.95, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)

	_card = _make_label(52, Color(0.96, 0.84, 0.55), _serif)
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.anchor_left = 0.0
	_card.anchor_right = 1.0
	_card.offset_top = -70
	_card.offset_bottom = 0
	_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.modulate.a = 0.0
	add_child(_card)
	_card_sub = _make_label(26, Color(0.88, 0.8, 0.62), _serif_italic)
	_card_sub.set_anchors_preset(Control.PRESET_CENTER)
	_card_sub.anchor_left = 0.0
	_card_sub.anchor_right = 1.0
	_card_sub.offset_top = 6
	_card_sub.offset_bottom = 60
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_sub.modulate.a = 0.0
	add_child(_card_sub)

	_card_div = AOT.divider(520)
	_card_div.set_anchors_preset(Control.PRESET_CENTER)
	_card_div.offset_left = -260
	_card_div.offset_right = 260
	_card_div.offset_top = -6
	_card_div.offset_bottom = 16
	_card_div.modulate.a = 0.0
	add_child(_card_div)
	_card_emblem = AOT.emblem(90)
	_card_emblem.set_anchors_preset(Control.PRESET_CENTER)
	_card_emblem.offset_left = -45
	_card_emblem.offset_right = 45
	_card_emblem.offset_top = -170
	_card_emblem.offset_bottom = -80
	_card_emblem.modulate.a = 0.0
	add_child(_card_emblem)

	_build_narration()
	_build_objective()
	_build_results()


func _bar(top: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = 0.0
	r.anchor_right = 1.0
	if top:
		r.anchor_top = 0.0
		r.anchor_bottom = 0.0
		r.offset_bottom = 0.0
	else:
		r.anchor_top = 1.0
		r.anchor_bottom = 1.0
		r.offset_top = 0.0
	add_child(r)
	return r


func _make_label(size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Panel de acero con filo dorado (arte de tools/generate_ui_art.gd).
func _panel_style(bg: Color) -> StyleBox:
	if AOT.tex("panel") != null:
		return AOT.box("panel_light" if bg == CLOAK else "panel", 40, 30, 22)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = BRONZE
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 8
	return s


func _build_narration() -> void:
	_narr_panel = PanelContainer.new()
	_narr_panel.add_theme_stylebox_override("panel", _panel_style(LEATHER))
	_narr_panel.anchor_left = 0.12
	_narr_panel.anchor_right = 0.88
	_narr_panel.anchor_top = 1.0
	_narr_panel.anchor_bottom = 1.0
	_narr_panel.offset_top = -190
	_narr_panel.offset_bottom = -40
	_narr_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	_narr_panel.add_child(box)
	var head := _make_label(15, Color(0.96, 0.82, 0.5), _serif)
	head.text = "NARRADOR"
	box.add_child(head)
	# Línea original en japonés (la voz del narrador) sobre el subtítulo.
	_narr_ja = _make_label(15, Color(0.82, 0.76, 0.62), _serif)
	_narr_ja.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narr_ja.visible = false
	box.add_child(_narr_ja)
	_narr_label = _make_label(22, Color(0.95, 0.92, 0.85), _serif_italic)
	_narr_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narr_label.add_theme_constant_override("outline_size", 4)
	box.add_child(_narr_label)
	_narr_hint = _make_label(13, Color(0.75, 0.68, 0.52), _serif)
	_narr_hint.text = "[Espacio / Enter] continuar"
	_narr_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_narr_hint)
	_narr_panel.visible = false
	add_child(_narr_panel)


func _build_objective() -> void:
	_obj_panel = PanelContainer.new()
	_obj_panel.add_theme_stylebox_override("panel", _panel_style(LEATHER))
	_obj_panel.anchor_left = 1.0
	_obj_panel.anchor_right = 1.0
	_obj_panel.offset_left = -470
	_obj_panel.offset_right = -20
	_obj_panel.offset_top = 270
	_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	_obj_panel.add_child(box)
	var ribbon := PanelContainer.new()
	var rs: StyleBox = AOT.box("banner", 44, 30, 5)
	if rs is StyleBoxTexture:
		(rs as StyleBoxTexture).texture_margin_top = 20
		(rs as StyleBoxTexture).texture_margin_bottom = 20
	ribbon.add_theme_stylebox_override("panel", rs)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_obj_title = _make_label(15, Color(0.96, 0.82, 0.5), _serif)
	ribbon.add_child(_obj_title)
	box.add_child(ribbon)
	_obj_text = _make_label(19, Color(0.95, 0.92, 0.85), _serif)
	_obj_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_text.add_theme_constant_override("outline_size", 4)
	box.add_child(_obj_text)
	_obj_timer = _make_label(17, Color(0.88, 0.8, 0.62), _serif_italic)
	box.add_child(_obj_timer)
	_obj_panel.visible = false
	add_child(_obj_panel)


func _build_results() -> void:
	_results = PanelContainer.new()
	_results.add_theme_stylebox_override("panel", _panel_style(LEATHER))
	_results.set_anchors_preset(Control.PRESET_CENTER)
	_results.offset_left = -300
	_results.offset_right = 300
	_results.offset_top = -170
	_results.offset_bottom = 170
	_results.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_results_label = _make_label(22, Color(0.95, 0.9, 0.8), _serif)
	_results_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_results_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_results.add_child(_results_label)
	_results.visible = false
	add_child(_results)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump"):
		advance_pressed.emit()


# ==========================================
# API
# ==========================================

func letterbox(on: bool, time: float = 0.6) -> void:
	_letterbox_on = on
	var h := 90.0 if on else 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_top_bar, "offset_bottom", h, time)
	tw.tween_property(_bottom_bar, "offset_top", -h, time)


func fade_to(alpha: float, time: float = 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, time)
	await tw.finished


func flash(strength: float = 1.0, time: float = 0.5) -> void:
	_flash.color.a = strength
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, time)


func red_pulse() -> void:
	_flash.color = Color(0.6, 0.0, 0.0, 0.7)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 1.2)
	tw.tween_callback(func() -> void: _flash.color = Color(1, 1, 0.95, 0))


func chapter_card(title: String, subtitle: String, hold: float = 2.6) -> void:
	_card.text = title
	_card_sub.text = subtitle
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 1.0, 0.8)
	tw.tween_property(_card_sub, "modulate:a", 1.0, 1.1)
	tw.tween_property(_card_div, "modulate:a", 1.0, 1.0)
	tw.tween_property(_card_emblem, "modulate:a", 1.0, 0.9)
	await tw.finished
	await get_tree().create_timer(hold, false).timeout
	var tw2 := create_tween().set_parallel(true)
	tw2.tween_property(_card, "modulate:a", 0.0, 0.7)
	tw2.tween_property(_card_sub, "modulate:a", 0.0, 0.7)
	tw2.tween_property(_card_div, "modulate:a", 0.0, 0.7)
	tw2.tween_property(_card_emblem, "modulate:a", 0.0, 0.7)
	await tw2.finished


## Muestra una línea del narrador y espera a que acabe la voz (o a que el
## jugador pulse Espacio/Enter). `voice` puede ser null.
func narrate(text: String, voice: AudioStream, player: AudioStreamPlayer, min_time: float = 2.5, ja_text: String = "") -> void:
	_narr_panel.visible = true
	_narr_ja.text = ja_text
	_narr_ja.visible = ja_text != ""
	_narr_label.text = text
	_narr_label.visible_ratio = 0.0
	var type_time := clampf(text.length() * 0.028, 0.6, 4.0)
	var tw := create_tween()
	tw.tween_property(_narr_label, "visible_ratio", 1.0, type_time)
	var wait := maxf(min_time, type_time + 1.2)
	if voice != null and player != null:
		player.stream = voice
		player.play()
		wait = maxf(wait, voice.get_length() + 0.4)
	var skipped := [false]
	var on_skip := func() -> void: skipped[0] = true
	advance_pressed.connect(on_skip)
	var t := 0.0
	while t < wait and not skipped[0]:
		await get_tree().process_frame
		t += get_process_delta_time() * (0.0 if get_tree().paused else 1.0)
	advance_pressed.disconnect(on_skip)
	if player != null:
		player.stop()
	_narr_label.visible_ratio = 1.0


func hide_narration() -> void:
	_narr_panel.visible = false


func show_objective(title: String, text: String) -> void:
	_obj_title.text = title
	_obj_text.text = text
	_obj_timer.text = ""
	_obj_panel.visible = true
	_obj_panel.modulate.a = 0.0
	create_tween().tween_property(_obj_panel, "modulate:a", 1.0, 0.4)


func update_objective(text: String, timer_text: String = "") -> void:
	_obj_text.text = text
	_obj_timer.text = timer_text


func hide_objective() -> void:
	_obj_panel.visible = false


func show_results(text: String, hold: float = 4.0) -> void:
	_results_label.text = text
	_results.visible = true
	_results.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_results, "modulate:a", 1.0, 0.4)
	await get_tree().create_timer(hold, false).timeout
	_results.visible = false

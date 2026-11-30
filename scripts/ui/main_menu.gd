extends Control

@export_file("*.tscn") var game_scene_path: String = "res://scenes/mundo/world.tscn"
@export_file("*.tscn") var loading_scene_path: String = "res://scenes/ui/loading_screen.tscn"

@onready var main_panel: Control = $Panel/MainMenu
@onready var character_panel: Control = $Panel/CharacterSelect
@onready var settings_panel: Control = $Panel/SettingsMenu
@onready var keybinds_panel: Control = $Panel/KeybindsMenu

@onready var volume_slider: HSlider = $Panel/SettingsMenu/VBox/VolumeRow/VolumeSlider
@onready var volume_value: Label = $Panel/SettingsMenu/VBox/VolumeRow/VolumeValue
@onready var sensitivity_slider: HSlider = $Panel/SettingsMenu/VBox/SensitivityRow/SensitivitySlider
@onready var sensitivity_value: Label = $Panel/SettingsMenu/VBox/SensitivityRow/SensitivityValue
@onready var resolution_slider: HSlider = get_node_or_null("Panel/SettingsMenu/VBox/ResolutionRow/ResolutionSlider")
@onready var resolution_value: Label = get_node_or_null("Panel/SettingsMenu/VBox/ResolutionRow/ResolutionValue")
@onready var keybinds_list: VBoxContainer = get_node_or_null("Panel/KeybindsMenu/KeyPanel/VBox/Scroll/KeybindsList")
@onready var capture_label: Label = get_node_or_null("Panel/KeybindsMenu/KeyPanel/VBox/CaptureLabel") if get_node_or_null("Panel/KeybindsMenu/KeyPanel/VBox/CaptureLabel") else get_node_or_null("Panel/KeybindsMenu/VBox/CaptureLabel")
## Autoloads se resuelven una sola vez: los eventos de ratón llegan a cientos
## por segundo y repetir get_node_or_null() en ese camino generaba micro-cortes.
@onready var _sound_node: Node = get_node_or_null("/root/AotSound")
@onready var _settings_node: Node = get_node_or_null("/root/GameSettings")

var _waiting_action: StringName = &""
var _keybind_buttons: Dictionary = {}
## El hover sigue sonando, pero como máximo una vez por 150 ms y solo al
## entrar en el botón, no por cada evento de movimiento del ratón.
var _last_hover_sound_ms: int = 0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_restyle_menu()
	_connect_buttons()
	_setup_menu_music()
	_show_main()
	_setup_settings_ui()
	_build_keybinds()
	_fit_to_viewport()
	if not get_viewport().size_changed.is_connected(_fit_to_viewport):
		get_viewport().size_changed.connect(_fit_to_viewport)


## Con stretch desactivado el viewport crece en pantalla completa; escalar la
## raíz evita que los botones se vean pequeños sin tocar `project.godot`.
func _fit_to_viewport() -> void:
	UIFIT.fit(self)


func _setup_menu_music() -> void:
	var music := get_node_or_null("MenuMusic") as AudioStreamPlayer
	if music == null:
		return
	var stream := music.stream
	if stream == null:
		stream = load("res://assets/audio/UI MUSIC/Shingeki no Kyojin - Attack on Titan Fight Theme.mp3")
		music.stream = stream
	if stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	if not music.playing:
		music.play()


func _connect_buttons() -> void:
	var play_btn := get_node_or_null("Panel/MainMenu/VBox/PlayButton") as BaseButton
	var levi_btn := get_node_or_null("Panel/CharacterSelect/VBox/LeviButton") as BaseButton
	var eren_btn := get_node_or_null("Panel/CharacterSelect/VBox/ErenButton") as BaseButton
	var back_character_btn := get_node_or_null("Panel/CharacterSelect/VBox/BackButton") as BaseButton
	var settings_btn := get_node_or_null("Panel/MainMenu/VBox/SettingsButton") as BaseButton
	var quit_btn := get_node_or_null("Panel/MainMenu/VBox/QuitButton") as BaseButton
	var keybinds_btn := get_node_or_null("Panel/SettingsMenu/VBox/KeybindsButton") as BaseButton
	var back_settings_btn := get_node_or_null("Panel/SettingsMenu/VBox/BackButton") as BaseButton
	var back_keybinds_btn := (get_node_or_null("Panel/KeybindsMenu/KeyPanel/VBox/BackButton") if get_node_or_null("Panel/KeybindsMenu/KeyPanel/VBox/BackButton") else get_node_or_null("Panel/KeybindsMenu/VBox/BackButton")) as BaseButton

	if play_btn and not play_btn.pressed.is_connected(_on_play_pressed):
		play_btn.pressed.connect(_on_play_pressed)
	if levi_btn and not levi_btn.pressed.is_connected(_on_levi_pressed):
		levi_btn.pressed.connect(_on_levi_pressed)
	if eren_btn and not eren_btn.pressed.is_connected(_on_eren_pressed):
		eren_btn.pressed.connect(_on_eren_pressed)
	if back_character_btn and not back_character_btn.pressed.is_connected(_on_back_from_character_pressed):
		back_character_btn.pressed.connect(_on_back_from_character_pressed)

	# Feedback al entrar con el ratón (mouse_entered, un disparo por botón) y al
	# enfocar con teclado/gamepad. Antes se usaba gui_input y sonaba por CADA
	# InputEventMouseMotion: con un ratón de 1000 Hz salían cientos de sonidos
	# y se creaban/destruían reproductores sin parar.
	for button in [levi_btn, eren_btn, back_character_btn]:
		if button == null:
			continue
		if not button.mouse_entered.is_connected(_on_character_button_hovered):
			button.mouse_entered.connect(_on_character_button_hovered)
		if not button.focus_entered.is_connected(_on_character_button_focused):
			button.focus_entered.connect(_on_character_button_focused)
	if settings_btn and not settings_btn.pressed.is_connected(_on_settings_pressed):
		settings_btn.pressed.connect(_on_settings_pressed)
	if quit_btn and not quit_btn.pressed.is_connected(_on_quit_pressed):
		quit_btn.pressed.connect(_on_quit_pressed)
	if keybinds_btn and not keybinds_btn.pressed.is_connected(_on_keybinds_pressed):
		keybinds_btn.pressed.connect(_on_keybinds_pressed)
	if back_settings_btn and not back_settings_btn.pressed.is_connected(_on_back_from_settings_pressed):
		back_settings_btn.pressed.connect(_on_back_from_settings_pressed)
	if back_keybinds_btn and not back_keybinds_btn.pressed.is_connected(_on_back_from_keybinds_pressed):
		back_keybinds_btn.pressed.connect(_on_back_from_keybinds_pressed)


func _show_main() -> void:
	_hide_extra_panels()
	_set_background("bg_principal")
	main_panel.visible = true
	character_panel.visible = false
	settings_panel.visible = false
	keybinds_panel.visible = false
	_waiting_action = &""


func _show_character_select() -> void:
	if _mode_panel != null:
		_mode_panel.visible = false
	main_panel.visible = false
	character_panel.visible = true
	settings_panel.visible = false
	keybinds_panel.visible = false
	_waiting_action = &""


## Fondo del menú: el principal lleva el título; el resto, el de selección.
func _set_background(name: String) -> void:
	var tr := get_node_or_null("Background") as TextureRect
	var t := AOT.tex(name)
	if tr != null and t != null:
		tr.texture = t


func _hide_extra_panels() -> void:
	if _mode_panel != null:
		_mode_panel.visible = false
	if _roster_panel != null:
		_roster_panel.visible = false


func _show_settings() -> void:
	_hide_extra_panels()
	_set_background("bg_seleccion")
	main_panel.visible = false
	character_panel.visible = false
	settings_panel.visible = true
	keybinds_panel.visible = false
	_refresh_settings_ui()


func _show_keybinds() -> void:
	_hide_extra_panels()
	_set_background("bg_seleccion")
	main_panel.visible = false
	character_panel.visible = false
	settings_panel.visible = false
	keybinds_panel.visible = true
	_waiting_action = &""
	_refresh_keybinds()
	if capture_label:
		capture_label.text = "Selecciona una acción y pulsa la nueva tecla/botón."


func _setup_settings_ui() -> void:
	if volume_slider:
		volume_slider.min_value = 0.0
		volume_slider.max_value = 100.0
		volume_slider.step = 1.0
		if not volume_slider.value_changed.is_connected(_on_volume_changed):
			volume_slider.value_changed.connect(_on_volume_changed)
	if sensitivity_slider:
		sensitivity_slider.min_value = 0.02
		sensitivity_slider.max_value = 2.0
		sensitivity_slider.step = 0.01
		if not sensitivity_slider.value_changed.is_connected(_on_sensitivity_changed):
			sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	if resolution_slider:
		resolution_slider.min_value = 0.5
		resolution_slider.max_value = 1.0
		resolution_slider.step = 0.05
		if not resolution_slider.value_changed.is_connected(_on_resolution_changed):
			resolution_slider.value_changed.connect(_on_resolution_changed)
		var gs_q = _gs()
		if gs_q and gs_q.has_method("build_quality_row"):
			var opt: OptionButton = gs_q.build_quality_row(resolution_slider.get_parent())
			if opt != null:
				opt.item_selected.connect(func(_i: int) -> void: _refresh_settings_ui())
	_refresh_settings_ui()


func _refresh_settings_ui() -> void:
	var gs = _gs()
	var vol := 100.0
	var sens := 0.2
	var res_scale := 1.0
	if gs:
		vol = gs.master_volume * 100.0
		sens = gs.mouse_sensitivity * 100.0
		res_scale = gs.resolution_scale
	if volume_slider:
		volume_slider.set_value_no_signal(vol)
	if volume_value:
		volume_value.text = "%d%%" % int(round(vol))
	if sensitivity_slider:
		sensitivity_slider.set_value_no_signal(sens)
	if sensitivity_value:
		sensitivity_value.text = "%.2f" % sens
	if resolution_slider:
		resolution_slider.set_value_no_signal(res_scale)
	if resolution_value:
		resolution_value.text = "%d%%" % int(round(res_scale * 100.0))


func _on_volume_changed(value: float) -> void:
	if volume_value:
		volume_value.text = "%d%%" % int(round(value))
	var gs = _gs()
	if gs:
		gs.set_master_volume(value / 100.0)
		gs.save_settings()


func _on_sensitivity_changed(value: float) -> void:
	if sensitivity_value:
		sensitivity_value.text = "%.2f" % value
	var gs = _gs()
	if gs:
		gs.set_mouse_sensitivity(value / 100.0)
		gs.save_settings()


func _on_resolution_changed(value: float) -> void:
	if resolution_value:
		resolution_value.text = "%d%%" % int(round(value * 100.0))
	var gs = _gs()
	if gs:
		gs.set_resolution_scale(value)
		gs.save_settings()


func _build_keybinds() -> void:
	if keybinds_list == null:
		return
	for child in keybinds_list.get_children():
		child.queue_free()
	_keybind_buttons.clear()

	var gs = _gs()
	var actions: Array = []
	if gs:
		actions = gs.REMAPPABLE_ACTIONS
	else:
		actions = ["move_left","move_forward","move_back","move_right","sprint","jump","climb","hook_left","hook_right","attack"]

	for action in actions:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var lbl := Label.new()
		lbl.text = gs.get_action_label(action) if gs else String(action)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 0)
		btn.text = gs.get_action_events_text(action) if gs else "..."
		btn.pressed.connect(func():
			_ui_click()
			_begin_capture(action)
		)
		row.add_child(btn)

		keybinds_list.add_child(row)
		_keybind_buttons[action] = btn


func _refresh_keybinds() -> void:
	var gs = _gs()
	if gs == null:
		return
	for action in _keybind_buttons.keys():
		var btn := _keybind_buttons[action] as Button
		if btn:
			btn.text = gs.get_action_events_text(action)


func _begin_capture(action: StringName) -> void:
	_waiting_action = action
	var gs = _gs()
	var label_text: String = String(action)
	if gs:
		label_text = gs.get_action_label(action)
	if capture_label:
		capture_label.text = "Pulsa una tecla o botón para: " + label_text + " (Esc para cancelar)"


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_action == &"":
		return
	if event is InputEventKey and not event.pressed:
		return
	if event is InputEventMouseButton and not event.pressed:
		return
	if event is InputEventMouseMotion:
		return

	if event.is_action_pressed("ui_cancel"):
		_ui_back()
		_waiting_action = &""
		if capture_label:
			capture_label.text = "Asignación cancelada."
		accept_event()
		return

	var gs = _gs()
	if gs:
		gs.set_action_event(_waiting_action, event)
		gs.save_settings()
		_refresh_keybinds()
	if capture_label:
		capture_label.text = "Tecla asignada. Selecciona otra acción o vuelve atrás."
	_waiting_action = &""
	accept_event()


func _gs():
	return _settings_node


func _ui_click() -> void:
	if _sound_node != null:
		_sound_node.call("ui_click")


func _ui_back() -> void:
	if _sound_node != null:
		_sound_node.call("ui_back")


func _on_play_pressed() -> void:
	_ui_click()
	_show_mode_select()


# ==========================================
# ELECCIÓN DE MODO: ARCADE / HISTORIA
# ==========================================

var _mode_panel: Control = null
var _roster_panel: Control = null
var _roster_selected: String = "levi"
var _roster_info: Label = null
var _roster_name: Label = null
var _roster_portrait: TextureRect = null
var _roster_stats: VBoxContainer = null

const ROSTER := preload("res://scripts/personajes/aot_roster.gd")
const AOT := preload("res://scripts/ui/aot_theme.gd")
const UIFIT := preload("res://scripts/ui/ui_fit.gd")
const TROST_SCENE := "res://scenes/historia/trost.tscn"
const LEVI_PORTRAIT := "res://assets/ui/retratos/LEVI CHARACTER.jpg"
const EREN_PORTRAIT := "res://assets/ui/retratos/EREN CHARACTER.jpg"

const CHARACTER_INFO := {
	"levi": "LEVI ACKERMAN — El mejor personaje: ejecuta la nuca de cualquier titán al instante.\nODM rápido · Combo de 4 golpes · Giro taladro · Daño corporal normal · Volteretas.",
	"eren": "EREN JAEGER — H alterna humano/titán; ya transformado, G ruge y detiene a los titanes.\nTitán: puñetazos, patadas (clic der.) y guardia (F).",
}


func _aot_button(text: String, sub: String) -> Button:
	var b := AOT.button(text + ("\n" + sub if sub != "" else ""), Vector2(560, 92 if sub != "" else 58), 24 if sub != "" else 21)
	b.mouse_entered.connect(_on_character_button_hovered)
	return b


## Emblema pequeño para los botones del menú principal.
func _small_emblem(side: int) -> Texture2D:
	var t := AOT.tex("emblem")
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


## Cambia los botones de imagen antiguos por los diseños AoT nuevos (mismos
## nombres de nodo, así las conexiones y las pruebas siguen funcionando).
func _restyle_menu() -> void:
	# Diseño ya guardado en main_menu.tscn: no se vuelve a montar.
	if has_meta("aot_baked"):
		return
	AOT.apply(self)
	var labels := {"PlayButton": "JUGAR", "SettingsButton": "AJUSTES", "QuitButton": "SALIR"}
	var icon := _small_emblem(34)
	for n: String in labels:
		var old := get_node_or_null("Panel/MainMenu/VBox/" + n) as TextureButton
		if old == null:
			continue
		var b := AOT.button(String(labels[n]), Vector2(330, 64), 24)
		b.name = n
		b.visible = old.visible
		b.size_flags_horizontal = old.size_flags_horizontal
		b.icon = icon
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("h_separation", 14)
		b.mouse_entered.connect(_on_character_button_hovered)
		var parent := old.get_parent()
		var idx := old.get_index()
		parent.remove_child(old)
		old.queue_free()
		parent.add_child(b)
		parent.move_child(b, idx)
	# Fondos propios renderizados desde el juego (tools/render_menu_backgrounds.gd).
	for pair: Array in [["Background", "bg_principal"], ["Panel/CharacterSelect/TextureRect", "bg_seleccion"]]:
		var tr := get_node_or_null(String(pair[0])) as TextureRect
		var t := AOT.tex(String(pair[1]))
		if tr != null and t != null:
			tr.texture = t
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Botones bajo el título del fondo, en la columna oscura de la izquierda.
	var main_box := get_node_or_null("Panel/MainMenu/VBox") as Control
	if main_box != null:
		main_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
		main_box.position = Vector2(64, 250)
		main_box.size = Vector2(340, 220)
		(main_box as VBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN
	# Fondos con viñeta para dar profundidad.
	for path: String in ["Background", "Panel/CharacterSelect/TextureRect"]:
		var bg := get_node_or_null(path) as Control
		if bg != null and bg.get_parent().get_node_or_null(NodePath("Vignette_" + bg.name)) == null:
			var v := AOT.vignette()
			v.name = "Vignette_" + bg.name
			bg.get_parent().add_child(v)
			bg.get_parent().move_child(v, bg.get_index() + 1)
	# Ajustes: placa de acero detrás de las opciones.
	var svbox := get_node_or_null("Panel/SettingsMenu/VBox") as Control
	if svbox != null and svbox.get_parent().get_node_or_null(^"AotPlate") == null:
		var plate := Panel.new()
		plate.name = "AotPlate"
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.anchor_left = svbox.anchor_left
		plate.anchor_right = svbox.anchor_right
		plate.anchor_top = svbox.anchor_top
		plate.anchor_bottom = svbox.anchor_bottom
		plate.offset_left = svbox.offset_left - 44
		plate.offset_right = svbox.offset_right + 44
		plate.offset_top = svbox.offset_top - 34
		plate.offset_bottom = svbox.offset_bottom + 30
		svbox.get_parent().add_child(plate)
		svbox.get_parent().move_child(plate, svbox.get_index())
	# Títulos de ajustes y teclas con el estandarte.
	for title_path: String in ["Panel/SettingsMenu/VBox/Title", "Panel/KeybindsMenu/KeyPanel/VBox/Title"]:
		var title := get_node_or_null(title_path) as Label
		if title != null:
			title.add_theme_font_override("font", AOT.font())
			title.add_theme_color_override("font_color", AOT.GOLD)
			title.add_theme_constant_override("outline_size", 8)

func _build_mode_panel() -> void:
	if _mode_panel != null:
		return
	_mode_panel = Control.new()
	_mode_panel.name = "ModeSelect"
	_mode_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel := get_node("Panel")
	panel.add_child(_mode_panel)
	# Mismo fondo que la elección de personaje.
	for n in ["TextureRect", "Dim"]:
		var src := character_panel.get_node_or_null(NodePath(n))
		if src != null:
			_mode_panel.add_child(src.duplicate())
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -280
	box.offset_right = 280
	box.offset_top = -250
	box.offset_bottom = 250
	box.add_theme_constant_override("separation", 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_mode_panel.add_child(AOT.vignette())
	_mode_panel.add_child(box)
	var em := AOT.emblem(110)
	box.add_child(em)
	box.add_child(AOT.banner("ELIGE UN MODO", 34, 560))
	box.add_child(AOT.divider(560))
	var arcade := _aot_button("ARCADE", "Juego libre con cualquiera de los %d personajes" % (2 + ROSTER.ORDER.size()))
	arcade.pressed.connect(func() -> void:
		_ui_click()
		get_tree().root.set_meta("game_mode", "arcade")
		_show_roster())
	box.add_child(arcade)
	var story := _aot_button("MODO HISTORIA", "El arco de Trost · narrado, con misiones")
	story.pressed.connect(func() -> void:
		_ui_click()
		get_tree().root.set_meta("game_mode", "story")
		get_tree().root.set_meta("story_start_chapter", 0)
		_start_game("eren_jaeger", TROST_SCENE))
	box.add_child(story)
	var back := _aot_button("VOLVER", "")
	back.pressed.connect(func() -> void:
		_ui_back()
		_show_main())
	box.add_child(back)
	_mode_panel.visible = false


# ==========================================
# ARCADE: TODOS LOS PERSONAJES
# ==========================================

func _serif_font(bold: bool = true) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	font.font_weight = 700 if bold else 400
	return font


func _roster_entry(id: String) -> Dictionary:
	if id == "levi":
		return {"name": "LEVI ACKERMAN", "rank": "Capitán · EL MEJOR", "desc": "El soldado más fuerte: su corte de nuca es letal al instante.",
			"ability_name": "EJECUCIÓN DE NUCA + COMBOS", "ability_desc": "Corte de nuca instantáneo; en el resto del cuerpo el daño es normal. Combo de 4 golpes y giro taladro.",
			"stats": ROSTER.HERO_STATS["levi"]}
	if id == "eren":
		return {"name": "EREN (TITÁN DE ATAQUE)", "rank": "Cuerpo de Exploración", "desc": "H transforma; en forma titán G ruge y frena a los titanes.",
			"ability_name": "RUGIDO", "ability_desc": "Titán: G inmoviliza a los titanes cercanos durante unos segundos. H vuelve a humano.",
			"stats": ROSTER.HERO_STATS["eren"]}
	return ROSTER.info(id)


func _roster_texture(id: String) -> Texture2D:
	# Preferimos los retratos "<NOMBRE> CHARACTER" del usuario; cast/ queda
	# como respaldo. La misma textura alimenta el icono y la ficha derecha.
	var tex := ROSTER.portrait(id, true)
	if tex != null:
		return tex
	var path := LEVI_PORTRAIT if id == "levi" else (EREN_PORTRAIT if id == "eren" else "")
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _build_roster_panel() -> void:
	if _roster_panel != null:
		return
	_roster_panel = Control.new()
	_roster_panel.name = "ArcadeRoster"
	_roster_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_node("Panel").add_child(_roster_panel)
	for n in ["TextureRect", "Dim"]:
		var src := character_panel.get_node_or_null(NodePath(n))
		if src != null:
			_roster_panel.add_child(src.duplicate())
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_panel.add_child(shade)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40
	root.offset_right = -40
	root.offset_top = 22
	root.offset_bottom = -26
	root.add_theme_constant_override("separation", 30)
	_roster_panel.add_child(root)

	# Columna izquierda: título + rejilla de retratos.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	root.add_child(left)
	var title := AOT.banner("ARCADE · ELIGE A TU SOLDADO", 28, 720)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	left.add_child(grid)
	var ids: Array = ["levi", "eren"]
	ids.append_array(ROSTER.ORDER)
	for id: String in ids:
		grid.add_child(_roster_card(id))

	# Columna derecha: ficha del personaje.
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(360, 0)
	right.add_theme_stylebox_override("panel", AOT.box("panel", 44, 26, 24))
	root.add_child(right)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	right.add_child(info_box)
	_roster_portrait = TextureRect.new()
	_roster_portrait.custom_minimum_size = Vector2(300, 118)
	_roster_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_roster_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	info_box.add_child(_roster_portrait)
	_roster_name = Label.new()
	_roster_name.add_theme_font_override("font", _serif_font())
	_roster_name.add_theme_font_size_override("font_size", 26)
	_roster_name.add_theme_color_override("font_color", Color(0.96, 0.84, 0.55))
	info_box.add_child(_roster_name)
	_roster_info = Label.new()
	_roster_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster_info.custom_minimum_size = Vector2(300, 0)
	_roster_info.add_theme_font_size_override("font_size", 14)
	_roster_info.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	info_box.add_child(_roster_info)
	_roster_stats = VBoxContainer.new()
	info_box.add_child(_roster_stats)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(spacer)
	var play := _aot_button("¡A LUCHAR!", "")
	play.custom_minimum_size = Vector2(300, 56)
	play.pressed.connect(func() -> void:
		_ui_click()
		_start_game(_roster_selected))
	info_box.add_child(play)
	var back := _aot_button("VOLVER", "")
	back.custom_minimum_size = Vector2(300, 46)
	back.add_theme_font_size_override("font_size", 17)
	back.pressed.connect(func() -> void:
		_ui_back()
		_show_mode_select())
	info_box.add_child(back)
	_roster_panel.visible = false
	_select_roster("levi")


func _roster_card(id: String) -> Button:
	var e := _roster_entry(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(110, 146)
	b.icon = _roster_texture(id)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var short := String(e.get("name", id)).split(" ")[0]
	b.text = short
	b.add_theme_font_override("font", _serif_font())
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.96, 0.86, 0.6))
	b.name = "Card_" + id
	b.add_theme_stylebox_override("normal", AOT.box("card", 16, 7, 7))
	b.add_theme_stylebox_override("hover", AOT.box("card_selected", 16, 7, 7))
	b.add_theme_stylebox_override("pressed", AOT.box("card_selected", 16, 7, 7))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 4)
	b.mouse_entered.connect(_on_character_button_hovered)
	b.pressed.connect(func() -> void:
		_ui_click()
		if _roster_selected == id:
			_start_game(id)
		else:
			_select_roster(id))
	return b


func _select_roster(id: String) -> void:
	_roster_selected = id
	if _roster_panel != null:
		for card in _roster_panel.find_children("Card_*", "Button", true, false):
			var on := String(card.name) == "Card_" + id
			(card as Button).add_theme_stylebox_override("normal", AOT.box("card_selected" if on else "card", 16, 7, 7))
	var e := _roster_entry(id)
	_roster_portrait.texture = _roster_texture(id)
	_roster_name.text = String(e.get("name", id))
	_roster_info.text = "%s\n\n%s\n\nHABILIDAD [G] — %s\n%s" % [
		String(e.get("rank", "")), String(e.get("desc", "")),
		String(e.get("ability_name", "")), String(e.get("ability_desc", ""))]
	for c in _roster_stats.get_children():
		c.queue_free()
	var stats: Dictionary = e.get("stats", {})
	var stat_values: Array = stats.values()
	var stat_max := maxf(1.7, float(stat_values.max())) if not stat_values.is_empty() else 1.7
	for pair: Array in [["VIDA", "health"], ["VELOCIDAD", "speed"], ["GANCHOS", "hook"], ["GAS", "gas"], ["ATAQUE", "damage"]]:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = String(pair[0])
		l.custom_minimum_size = Vector2(96, 0)
		l.add_theme_font_size_override("font_size", 13)
		row.add_child(l)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = stat_max
		bar.value = float(stats.get(pair[1], 1.0))
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(170, 16)
		bar.add_theme_stylebox_override("background", AOT.box("bar_frame", 14, 0, 0, 0))
		bar.add_theme_stylebox_override("fill", AOT.box("bar_gold", 14, 0, 0, 0))
		row.add_child(bar)
		# Valor real: vida en puntos; el resto en % respecto a un soldado normal.
		var mul := float(stats.get(pair[1], 1.0))
		var val := Label.new()
		val.custom_minimum_size = Vector2(48, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 13)
		val.add_theme_color_override("font_color", AOT.GOLD if mul >= 1.2 else (Color(0.85, 0.55, 0.45) if mul < 0.95 else AOT.TEXT))
		val.text = str(int(round(100.0 * mul))) if pair[1] == "health" else "%d%%" % int(round(100.0 * mul))
		row.add_child(val)
		_roster_stats.add_child(row)


func _show_roster() -> void:
	_build_roster_panel()
	if _mode_panel != null:
		_mode_panel.visible = false
	main_panel.visible = false
	character_panel.visible = false
	_roster_panel.visible = true


func _show_mode_select() -> void:
	if _roster_panel != null:
		_roster_panel.visible = false
	_build_mode_panel()
	main_panel.visible = false
	character_panel.visible = false
	settings_panel.visible = false
	keybinds_panel.visible = false
	_mode_panel.visible = true
	_add_character_info()


## Debajo de cada botón de personaje: sus habilidades.
func _add_character_info() -> void:
	for pair in [["Panel/CharacterSelect/VBox/LeviButton", "levi"], ["Panel/CharacterSelect/VBox/ErenButton", "eren"]]:
		var btn := get_node_or_null(NodePath(pair[0])) as Control
		if btn == null or btn.get_parent().get_node_or_null(NodePath("Info_" + pair[1])) != null:
			continue
		var info := Label.new()
		info.name = "Info_" + pair[1]
		info.text = CHARACTER_INFO[pair[1]]
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(520, 0)
		info.add_theme_font_size_override("font_size", 15)
		info.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
		info.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		info.add_theme_constant_override("outline_size", 5)
		btn.get_parent().add_child(info)
		btn.get_parent().move_child(info, btn.get_index() + 1)


func _on_levi_pressed() -> void:
	_ui_click()
	_start_game("levi")


func _on_eren_pressed() -> void:
	_ui_click()
	_start_game("eren")


func _on_back_from_character_pressed() -> void:
	_ui_back()
	_show_mode_select()


func _on_character_button_hovered() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_sound_ms < 150:
		return
	_last_hover_sound_ms = now
	_ui_click()


func _on_character_button_focused() -> void:
	_ui_click()


func _start_game(character: String, scene_path: String = "") -> void:
	# El viewport sobrevive al cambio de escena, así que el mundo puede leer
	# esta meta en su _ready y spawnear al personaje correcto.
	get_tree().root.set_meta("selected_character", character)
	var target_path := scene_path if scene_path != "" else game_scene_path

	var tree := get_tree()
	if loading_scene_path != "" and ResourceLoader.exists(loading_scene_path):
		var ls = load(loading_scene_path)
		if ls is PackedScene:
			var inst = ls.instantiate()
			# La ruta se fija ANTES de añadirla: su _ready empieza a cargar ya.
			if inst.get("target_scene_path") != null:
				inst.target_scene_path = target_path
			tree.root.add_child(inst)
			tree.current_scene.queue_free()
			tree.current_scene = inst
			if inst.get("target_scene_path") != null:
				inst.target_scene_path = target_path
			if inst.has_method("start_loading"):
				inst.start_loading(target_path)
			return
	tree.change_scene_to_file(target_path)


func _on_settings_pressed() -> void:
	_ui_click()
	_show_settings()


func _on_keybinds_pressed() -> void:
	_ui_click()
	_show_keybinds()


func _on_back_from_settings_pressed() -> void:
	_ui_back()
	_show_main()


func _on_back_from_keybinds_pressed() -> void:
	_ui_back()
	_show_settings()


func _on_quit_pressed() -> void:
	_ui_click()
	get_tree().quit()

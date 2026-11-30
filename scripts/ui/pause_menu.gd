extends Control

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/ui/main_menu.tscn"

@onready var panel: Control = get_node_or_null("Panel")
@onready var settings_panel: Control = get_node_or_null("SettingsPanel")
@onready var keybinds_panel: Control = get_node_or_null("KeybindsPanel")

@onready var volume_slider: HSlider = get_node_or_null("SettingsPanel/VBox/VolumeRow/VolumeSlider")
@onready var volume_value: Label = get_node_or_null("SettingsPanel/VBox/VolumeRow/VolumeValue")
@onready var sensitivity_slider: HSlider = get_node_or_null("SettingsPanel/VBox/SensitivityRow/SensitivitySlider")
@onready var sensitivity_value: Label = get_node_or_null("SettingsPanel/VBox/SensitivityRow/SensitivityValue")
@onready var resolution_slider: HSlider = get_node_or_null("SettingsPanel/VBox/ResolutionRow/ResolutionSlider")
@onready var resolution_value: Label = get_node_or_null("SettingsPanel/VBox/ResolutionRow/ResolutionValue")
@onready var keybinds_list: VBoxContainer = get_node_or_null("KeybindsPanel/VBox/Scroll/KeybindsList")
@onready var capture_label: Label = get_node_or_null("KeybindsPanel/VBox/CaptureLabel")
@onready var pause_music: AudioStreamPlayer = get_node_or_null("AudioStreamPlayer")

var _waiting_action: StringName = &""
var _keybind_buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_restyle()
	_connect()
	_setup_settings_ui()
	_build_keybinds()
	_setup_pause_music()
	_fit_to_viewport()
	if not get_viewport().size_changed.is_connected(_fit_to_viewport):
		get_viewport().size_changed.connect(_fit_to_viewport)


const AOT := preload("res://scripts/ui/aot_theme.gd")
const UIFIT := preload("res://scripts/ui/ui_fit.gd")


## Mantiene el panel de pausa y sus botones proporcionados al ventana completa.
func _fit_to_viewport() -> void:
	UIFIT.fit(self)


## Diseño estilo AoT: panel centrado con emblema, estandarte y botones de acero.
func _restyle() -> void:
	# Diseño ya guardado en pause_menu.tscn: no se vuelve a montar.
	if has_meta("aot_baked"):
		return
	AOT.apply(self)
	var art := get_node_or_null("PAUSE") as Control
	if art is TextureRect and AOT.tex("bg_pausa") != null:
		(art as TextureRect).texture = AOT.tex("bg_pausa")
		(art as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		(art as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if art != null and get_node_or_null("Vignette") == null:
		var v := AOT.vignette()
		v.name = "Vignette"
		add_child(v)
		move_child(v, art.get_index() + 1)
	if panel != null:
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.offset_left = -250
		panel.offset_right = 250
		panel.offset_top = -250
		panel.offset_bottom = 250
		var box := panel.get_node_or_null("VBox") as VBoxContainer
		if box != null:
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			box.add_theme_constant_override("separation", 12)
			var title := box.get_node_or_null("Title") as Label
			if title != null:
				title.visible = false
				var em := AOT.emblem(84)
				box.add_child(em)
				box.move_child(em, 0)
				var ban := AOT.banner("PAUSA", 32, 420)
				box.add_child(ban)
				box.move_child(ban, 1)
			var texts := {"ResumeButton": "REANUDAR", "SettingsButton": "AJUSTES", "MainMenuButton": "MENÚ PRINCIPAL", "QuitButton": "SALIR DEL JUEGO"}
			for n: String in texts:
				var b := box.get_node_or_null(n) as Button
				if b != null:
					b.text = String(texts[n])
					b.custom_minimum_size = Vector2(400, 54)
					b.add_theme_font_size_override("font_size", 20)
	for sp: Control in [settings_panel, keybinds_panel]:
		if sp == null:
			continue
		var t2 := sp.get_node_or_null("VBox/Title") as Label
		if t2 != null:
			t2.add_theme_font_override("font", AOT.font())
			t2.add_theme_font_size_override("font_size", 30)
			t2.add_theme_color_override("font_color", AOT.GOLD)
			t2.add_theme_constant_override("outline_size", 8)
		for b2 in sp.find_children("*", "Button", true, false):
			(b2 as Button).custom_minimum_size.y = maxf((b2 as Button).custom_minimum_size.y, 46)


func _setup_pause_music() -> void:
	if pause_music == null:
		return
	var stream := pause_music.stream
	if stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamOggVorbis:
		stream.loop = true
	pause_music.stop()


func _connect() -> void:
	var resume_btn := get_node_or_null("Panel/VBox/ResumeButton") as BaseButton
	var settings_btn := get_node_or_null("Panel/VBox/SettingsButton") as BaseButton
	var menu_btn := get_node_or_null("Panel/VBox/MainMenuButton") as BaseButton
	var quit_btn := get_node_or_null("Panel/VBox/QuitButton") as BaseButton
	var keybinds_btn := get_node_or_null("SettingsPanel/VBox/KeybindsButton") as BaseButton
	var back_settings_btn := get_node_or_null("SettingsPanel/VBox/BackButton") as BaseButton
	var back_keybinds_btn := get_node_or_null("KeybindsPanel/VBox/BackButton") as BaseButton

	if resume_btn and not resume_btn.pressed.is_connected(resume_game):
		resume_btn.pressed.connect(func():
			_ui_click()
			resume_game()
		)
	if settings_btn and not settings_btn.pressed.is_connected(_show_settings):
		settings_btn.pressed.connect(func():
			_ui_click()
			_show_settings()
		)
	if menu_btn and not menu_btn.pressed.is_connected(_go_main_menu):
		menu_btn.pressed.connect(func():
			_ui_click()
			_go_main_menu()
		)
	if quit_btn and not quit_btn.pressed.is_connected(_quit_game):
		quit_btn.pressed.connect(func():
			_ui_click()
			_quit_game()
		)
	if keybinds_btn and not keybinds_btn.pressed.is_connected(_show_keybinds):
		keybinds_btn.pressed.connect(func():
			_ui_click()
			_show_keybinds()
		)
	if back_settings_btn and not back_settings_btn.pressed.is_connected(_show_main_panel):
		back_settings_btn.pressed.connect(func():
			_ui_back()
			_show_main_panel()
		)
	if back_keybinds_btn and not back_keybinds_btn.pressed.is_connected(_show_settings):
		back_keybinds_btn.pressed.connect(func():
			_ui_back()
			_show_settings()
		)


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_action != &"":
		_handle_capture(event)
		return

	if event.is_action_pressed("ui_cancel"):
		if visible:
			if keybinds_panel and keybinds_panel.visible:
				_ui_back()
				_show_settings()
			elif settings_panel and settings_panel.visible:
				_ui_back()
				_show_main_panel()
			else:
				resume_game()
		else:
			_ui_click()
			pause_game()
		get_viewport().set_input_as_handled()


## Capas del jugador que se esconden durante la pausa: recuadro de vida/gas
## (HUD), marcadores de gancho y nuca (NapeAssist) y burbuja de diálogo.
const HIDE_ON_PAUSE: Array[String] = ["HUD", "NapeAssist", "CharacterQuips"]
var _hidden_on_pause: Array = []


func _hide_player_overlays() -> void:
	_restore_player_overlays()
	for player in get_tree().get_nodes_in_group("Player"):
		for layer_name in HIDE_ON_PAUSE:
			var node := player.get_node_or_null(NodePath(layer_name))
			if node == null or not ("visible" in node):
				continue
			if bool(node.get("visible")):
				_hidden_on_pause.append(node)
				node.set("visible", false)
	# Otras capas que se esconden en pausa (p. ej. la interfaz del modo historia).
	for node in get_tree().get_nodes_in_group("hide_on_pause"):
		if "visible" in node and bool(node.get("visible")):
			_hidden_on_pause.append(node)
			node.set("visible", false)


func _restore_player_overlays() -> void:
	for node in _hidden_on_pause:
		if is_instance_valid(node):
			node.set("visible", true)
	_hidden_on_pause.clear()


func pause_game() -> void:
	visible = true
	_hide_player_overlays()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_main_panel()
	if pause_music and not pause_music.playing:
		pause_music.play()


func resume_game() -> void:
	_waiting_action = &""
	if pause_music and pause_music.playing:
		pause_music.stop()
	visible = false
	_restore_player_overlays()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_main_panel() -> void:
	if panel: panel.visible = true
	if settings_panel: settings_panel.visible = false
	if keybinds_panel: keybinds_panel.visible = false
	_waiting_action = &""


func _show_settings() -> void:
	if panel: panel.visible = false
	if settings_panel: settings_panel.visible = true
	if keybinds_panel: keybinds_panel.visible = false
	_refresh_settings_ui()


func _show_keybinds() -> void:
	if panel: panel.visible = false
	if settings_panel: settings_panel.visible = false
	if keybinds_panel: keybinds_panel.visible = true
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
	if volume_slider: volume_slider.set_value_no_signal(vol)
	if volume_value: volume_value.text = "%d%%" % int(round(vol))
	if sensitivity_slider: sensitivity_slider.set_value_no_signal(sens)
	if sensitivity_value: sensitivity_value.text = "%.2f" % sens
	if resolution_slider: resolution_slider.set_value_no_signal(res_scale)
	if resolution_value: resolution_value.text = "%d%%" % int(round(res_scale * 100.0))


func _on_volume_changed(value: float) -> void:
	if volume_value: volume_value.text = "%d%%" % int(round(value))
	var gs = _gs()
	if gs:
		gs.set_master_volume(value / 100.0)
		gs.save_settings()


func _on_sensitivity_changed(value: float) -> void:
	if sensitivity_value: sensitivity_value.text = "%.2f" % value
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


func _handle_capture(event: InputEvent) -> void:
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
		get_viewport().set_input_as_handled()
		return
	var gs = _gs()
	if gs:
		gs.set_action_event(_waiting_action, event)
		gs.save_settings()
		_refresh_keybinds()
	if capture_label:
		capture_label.text = "Tecla asignada."
	_waiting_action = &""
	get_viewport().set_input_as_handled()


func _go_main_menu() -> void:
	if pause_music and pause_music.playing:
		pause_music.stop()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if main_menu_scene != "" and ResourceLoader.exists(main_menu_scene):
		get_tree().change_scene_to_file(main_menu_scene)
	else:
		get_tree().quit()


func _quit_game() -> void:
	get_tree().quit()


func _gs():
	return get_node_or_null("/root/GameSettings")


func _ui_click() -> void:
	var sound := get_node_or_null("/root/AotSound")
	if sound != null:
		sound.call("ui_click")


func _ui_back() -> void:
	var sound := get_node_or_null("/root/AotSound")
	if sound != null:
		sound.call("ui_back")

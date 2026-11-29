extends SceneTree
## Capturas de los menús: principal, modos, arcade, ajustes y pausa.
## Uso: godot --path . -s res://tests/_shots_menus.gd -- <carpeta_salida>

var _out := "user://shots_menus/"


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + name + ".png")
	print("captura ", name)


func _run() -> void:
	var menu: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	var music := menu.get_node_or_null("MenuMusic") as AudioStreamPlayer
	if music:
		music.stop()
	await _shot("menu_01_principal")
	menu.call("_show_mode_select")
	await _shot("menu_02_modos")
	menu.call("_show_roster")
	await _shot("menu_03_arcade")
	menu.call("_select_roster", "mikasa")
	await _shot("menu_04_arcade_mikasa")
	menu.call("_show_settings")
	await _shot("menu_05_ajustes")
	menu.call("_show_keybinds")
	await _shot("menu_06_teclas")
	menu.queue_free()
	await process_frame
	var pause_scene := load("res://scenes/ui/pause_menu.tscn") as PackedScene
	if pause_scene:
		var layer := CanvasLayer.new()
		root.add_child(layer)
		var pm := pause_scene.instantiate()
		layer.add_child(pm)
		if pm.has_method("open"):
			pm.call("open")
		elif pm.has_method("show_pause"):
			pm.call("show_pause")
		pm.set("visible", true)
		paused = false
		await _shot("menu_07_pausa")
	quit()

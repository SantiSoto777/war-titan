extends SceneTree
## Capturas de Trost (ambiente) y del HUD nuevo. Carpeta: variable SHOTS_OUT.

var _out := "user://shots_trost/"


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + name + ".png")
	print("captura ", name)


func _run() -> void:
	root.set_meta("game_mode", "arcade")
	root.set_meta("selected_character", OS.get_environment("PLAYER_CHAR") if OS.get_environment("PLAYER_CHAR") != "" else "mikasa")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	for i in 10:
		await process_frame
	var pm := current_scene.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 150:
		await process_frame
	var p := current_scene.get_node("Player") as Node3D
	await _shot("trost_01_jugador_hud")
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 65.0
	current_scene.add_child(cam)
	var views := [
		[p.global_position + Vector3(0, 45, 60), p.global_position + Vector3(0, 10, -80)],
		[p.global_position + Vector3(-80, 70, -40), p.global_position + Vector3(120, 0, -160)],
		[p.global_position + Vector3(0, 6, 0), p.global_position + Vector3(60, 12, 100)],
	]
	for i in views.size():
		cam.global_position = views[i][0]
		cam.look_at(views[i][1], Vector3.UP)
		cam.current = true
		await _shot("trost_%02d_vista" % (i + 2))
	quit()

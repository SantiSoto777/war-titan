extends SceneTree
## Capturas del equipo de maniobras puesto en varios personajes (espalda,
## lado y frente). Carpeta: SHOTS_OUT. Personajes: ODM_IDS (separados por coma).

var _out := "user://shots_odm/"


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(150)
	var world := current_scene as Node3D
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var player := world.get_node("Player") as Node3D
	player.visible = false
	var base := player.global_position + Vector3(0, 0, 6)
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.current = true
	var ids := (OS.get_environment("ODM_IDS") if OS.get_environment("ODM_IDS") != "" else "armin,reiner,mikasa").split(",")
	for id: String in ids:
		var a := (load("res://scenes/personajes/cast/actores/%s.tscn" % id) as PackedScene).instantiate() as Node3D
		world.add_child(a)
		a.global_position = base + Vector3.UP * 0.2
		a.call("face", base + Vector3(0, 0, 10))
		await _frames(30)
		if OS.get_environment("ODM_POSE") != "":
			a.call("set_pose", OS.get_environment("ODM_POSE"))
			await _frames(20)
		var c := a.global_position + Vector3.UP * 0.95
		for v: Array in [["espalda", Vector3(0.6, 0.35, -2.1)], ["lado", Vector3(2.1, 0.3, -0.3)], ["frente", Vector3(-0.5, 0.25, 2.0)]]:
			cam.global_position = c + (v[1] as Vector3)
			cam.look_at(c, Vector3.UP)
			await _frames(3)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_out + "%s_%s.png" % [id, v[0]])
		a.queue_free()
		await _frames(2)
	quit()

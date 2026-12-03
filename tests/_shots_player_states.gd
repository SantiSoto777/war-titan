extends SceneTree
## Capturas de estados del jugador que antes se quedaban congelados (pose fija
## de 0,03 s): aterrizaje y muerte. Personaje: PLAYER_CHAR. Carpeta: SHOTS_OUT.

var _out := "user://shots_states/"


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String, cam: Camera3D, p: Node3D) -> void:
	var c := p.global_position + Vector3.UP * 0.9
	cam.global_position = c + Vector3(3.2, 0.8, 3.2)
	cam.look_at(c, Vector3.UP)
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + name + ".png")


func _run() -> void:
	var who := OS.get_environment("PLAYER_CHAR") if OS.get_environment("PLAYER_CHAR") != "" else "levi"
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", who)
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(150)
	var world := current_scene as Node3D
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var p := world.get_node("Player") as CharacterBody3D
	var cam := Camera3D.new()
	cam.fov = 50.0
	world.add_child(cam)
	cam.current = true
	p.global_position += Vector3.UP * 8.0
	p.velocity = Vector3.DOWN * 12.0
	for i in 120:
		await physics_frame
		if p.is_on_floor():
			break
	await _frames(6)
	await _shot(who + "_1_aterriza", cam, p)
	await _frames(20)
	await _shot(who + "_2_aterriza_b", cam, p)
	await _frames(60)
	p.call("die")
	await _frames(25)
	await _shot(who + "_3_muere_a", cam, p)
	await _frames(45)
	await _shot(who + "_4_muere_b", cam, p)
	quit()

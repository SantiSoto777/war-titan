extends SceneTree
## Capturas de las animaciones de los personajes de la historia (actores):
## reposo, andar, correr, vuelo con equipo de maniobras, aterrizaje, poses,
## golpe y muerte. Carpeta: SHOTS_OUT.

var _out := "user://shots_actor/"
var _cam: Camera3D
var _world: Node3D


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String, target: Node3D, dist: float = 3.2, h: float = 1.2) -> void:
	var p := target.global_position
	var fwd := target.global_transform.basis.z.normalized()
	var side := target.global_transform.basis.x.normalized()
	_cam.global_position = p + fwd * dist + side * dist * 0.5 + Vector3.UP * h
	_cam.look_at(p + Vector3.UP * 1.0, Vector3.UP)
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + name + ".png")


func _run() -> void:
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(150)
	_world = current_scene as Node3D
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var player := _world.get_node("Player") as Node3D
	var base := player.global_position + Vector3(0, 0, 6)
	player.visible = false
	_cam = Camera3D.new()
	_cam.fov = 50.0
	_world.add_child(_cam)
	_cam.current = true
	var id := OS.get_environment("ACTOR_ID") if OS.get_environment("ACTOR_ID") != "" else "armin"
	var a := (load("res://scenes/personajes/cast/actores/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	_world.add_child(a)
	a.global_position = base + Vector3.UP * 0.2
	a.call("face", base + Vector3(0, 0, 10))
	await _frames(40)
	await _shot(id + "_01_reposo", a)
	await _shot(id + "_02_reposo_espalda", a, -3.2)
	a.call("move_to", base + Vector3(0, 0, 25))
	await _frames(30)
	await _shot(id + "_03_andar", a)
	a.call("move_to", base + Vector3(0, 0, 45), true)
	await _frames(30)
	await _shot(id + "_04_correr", a)
	a.call("stop")
	await _frames(20)
	var dest := (a as Node3D).global_position + Vector3(14, 0, 4)
	a.call("odm_fly", dest, 1.6, 8.0, 1.0)
	await _frames(40)
	await _shot(id + "_05_vuelo", a, 5.0, 0.5)
	await _frames(45)
	await _shot(id + "_06_aterriza", a)
	await _frames(60)
	for pose: String in ["salute", "point", "cower", "arms_crossed", "lookout", "ready"]:
		a.call("set_pose", pose)
		await _frames(30)
		await _shot(id + "_07_pose_" + pose, a)
	a.call("clear_pose")
	a.call("take_damage", 10.0)
	await _frames(12)
	await _shot(id + "_08_golpe", a)
	a.call("die", true)
	await _frames(70)
	await _shot(id + "_09_muerte", a, 3.6, 2.0)
	quit()

extends SceneTree
## Personajes de la historia con vida propia: ¿suben a tejados, miran,
## cambian de postura? Capturas en SHOTS_OUT y comprobaciones básicas.

var _out := "user://shots_ambient/"
var _fails := 0


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out + name + ".png")


func _run() -> void:
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(150)
	var world := current_scene as Node3D
	var player := world.get_node("Player") as Node3D
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var base := player.global_position
	var ids := ["mikasa", "armin", "jean", "connie", "sasha", "ian"]
	var actors: Array = []
	for i in ids.size():
		var a := (load("res://scenes/personajes/cast/actores/%s.tscn" % ids[i]) as PackedScene).instantiate() as Node3D
		world.add_child(a)
		a.set_meta("cast_id", ids[i])
		a.global_position = base + Vector3(-10 + i * 4, 0.5, -8)
		actors.append(a)
	await _frames(20)
	var starts: Array = []
	for a in actors:
		starts.append((a as Node3D).global_position)
		a.call("set_ambient", true)
	# Un titán a lo lejos para que lo vigilen y lo señalen.
	var t := (load("res://scenes/titanes/nuevos/TITAN_4.tscn") as PackedScene).instantiate() as Node3D
	t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), base + Vector3(0, 0, -50))
	world.add_child(t)
	t.set("player", null)
	var cam := Camera3D.new()
	cam.far = 2000.0
	world.add_child(cam)
	cam.global_position = base + Vector3(0, 12, 22)
	cam.look_at(base + Vector3(0, 4, -12), Vector3.UP)
	cam.current = true
	await _frames(30)
	await _shot("ambient_01_inicio")
	var poses := {}
	var moved := 0
	var higher := 0
	var turned := 0
	var yaw0: Array = []
	for a in actors:
		yaw0.append((a as Node3D).rotation.y)
	for k in 12:
		await _frames(60)
		for a in actors:
			var pose := String(a.get("_pose"))
			if pose != "":
				poses[pose] = true
		if k == 5:
			await _shot("ambient_02_vigilando")
	for i in actors.size():
		var a := actors[i] as Node3D
		if a.global_position.distance_to(starts[i]) > 1.5:
			moved += 1
		if a.global_position.y > (starts[i] as Vector3).y + 3.0:
			higher += 1
		if absf(angle_difference(a.rotation.y, yaw0[i])) > 0.3:
			turned += 1
	print("  posturas vistas: ", poses.keys(), "  se movieron: ", moved, "  en alto: ", higher, "  giraron: ", turned)
	await _shot("ambient_03_final")
	_check(poses.size() >= 2, "cambian de postura (%d distintas)" % poses.size())
	_check(moved >= 3, "no se quedan quietos en su sitio (%d de %d)" % [moved, actors.size()])
	_check(higher >= 1, "alguno sube a un tejado a vigilar (%d)" % higher)
	_check(turned >= 3, "giran para mirar al titán (%d)" % turned)
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit()

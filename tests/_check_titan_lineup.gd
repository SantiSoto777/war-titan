extends SceneTree
## Los titanes (1, 2 y los nuevos 3-8) en fila: animados, con los pies en el
## suelo y con hitbox de nuca. Captura: titanes_fila.png
## Uso: godot --path . --resolution 1280x720 -s res://tests/_check_titan_lineup.gd

const SCENES := ["res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/TITAN2.tscn",
	"res://scenes/titanes/nuevos/TITAN_3.tscn", "res://scenes/titanes/nuevos/TITAN_4.tscn",
	"res://scenes/titanes/nuevos/TITAN_5.tscn", "res://scenes/titanes/nuevos/TITAN_6.tscn",
	"res://scenes/titanes/nuevos/TITAN_7.tscn", "res://scenes/titanes/nuevos/TITAN_8.tscn"]

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	var env := load("res://scenes/mundo/world_environment.tscn") as PackedScene
	get_root().add_child(env.instantiate())
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(600, 1, 600)
	cs.shape = bs
	cs.position.y = -0.5
	floor.add_child(cs)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	mi.mesh = pm
	floor.add_child(mi)
	get_root().add_child(floor)
	var dummy := Node3D.new()
	get_root().add_child(dummy)
	dummy.position = Vector3(0, 0, 400)
	var titans := []
	for i in SCENES.size():
		var t: Node3D = load(SCENES[i]).instantiate()
		t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), Vector3(-63 + i * 18.0, 0.5, 0))
		get_root().add_child(t)
		t.set("player", null)
		titans.append(t)
	var cam := Camera3D.new()
	get_root().add_child(cam)
	cam.current = true
	cam.global_position = Vector3(0, 14, 80)
	cam.look_at(Vector3(0, 8, 0), Vector3.UP)
	for i in 120:
		await process_frame
	for i in titans.size():
		var t: Node3D = titans[i]
		var ap := t.get("animation_player") as AnimationPlayer
		var sk := t.get("_titan_skeleton") as Skeleton3D
		var foot := sk.find_bone("mixamorig_LeftFoot") if sk else -1
		var foot_y := (sk.global_transform * sk.get_bone_global_pose(foot)).origin.y if foot >= 0 else -99.0
		var head := sk.find_bone("mixamorig_Head") if sk else -1
		var head_y := (sk.global_transform * sk.get_bone_global_pose(head)).origin.y if head >= 0 else -99.0
		var has_nape := (t.get("hitboxes") as Node).get_node_or_null("Nape") != null
		var playing := ap != null and ap.is_playing() and ap.current_animation != ""
		print("  ", SCENES[i].get_file(), "  anim=", ap.current_animation if ap else "-", "  pie=", snappedf(foot_y, 0.1), "  cabeza=", snappedf(head_y, 0.1))
		_check(playing, "%s se anima" % SCENES[i].get_file())
		_check(foot_y > -1.0 and foot_y < 3.2, "%s tiene los pies en el suelo" % SCENES[i].get_file())
		_check(head_y > 8.0, "%s tiene altura de titán" % SCENES[i].get_file())
		_check(has_nape, "%s tiene nuca cortable" % SCENES[i].get_file())
	var dir := OS.get_environment("SHOT_DIR")
	if dir != "":
		get_root().get_texture().get_image().save_png(dir + "/titanes_fila.png")
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

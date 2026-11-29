extends SceneTree
## Los NPC de la Guarnición (Ian, Rico, Mitabi) vuelan a la nuca de los
## titanes que se acercan a quien protegen; los soldados a rescatar reciben
## daño de los titanes.
## Uso: godot --path . --resolution 1280x720 -s res://tests/_check_npc_defenders.gd

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("game_mode", "story")
	get_root().set_meta("story_start_chapter", 99)
	get_root().set_meta("selected_character", "armin")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	for i in 12:
		await process_frame
	var w := current_scene
	var d := w.get_node_or_null("StoryDirector")
	if d:
		d.queue_free()
	for i in 60:
		await physics_frame
	var p := w.get_node("Player") as Node3D
	p.global_position = Vector3(6, 1, -120)
	var defenders := []
	for id in ["ian", "rico", "mitabi"]:
		var a: Node3D = load("res://scenes/personajes/cast/actores/%s.tscn" % id).instantiate()
		a.set_meta("cast_id", id)
		w.add_child(a)
		a.global_position = p.global_position + Vector3(randf_range(-6, 6), 0.5, randf_range(-6, 6))
		a.set("fighter", true)
		a.set("guard_target", p)
		defenders.append(a)
	var titans := []
	for i in 2:
		var t: Node3D = load("res://scenes/titanes/TITAN1.tscn").instantiate()
		t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), Vector3(6 + i * 10, 0, -150))
		w.add_child(t)
		t.set("player", p)
		titans.append(t)
	var flew := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000:
		await process_frame
		for a in defenders:
			if bool(a.get("_flying")):
				flew = true
		var alive := titans.filter(func(t) -> bool: return is_instance_valid(t) and not bool(t.get("is_dead")))
		if alive.is_empty():
			break
	for t in titans:
		if is_instance_valid(t):
			print("   titán vida=", t.get("current_health"), " muerto=", t.get("is_dead"))
	for a in defenders:
		print("   ", a.name, " pos=", (a as Node3D).global_position.snapped(Vector3.ONE), " luchando=", a.get("_fighting"), " cd=", snappedf(float(a.get("_fight_cd")), 0.1))
	var dead := titans.filter(func(t) -> bool: return not is_instance_valid(t) or bool(t.get("is_dead"))).size()
	_check(flew, "los defensores vuelan con el equipo de maniobras")
	_check(dead >= 1, "los defensores abaten titanes (%d / 2)" % dead)
	# Un titán ataca a un soldado a rescatar.
	var npc: Node3D = load("res://scenes/personajes/cast/actores/connie.tscn").instantiate()
	w.add_child(npc)
	npc.global_position = Vector3(-60, 0.5, -136)
	var hunter: Node3D = load("res://scenes/titanes/TITAN2.tscn").instantiate()
	hunter.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 10.0), Vector3(-30, 0, -136))
	w.add_child(hunter)
	hunter.set("player", npc)
	t0 = Time.get_ticks_msec()
	while float(npc.get("health")) >= 100.0 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	_check(float(npc.get("health")) < 100.0, "el titán persigue y hiere al soldado a rescatar")
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

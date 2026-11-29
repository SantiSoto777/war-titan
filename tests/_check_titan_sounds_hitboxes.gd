extends SceneTree
## Comprueba los sonidos nuevos de los titanes y el ajuste de cápsulas/hitboxes.
## Uso: godot --headless --path . -s res://tests/_check_titan_sounds_hitboxes.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 40:
		await physics_frame

	for key in ["groan", "roar", "hurt", "death", "bodyfall", "chomp", "step", "breath"]:
		var files: Array = load("res://scripts/titanes/TITANS.gd").TITAN_SFX[key]
		for f in files:
			_check(ResourceLoader.exists("res://assets/audio/titans/" + String(f)), "existe " + String(f))

	for n in ["TITAN1", "TITAN 2", "TITAN3"]:
		var t: CharacterBody3D = world.get_node_or_null(n)
		_check(t != null, n + " existe")
		if t == null:
			continue
		print("== ", n)
		var s := t.transform.basis.get_scale().y
		var cap := (t.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
		var chest := t.get_node("Hitboxes/Chest/Shape") as CollisionShape3D
		var chest_w := (chest.shape as BoxShape3D).size * chest.global_transform.basis.get_scale()
		print("  capsula radio=", snappedf(cap.radius * s, 0.01), " m  pecho=", chest_w.abs().snapped(Vector3.ONE * 0.1))
		_check(cap.radius * s <= maxf(absf(chest_w.x), absf(chest_w.z)) * 0.75, "cápsula no más gorda que el torso")

		var neck := t.get_node("Hitboxes/Neck/Shape") as CollisionShape3D
		var head := t.get_node("Hitboxes/Head/Shape") as CollisionShape3D
		var neck_size := ((neck.shape as BoxShape3D).size * neck.global_transform.basis.get_scale()).abs()
		var off := neck.global_position - head.global_position
		off.y = 0.0
		print("  cuello size=", neck_size.snapped(Vector3.ONE * 0.1), " desvio_horiz=", snappedf(off.length(), 0.1))
		_check(neck_size.x > 0.8 and neck_size.z > 0.8, "cuello con volumen")
		_check(off.length() < 1.5, "cuello alineado con la cabeza")

		var nape := t.get_node("Hitboxes/Nape/Shape") as CollisionShape3D
		var back := t.global_transform.basis.z.normalized()
		var nape_off := nape.global_position - head.global_position
		_check(nape_off.dot(back) < 0.0, "nuca detrás de la cabeza")

		var voice := t.get("_voice_player") as AudioStreamPlayer3D
		_check(voice != null, "voz creada")
		_check(voice != null and voice.position.y > 0.5, "voz a la altura de la cabeza")
		print("  tono voz=", snappedf(t.call("_voice_pitch"), 0.01), " alcance=", voice.max_distance if voice else 0.0)

		t.call("_play_voice", "groan")
		_check(voice.playing, "gemido suena")
		t.set("_hurt_cooldown_left", 0.0)
		t.call("take_damage", 1.0)
		_check(voice.playing and String(voice.stream.resource_path).contains("hurt"), "dolor al recibir daño")
		t.call("_play_titan_sound", "steps")
		var steps := t.get_node("TitanSound_Steps") as AudioStreamPlayer3D
		_check(steps.playing and String(steps.stream.resource_path).contains("footstep"), "pisada suena")
		t.call("_play_titan_sound", "bite")
		var bite := t.get_node("TitanSound_Bite") as AudioStreamPlayer3D
		_check(bite.playing and String(bite.stream.resource_path).contains("chomp"), "mordisco suena")

		# Mordisco imposible si el jugador vuela muy por encima.
		var p: Node3D = t.get("player")
		if p != null:
			var saved := p.global_position
			p.global_position = t.global_position + Vector3(0, 80, 2)
			_check(not bool(t.call("_player_in_attack_reach", 1.4)), "no muerde a 80 m de altura")
			p.global_position = t.global_position + t.global_transform.basis.z.normalized() * 2.0
			_check(bool(t.call("_player_in_attack_reach", 1.4)), "sí muerde al lado")
			p.global_position = saved

	var t1: Node = world.get_node_or_null("TITAN1")
	if t1 != null:
		t1.call("die")
		await physics_frame
		var voice := t1.get("_voice_player") as AudioStreamPlayer3D
		_check(voice.playing and String(voice.stream.resource_path).contains("death"), "grito de muerte")
		_check(t1.get("_steam_player") != null, "vapor al morir")
		_check(int((t1 as CollisionObject3D).collision_layer) == 0, "cadáver sin colisión")

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

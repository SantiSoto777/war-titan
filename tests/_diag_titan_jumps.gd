extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var prev := {}
	var max_step := {}
	var jumps := 0
	for n in names:
		var t: Node3D = world.get_node_or_null(n)
		prev[n] = t.global_position if t != null else Vector3.ZERO
		max_step[n] = 0.0

	for f in 900:
		await physics_frame
		for n in names:
			var t: Node3D = world.get_node_or_null(n)
			if t == null:
				continue
			var p: Vector3 = t.global_position
			var d: float = p.distance_to(prev[n])
			if d > max_step[n]:
				max_step[n] = d
			if d > 3.0:
				jumps += 1
				print("SALTO frame=", f, " ", n, " d=", snappedf(d, 0.01),
					" de=", prev[n].snapped(Vector3.ONE * 0.1),
					" a=", p.snapped(Vector3.ONE * 0.1),
					" vel=", (t as CharacterBody3D).velocity.snapped(Vector3.ONE * 0.1))
			prev[n] = p

	for n in names:
		print("MAX step ", n, "=", snappedf(max_step[n], 0.01))
	print("SALTOS totales=", jumps)
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var t1: Node3D = world.get_node_or_null("TITAN1")
	var t2: Node3D = world.get_node_or_null("CharacterBody3D2")
	var player: Node3D = world.get_node_or_null("Player")

	# Pegamos dos titanes y ponemos al jugador a la altura de la nuca.
	t2.global_position = t1.global_position + Vector3(1.5, 0.0, 0.0)
	player.global_position = t1.global_position + Vector3(0.0, 9.0, 2.0)

	for step in 6:
		player.call("attack")
		for f in 12:
			await physics_frame
		var line := "PASO %d: " % step
		for n in names:
			var t: Node = world.get_node_or_null(n)
			line += "%s dead=%s hp=%s | " % [n, t.get("is_dead") if t != null else "freed",
				t.get("current_health") if t != null else "-"]
		print(line)

	var muertos := 0
	for n in names:
		var t: Node = world.get_node_or_null(n)
		if t != null and bool(t.get("is_dead")):
			muertos += 1
	print("TOTALES muertos=", muertos, " (esperado como maximo 1)")
	quit()

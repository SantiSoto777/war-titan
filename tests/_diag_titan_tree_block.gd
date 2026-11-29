extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 60:
		await physics_frame
	var titan := world.get_node_or_null("CharacterBody3D2") as CharacterBody3D
	var forest := world.get_node_or_null("Forest")
	var tree: StaticBody3D = null
	var best := INF
	for b in forest.find_children("*", "StaticBody3D", true, false):
		var d := (b as StaticBody3D).global_position.distance_to(Vector3(0, 0, 62))
		if d < best and (b as StaticBody3D).global_position.z > -50:
			best = d
			tree = b as StaticBody3D
	print("TREE elegido=", tree.name if tree else "null", " pos=", tree.global_position if tree else Vector3.ZERO)
	if tree == null:
		quit(); return

	titan.set_physics_process(false)
	# Coloca al titán a 18 m al sur del árbol, mirando hacia él.
	var start := tree.global_position + Vector3(0, 0, 18.0)
	titan.global_position = start
	titan.rotation.y = PI
	await physics_frame
	var closest := INF
	for i in 120:
		titan.velocity = Vector3(0, 0, -8.0)
		titan.move_and_slide()
		await physics_frame
		var d := Vector2(titan.global_position.x - tree.global_position.x,
			titan.global_position.z - tree.global_position.z).length()
		closest = minf(closest, d)
	print("RESULT start=", start.snapped(Vector3.ONE * 0.1),
		" end=", titan.global_position.snapped(Vector3.ONE * 0.1),
		" closest=", snappedf(closest, 0.2), " esperado>=~7 m")
	quit()

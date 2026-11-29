extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var boss := world.get_node_or_null("TITAN3")
	var other := world.get_node_or_null("TITAN1")
	if boss == null or other == null:
		print("FALLO: no se encontraron TITAN3/TITAN1")
		quit()
		return

	print("BOSS is_boss=", boss.get("is_boss"), " awake=", boss.get("_boss_awake"))
	var arm_shapes := boss.find_children("ArmCollider_*", "CollisionShape3D", true, false)
	print("BOSS arm_colliders=", arm_shapes.size())
	for c in arm_shapes:
		var cs := c as CollisionShape3D
		print("  ", cs.name, " shape=", cs.shape.get_class(),
			" pos=", cs.global_position.snapped(Vector3.ONE * 0.1))

	var start: Vector3 = boss.global_position
	for i in 30:
		await physics_frame
	var still: float = boss.global_position.distance_to(start)
	print("BOSS observando: movimiento=", snappedf(still, 0.2), " (esperado < 0.5)")

	# Simula que muere uno de los otros dos titanes.
	other.set("is_dead", true)
	for i in 10:
		await physics_frame
	print("BOSS tras morir otro titán: awake=", boss.get("_boss_awake"))

	start = boss.global_position
	for i in 30:
		await physics_frame
	var moved: float = boss.global_position.distance_to(start)
	print("BOSS despertado: movimiento=", snappedf(moved, 0.2), " (esperado > 0.5)")
	quit()

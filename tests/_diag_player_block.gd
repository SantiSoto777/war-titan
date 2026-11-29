extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame
	var player := world.get_node_or_null("Player") as CharacterBody3D
	var titan := world.get_node_or_null("TITAN1") as CharacterBody3D
	var block: AnimatableBody3D = titan.find_child("PlayerBlock", true, false) as AnimatableBody3D
	print("BLOCK pos=", block.global_position.snapped(Vector3.ONE * 0.1),
		" scale=", block.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01))
	var shapes := block.find_children("*", "CollisionShape3D", true, false)
	print("BLOCK shapes=", shapes.size())
	for s in shapes:
		var cs := s as CollisionShape3D
		print("  ", cs.name, " shape=", cs.shape.get_class() if cs.shape != null else "null",
			" radius=", (cs.shape as CapsuleShape3D).radius if (cs.shape as CapsuleShape3D) != null else -1,
			" pos=", cs.position)
	var origin := titan.global_position + Vector3(0, 2, 20)
	var q := PhysicsRayQueryParameters3D.create(origin, titan.global_position + Vector3.UP * 2)
	q.collision_mask = 16
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	print("RAY mask16 hit=", hit.get("collider").name if not hit.is_empty() else "nada",
		" pos=", hit.get("position", Vector3.ZERO) if not hit.is_empty() else Vector3.ZERO)
	quit()

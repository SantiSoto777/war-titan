extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame
	var titan := world.get_node_or_null("TITAN1") as CharacterBody3D
	var block: AnimatableBody3D = titan.find_child("PlayerBlock", true, false) as AnimatableBody3D
	print("TITAN pos=", titan.global_position.snapped(Vector3.ONE * 0.1))
	print("BLOCK pos=", block.global_position.snapped(Vector3.ONE * 0.1), " rid=", block.get_rid())
	for mask in [16, 8, 1 | 16]:
		var origin := block.global_position + Vector3(0, 20, 0)
		var q := PhysicsRayQueryParameters3D.create(origin, block.global_position + Vector3.DOWN * 20)
		q.collision_mask = mask
		var hit := block.get_world_3d().direct_space_state.intersect_ray(q)
		print("RAY mask=", mask, " hit=", hit.get("collider").name if not hit.is_empty() else "nada",
			" at=", hit.get("position", Vector3.ZERO).snapped(Vector3.ONE * 0.1) if not hit.is_empty() else Vector3.ZERO)
	quit()

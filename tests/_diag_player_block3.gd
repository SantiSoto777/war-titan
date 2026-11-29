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
	print("BLOCK inside_tree=", block.is_inside_tree(), " owners=", block.get_shape_owners(),
		" shape0=", block.shape_owner_get_shape(0, 0) if block.get_shape_owners().size() > 0 else null,
		" layer=", block.collision_layer, " mask=", block.collision_mask,
		" pos=", block.global_position.snapped(Vector3.ONE * 0.1))
	var cs := block.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	print("CS disabled=", cs.disabled, " global=", cs.global_transform, " shape=", cs.shape)
	var origin := block.global_position + Vector3(0, 30, 0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 60)
	q.collision_mask = 16
	q.exclude = []
	var hit := block.get_world_3d().direct_space_state.intersect_ray(q)
	print("RAY hit=", hit.get("collider").get_class() if not hit.is_empty() else "nada",
		" pos=", hit.get("position", Vector3.ZERO).snapped(Vector3.ONE * 0.1) if not hit.is_empty() else Vector3.ZERO)
	quit()

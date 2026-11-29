extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 2.0
	shape.height = 6.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	get_root().add_child(body)
	await physics_frame
	await physics_frame
	print("BODY class=", body.get_class(), " shapes=", body.get_shape_owners().size(),
		" layer=", body.collision_layer, " disabled=", cs.disabled)
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, 20, 0), Vector3(0, -20, 0))
	q.collision_mask = 16
	var hit := get_root().world_3d.direct_space_state.intersect_ray(q)
	print("RAY hit=", hit.get("collider").get_class() if not hit.is_empty() else "nada")
	quit()

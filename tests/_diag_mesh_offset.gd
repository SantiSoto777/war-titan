extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	for n in ["TITAN1", "CharacterBody3D2", "TITAN3"]:
		var t: Node3D = world.get_node_or_null(n)
		if t == null:
			continue
		print("=== ", n, " root=", t.global_position.snapped(Vector3.ONE * 0.1),
			" scale=", t.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01))
		for m in t.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
			print("  mesh ", mi.name, " parent=", mi.get_parent().name,
				" AABB pos=", wa.position.snapped(Vector3.ONE * 0.1),
				" size=", wa.size.snapped(Vector3.ONE * 0.1),
				" center=", wa.get_center().snapped(Vector3.ONE * 0.1))
		var cs := t.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null:
			print("  body shape world=", (cs.global_transform * (cs.shape as CapsuleShape3D).get_debug_mesh().get_aabb()).get_center().snapped(Vector3.ONE * 0.1))
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 60:
		await physics_frame
	var forest := world.get_node_or_null("Forest")
	var bodies := forest.find_children("*", "StaticBody3D", true, false)
	print("ARBOL bodies=", bodies.size())
	if not bodies.is_empty():
		var b := bodies[0] as StaticBody3D
		print("  primero=", b.name, " layer=", b.collision_layer, " mask=", b.collision_mask,
			" parent=", b.get_parent().name, " pos=", b.global_position)
	for tname in ["TITAN1", "CharacterBody3D2", "TITAN3"]:
		var t := world.get_node_or_null(tname) as CharacterBody3D
		print("TITAN ", tname, " layer=", t.collision_layer, " mask=", t.collision_mask,
			" pos=", t.global_position.snapped(Vector3.ONE * 0.1))
		var origin := t.global_position + Vector3.UP * 2.0
		var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.FORWARD * 40.0)
		q.collision_mask = t.collision_mask
		q.exclude = [t.get_rid()]
		var hit := t.get_world_3d().direct_space_state.intersect_ray(q)
		print("  ray=", (hit.get("collider").name if not hit.is_empty() else "nada"),
			" dist=", snappedf(origin.distance_to(hit.get("position", origin)), 0.2) if not hit.is_empty() else -1)
	quit()

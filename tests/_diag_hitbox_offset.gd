extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await process_frame
	var titan: Node3D = world.get_node_or_null("CharacterBody3D2")
	var skel: Skeleton3D = titan.call("_find_visible_skeleton")
	var area := titan.get_node_or_null("Hitboxes/Nape") as Area3D
	var idx := skel.find_bone("mixamorig_Head")
	var rest: Transform3D = skel.global_transform * skel.get_bone_global_rest(idx)
	var pose: Transform3D = skel.global_transform * skel.get_bone_global_pose(idx)
	var anchors: Array = titan.get("_hitbox_anchors")
	print("titan pos=", titan.global_position.snapped(Vector3.ONE * 0.01),
		" yaw=", snappedf(rad_to_deg(titan.rotation.y), 0.1))
	print("skel scale=", skel.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.001))
	print("rest origin=", rest.origin.snapped(Vector3.ONE * 0.01),
		" pose origin=", pose.origin.snapped(Vector3.ONE * 0.01))
	print("area now=", area.global_position.snapped(Vector3.ONE * 0.01))
	for entry in anchors:
		if entry.get("area") == area:
			var offset: Transform3D = entry.get("offset")
			print("ANCHOR bone=", entry.get("bone"), " offset origin=", offset.origin.snapped(Vector3.ONE * 0.01),
				" offset scale=", offset.basis.get_scale().snapped(Vector3.ONE * 0.001))
			var recomputed: Transform3D = pose * offset
			print("recomputed=", recomputed.origin.snapped(Vector3.ONE * 0.01))
			print("rest*offset=", (rest * offset).origin.snapped(Vector3.ONE * 0.01))
			break
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await process_frame
	var titan: Node3D = world.get_node_or_null("CharacterBody3D2")
	var skel: Skeleton3D = titan.call("_find_visible_skeleton")
	print("TITAN world scale=", titan.global_transform.basis.get_scale(), " pos=", titan.global_position)
	var node: Node = skel
	while node != null and node != world:
		if node is Node3D:
			var n3 := node as Node3D
			print("  ", n3.name, " local=", n3.scale, " global=", n3.global_transform.basis.get_scale())
		node = node.get_parent()
	var idx := skel.find_bone("mixamorig_Head")
	print("bone Head local pose=", skel.get_bone_global_pose(idx).origin,
		" rest=", skel.get_bone_global_rest(idx).origin,
		" world pose=", (skel.global_transform * skel.get_bone_global_pose(idx)).origin,
		" world rest=", (skel.global_transform * skel.get_bone_global_rest(idx)).origin)
	quit()

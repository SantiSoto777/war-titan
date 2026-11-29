extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var titan: Node3D = (load("res://scenes/titanes/TITAN2.tscn") as PackedScene).instantiate()
	get_root().add_child(titan)
	var skel: Skeleton3D = titan.call("_find_visible_skeleton")
	var area := titan.get_node_or_null("Hitboxes/Nape") as Area3D
	var chain: Transform3D = titan.call("_skeleton_transform_in_root")
	var idx := skel.find_bone("mixamorig_Head")
	var rest_root: Transform3D = chain * skel.get_bone_global_rest(idx)
	var area_root: Transform3D = titan.global_transform.affine_inverse() * area.global_transform
	print("INMEDIATO skel scale=", skel.global_transform.basis.get_scale(),
		" chain scale=", chain.basis.get_scale(), " chain origin=", chain.origin,
		" rest_root=", rest_root.origin, " area_root=", area_root.origin,
		" offset=", (rest_root.affine_inverse() * area_root).origin)
	var anchors: Array = titan.get("_hitbox_anchors")
	if not anchors.is_empty():
		print("INMEDIATO stored offset=", (anchors[0].get("offset") as Transform3D).origin)
	quit()

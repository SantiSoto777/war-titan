extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _skinned_world_point(mi: MeshInstance3D, skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var idx := skeleton.find_bone(bone_name)
	if idx < 0:
		return Vector3.ZERO
	var sum := Vector3.ZERO
	var count := 0
	for surface in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(surface)
		if arrays.size() <= Mesh.ARRAY_WEIGHTS:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in verts.size():
			var dominant := -1
			var best_w := 0.0
			for k in 4:
				if bones[i * 4 + k] == idx and weights[i * 4 + k] > best_w:
					best_w = weights[i * 4 + k]
					dominant = k
			if best_w < 0.95:
				continue
			var pose := skeleton.get_bone_global_pose(idx)
			var bind := mi.skin.get_bind_pose(idx)
			sum += mi.global_transform * ((pose * bind) * verts[i])
			count += 1
			if count >= 400:
				break
		if count >= 400:
			break
	if count == 0:
		return Vector3.ZERO
	return sum / float(count)

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	for n in ["TITAN1", "CharacterBody3D2", "TITAN3"]:
		var t: Node3D = world.get_node_or_null(n)
		if t == null:
			continue
		var skel: Skeleton3D = t.call("_find_visible_skeleton")
		var nape: Area3D = t.get_node_or_null("Hitboxes/Nape") as Area3D
		var chest: Area3D = t.get_node_or_null("Hitboxes/Chest") as Area3D
		var body: CollisionShape3D = t.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var mi: MeshInstance3D = null
		for m in t.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).skin != null:
				mi = m as MeshInstance3D
				break
		if skel == null or mi == null:
			print(n, " SIN DATOS skel=", skel, " mi=", mi)
			continue

		var head_idx: int = int(t.call("_find_titan_bone_by_suffix", "Head"))
		print(n, " hueso Head idx=", head_idx, " nombre=", skel.get_bone_name(head_idx) if head_idx >= 0 else "?")
		for phase in [0, 1]:
			if phase == 1:
				for f in 120:
					await physics_frame
			var head_visible := _skinned_world_point(mi, skel, skel.get_bone_name(head_idx) if head_idx >= 0 else "Head")
			var head_bone: Vector3 = skel.global_transform * skel.get_bone_global_pose(head_idx).origin if head_idx >= 0 else Vector3.ZERO
			var nape_pos: Vector3 = nape.global_position if nape != null else Vector3.ZERO
			var chest_pos: Vector3 = chest.global_position if chest != null else Vector3.ZERO
			var body_pos: Vector3 = body.global_position if body != null else Vector3.ZERO
			print(n, " fase=", phase,
				" root=", t.global_position.snapped(Vector3.ONE * 0.1),
				" cabeza_malla=", head_visible.snapped(Vector3.ONE * 0.1),
				" hueso_head=", head_bone.snapped(Vector3.ONE * 0.1),
				" nuca_hitbox=", nape_pos.snapped(Vector3.ONE * 0.1),
				" pecho_hitbox=", chest_pos.snapped(Vector3.ONE * 0.1),
				" cuerpo=", body_pos.snapped(Vector3.ONE * 0.1))
			if nape != null and head_visible != Vector3.ZERO:
				print("   desfase nuca->cabeza=", snappedf(nape_pos.distance_to(head_visible), 0.2),
					" m(", snappedf(nape_pos.x - head_visible.x, 0.2), ",",
					snappedf(nape_pos.y - head_visible.y, 0.2), ",",
					snappedf(nape_pos.z - head_visible.z, 0.2), ")")
	quit()

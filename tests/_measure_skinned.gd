extends SceneTree
## Mide la caja real del modelo SKINNED (vértices transformados por los huesos),
## no la AABB en reposo del mesh, que no sirve para estos GLB.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in ["res://assets/titans/TITAN 1/TITAN_1.glb", "res://assets/titans/TITAN 2/TITAN_2.glb", "res://assets/titans/TITAN BOSS/TITAN BOSS.glb"]:
		var scene: PackedScene = load(path)
		var root: Node3D = scene.instantiate()
		get_root().add_child(root)
		for i in 3:
			await process_frame
		print("=== ", path)
		var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var skel := mi.get_parent() as Skeleton3D
		var box := _skinned_aabb(mi, skel)
		print("  skinned AABB pos=", box.position.snapped(Vector3.ONE * 0.01),
			" size=", box.size.snapped(Vector3.ONE * 0.01))
		var hips := skel.global_position + skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
		print("  hips world=", hips.snapped(Vector3.ONE * 0.01),
			" skeleton scale=", skel.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.001))
		root.queue_free()
		await process_frame
	quit()


func _skinned_aabb(mi: MeshInstance3D, skel: Skeleton3D) -> AABB:
	var result := AABB()
	var has := false
	if mi.skin == null or mi.mesh == null:
		return result
	for surface in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idxs: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in verts.size():
			var v := Vector3.ZERO
			for k in 4:
				var w: float = weights[i * 4 + k]
				if w <= 0.0001:
					continue
				var bone: int = idxs[i * 4 + k]
				var pose := skel.get_bone_global_pose(bone)
				var bind := mi.skin.get_bind_pose(bone)
				v += ((pose * bind) * verts[i]) * w
			var world: Vector3 = mi.global_transform * v
			var point_box := AABB(world, Vector3.ZERO)
			result = point_box if not has else result.merge(point_box)
			has = true
	return result

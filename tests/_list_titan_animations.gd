extends SceneTree
## Lista los clips y esqueletos de los nuevos GLB de titanes.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths := [
		"res://assets/titans/TITAN 1/TITAN_1.glb",
		"res://assets/titans/TITAN 2/TITAN_2.glb",
		"res://assets/titans/TITAN BOSS/TITAN BOSS.glb",
	]
	for path in paths:
		print("=== ", path)
		var scene: PackedScene = load(path)
		if scene == null:
			print("  NO CARGA")
			continue
		var instance: Node = scene.instantiate()
		get_root().add_child(instance)
		for i in 2:
			await process_frame

		var aps := instance.find_children("*", "AnimationPlayer", true, false)
		if aps.is_empty():
			print("  SIN AnimationPlayer")
		for ap_node in aps:
			var ap := ap_node as AnimationPlayer
			print("  AnimationPlayer: ", ap.get_path())
			for clip_name in ap.get_animation_list():
				var clip := ap.get_animation(clip_name)
				print("    clip='", clip_name, "' len=", clip.length,
					" loop=", clip.loop_mode)
			break

		var skels := instance.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var skeleton := skels[0] as Skeleton3D
			var bones: Array[String] = []
			for i in skeleton.get_bone_count():
				bones.append(skeleton.get_bone_name(i))
			print("  Skeleton bones(", bones.size(), "): ", bones)

		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		var box := AABB()
		var has := false
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var xf: Transform3D = instance.global_transform.affine_inverse() * mi.global_transform
			var mb: AABB = xf * mi.get_aabb()
			box = mb if not has else box.merge(mb)
			has = true
		print("  AABB pos=", box.position, " size=", box.size)

		instance.queue_free()
		await process_frame
	quit()

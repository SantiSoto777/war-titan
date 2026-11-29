extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scenes := [
		["TITAN1", "res://scenes/titanes/TITAN1.tscn"],
		["TITAN2", "res://scenes/titanes/TITAN2.tscn"],
		["TITAN3", "res://scenes/titanes/TITAN3.tscn"],
	]
	for entry in scenes:
		var titan: Node3D = (load(entry[1]) as PackedScene).instantiate()
		get_root().add_child(titan)
		for i in 4:
			await process_frame
		var skel: Skeleton3D = titan.call("_find_visible_skeleton")
		var ap := titan.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var clip_name: StringName = titan.get("idle_animation")
		if ap.has_animation(clip_name):
			ap.play(clip_name)
			ap.seek(0.2, true)
		for i in 3:
			await process_frame
		print("=== ", entry[0], " clip=", clip_name)
		var base := titan.global_position
		for bone_name in ["Hips", "Head", "LeftFoot", "RightFoot", "LeftHand"]:
			var idx := skel.find_bone(bone_name)
			if idx < 0:
				idx = skel.find_bone("mixamorig_" + bone_name)
			if idx < 0:
				print("  ", bone_name, " no encontrado")
				continue
			var p := skel.global_transform * skel.get_bone_global_pose(idx).origin
			print("  ", bone_name, " rel=", (p - base).snapped(Vector3.ONE * 0.01))
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for i in skel.get_bone_count():
			var p := skel.global_transform * skel.get_bone_global_pose(i).origin
			lo.x = minf(lo.x, p.x); lo.y = minf(lo.y, p.y); lo.z = minf(lo.z, p.z)
			hi.x = maxf(hi.x, p.x); hi.y = maxf(hi.y, p.y); hi.z = maxf(hi.z, p.z)
		print("  bones aabb rel lo=", (lo - base).snapped(Vector3.ONE * 0.01),
			" hi=", (hi - base).snapped(Vector3.ONE * 0.01))
		titan.queue_free()
		await process_frame
	quit()

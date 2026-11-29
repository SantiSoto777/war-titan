extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for entry in [["TITAN1", "res://scenes/titanes/TITAN1.tscn"], ["TITAN2", "res://scenes/titanes/TITAN2.tscn"], ["TITAN3", "res://scenes/titanes/TITAN3.tscn"]]:
		var titan: Node3D = (load(entry[1]) as PackedScene).instantiate()
		titan.set_physics_process(false)
		get_root().add_child(titan)
		for i in 3:
			await process_frame
		var ap := titan.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skel: Skeleton3D = titan.call("_find_visible_skeleton")
		var foot := skel.find_bone("mixamorig_LeftFoot")
		var hand := skel.find_bone("mixamorig_LeftHand")
		ap.play("Walking")
		ap.seek(0.0, true)
		await process_frame
		var p0 := skel.get_bone_global_pose(foot).origin
		var h0 := skel.get_bone_global_pose(hand).origin
		ap.seek(minf(ap.get_animation("Walking").length * 0.45, 1.0), true)
		await process_frame
		var p1 := skel.get_bone_global_pose(foot).origin
		var h1 := skel.get_bone_global_pose(hand).origin
		print(entry[0], " foot delta=", snappedf(p0.distance_to(p1), 0.001),
			" hand delta=", snappedf(h0.distance_to(h1), 0.001))
		titan.queue_free()
		await process_frame
	quit()

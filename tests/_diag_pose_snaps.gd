extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var data := {}
	for n in names:
		var t: Node3D = world.get_node_or_null(n)
		if t == null:
			continue
		var skel: Skeleton3D = t.call("_find_visible_skeleton")
		var ap: AnimationPlayer = t.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var bone0: int = maxi(0, skel.find_bone("Head"))
		var p0: Vector3 = skel.global_transform * skel.get_bone_global_pose(bone0).origin
		data[n] = {"skel": skel, "ap": ap, "prev": p0, "prev_anim": ap.current_animation,
				"prev_pos": ap.current_animation_position, "snaps": 0}

	for f in 600:
		await physics_frame
		if f % 3 != 0:
			continue
		for n in data.keys():
			var d: Dictionary = data[n]
			var skel: Skeleton3D = d["skel"]
			var ap: AnimationPlayer = d["ap"]
			if skel == null or ap == null:
				continue
			var bone: int = maxi(0, skel.find_bone("Head"))
			var p: Vector3 = skel.global_transform * skel.get_bone_global_pose(bone).origin
			var prev: Vector3 = d["prev"]
			var jump: float = p.distance_to(prev)
			var anim: String = ap.current_animation
			var apos: float = ap.current_animation_position
			var aprev: float = d["prev_pos"]
			var backwards: bool = anim == d["prev_anim"] and apos < aprev - 0.25 and apos < ap.length - 0.25
			if jump > 1.5 or backwards:
				d["snaps"] = int(d["snaps"]) + 1
				if int(d["snaps"]) <= 12:
					print("SNAP frame=", f, " ", n, " bone_jump=", snappedf(jump, 0.01),
						" anim=", anim, " <- ", d["prev_anim"],
						" pos=", snappedf(apos, 2), " <- ", snappedf(aprev, 2),
						" speed=", snappedf(ap.speed_scale, 2))
			d["prev"] = p
			d["prev_anim"] = anim
			d["prev_pos"] = apos

	for n in data.keys():
		print("SNAPS ", n, "=", data[n]["snaps"])
	quit()

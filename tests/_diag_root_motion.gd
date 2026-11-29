extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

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
		var ap: AnimationPlayer = t.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var hips: int = -1
		if skel != null:
			for i in skel.get_bone_count():
				if skel.get_bone_name(i).to_lower().ends_with("hips"):
					hips = i
					break
		print("=== ", n, " anim=", ap.current_animation, " pos=", snappedf(ap.current_animation_position, 2),
			" speed=", snappedf(ap.speed_scale, 2), " hips=", hips)
		if ap.has_animation(ap.current_animation):
			var clip := ap.get_animation(ap.current_animation)
			print("  clip length=", snappedf(clip.length, 2), " tracks=", clip.get_track_count())
			for ti in clip.get_track_count():
				var path := String(clip.track_get_path(ti))
				if path.contains("Hips") or path.contains("Armature") or path.ends_with("Skeleton3D"):
					var first: Variant = clip.track_get_key_value(ti, 0) if clip.track_get_key_count(ti) > 0 else "?"
					var last: Variant = clip.track_get_key_value(ti, clip.track_get_key_count(ti) - 1) if clip.track_get_key_count(ti) > 0 else "?"
					if first is Vector3:
						print("   track ", ti, " ", path, " keys=", clip.track_get_key_count(ti),
							" first=", (first as Vector3).snapped(Vector3.ONE * 0.01),
							" last=", (last as Vector3).snapped(Vector3.ONE * 0.01))
					else:
						print("   track ", ti, " ", path, " type=", clip.track_get_type(ti), " keys=", clip.track_get_key_count(ti))
		for phase in [0, 1]:
			if phase == 1:
				for f in 120:
					await physics_frame
			var hips_local: Vector3 = skel.get_bone_global_pose(hips).origin if hips >= 0 else Vector3.ZERO
			var skel_origin: Vector3 = skel.global_transform.origin - t.global_transform.origin
			print("   fase", phase, " root=", t.global_position.snapped(Vector3.ONE * 0.1),
				" hips_en_esqueleto=", hips_local.snapped(Vector3.ONE * 0.01),
				" skel_origin_rel=", skel_origin.snapped(Vector3.ONE * 0.1),
				" anim_pos=", snappedf(ap.current_animation_position, 2))
	quit()

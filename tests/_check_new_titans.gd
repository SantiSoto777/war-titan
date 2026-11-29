extends SceneTree
## Verifica que los tres titanes nuevos cargan con su modelo, sus clips y una
## cápsula de colisión razonable.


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

		var ap := titan.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skel := titan.call("_find_visible_skeleton") as Skeleton3D
		var shape := titan.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var capsule := shape.shape as CapsuleShape3D if shape != null else null

		print("=== ", entry[0], " skel=", skel.get_path() if skel != null else "null",
			" clips=", ap.get_animation_list() if ap != null else "null")

		if ap != null:
			for clip_name in ap.get_animation_list():
				var clip := ap.get_animation(clip_name)
				var max_keys := 0
				for t in clip.get_track_count():
					max_keys = maxi(max_keys, clip.track_get_key_count(t))
				print("  clip '", clip_name, "' len=", snappedf(clip.length, 0.01),
					" maxkeys=", max_keys)
			for wanted in ["Idle", "Walking", "Attack", "Death"]:
				if ap.has_animation(wanted):
					ap.play(wanted)
					ap.seek(0.4, true)
					await process_frame
					print("  play ", wanted, " current=", ap.current_animation,
						" pos=", snappedf(ap.current_animation_position, 0.01))
		if capsule != null:
			var bounds: AABB = titan.call("_model_aabb")
			print("  bounds pos=", bounds.position, " size=", bounds.size)
			print("  capsule radius=", snappedf(capsule.radius, 0.001),
				" height=", snappedf(capsule.height, 0.001),
				" y=", snappedf(shape.position.y, 0.001))
		titan.queue_free()
		await process_frame
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/TITAN2.tscn", "res://scenes/titanes/TITAN3.tscn"]:
		var titan: Node3D = (load(path) as PackedScene).instantiate()
		get_root().add_child(titan)
		for i in 3:
			await process_frame
		print("=== ", path)
		var ap := titan.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for clip_name in ap.get_animation_list():
			var clip := ap.get_animation(clip_name)
			var vis_tracks := []
			for t in clip.get_track_count():
				if String(clip.track_get_path(t)).contains("visible"):
					vis_tracks.append(String(clip.track_get_path(t)))
			if not vis_tracks.is_empty():
				print("  clip=", clip_name, " VIS=", vis_tracks)
		var meshes := titan.find_children("*", "MeshInstance3D", true, false)
		print("  meshes=", meshes.size())
		for m in meshes:
			var mi := m as MeshInstance3D
			print("    ", mi.name, " visible=", mi.visible, " aabb=", mi.get_aabb(),
				" custom=", mi.custom_aabb, " skin=", (mi.skin != null))
		titan.queue_free()
		await process_frame
	quit()

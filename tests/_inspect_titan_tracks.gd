extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths := [
		"res://assets/titans/TITAN 1/TITAN_1.glb",
		"res://assets/titans/TITAN 2/TITAN_2.glb",
		"res://assets/titans/TITAN BOSS/TITAN BOSS.glb",
	]
	for path in paths:
		var scene: PackedScene = load(path)
		var instance: Node = scene.instantiate()
		get_root().add_child(instance)
		for i in 2:
			await process_frame
		print("############ ", path)

		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			var mi := m as MeshInstance3D
			print("MESH ", mi.get_path(), " aabb=", mi.get_aabb())
		var skels := instance.find_children("*", "Skeleton3D", true, false)
		for s in skels:
			print("SKEL ", (s as Skeleton3D).get_path())

		var ap := instance.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for clip_name in ap.get_animation_list():
			var clip := ap.get_animation(clip_name)
			var paths_used := {}
			var max_keys := 0
			for t in clip.get_track_count():
				var p := String(clip.track_get_path(t))
				var node_path := p.get_slice(":", 0)
				paths_used[node_path] = true
				max_keys = maxi(max_keys, clip.track_get_key_count(t))
			print("CLIP '", clip_name, "' len=", clip.length, " tracks=", clip.get_track_count(),
				" maxkeys=", max_keys, " nodes=", paths_used.keys())
		instance.queue_free()
		await process_frame
	quit()

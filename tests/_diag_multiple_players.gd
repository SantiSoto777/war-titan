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
		var aps := titan.find_children("*", "AnimationPlayer", true, false)
		print("  AnimationPlayers=", aps.size())
		for ap_node in aps:
			var ap := ap_node as AnimationPlayer
			print("    ", ap.name, " autoplay=", ap.autoplay,
				" current=", ap.current_animation, " playing=", ap.is_playing(),
				" root=", ap.root_node, " speed=", ap.speed_scale)
		var skels := titan.find_children("*", "Skeleton3D", true, false)
		print("  Skeletons=", skels.size())
		for s in skels:
			print("    ", (s as Skeleton3D).name, " bones=", (s as Skeleton3D).get_bone_count())
		var meshes := titan.find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			var mi := m as MeshInstance3D
			print("    mesh ", mi.name, " parent=", mi.get_parent().name,
				" skin=", (mi.skin != null))
		titan.queue_free()
		await process_frame
	quit()

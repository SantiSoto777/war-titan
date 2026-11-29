extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var titan: Node3D = (load("res://scenes/titanes/TITAN1.tscn") as PackedScene).instantiate()
	get_root().add_child(titan)
	for i in 3:
		await process_frame
	var ap := titan.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var root := ap.get_node_or_null(ap.root_node)
	if root == null:
		root = ap.get_parent()
	print("AP root_node=", ap.root_node, " root=", root.name if root else "null")
	var skels := titan.find_children("*", "Skeleton3D", true, false)
	for s in skels:
		print("SKEL path_from_root=", root.get_path_to(s as Node3D), " name=", s.name)
	for clip_name in ap.get_animation_list():
		var clip := ap.get_animation(clip_name)
		print("CLIP ", clip_name, " tracks=", clip.get_track_count())
		var seen := {}
		for t in clip.get_track_count():
			var p := String(clip.track_get_path(t))
			var prefix := p.split(":")[0]
			seen[prefix] = int(seen.get(prefix, 0)) + 1
		for k in seen.keys():
			print("   ", k, " x", seen[k])
	quit()

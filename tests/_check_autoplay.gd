extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://assets/titans/TITAN 1/TITAN_1.glb", "res://assets/titans/TITAN 2/TITAN_2.glb", "res://assets/titans/TITAN BOSS/TITAN BOSS.glb"]:
		var root: Node3D = (load(path) as PackedScene).instantiate()
		get_root().add_child(root)
		var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		print(path, " autoplay=", ap.autoplay, " playing=", ap.is_playing(),
			" current=", ap.current_animation)
		root.queue_free()
		await process_frame
	quit()

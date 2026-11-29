extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var titan: Node3D = (load("res://scenes/titanes/TITAN2.tscn") as PackedScene).instantiate()
	get_root().add_child(titan)
	for i in 3:
		await process_frame
	var mi := titan.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	print("mi.name=", mi.name, " transform=", mi.transform, " global=", mi.global_transform)
	print("mesh aabb=", mi.mesh.get_aabb())
	print("mi.get_aabb=", mi.get_aabb())
	print("skin bind0=", mi.skin.get_bind_pose(0))
	quit()

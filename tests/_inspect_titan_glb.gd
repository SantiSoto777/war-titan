extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in ["res://assets/titans/TITAN 1/TITAN_1.glb", "res://assets/titans/TITAN BOSS/TITAN BOSS.glb"]:
		var scene: PackedScene = load(path)
		var instance: Node = scene.instantiate()
		get_root().add_child(instance)
		for i in 2:
			await process_frame
		print("=== ", path)
		_dump(instance, 0)
		instance.queue_free()
		await process_frame
	quit()


func _dump(node: Node, depth: int) -> void:
	var prefix := "  ".repeat(depth)
	var extra := ""
	if node is Node3D:
		var n3 := node as Node3D
		extra = " xf=%s" % [n3.transform]
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			extra += " aabb=%s" % [mi.get_aabb()]
	print(prefix, node.name, " [", node.get_class(), "]", extra)
	for child in node.get_children():
		if depth < 3:
			_dump(child, depth + 1)

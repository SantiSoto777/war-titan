extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for path in ["res://assets/titans/TITAN 1/TITAN_1.glb", "res://assets/titans/TITAN 2/TITAN_2.glb", "res://assets/titans/TITAN BOSS/TITAN BOSS.glb"]:
		var root: Node3D = (load(path) as PackedScene).instantiate()
		get_root().add_child(root)
		for i in 2:
			await process_frame
		var total := 0
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				total += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		print(path, " vertices=", total)
		root.queue_free()
		await process_frame
	quit()

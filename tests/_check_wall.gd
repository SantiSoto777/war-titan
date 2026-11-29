extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 5:
		await process_frame

	var n := world.get_node_or_null("walls") as Node3D
	if n != null:
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				print("MESH ", mi.name, " null")
				continue
			var total := 0
			var surf_info := ""
			for s in mi.mesh.get_surface_count():
				var arrays: Array = mi.mesh.surface_get_arrays(s)
				var idx = arrays[Mesh.ARRAY_INDEX]
				var verts = arrays[Mesh.ARRAY_VERTEX]
				var tris: int = (idx.size() / 3) if idx != null and idx.size() > 0 else (verts.size() / 3)
				total += tris
				surf_info += " [s%d tris=%d verts=%d]" % [s, tris, verts.size()]
			print("MESH ", mi.name, " aabb=", mi.get_aabb(), " world=", mi.global_transform * mi.get_aabb(), surf_info)
			print("  total_tris=", total, " surface_count=", mi.mesh.get_surface_count(), " class=", mi.mesh.get_class())

	print("CHECK_DONE")
	quit()

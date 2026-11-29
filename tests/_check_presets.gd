extends SceneTree
## Mide la altura, anchura y triángulos base de cada preset de árbol (escala 1).


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in [
		"res://addons/cosmo_tree_gen/presets/ash.tres",
		"res://addons/cosmo_tree_gen/presets/broadleaf.tres",
	]:
		var preset: CosmoTreePreset = load(path)
		var tree := CosmoTreeGen.new()
		tree.trunk_params = preset.trunk_params
		tree.branch_levels = preset.branch_levels
		tree.foliage_params = preset.foliage_params
		tree.trunk_material = preset.trunk_material
		tree.foliage_material = preset.foliage_material
		tree.texel_density = preset.texel_density
		tree.combine_trunk_and_foliage = preset.combine_trunk_and_foliage
		tree.flat_shading = preset.flat_shading
		tree.create_trunk = preset.create_trunk
		tree.create_foliage = preset.create_foliage
		tree.noise_seed = 12345
		get_root().add_child(tree)
		for i in 3:
			await process_frame

		var box := AABB()
		var first := true
		var tris := 0
		for mi in tree.get_meshes(0):
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
			var m := mi.mesh as ArrayMesh
			if m == null:
				continue
			for s in m.get_surface_count():
				var idx := m.surface_get_array_index_len(s)
				var arr := m.surface_get_array_len(s)
				tris += (idx if idx > 0 else arr) / 3

		print("%s alto=%.2f ancho=%.2f tris=%d radio_base=%.2f" % [
			path.get_file(), box.size.y, box.size.x, tris, preset.trunk_params.radius_bottom])
		tree.queue_free()

	quit()

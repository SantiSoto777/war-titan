extends SceneTree

const PRESETS := [
	"res://addons/cosmo_tree_gen/presets/low_poly_tree.tres",
	"res://addons/cosmo_tree_gen/presets/ash.tres",
	"res://addons/cosmo_tree_gen/presets/bush.tres",
	"res://addons/cosmo_tree_gen/presets/low_poly_bush.tres",
]


func _initialize() -> void:
	for path in PRESETS:
		var preset: Resource = load(path)
		if preset == null:
			print("FAILED preset ", path)
			continue
		var t0 := Time.get_ticks_msec()
		var tree := CosmoTreeGen.new()
		get_root().add_child(tree)
		tree.apply_preset(preset)
		tree.generate()
		var dt := Time.get_ticks_msec() - t0
		var tris := 0
		var verts := 0
		var aabb := AABB()
		var first := true
		for mi in tree.get_meshes():
			var m := mi.mesh as ArrayMesh
			if m == null:
				continue
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				verts += v.size()
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() / 3) if idx != null else (v.size() / 3)
			if first:
				aabb = mi.get_aabb()
				first = false
			else:
				aabb = aabb.merge(mi.get_aabb())
		print("TREE ", path.get_file(), " ms=", dt, " verts=", verts, " tris=", tris, " aabb=", aabb, " cols=", tree.get_collisions().size())
		tree.queue_free()
	quit()

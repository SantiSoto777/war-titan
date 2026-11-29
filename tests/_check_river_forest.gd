extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await process_frame

	var terrain := world.get_node_or_null("Terrain")
	var river := world.get_node_or_null("River") as MeshInstance3D
	var forest := world.get_node_or_null("Forest")
	var player := world.get_node_or_null("Player") as CharacterBody3D

	print("TERRAIN=", terrain != null, " RIVER=", river != null, " FOREST=", forest != null, " PLAYER=", player != null)

	var axis := Callable()
	if terrain != null:
		axis = Callable(terrain, "river_axis_x")
		var data = terrain.get_data()
		for z in [161.0, 100.0, 62.0, 0.0, -100.0, -200.0, -250.0, -300.0]:
			var ax: float = axis.call(z)
			var hs := []
			for dx in [-18.0, -13.0, -6.0, 0.0, 6.0, 13.0, 18.0]:
				var mp: Vector3 = terrain.world_to_map(Vector3(ax + dx, 0, z))
				hs.append("%.2f" % data.get_height_at(int(mp.x), int(mp.z)))
			print("Z=%.0f axis_x=%.1f h[%s]" % [z, ax, ", ".join(hs)])

	if river != null and river.mesh != null:
		print("RIVER_AABB=", river.get_aabb(), " surfaces=", river.mesh.get_surface_count())

	if forest != null:
		var trees: Array = []
		for c in forest.get_children():
			if c is CosmoTreeGen:
				trees.append(c)
		var tallest := 0.0
		var shortest := 999.0
		var colliding := 0
		var near_river := 0
		var ash := 0
		var broadleaf := 0
		var min_gap := 999.0
		for t in trees:
			var box := AABB()
			var first := true
			for mi in t.get_meshes(0):
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
			tallest = maxf(tallest, box.size.y)
			shortest = minf(shortest, box.size.y)
			if t.get_collisions().size() > 0:
				colliding += 1
			if String(t.name).begins_with("Broadleaf"):
				broadleaf += 1
			else:
				ash += 1
			var p := Vector2(t.global_position.x, t.global_position.z)
			var ax: float = axis.call(p.y)
			if absf(p.x - ax) < 18.0:
				near_river += 1
			for other in trees:
				if other == t:
					continue
				var q := Vector2(other.global_position.x, other.global_position.z)
				min_gap = minf(min_gap, p.distance_to(q))
		print("FOREST_TREES=%d fresnos=%d hoja_ancha=%d alturas=%.1f..%.1f m colliding=%d near_river=%d gap_min=%.1f m" % [
			trees.size(), ash, broadleaf, shortest, tallest, colliding, near_river, min_gap])

	if player != null:
		print("PLAYER layer=", player.collision_layer, " mask=", player.collision_mask, " pos=", player.global_position)
		for t in world.get_children():
			if t is CharacterBody3D and t != player:
				print("TITAN ", t.name, " layer=", t.collision_layer, " mask=", t.collision_mask,
					" overlap_player=", (t.collision_mask & player.collision_layer) != 0)

	print("CHECK_DONE")
	quit()

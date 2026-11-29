extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame
	var player := world.get_node_or_null("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(-150, 2, 100)
	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var prev := {}
	for i in 600:
		await physics_frame
		if i % 60 != 0:
			continue
		for n in names:
			var t := world.get_node_or_null(n) as Node3D
			if t == null:
				print(i, " ", n, " = NULL (desapareció)")
				continue
			var mi := t.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var jump := 0.0
			if prev.has(n):
				jump = (t.global_position - prev[n]).length()
			prev[n] = t.global_position
			print(i, " ", n, " pos=", t.global_position.snapped(Vector3.ONE * 0.1),
				" salto=", snappedf(jump, 0.1), " y=", snappedf(t.global_position.y, 2),
				" mesh_vis=", mi.visible, " in_tree=", mi.is_visible_in_tree(),
				" aabb_y=", snappedf((mi.global_transform * mi.get_aabb()).position.y, 1))
	quit()

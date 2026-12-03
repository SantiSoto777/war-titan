extends SceneTree
## ¿Dónde se apoya cada titán? Altura del origen, del terreno debajo y del
## fondo de su cápsula (world.tscn, el mapa grande con terreno HTerrain).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	var world: Node3D = load(OS.get_environment("DIAG_SCENE") if OS.get_environment("DIAG_SCENE") != "" else "res://scenes/mundo/world.tscn").instantiate()
	root.add_child(world)
	for i in 240:
		await physics_frame
	for t in get_nodes_in_group("titan"):
		var tt := t as CharacterBody3D
		var col := tt.get("body_collider") as CollisionShape3D
		var bottom := NAN
		if col != null and col.shape is CapsuleShape3D:
			var cap := col.shape as CapsuleShape3D
			bottom = (col.global_transform * Vector3(0, -cap.height * 0.5, 0)).y
		var gy: float = tt.call("_terrain_height", tt.global_position) if tt.has_method("_terrain_height") else NAN
		print("%-10s origen_y=%7.2f terreno_y=%7.2f fondo_capsula=%7.2f suelo=%s vel_y=%.2f" % [tt.name, tt.global_position.y, gy, bottom, tt.is_on_floor(), tt.velocity.y])
	quit()

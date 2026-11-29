extends SceneTree
## Comprueba que al mirar hacia abajo la cámara no se mete debajo del terreno.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await process_frame

	var player: Node3D = world.get_node_or_null("Player")
	# Con el plugin TPC activo la cámara real es la de ShakyCamera3D; el
	# SpringArm3D del plugin es el que evita atravesar el terreno.
	var camera: Camera3D = player.get("camera") as Camera3D

	for deg in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		player.set("camera_pitch", deg_to_rad(deg))
		for i in 5:
			await process_frame
		var cam_pos := camera.global_position
		var space := player.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(cam_pos.x, cam_pos.y + 30.0, cam_pos.z),
			Vector3(cam_pos.x, cam_pos.y - 60.0, cam_pos.z))
		query.collision_mask = 1
		var hit := space.intersect_ray(query)
		var ground_y: float = hit.get("position", Vector3(cam_pos.x, -1000.0, cam_pos.z)).y
		print("pitch=", deg, " camY=", snappedf(cam_pos.y, 0.01),
			" groundY=", snappedf(ground_y, 0.01),
			" clearance=", snappedf(cam_pos.y - ground_y, 0.01),
			" localZ=", snappedf(camera.position.z, 0.01))
	quit()

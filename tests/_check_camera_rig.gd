extends SceneTree
## Verificación rápida de las integraciones nuevas: rig TPC + Shaky, auto-reel,
## barra 3D de vida y ciudad destructible.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var player: Node3D = world.get_node_or_null("Player") as Node3D
	if player == null:
		print("FALLO: no hay Player")
		quit()
		return

	var rig: Node = player.get("_third_person_rig")
	var shake_rig: Node3D = player.get("_shake_rig") as Node3D
	var shake_camera: Camera3D = player.get("_shake_camera") as Camera3D
	var active_camera: Camera3D = player.get("camera") as Camera3D
	print("CAMARA plugin=", player.get("_using_plugin_camera"),
		" rig=", (rig.name if rig != null else "null"),
		" shake_rig=", (shake_rig.name if shake_rig != null else "null"))
	print("CAMARA activa=", (active_camera.name if active_camera != null else "null"),
		" current=", (active_camera.current if active_camera != null else false),
		" shake_camera=", (shake_camera.name if shake_camera != null else "null"))
	if rig != null:
		var tpc_cam: Camera3D = rig.call("get_camera") as Camera3D
		var spring := rig.find_child("CameraSpringArm", true, false) as SpringArm3D
		print("TPC camera=", (tpc_cam.name if tpc_cam != null else "null"),
			" spring=", (snappedf(spring.spring_length, 0.2) if spring != null else -1.0),
			" mask=", (spring.collision_mask if spring != null else -1),
			" tpc_current=", (tpc_cam.current if tpc_cam != null else false))
	if shake_camera != null:
		print("SHAKY shift=", snappedf(float(shake_camera.get("shake_shift_intensity")), 3),
			" roll=", snappedf(float(shake_camera.get("shake_roll_intensity")), 2),
			" pos=", shake_camera.global_position.snapped(Vector3.ONE * 0.1))

	# Auto-reel: con 0.1 s no se recoge; pasado el retardo sí.
	player.dead = false
	player.set("left_hook_active", true)
	player.set("left_hook_position", player.global_position + Vector3(0, 0, -20))
	player.set("_left_hook_age", 0.1)
	player.set("_left_hook_target", null)
	player.call("_maybe_auto_reel", true)
	print("AUTO-REEL joven activo=", player.get("left_hook_active"))
	player.set("_left_hook_age", float(player.get("auto_reel_delay")) + 0.1)
	player.velocity = Vector3.ZERO
	player.call("_maybe_auto_reel", true)
	print("AUTO-REEL tardío activo=", player.get("left_hook_active"),
		" velocidad=", (player.velocity.length() if player.velocity is Vector3 else 0.0))

	# Barra de vida 3D de los titanes.
	for titan_name in ["TITAN1", "CharacterBody3D2", "TITAN3"]:
		var titan: Node = world.get_node_or_null(titan_name)
		if titan == null:
			print(titan_name, " FALTA")
			continue
		var bar: Node = titan.find_child("HealthBar3D", true, false)
		print(titan_name, " script=", titan.get_script().resource_path if titan.get_script() else "null",
			" barra3D=", (bar.name if bar != null else "FALTA"),
			" value=", (bar.get("value") if bar != null else -1))

	# Ciudad generada y río sustituido.
	var city: Node = world.get_node_or_null("City")
	var buildings: Array = city.find_children("Building_*", "StaticBody3D", true, false) if city != null else []
	var river: Node = world.get_node_or_null("River")
	var river_mat: Material = null
	if river is MeshInstance3D and (river as MeshInstance3D).mesh != null:
		river_mat = (river as MeshInstance3D).mesh.surface_get_material(0)
	print("CIUDAD edificios=", buildings.size(),
		" RIO shader=", (river_mat.shader.resource_path if river_mat is ShaderMaterial and river_mat.shader else "FALTA"))
	quit()

extends SceneTree
## Capturas reales + validación del río, la muralla y el bosque.
##
## No sirve `--headless`: el renderizador dummy no produce píxeles. Se lanza con
## ventana a 1280x720. Además de guardar las imágenes, comprueba con rayos que
## el cauce está abierto y con píxeles que el agua se ve donde toca.

const MEDIA := "res://tests/capturas"

var _world: Node
var _cam: Camera3D
var _terrain: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	get_root().size = Vector2i(1280, 720)

	_world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(_world)
	for i in 30:
		await process_frame

	_terrain = _world.get_node_or_null("Terrain")

	var env_node := _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		env_node.environment.fog_enabled = false
		env_node.environment.ambient_light_energy = 1.0

	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.far = 2000.0
	_cam.near = 0.1
	get_root().add_child(_cam)
	_cam.current = true

	# 1. Desde el spawn mirando al cruce del río con la muralla del fondo.
	await _shot(Vector3(25, 8.0, 55.0), Vector3(67, 3.0, 163.0), Vector3.UP,
		MEDIA + "/_check_river_01_gameplay.png")

	# 2. Vista alta del cruce norte (muralla + río).
	await _shot(Vector3(67, 70.0, 105.0), Vector3(67, 0.0, 163.0), Vector3.UP,
		MEDIA + "/_check_river_02_breach.png")

	# 3. Primer plano del agua pasando bajo el arco de la muralla.
	await _shot(Vector3(67, 6.0, 118.0), Vector3(67, 1.0, 158.0), Vector3.UP,
		MEDIA + "/_check_river_03_breach_close.png")

	# 4. La puerta sur, con el río saliendo por debajo.
	await _shot(Vector3(18, 14.0, -165.0), Vector3(8, 3.0, -270.0), Vector3.UP,
		MEDIA + "/_check_river_04_south_gate.png")

	# 5. Bosque de fresnos gigantes: titanes en primer plano y copas al fondo.
	await _shot(Vector3(-58, 11.0, 38.0), Vector3(25, 22.0, 92.0), Vector3.UP,
		MEDIA + "/_check_river_05_forest.png")

	# 5b. Vista ancha de una zona mixta (fresnos + hoja ancha).
	await _shot(Vector3(-60, 42.0, 45.0), Vector3(-161, 10.0, -35.0), Vector3.UP,
		MEDIA + "/_check_river_05b_forest_wide.png")

	# 7. Primer plano de un tronco, para ver el grosor.
	var forest := _world.get_node_or_null("Forest")
	var pick: Node3D = null
	var best := 1e20
	if forest != null:
		for c in forest.get_children():
			if c is CosmoTreeGen:
				var d := Vector2(c.global_position.x + 90.0, c.global_position.z - 40.0).length()
				if d < best:
					best = d
					pick = c
	if pick != null:
		var tp := pick.global_position
		await _shot(Vector3(tp.x + 13.0, 2.5, tp.z + 13.0), Vector3(tp.x, 15.0, tp.z), Vector3.UP,
			MEDIA + "/_check_river_07_trunk.png")

	# 9. Primer plano de un árbol de hoja ancha (el segundo estilo del bosque).
	var broadleaf: Node3D = null
	if forest != null:
		for c in forest.get_children():
			if c is CosmoTreeGen and String(c.name).begins_with("Broadleaf"):
				broadleaf = c
				break
	if broadleaf != null:
		var bp := broadleaf.global_position
		await _shot(Vector3(bp.x + 26.0, 3.0, bp.z + 26.0), Vector3(bp.x, 20.0, bp.z), Vector3.UP,
			MEDIA + "/_check_river_09_broadleaf.png")
		await _shot(Vector3(bp.x + 34.0, 30.0, bp.z + 34.0), Vector3(bp.x, 26.0, bp.z), Vector3.UP,
			MEDIA + "/_check_river_09b_broadleaf_canopy.png")

	# 8. Altura relativa: copas y muralla del fondo en la misma toma.
	await _shot(Vector3(0, 30.0, 10.0), Vector3(0, 30.0, 166.0), Vector3.UP,
		MEDIA + "/_check_river_08_wall_height.png")

	# 6. Planta ortográfica del río completo.
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 640.0
	_cam.position = Vector3(30, 500.0, -25.0)
	_cam.look_at(Vector3(30, 0.0, -25.0), Vector3(0, 0, -1))
	await _shot_keep(Vector3(30, 500.0, -25.0), Vector3(30, 0.0, -25.0), Vector3(0, 0, -1),
		MEDIA + "/_check_river_06_top.png")

	# --- Validación geométrica: el cauce está abierto de lado a lado. ---
	_check_passage("norte (muralla)", 135.0, 195.0)
	_check_passage("sur (puerta)", -200.0, -312.0)

	# --- Validación de píxeles sobre la planta ortográfica. ---
	print("--- agua en la planta (fracción de píxeles de agua) ---")
	var top_img: Image = get_root().get_texture().get_image()
	var zs := [120.0, 60.0, 0.0, -60.0, -120.0, -180.0, -230.0, -300.0]
	var total := 0.0
	for z in zs:
		var x: float = _terrain.river_axis_x(z)
		var p: Vector2 = _cam.unproject_position(Vector3(x, -0.3, z))
		var frac := _water_fraction(top_img, p, 8)
		total += frac
		print("  z=%.0f  x=%.1f  px=(%.0f, %.0f)  agua=%.0f%%" % [z, x, p.x, p.y, frac * 100.0])
	print("AGUA_MEDIA=%.0f%%" % (total / float(zs.size()) * 100.0))

	print("SHOTS_DONE")
	quit()


func _check_passage(label: String, z_from: float, z_to: float) -> void:
	var x_from: float = _terrain.river_axis_x(z_from)
	var x_to: float = _terrain.river_axis_x(z_to)
	var from := Vector3(x_from, 1.0, z_from)
	var to := Vector3(x_to, 1.0, z_to)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	var hit := get_root().world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		print("PASO %s: ABIERTO (sin colisión entre z=%.0f y z=%.0f)" % [label, z_from, z_to])
	else:
		print("PASO %s: BLOQUEADO por %s en %s" % [label, hit.get("collider"), hit.get("position")])


func _water_fraction(img: Image, center: Vector2, radius: int) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var water := 0
	var count := 0
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var px := int(center.x) + dx
			var py := int(center.y) + dy
			if px < 0 or py < 0 or px >= w or py >= h:
				continue
			var c := img.get_pixel(px, py)
			count += 1
			# Agua azul-verdosa: el azul manda sobre el rojo y el verde no es
			# muy superior al azul (la hierba es verde con azul bajo).
			if c.b > 0.14 and c.b > c.r * 1.12 and c.g > c.r * 0.85 and c.b > c.g * 0.55:
				water += 1
	if count == 0:
		return 0.0
	return float(water) / float(count)


func _shot(from: Vector3, to: Vector3, up: Vector3, path: String) -> void:
	_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	_cam.size = 1.0
	await _shot_keep(from, to, up, path)


func _shot_keep(from: Vector3, to: Vector3, up: Vector3, path: String) -> void:
	_cam.global_position = from
	_cam.look_at(to, up)
	_cam.current = true
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT ", path, " ", img.get_width(), "x", img.get_height(), " err=", err)

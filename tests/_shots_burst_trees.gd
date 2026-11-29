extends SceneTree
## Capturas de las novedades:
##  - retícula del gancho sobre un árbol (verde),
##  - retícula del gancho sobre un titán (naranja),
##  - HUD con el aviso "¡DOBLE ESPACIO → NUCA!",
##  - plano de los árboles altos junto a un titán.

const MEDIA := "res://tests/capturas"

var _world: Node
var _player: Node3D
var _assist: Node
var _pivot: Node3D
var _cam: Camera3D
var _tree: Node3D
var _tree_away: Vector3 = Vector3.FORWARD


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	get_root().size = Vector2i(1280, 720)

	_world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(_world)
	for i in 40:
		await process_frame

	_player = _world.get_node_or_null("Player") as Node3D
	_assist = _player.get_node_or_null(^"NapeAssist")
	_pivot = _player.get("camera_pivot") as Node3D
	_cam = _player.get("camera") as Camera3D
	_cam.current = true

	for node in get_nodes_in_group("titan"):
		node.set_physics_process(false)
	_player.set_physics_process(false)

	# El auto-apuntado torcería el rayo hacia el titán; para las capturas del
	# marcador se apunta recto con la cámara.
	_assist.set("auto_aim", false)

	await _shot_tree()
	await _shot_titan()
	await _shot_hud_burst()
	await _shot_tall_trees()

	print("BURST_SHOTS_DONE")
	quit()


func _shot_tree() -> void:
	var tree := _nearest_tree(_player.global_position)
	if tree == null:
		print("SIN ÁRBOL")
		return
	_tree = tree

	var base := tree.global_position
	var away := _player.global_position - base
	away.y = 0.0
	if away.length_squared() < 1.0:
		away = Vector3.FORWARD
	away = away.normalized()
	_tree_away = away

	var spot := base + away * 26.0
	spot.y = _ground_y(spot) + 1.5
	_player.global_position = spot
	_pivot.look_at(base + Vector3(0.0, 16.0, 0.0), Vector3.UP)
	await _wait(24)

	var info: Dictionary = _player.call("get_hook_aim_preview", false)
	print("TREE preview hit=%s is_titan=%s dist=%.1f base=%s" % [
		str(info.get("hit")), str(info.get("is_titan")), float(info.get("distance", 0.0)),
		str(base)])
	await _capture(MEDIA + "/_hook_aim_tree.png")


func _shot_titan() -> void:
	var titan := _world.get_node_or_null("TITAN1") as Node3D
	if titan == null:
		print("SIN TITÁN")
		return

	var chest: Vector3 = _assist.call("_anchor_point", "Chest")
	var spot := titan.global_position + Vector3(0.0, 0.0, 30.0)
	spot.y = _ground_y(spot) + 1.5
	_player.global_position = spot
	_pivot.look_at(chest, Vector3.UP)
	await _wait(24)

	var info: Dictionary = _player.call("get_hook_aim_preview", false)
	print("TITAN preview hit=%s is_titan=%s dist=%.1f" % [
		str(info.get("hit")), str(info.get("is_titan")), float(info.get("distance", 0.0))])
	await _capture(MEDIA + "/_hook_aim_titan.png")


func _shot_hud_burst() -> void:
	var titan: Node3D = _assist.call("get_target_titan")
	if titan == null:
		print("SIN OBJETIVO PARA HUD")
		return

	var nape: Vector3 = _assist.call("get_nape_point")
	var forward := titan.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var spot := nape - forward * 1.6 + Vector3.DOWN * 1.0
	_player.global_position = spot
	_player.set("velocity", Vector3.ZERO)
	# Simula el gancho clavado en la nuca para que salga el aviso del HUD.
	_player.set("left_hook_active", true)
	_player.set("left_hook_position", nape)
	_pivot.look_at(nape + Vector3(0.0, 0.2, 0.0), Vector3.UP)
	await _wait(24)

	print("HUD hooked=%s nape=%s" % [
		str(_player.call("is_hooked_to_nape")), str(nape)])
	await _capture(MEDIA + "/_nape_burst_hud.png")


func _shot_tall_trees() -> void:
	_assist.set("show_hook_aim", false)
	if _tree == null:
		print("SIN ÁRBOL PARA PLANO ALTO")
		return

	var base := _tree.global_position
	var away := _tree_away
	# El jugador (1.7 m) al pie del árbol para que se aprecie la escala.
	_player.global_position = base + away * 5.0 + Vector3.UP * 1.5

	var free_cam := Camera3D.new()
	free_cam.fov = 62.0
	free_cam.far = 2000.0
	get_root().add_child(free_cam)
	free_cam.global_position = base + away * 48.0 + Vector3.UP * 8.0
	free_cam.look_at(base + Vector3.UP * 23.0, Vector3.UP)
	free_cam.current = true
	await _wait(24)
	await _capture(MEDIA + "/_tall_trees.png")
	free_cam.current = false


func _nearest_tree(from: Vector3) -> Node3D:
	var forest := _world.get_node_or_null("Forest")
	if forest == null:
		return null

	var best: Node3D = null
	var best_distance := 1e9
	for child in forest.get_children():
		if not (child is CosmoTreeGen):
			continue
		var node := child as Node3D
		var d := from.distance_to(node.global_position)
		if d < best_distance:
			best_distance = d
			best = node
	return best


func _ground_y(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(at.x, 300.0, at.z), Vector3(at.x, -50.0, at.z))
	query.collision_mask = 1
	var world3d: World3D = _world.get_world_3d()
	var result: Dictionary = world3d.direct_space_state.intersect_ray(query)
	if result.is_empty():
		return at.y
	return float(result.position.y)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(path)
	print("SHOT ", path)


func _wait(count: int) -> void:
	for i in count:
		await process_frame

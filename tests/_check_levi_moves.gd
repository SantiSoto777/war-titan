extends SceneTree
## Movimientos de Levi estilo anime: giro taladro, tonel, voltereta con
## cámara lenta al cortar una nuca y estelas de las hojas.
## Uso: godot --headless --path . -s res://tests/_check_levi_moves.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	get_root().set_meta("selected_character", "levi")
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await physics_frame
	var player: CharacterBody3D = world.get_node("Player")
	var moves := player.get_node_or_null("LeviMoves")
	_check(moves != null, "Levi tiene LeviMoves")
	var visual: Node3D = player.get("visual")

	# Giro taladro al atacar en el aire con velocidad.
	player.global_position = Vector3(0, 40, 40)
	player.velocity = Vector3(0, 0, -20)
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	_check(String(moves.get("_move")) == "spin", "ataque aéreo rápido = giro taladro")
	var rotated := false
	var base_y := visual.rotation.y
	for i in 10:
		await process_frame
		if not visual.transform.basis.is_equal_approx(moves.get("_clean").basis):
			rotated = true
	_check(rotated, "el modelo gira alrededor de su vuelo")
	for i in 60:
		await physics_frame
	_check(String(moves.get("_move")) == "", "el giro termina")
	await process_frame
	await physics_frame
	var up := visual.global_transform.basis.y.normalized()
	_check(up.dot(Vector3.UP) > 0.8, "el modelo vuelve a su pose (sin quedarse torcido)")

	# Tonel con el impulso en el aire.
	player.global_position = Vector3(0, 40, 40)
	player.velocity = Vector3(8, 0, -10)
	# Un frame para que is_on_floor() se actualice tras el teletransporte.
	await physics_frame
	await physics_frame
	player.velocity = Vector3(8, 0, -10)
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	_check(String(moves.get("_move")) == "roll", "doble espacio en el aire = tonel")
	for i in 40:
		await physics_frame

	# Voltereta + cámara lenta al morir un titán cerca.
	var titan: Node3D = world.get_node("TITAN 2")
	var nape := titan.get_node("Hitboxes/Nape") as Node3D
	player.global_position = nape.global_position + Vector3(0, 2, -4)
	titan.call("receive_zone_hit", 0.0, true, nape.global_position, player)
	# LeviMoves revisa las muertes de titanes cada 0,1 s.
	for i in 9:
		await physics_frame
	_check(String(moves.get("_move")) == "flip", "corte de nuca = voltereta")
	_check(Engine.time_scale < 0.9, "cámara lenta al cortar la nuca (%.2f)" % Engine.time_scale)
	await create_timer(0.6, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, 1.0), "la cámara lenta se acaba sola")

	# Estelas.
	player.set("attack_timer", 0.5)
	for i in 5:
		await process_frame
	var mesh := (moves.get("_trail_mesh") as ImmediateMesh)
	_check(mesh != null and mesh.get_surface_count() >= 1, "estelas de las hojas al atacar (%d)" % (mesh.get_surface_count() if mesh else 0))

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

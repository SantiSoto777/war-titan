extends SceneTree
## Comprueba que los ganchos disparados con el raycast propio (por ejemplo con
## Hook Split) se recogen al soltar la tecla en vez de quedarse estirados.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player: Node3D = load("res://scenes/personajes/player.tscn").instantiate()
	get_root().add_child(player)
	for i in 5:
		await process_frame

	# Caso 1: raycast propio / Hook Split (la librería no tiene gancho lanzado).
	player.set("left_hook_active", true)
	player.set("right_hook_active", true)
	player.call("_release_hook", true)
	player.call("_release_hook", false)
	print("fallback_release left=", player.get("left_hook_active"),
		" right=", player.get("right_hook_active"))

	# Caso 2: ancla forzada (LauncherControl) y liberación con la tecla Q.
	player.call("shoot_hook", true,
		{"position": player.global_position + Vector3(20.0, 5.0, 0.0)})
	print("forced_active=", player.get("left_hook_active"))

	Input.action_press("hook_left")
	await physics_frame
	Input.action_release("hook_left")
	await physics_frame
	print("input_release_active=", player.get("left_hook_active"))

	# Caso 3: el nodo ancla desaparece (titán muerto) mientras el gancho sigue.
	var anchor := Node3D.new()
	get_root().add_child(anchor)
	player.set("right_hook_active", true)
	player.set("_right_hook_target", anchor)
	player.set("_right_hook_has_target", true)
	await physics_frame
	print("target_alive_active=", player.get("right_hook_active"))
	anchor.free()
	print("target_freed_ref_null=", player.get("_right_hook_target") == null,
		" valid=", is_instance_valid(player.get("_right_hook_target")))
	player.set("right_hook_active", true)
	await physics_frame
	await physics_frame
	print("freed_target_after=", player.get("right_hook_active"))

	# La cuerda se recoge en ~0,08 s; tras 12 frames ya debe estar oculta.
	for i in 12:
		await physics_frame
	var left_line: Node3D = player.get("_left_hook_line")
	print("left_line_visible=", left_line.visible if left_line != null else "null")
	quit()

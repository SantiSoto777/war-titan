extends SceneTree
## Valida el equipo de maniobras original: depósito de impulsos, recarga,
## saludo, chispas/gas y alias de animación de recarga.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actions := ["reload", "salute", "hook_split", "burst_vertical"]
	var missing_actions := []
	for action in actions:
		if not InputMap.has_action(action):
			missing_actions.append(action)
	print("input actions missing=", missing_actions.size(), " ", missing_actions)

	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(100.0, 1.0, 100.0)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	get_root().add_child(floor_body)

	var player: Node3D = load("res://scenes/personajes/player.tscn").instantiate()
	get_root().add_child(player)
	player.global_position = Vector3(0.0, 0.2, 0.0)
	for i in 25:
		await process_frame

	var ap := player.get_node_or_null(^"Visual/AnimationPlayer") as AnimationPlayer
	var expected := [&"Idle_Reload", &"Run_Reload", &"Airborne_Reload",
		&"Salute_In", &"Burst_Forward", &"Hooked_Both_Fast"]
	var missing := []
	for name in expected:
		if ap == null or not ap.has_animation(name):
			missing.append(String(name))
	print("odm animation alias missing=", missing.size(), " ", missing)

	# Depósito de impulsos.
	player.set("burst_tank", 3.0)
	player.set("gas", 500.0)
	player.set("velocity", Vector3(0.0, 8.0, 0.0))
	for i in 2:
		await physics_frame
	var before_tank := float(player.get("burst_tank"))
	player.call("_apply_air_boost")
	print("boost tank ", snappedf(before_tank, 0.01), " -> ",
		snappedf(float(player.get("burst_tank")), 0.01))

	# Recarga en tierra.
	player.set("gas", 100.0)
	player.set("blades_ready", false)
	player.set("velocity", Vector3.ZERO)
	player.global_position = Vector3(0.0, 0.2, 0.0)
	for i in 20:
		await physics_frame
	player.call("reload")
	print("reload gas=", snappedf(float(player.get("gas")), 0.01),
		" blades=", player.get("blades_ready"),
		" timer=", snappedf(float(player.get("_reload_left")), 0.01))

	# Saludo (se permite al terminar la recarga).
	player.set("_reload_left", 0.0)
	player.call("salute")
	print("salute timer=", snappedf(float(player.get("_salute_left")), 0.01))
	player.call("update_movement_animation", Vector2.ZERO)
	if ap != null:
		print("salute_state=", ap.current_animation)

	# Partículas del equipo.
	var attachments: Node = null
	for child in player.get_children():
		if child.get_script() != null and String(child.get_script().resource_path).ends_with("player_attachments.gd"):
			attachments = child
			break
	var gas_fx: Node = null
	var sparks: Node = null
	if attachments != null:
		gas_fx = player.get_node_or_null(^"GasVFX")
		sparks = player.get_node_or_null(^"ReloadSparks")
		attachments.call("set_gas_emit", true, 0.3)
		attachments.call("flash_reload_sparks", 0.3)
		attachments.call("set_blades_deployed", false)
		print("gas_fx=", gas_fx != null, " sparks=", sparks != null,
			" blades_hidden=", not bool(attachments.call("is_blades_deployed")))
	else:
		print("gas_fx=false sparks=false blades_hidden=false")

	quit(0 if missing_actions.is_empty() and missing.is_empty() else 1)

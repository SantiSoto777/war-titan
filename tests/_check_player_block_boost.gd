extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var player := world.get_node_or_null("Player") as CharacterBody3D
	var titan := world.get_node_or_null("TITAN1") as CharacterBody3D
	var block: AnimatableBody3D = titan.find_child("PlayerBlock", true, false) as AnimatableBody3D
	print("PLAYER mask=", player.collision_mask, " (bloqueador=", (player.collision_mask & 16) != 0, ")")
	print("TITAN block=", block != null, " layer=", block.collision_layer if block else -1,
		" mask=", block.collision_mask if block else -1)
	if block != null:
		var cs := block.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
		var cap: CapsuleShape3D = null
		if cs != null:
			cap = cs.shape as CapsuleShape3D
		print("  capsule radius=", cap.radius if cap else -1, " height=", cap.height if cap else -1,
			" world_radius=", (cap.radius * titan.global_transform.basis.get_scale().x) if cap else -1)

	# Choque: el jugador se lanza contra el torso del titán y debe frenar.
	player.set_physics_process(false)
	var start := titan.global_position + Vector3(0, 2, 20)
	player.global_position = start
	var closest := INF
	for i in 90:
		player.velocity = Vector3(0, 0, -20)
		player.move_and_slide()
		await physics_frame
		closest = minf(closest, player.global_position.distance_to(titan.global_position))
	# La cápsula del titán se ajusta ahora al torso (~2,3 m de radio en el
	# TITAN1), no a la envergadura de brazos (~4,7 m).
	print("COLISION closest=", snappedf(closest, 0.2), " m (esperado >= ~2.7 m: torso + jugador)")

	# Impulso con gancho: espacio acelera y gasta gas.
	player.global_position = Vector3(0, 10, 60)
	player.dead = false
	player.health = player.max_health
	player.set_physics_process(true)
	player.left_hook_active = true
	player.left_hook_position = player.global_position + Vector3(0, 0, -30)
	player.gas = 1000.0
	for i in 3:
		await physics_frame
	var before_speed: float = player.velocity.length()
	var before_gas: float = player.gas
	Input.action_press("jump")
	await process_frame
	print("INPUT jump=", Input.is_action_just_pressed("jump"), " pressed=", Input.is_action_pressed("jump"))
	Input.action_release("jump")
	for i in 8:
		await physics_frame
	# Llamada directa para comprobar la física del impulso aunque el Input
	# headless no propague el evento.
	print("BOOST method=", player.has_method("_start_hook_boost"),
		" duration=", player.get("hook_boost_duration"),
		" enabled=", player.get("hook_boost_enabled"))
	player.call("_start_hook_boost")
	print("BOOST immediato left=", snappedf(player.get("_hook_boost_left"), 0.01),
		" hook=", player.left_hook_active, " dead=", player.dead)
	for i in 8:
		await physics_frame
	print("BOOST speed ", snappedf(before_speed, 1), " -> ", snappedf(player.velocity.length(), 1),
		" gas ", snappedf(before_gas, 1), " -> ", snappedf(player.gas, 1),
		" boost_left=", snappedf(player.get("_hook_boost_left"), 0.01))
	quit()

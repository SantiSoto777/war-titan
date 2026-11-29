extends SceneTree
## Simula el flujo real de input: mantener Q para enganchar y soltar Q para recoger.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await process_frame
	var player: Node3D = world.get_node_or_null("Player")
	var titan: Node3D = world.get_node_or_null("CharacterBody3D2")
	player.global_position = titan.global_position + Vector3(0, 10, -18)
	for i in 5:
		await physics_frame

	Input.action_press("hook_left")
	for i in 12:
		await physics_frame
	print("TRAS PRESIONAR active=", player.get("left_hook_active"),
		" ctrl=", (player.get_node_or_null("LeftHookController") != null),
		" line=", (player.get("_left_hook_line") as Node3D).visible if player.get("_left_hook_line") != null else "null")

	Input.action_release("hook_left")
	for i in 20:
		await physics_frame
	var line := player.get("_left_hook_line") as Node3D
	var ctrl: Node = player.get_node_or_null("LeftHookController")
	print("TRAS SOLTAR active=", player.get("left_hook_active"),
		" ctrl_launched=", (ctrl.get("is_hook_launched") if ctrl != null else "null"),
		" line_visible=", (line.visible if line != null else "null"),
		" retract=", snappedf(float(player.get("_left_hook_retract")), 0.02))
	quit()

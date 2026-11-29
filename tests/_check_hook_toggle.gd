extends SceneTree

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

	Input.action_press("hook_right")
	for i in 10:
		await physics_frame
	print("TOGGLE lanzado=", player.get("right_hook_active"))
	Input.action_release("hook_right")
	for i in 5:
		await physics_frame
	print("TOGGLE tras soltar=", player.get("right_hook_active"))
	Input.action_press("hook_right")
	for i in 15:
		await physics_frame
	var line := player.get("_right_hook_line") as Node3D
	var ctrl: Node = player.get_node_or_null("RightHookController")
	print("TOGGLE recogido active=", player.get("right_hook_active"),
		" ctrl=", (ctrl.get("is_hook_launched") if ctrl != null else "null"),
		" line=", (line.visible if line != null else "null"))
	quit()

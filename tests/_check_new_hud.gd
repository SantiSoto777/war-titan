extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var player: Node3D = world.get_node_or_null("Player")
	var hud: Node = player.get_node_or_null("HUD")
	print("HUD=", hud.get_class() if hud != null else "null")
	if hud != null:
		for n in ["Portrait", "NameLabel", "HealthLabel", "HealthBar", "GasLabel", "GasBar", "DeathLabel"]:
			var node: Node = hud.find_child(n, true, false)
			print("  ", n, "=", node.get_class() if node != null else "FALTA",
				" text=", (node as Label).text if node is Label else "")
		var bar := hud.find_child("HealthBar", true, false) as ProgressBar
		print("  HealthBar value=", bar.value if bar else -1)
	print("FOV boost=", player.get("speed_fov_boost"), " kick=", player.get("boost_fov_kick"),
		" burst_anim=", player.get("burst_animation"))
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	for n in names:
		var t: Node = world.get_node_or_null(n)
		print("ANTES ", n, " dead=", t.get("is_dead"), " hp=", t.get("current_health"))

	var victim: Node = world.get_node_or_null("TITAN1")
	victim.call("receive_zone_hit", 0.0, true)
	print("LLAMADA insta-kill a TITAN1")
	for f in 240:
		await physics_frame
		if f % 60 == 0:
			var line := "FRAME %d: " % f
			for n in names:
				var t: Node = world.get_node_or_null(n)
				line += "%s dead=%s hp=%s | " % [n, t.get("is_dead") if t != null else "freed", t.get("current_health") if t != null else "-"]
			print(line)
	quit()

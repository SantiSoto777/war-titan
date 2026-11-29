extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Esperamos un frame para que los autoloads estén dentro del árbol.
	await process_frame
	var sound := root.get_node_or_null("AotSound")
	if sound == null:
		print("FAIL: no existe el autoload AotSound")
		quit(1)
		return

	var clips: Dictionary = sound.get("CLIPS")
	var total := 0
	var missing: Array[String] = []
	for key in clips.keys():
		for file in clips[key]:
			total += 1
			var stream = sound.call("_get_stream_file", String(file))
			if stream == null:
				missing.append(String(file))
	print("AotSound clips=", total, " missing=", missing.size())
	if not missing.is_empty():
		print("FALTAN: ", ", ".join(missing))

	await process_frame
	var one = sound.call("play", "hookfire")
	var three = sound.call("play_3d", "stomp", Vector3.ZERO)
	var loop = sound.call("start_loop", "test", "gasloop")
	print("players: one=", one != null, " 3d=", three != null, " loop=", loop != null)
	sound.call("stop_loop", "test")
	sound.call("stop_all")

	for path in [
		"res://scripts/jugador/player.gd",
		"res://scripts/titanes/TITANS.gd",
		"res://scripts/sistema/aot_sound.gd",
		"res://scripts/ui/main_menu.gd",
		"res://scripts/ui/pause_menu.gd",
	]:
		var script := load(path) as Script
		print("script ", path, " => ", script != null)

	quit(0 if missing.is_empty() else 1)

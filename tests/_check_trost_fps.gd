extends SceneTree
## FPS jugando en Trost (sin --headless): media de 5 s desde la cámara del jugador.
## Uso: godot --path . --resolution 1280x720 -s res://tests/_check_trost_fps.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	get_root().set_meta("game_mode", "arcade")
	get_root().set_meta("selected_character", "armin")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	for i in 10:
		await process_frame
	var pm := current_scene.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 180:
		await process_frame
	var p := current_scene.get_node("Player") as Node3D
	var samples := []
	Input.action_press("move_forward")
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - t0 < 5000:
		await process_frame
		frames += 1
	Input.action_release("move_forward")
	var fps := frames / 5.0
	var gs := get_root().get_node_or_null("GameSettings")
	print("calidad=", gs.call("get_quality") if gs else "?", "  FPS medio jugando en Trost: ", snappedf(fps, 0.1), "  pos=", p.global_position.snapped(Vector3.ONE))
	quit()

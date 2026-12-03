extends SceneTree
## Niveles gráficos: aplica Baja / Media / Alta / Ultra en Trost y mide FPS
## (4 s cada uno) y lo que activa cada nivel. Con ventana:
##   godot --path . --resolution 1280x720 -s res://tests/_check_quality_presets.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node("GameSettings")
	var saved := int(gs.get("quality_setting"))
	gs.set("resolution_custom", false)
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	for i in 150:
		await process_frame
	var pm := current_scene.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	var fails := 0
	for q in [0, 1, 2, 3]:
		gs.call("set_quality", q)
		for i in 30:
			await process_frame
		var t0 := Time.get_ticks_msec()
		var frames := 0
		while Time.get_ticks_msec() - t0 < 4000:
			await process_frame
			frames += 1
		var env := (current_scene.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
		var vp := root.get_viewport()
		print("calidad %d (%s): FPS=%.1f  msaa=%d  ssao=%s ssr=%s  escala=%.2f" % [q, gs.QUALITY_NAMES[q], frames / 4.0, vp.msaa_3d, env.ssao_enabled, env.ssr_enabled, vp.scaling_3d_scale])
		if q == 3 and not (env.ssao_enabled and env.ssr_enabled and vp.msaa_3d == Viewport.MSAA_2X):
			fails += 1
	gs.call("set_quality", saved)
	print("RESULTADO: ", "OK" if fails == 0 else "Ultra no aplicó sus efectos")
	quit()

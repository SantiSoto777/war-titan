extends SceneTree

var _world: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Sin vsync para medir el coste real y no los saltos de sincronía.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(_world)
	for i in 40:
		await process_frame

	var forest := _world.get_node_or_null("Forest")
	var trees := 0
	var meshes := 0
	var tris := 0
	if forest != null:
		for c in forest.get_children():
			trees += 1
			for g in c.get_children():
				if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
					meshes += 1
					var m := (g as MeshInstance3D).mesh as ArrayMesh
					for s in m.get_surface_count():
						var idx := m.surface_get_array_index_len(s)
						var arr := m.surface_get_array_len(s)
						tris += (idx if idx > 0 else arr) / 3
	print("FOREST trees=", trees, " meshes=", meshes, " tris=", tris)

	# Espera a que se estabilicen las colas de render.
	for i in 60:
		await process_frame

	var t0 := Time.get_ticks_usec()
	var frames := 240
	for i in frames:
		await process_frame
	var dt := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	var draw_calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("PERF avg_frame_ms=%.2f fps=%.1f draw_calls=%d objects=%d primitives=%d" % [
		dt, 1000.0 / dt, draw_calls, objects, prims])

	# Coste marginal del bosque: mismo encuadre sin árboles.
	if forest != null:
		forest.visible = false
		for i in 30:
			await process_frame
		t0 = Time.get_ticks_usec()
		for i in frames:
			await process_frame
		dt = (Time.get_ticks_usec() - t0) / 1000.0 / frames
		print("PERF_SIN_BOSQUE avg_frame_ms=%.2f fps=%.1f" % [dt, 1000.0 / dt])
		forest.visible = true

	# Coste de las sombras del bosque.
	if forest != null:
		for c in forest.get_children():
			for g in c.get_children():
				if g is GeometryInstance3D:
					(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 30:
			await process_frame
		t0 = Time.get_ticks_usec()
		for i in frames:
			await process_frame
		dt = (Time.get_ticks_usec() - t0) / 1000.0 / frames
		print("PERF_SIN_SOMBRAS avg_frame_ms=%.2f fps=%.1f" % [dt, 1000.0 / dt])
	quit()

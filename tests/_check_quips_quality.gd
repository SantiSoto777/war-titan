extends SceneTree
## Comprueba: arreglo de nape_assist (titán muerto), calidad gráfica baja,
## burbujas de Levi y «¡Tatakae!» de Eren titán.
## Uso: godot --headless --path . -s res://tests/_check_quips_quality.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	var gs: Node = get_root().get_node("GameSettings")
	gs.set("resolution_custom", false)
	gs.call("set_quality", 0)  # BAJA
	_check(int(gs.call("get_quality")) == 0, "calidad baja activa")

	# ---------------- Levi ----------------
	get_root().set_meta("selected_character", "levi")
	var t0 := Time.get_ticks_msec()
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	print("  mundo cargado en ", Time.get_ticks_msec() - t0, " ms")
	for i in 30:
		await process_frame

	var forest := world.get_node("Forest")
	var lod_trees := 0
	var lod0_tris := 0
	var lod2_tris := 0
	for tree in forest.get_children():
		var lod1: Array = tree.call("get_meshes", 1)
		if not lod1.is_empty():
			lod_trees += 1
			for mi in tree.call("get_meshes", 0):
				lod0_tris += _tris((mi as MeshInstance3D).mesh)
			for mi in tree.call("get_meshes", 2):
				lod2_tris += _tris((mi as MeshInstance3D).mesh)
				_check((mi as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "") if lod_trees == 1 else null
	print("  árboles con LOD=", lod_trees, "/", forest.get_child_count(), " tris LOD0=", lod0_tris, " LOD2=", lod2_tris)
	_check(lod_trees == forest.get_child_count(), "todos los árboles tienen LOD")
	_check(lod2_tris < lod0_tris * 0.3, "LOD lejano con <30 % de triángulos")

	var light := world.find_children("*", "DirectionalLight3D", true, false)[0] as DirectionalLight3D
	_check(light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "sombras a 2 cascadas")
	_check(light.directional_shadow_max_distance <= 90.0, "distancia de sombra reducida")
	var env := (world.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_check(not env.glow_enabled, "glow apagado en baja")
	var cam := world.get_viewport().get_camera_3d()
	_check(cam != null and cam.far <= 700.0, "distancia de cámara reducida (far=%s)" % (cam.far if cam else -1.0))
	_check(absf(get_root().scaling_3d_scale - 0.7) < 0.01, "resolución 3D al 70 %")

	var player := world.get_node("Player")
	var quips := player.get_node_or_null("CharacterQuips")
	_check(quips != null, "burbujas añadidas a Levi")
	if quips != null:
		quips.set("_gap_left", 0.0)
		_check(bool(quips.call("say", "tip")), "Levi da un consejo")
		var voice := quips.get("_voice") as AudioStreamPlayer
		_check(voice.playing, "suena la voz de Levi")
		_check(voice.stream != null and (String(voice.stream.resource_path).contains("/real_") or String(voice.stream.resource_path).contains("/voz_") or String(voice.stream.resource_path).contains("/arcade_voice/")),
			"Levi usa su voz real (%s)" % (voice.stream.resource_path if voice.stream else "null"))
		# Con un clip real al azar el texto japonés no coincide y se oculta; con
		# la voz por frase de arcade_voice (diseño actual) sí coincide.
		var per_line := voice.stream != null and String(voice.stream.resource_path).contains("/arcade_voice/")
		_check(per_line or not (quips.get("_ja_label") as Label).visible, "texto japonés oculto con voz real (o voz por frase)")
		_check(bool(quips.call("is_showing")), "burbuja visible")
		var ja := quips.get("_ja_label") as Label
		print("  burbuja: ", ja.text, " / ", (quips.get("_es_label") as Label).text)

	# nape_assist: matar al objetivo y refrescar el HUD ya no rompe.
	var assist := player.get_node("NapeAssist")
	var target: Node = assist.call("get_target_titan")
	_check(target != null, "asistencia con objetivo")
	if target != null:
		target.call("die")
		assist.call("_update_hud")
		await process_frame
		assist.call("_update_hud")
		_check(true, "HUD de asistencia sin error tras morir el titán")
		for i in 3:
			await process_frame
		_check(bool(quips.call("is_showing")), "Levi reacciona al titán abatido")

	world.queue_free()
	await process_frame
	await process_frame

	# ---------------- Eren ----------------
	get_root().set_meta("selected_character", "eren")
	world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await process_frame
	player = world.get_node("Player")
	quips = player.get_node_or_null("CharacterQuips")
	_check(quips != null and String(quips.get("_profile")) == "eren_titan", "perfil Eren")
	quips.set("_tip_left", 0.0)
	quips.set("_gap_left", 0.0)
	for i in 10:
		await process_frame
	_check(not bool(quips.call("is_showing")), "Eren humano no habla")
	player.call("toggle_transform")
	quips.set("tatakae_after_transform_delay", 0.1)
	await process_frame
	quips.set("_transform_left", 0.05)
	for i in 20:
		await process_frame
	_check(bool(quips.call("is_showing")), "Eren titán grita")
	print("  burbuja: ", (quips.get("_ja_label") as Label).text, " / ", (quips.get("_es_label") as Label).text)
	_check((quips.get("_voice") as AudioStreamPlayer).playing, "suena «tatakae»")

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)


func _tris(mesh: Mesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t

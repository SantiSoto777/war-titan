extends SceneTree
## Oleadas del arcade, brazos cortados que regeneran y cinemática de nuca.
## Uso (mejor con ventana para las capturas):
##   godot --path . --resolution 1280x720 -s res://tests/_check_waves_killcam.gd

var _fails := 0
var _n := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _shot(tag: String) -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir != "":
		_n += 1
		get_root().get_texture().get_image().save_png(dir + "/wave_%02d_%s.png" % [_n, tag])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _alive_titans() -> Array:
	return get_nodes_in_group("titan").filter(func(t: Node) -> bool: return not bool(t.get("is_dead")))


func _run() -> void:
	get_root().set_meta("game_mode", "arcade")
	get_root().set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/mundo/world.tscn")
	await _frames(10)
	var world := current_scene
	var pm := world.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	var waves := world.get_node_or_null("ArcadeWaves")
	_check(waves != null, "el arcade crea las oleadas")
	var player := world.get_node("Player") as Node3D
	# Espera a la oleada 1.
	var t0 := Time.get_ticks_msec()
	while _alive_titans().is_empty() and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	_check(int(waves.get("wave")) == 1 and _alive_titans().size() == 1, "oleada 1: un titán")

	# --- Brazo cortado ---
	var titan := _alive_titans()[0] as Node3D
	titan.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)
	player.global_position = titan.global_position + titan.global_transform.basis.z.normalized() * 14.0 + Vector3.UP * 6.0
	for i in 2:
		titan.set("last_hit_zone", "ForearmR")
		titan.call("receive_zone_hit", 5.0, false, Vector3.INF, player)
	var severed: Dictionary = titan.get("_severed")
	_check(severed.has("R"), "dos cortes en el antebrazo derecho lo arrancan")
	_check(world.find_child("BrazoCortado", true, false) != null, "el brazo cae al suelo")
	var cam := Camera3D.new()
	world.add_child(cam)
	var fw := titan.global_transform.basis.z.normalized()
	var rt := titan.global_transform.basis.x.normalized()
	cam.global_position = titan.global_position + fw * 13.0 - rt * 9.0 + Vector3.UP * 10.0
	cam.look_at(titan.global_position + Vector3.UP * 9.0, Vector3.UP)
	cam.current = true
	titan.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(40)
	_shot("brazo_cortado")
	# Acelera la regeneración para la prueba.
	(severed["R"] as Dictionary)["wait"] = 0.3
	await _frames(70)
	_shot("brazo_creciendo")
	t0 = Time.get_ticks_msec()
	while (titan.get("_severed") as Dictionary).has("R") and Time.get_ticks_msec() - t0 < 12000:
		await process_frame
	_check(not (titan.get("_severed") as Dictionary).has("R"), "el brazo vuelve a crecer")
	cam.current = false
	(player.get("camera") as Camera3D).current = true

	# --- Cinemática de nuca ---
	var nape := (titan.get("hitboxes") as Node).get_node("Nape") as Node3D
	# Corte con velocidad (en el arcade hace falta para matar de un tajo).
	(player as CharacterBody3D).velocity = Vector3(0, 0, -30)
	titan.call("receive_zone_hit", 0.0, true, nape.global_position, player)
	await _frames(3)
	_check(world.get_node_or_null("KillCam") != null and Engine.time_scale < 0.5, "cortar la nuca lanza la cinemática a cámara lenta")
	await _frames(12)
	_shot("cinematica_nuca")
	t0 = Time.get_ticks_msec()
	while world.get_node_or_null("KillCam") != null and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
	_check(Engine.time_scale > 0.9 and (player.get("camera") as Camera3D).current, "tras la cinemática vuelve la cámara y el tiempo normal")

	# --- Oleadas hasta el jefe ---
	var seen := {}
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 240000:
		await process_frame
		var w := int(waves.get("wave"))
		seen[w] = true
		var state := String(waves.get("_state"))
		if state == "break" or state == "start":
			waves.set("_timer", 0.0)
		if state == "boss":
			break
		for t in _alive_titans():
			t.call("insta_kill")
		var kc := world.get_node_or_null("KillCam")
		if kc:
			kc.call("_finish")
	_check(seen.has(9), "se juegan las oleadas 1 a 9")
	_check(String(waves.get("_state")) == "boss", "la oleada 10 es la del jefe")
	t0 = Time.get_ticks_msec()
	while not bool(waves.get("_boss_spawned")) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
		if world.get_node_or_null("Rayo") != null and not seen.has("rayo"):
			seen["rayo"] = true
			var boss_pos := world.get_node("Rayo") as Node3D
			cam.global_position = player.global_position + Vector3.UP * 25.0
			cam.current = true
	_check(seen.has("rayo"), "cae un rayo antes del jefe")
	var boss := waves.get("_boss") as Node3D
	_check(boss != null and bool(boss.get("is_boss")), "aparece el Titán Bestia")
	if boss != null:
		var bf := boss.global_transform.basis.z.normalized()
		cam.global_position = boss.global_position + bf * 55.0 + Vector3.UP * 22.0
		cam.look_at(boss.global_position + Vector3.UP * 22.0, Vector3.UP)
		cam.current = true
		await _frames(30)
		_shot("titan_bestia")
		boss.call("insta_kill")
	t0 = Time.get_ticks_msec()
	while String(waves.get("_state")) != "done" and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	_check(String(waves.get("_state")) == "done", "al vencer al jefe: victoria")
	await _frames(20)
	_shot("victoria")
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

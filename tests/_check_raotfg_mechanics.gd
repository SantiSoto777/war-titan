extends SceneTree
## Mecánicas al estilo RAoTFG: corte de nuca según velocidad, rodillas,
## agarre con escape por teclas y puntuación con racha.
## Uso: godot --path . --resolution 1280x720 -s res://tests/_check_raotfg_mechanics.gd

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
		get_root().get_texture().get_image().save_png(dir + "/raotfg_%02d_%s.png" % [_n, tag])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _spawn(w: Node, p: Node3D) -> Node3D:
	var t: Node3D = load("res://scenes/titanes/TITAN1.tscn").instantiate()
	t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), p.global_position + Vector3(0, 0, -14))
	w.add_child(t)
	t.set("player", p)
	t.set("nape_min_speed", 12.0)
	return t


func _run() -> void:
	get_root().set_meta("game_mode", "arcade")
	# Mikasa: Levi corta la nuca a cualquier velocidad (regla del juego), así
	# que la comprobación del corte débil necesita a otro personaje.
	get_root().set_meta("selected_character", "mikasa")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(12)
	var w := current_scene
	var pm := w.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	var waves := w.get_node("ArcadeWaves")
	waves.process_mode = Node.PROCESS_MODE_DISABLED  # sin oleadas: titanes de prueba
	var ss := w.find_child("Puntuacion", true, false)
	_check(ss != null, "hay marcador de puntuación")
	await _frames(90)
	var p := w.get_node("Player") as CharacterBody3D
	p.global_position = Vector3(6, 1, -120)
	var t := _spawn(w, p)
	await _frames(20)
	t.process_mode = Node.PROCESS_MODE_DISABLED
	var nape := (t.get("hitboxes") as Node).get_node("Nape") as Node3D

	# --- Nuca: lento = corte débil; rápido = muerte ---
	p.velocity = Vector3.ZERO
	t.call("receive_zone_hit", 0.0, true, nape.global_position, p)
	_check(not bool(t.get("is_dead")), "sin velocidad la nuca no muere (corte débil)")
	await _frames(15)
	_shot("corte_debil")
	p.velocity = Vector3(0, 0, -30)
	t.call("receive_zone_hit", 0.0, true, nape.global_position, p)
	_check(bool(t.get("is_dead")), "a 30 m/s la nuca cae de un tajo")
	_check(int(ss.get("score")) > 1000, "la nuca da más de 1000 puntos (%d)" % int(ss.get("score")))
	var kc := w.get_node_or_null("KillCam")
	if kc:
		kc.call("_finish")
	await _frames(30)

	# --- Rodillas ---
	var t2 := _spawn(w, p)
	await _frames(20)
	for i in 2:
		t2.set("last_hit_zone", "ShinL")
		t2.call("receive_zone_hit", 10.0, false, Vector3.INF, p)
	_check(bool(t2.call("is_crippled")), "dos cortes en la pierna lo tiran de rodillas")
	var cam := Camera3D.new()
	w.add_child(cam)
	var fw := t2.global_transform.basis.z.normalized()
	cam.global_position = t2.global_position + fw * 22.0 + t2.global_transform.basis.x * 10.0 + Vector3.UP * 7.0
	cam.look_at(t2.global_position + Vector3.UP * 5.0, Vector3.UP)
	cam.current = true
	await _frames(40)
	_shot("rodillas")
	cam.current = false
	(p.get("camera") as Camera3D).current = true
	t2.queue_free()
	await _frames(5)

	# --- Agarre: escapar ---
	var t3 := _spawn(w, p)
	await _frames(25)
	t3.call("_start_grab", p)
	await _frames(20)
	var ge := get_first_node_in_group("grab_escape")
	_check(ge != null and p.process_mode == Node.PROCESS_MODE_DISABLED, "el titán agarra al jugador y aparece la secuencia")
	_shot("agarre")
	var before := int(ss.get("score"))
	for k in (ge.get("_seq") as Array):
		ge.call("press", String(k))
	await _frames(10)
	_check(not bool(p.get("dead")) and p.process_mode != Node.PROCESS_MODE_DISABLED, "completar la secuencia: escapa")
	_check(not bool(t3.call("has_arm", "R")) or not bool(t3.call("has_arm", "L")), "al escapar le corta la mano")
	_check(int(ss.get("score")) > before, "escapar da puntos")
	await _frames(150)

	# --- Agarre: devorado ---
	p.set("auto_respawn", true)
	t3.call("_start_grab", p)
	await _frames(5)
	var ge2 := get_first_node_in_group("grab_escape")
	ge2.set("_time", 0.05)
	await _frames(20)
	_check(bool(p.get("dead")), "si se acaba el tiempo, el titán lo devora")
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

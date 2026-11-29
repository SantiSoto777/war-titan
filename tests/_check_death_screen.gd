extends SceneTree
## Pantalla de muerte del arcade: cámara de muerte, botones y sus efectos.
## Uso: godot --path . --resolution 1280x720 -s res://tests/_check_death_screen.gd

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
		get_root().get_texture().get_image().save_png(dir + "/death_%02d_%s.png" % [_n, tag])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _kill(p: Node) -> void:
	p.set("_invulnerability", 0.0)
	p.call("take_damage", 9999.0)


func _run() -> void:
	get_root().set_meta("game_mode", "arcade")
	get_root().set_meta("selected_character", "armin")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(12)
	var pm := current_scene.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(120)
	var p := current_scene.get_node("Player")
	_check(not bool(p.get("auto_respawn")), "en el arcade no reaparece solo")
	_kill(p)
	await _frames(4)
	var ds := get_first_node_in_group("death_screen")
	_check(ds != null and Engine.time_scale < 0.5, "al morir: pantalla de muerte a cámara lenta")
	await _frames(45)
	_shot("camara_muerte")
	var t0 := Time.get_ticks_msec()
	while not paused and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	_check(paused and bool(ds.get("_buttons_shown")), "aparecen los botones y el juego se pausa")
	await _frames(10)
	_shot("botones")
	var buttons := (ds as Node).find_children("*", "Button", true, false)
	_check(buttons.size() == 3, "tres botones: revivir, volver a intentar, menú")
	var death_pos := (p as Node3D).global_position
	(buttons[0] as Button).pressed.emit()
	await _frames(10)
	_check(not paused and not bool(p.get("dead")), "REVIVIR: vuelve a la partida")
	_check(absf(float(p.get("health")) - float(p.get("max_health")) * 0.5) < 1.0, "revive con el 50 % de vida")
	_check((p as Node3D).global_position.distance_to(death_pos) < 3.0, "revive donde cayó")
	_check(Engine.time_scale > 0.9, "el tiempo vuelve a la normalidad")
	# Segunda muerte: revivir ya no está disponible.
	await _frames(200)
	_kill(p)
	t0 = Time.get_ticks_msec()
	while not paused and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	ds = get_first_node_in_group("death_screen")
	var b2 := (ds as Node).find_children("*", "Button", true, false)
	_check((b2[0] as Button).disabled, "la segunda vez revivir está agotado")
	(b2[1] as Button).pressed.emit()
	await _frames(30)
	var waves := current_scene.get_node_or_null("ArcadeWaves")
	_check(waves != null and int(waves.get("wave")) <= 1 and not paused, "VOLVER A INTENTAR reinicia desde cero")
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

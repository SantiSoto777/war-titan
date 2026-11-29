extends SceneTree
## Prueba de humo: cada personaje jugable en el arcade (world.tscn) y en Trost.
## Se mueve, ataca, lanza ganchos, usa la habilidad (G), recibe daño, muere y
## reaparece. Los errores de script salen en stderr; aquí se comprueba que el
## jugador sigue vivo/funcional en cada paso.
## Uso: godot --headless --path . -s res://tests/_check_all_characters.gd

const Roster := preload("res://scripts/personajes/aot_roster.gd")

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		print("  FAIL ", msg)
		_fails += 1


func _press(action: String, frames: int = 2) -> void:
	Input.action_press(action)
	for i in frames:
		await physics_frame
	Input.action_release(action)
	await physics_frame


func _run() -> void:
	var ids: Array = ["levi", "eren"]
	ids.append_array(Roster.ORDER)
	for scene: String in ["res://scenes/mundo/world.tscn", "res://scenes/historia/trost.tscn"]:
		for id: String in ids:
			if scene.contains("trost") and not (id in ["levi", "armin", "eren", "pixis"]):
				continue
			await _play(scene, id)
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)


func _play(scene: String, id: String) -> void:
	printerr("== ", scene.get_file(), " ", id)
	get_root().set_meta("game_mode", "arcade")
	get_root().set_meta("selected_character", id)
	change_scene_to_file(scene)
	for i in 8:
		await process_frame
	var world := current_scene
	var p := world.get_node_or_null("Player") as CharacterBody3D
	_check(p != null, "%s/%s: hay jugador" % [scene.get_file(), id])
	if p == null:
		return
	if "character_id" in p:
		_check(String(p.get("character_id")) == id, "%s: personaje correcto" % id)
	printerr("-- cargado")
	for i in 30:
		await physics_frame
	printerr("-- andar")
	Input.action_press("move_forward")
	for i in 40:
		await physics_frame
	Input.action_release("move_forward")
	printerr("-- atacar")
	await _press("attack")
	for i in 20:
		await physics_frame
	await _press("attack_heavy")
	printerr("-- saltar y ganchos")
	await _press("jump")
	await _press("hook_left", 10)
	await _press("hook_right", 10)
	printerr("-- habilidad")
	await _press("transform")
	for i in 60:
		await physics_frame
	_check(is_instance_valid(p), "%s: el jugador sigue en escena" % id)
	if not is_instance_valid(p):
		return
	printerr("-- daño")
	p.call("take_damage", 20.0)
	_check(float(p.get("health")) < float(p.get("max_health")), "%s: recibe daño" % id)
	# Tras un golpe hay 0,6 s de invulnerabilidad.
	for i in 50:
		await physics_frame
	p.call("take_damage", 9999.0)
	for i in 10:
		await physics_frame
	_check(bool(p.get("dead")) or float(p.get("health")) <= 0.0, "%s: muere" % id)
	printerr("-- muerte y reaparición")
	# Arcade: pantalla de muerte (se pulsa REVIVIR); si no, reaparece solo.
	var t_wait := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_wait < 6000:
		await process_frame
		var ds := get_first_node_in_group("death_screen")
		if ds != null and paused:
			ds.call("_choose", "revive")
			break
		if not bool(p.get("dead")):
			break
	for i in 30:
		await physics_frame
	var p2 := world.get_node_or_null("Player") as CharacterBody3D
	_check(p2 != null and not bool(p2.get("dead")), "%s: reaparece" % id)
	print("  ok ", scene.get_file(), " ", id)

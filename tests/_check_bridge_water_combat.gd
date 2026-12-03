extends SceneTree
## Puente, agua (nado, flotación, vadeo), Titán Bestia (bombardeo y grito),
## combos y ejecución de Levi, y diálogos contra el Bestia.
## Uso: godot --headless --path . -s res://tests/_check_bridge_water_combat.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	get_root().set_meta("selected_character", "levi")
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	await _frames(20)
	# Esta prueba no cubre los agarres (tienen su propia prueba RAoTFG).
	for tt in get_nodes_in_group("titan"):
		tt.set("grab_chance", 0.0)
	var player: CharacterBody3D = world.get_node("Player")
	var river: Node = world.get_node_or_null("RiverPhysics")
	_check(river != null, "física del río creada")

	# ---------------- Puente ----------------
	var bridge := world.get_node_or_null("Town/Puente") as Node3D
	_check(bridge != null, "puente creado")
	var z := float(bridge.get("center_z"))
	var rx := float(bridge.get("river_x"))
	var space := world.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(rx, 30, z), Vector3(rx, -10, z)))
	_check(not hit.is_empty() and hit["collider"] == bridge and float(hit["position"].y) > 1.5,
		"se puede pisar sobre el agua (tablero a %.1f m)" % (hit["position"].y if not hit.is_empty() else -99.0))
	_check(bool(river.call("is_over_water", Vector3(rx, 0, z))), "el puente cruza el río")
	var east := float(bridge.get("east_x"))
	var town: Node = world.get_node("Town")
	var tc: Vector2 = town.get("town_center")
	_check(east >= tc.x - float(town.get("town_radius")) - 2.0, "llega hasta la calle del pueblo")
	# Caminar sobre el puente: el jugador no cae al agua.
	player.global_position = Vector3(rx, float(hit["position"].y) + 1.0, z)
	player.velocity = Vector3.ZERO
	await _frames(40)
	_check(player.global_position.y > 1.0, "Levi se queda de pie sobre el puente (y=%.1f)" % player.global_position.y)

	# ---------------- Nado ----------------
	var swim := player.get_node("SwimController")
	var wz := z + 40.0
	var wx := float(river.call("axis_x", wz))
	player.global_position = Vector3(wx, 4.0, wz)
	player.velocity = Vector3(0, -6, 0)
	await _frames(90)
	_check(bool(swim.get("swimming")), "Levi nada al caer al río")
	var surface := float(river.call("surface_y"))
	var chest := player.global_position.y + float(swim.get("chest_height"))
	_check(absf(chest - surface) < 0.8, "flota con el pecho a ras de agua (%.2f vs %.2f)" % [chest, surface])
	_check(player.get("anim_override") != &"", "animación de nado activa")
	_check(_count(get_root(), "Splash") + _count(get_root(), "Ripple") > 0, "salpicadura/ondas al entrar")
	# Salir: volver a tierra firme.
	player.global_position = Vector3(wx - 40.0, 3.0, wz)
	await _frames(30)
	_check(not bool(swim.get("swimming")) and player.get("anim_override") == &"", "deja de nadar fuera del agua")

	# ---------------- Escombros que flotan ----------------
	var rb := RigidBody3D.new()
	rb.add_to_group("floats")
	rb.mass = 4.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1, 0.5, 1)
	cs.shape = bs
	rb.add_child(cs)
	world.add_child(rb)
	rb.global_position = Vector3(wx, 3.0, wz)
	await _frames(240)
	_check(rb.global_position.y > surface - 1.2, "un escombro flota (y=%.2f)" % rb.global_position.y)
	_check(rb.global_position.z < wz - 0.5, "la corriente lo arrastra río abajo (%.1f m)" % (wz - rb.global_position.z))

	# ---------------- Titán vadeando ----------------
	var t1: Node = world.get_node("TITAN1")
	(t1 as Node3D).global_position = Vector3(wx, -2.5, wz)
	await _frames(3)
	_check(float(t1.call("_water_slowdown")) < 1.0, "el agua frena a los titanes")

	# ---------------- Titán Bestia: bombardeo y grito ----------------
	var boss: Node = world.get_node("TITAN3")
	boss.set("_boss_awake", true)
	player.global_position = (boss as Node3D).global_position + Vector3(0, 1, 60)
	boss.set("player", player)
	boss.call("start_throw")
	_check(String(boss.call("is_doing_special")) == "throw", "el Bestia prepara el lanzamiento")
	var rocks_seen := 0
	for i in 200:
		await physics_frame
		rocks_seen = maxi(rocks_seen, _count(get_root(), "", "beast_rock"))
		if String(boss.call("is_doing_special")) == "" and i > 60:
			break
	_check(rocks_seen >= 3, "lanza una ráfaga de rocas (%d)" % rocks_seen)
	await _frames(150)
	_check(_count(get_root(), "", "beast_rock") == 0, "las rocas impactan y desaparecen")
	var t2: Node = world.get_node("TITAN 2")
	boss.call("start_scream")
	_check(float(t2.get("_enrage_left")) > 0.0 and float(t2.call("_enrage_factor")) > 1.0, "el grito enfurece a los demás titanes")
	await _frames(200)

	# ---------------- Combos de Levi ----------------
	var moves := player.get_node("LeviMoves")
	# Sin agarres (mecánica RAoTFG): aquí solo se prueban los combos.
	for tt in get_nodes_in_group("titan"):
		tt.set("grab_chance", 0.0)
	for ge in get_nodes_in_group("grab_escape"):
		ge.emit_signal("finished", true)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.set_physics_process(true)
	# Combo en un sitio despejado (lejos de cualquier titán vivo).
	var spot := Vector3(0, 2, 40)
	var cands: Array = []
	for gx in range(-120, 121, 40):
		for gz in range(-60, 161, 40):
			cands.append(Vector3(gx, 0, gz))
	for cand: Vector3 in cands:
		var near := false
		for tt in get_nodes_in_group("titan"):
			if not bool(tt.get("is_dead")) and (tt as Node3D).global_position.distance_to(cand) < 35.0:
				near = true
		if not near:
			var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3.UP * 60, cand + Vector3.DOWN * 30))
			if g.is_empty() or float(g["position"].y) > 3.0 or float(g["position"].y) < -0.5:
				continue
			player.global_position = g["position"] + Vector3.UP * 0.05
			player.velocity = Vector3.ZERO
			await _frames(25)
			if player.is_on_floor():
				spot = player.global_position
				break
	player.global_position = spot
	player.velocity = Vector3.ZERO
	await _frames(30)
	print("  combo en ", spot.snapped(Vector3.ONE), " suelo=", player.is_on_floor())
	# Espera a que acabe cualquier cámara lenta (cortes/rocas anteriores).
	for i in 300:
		if Engine.time_scale >= 0.999:
			break
		await physics_frame
	for step in 4:
		# action_press entre fotogramas de física a veces no cuenta como
		# "recién pulsado": se repite hasta que el combo avanza (máx. 3).
		var before := int(moves.get("_combo_step"))
		for attempt in 3:
			Input.action_press("attack")
			await physics_frame
			Input.action_release("attack")
			await physics_frame
			if int(moves.get("_combo_step")) != before:
				break
		await _frames(int(60.0 * 1.8 / 2.4) + 2)
	_check(int(moves.get("_combo_step")) >= 3, "combo encadenado (paso %d)" % int(moves.get("_combo_step")))

	# ---------------- Ejecución de nuca ----------------
	var victim: Node3D = world.get_node("TITAN 2")
	# Las rocas del Bestia pueden haberlo matado: vale cualquier titán vivo.
	if bool(victim.get("is_dead")):
		for tt in get_nodes_in_group("titan"):
			if tt != boss and not bool(tt.get("is_dead")):
				victim = tt
				break
	var nape := victim.get_node("Hitboxes/Nape") as Node3D
	# Quieto mientras se coloca a Levi detrás (el titán ya camina libre: antes
	# se quedaba atascado contra el mapa de alturas y las piezas de las casas).
	victim.set_physics_process(false)
	var back := -victim.global_transform.basis.z
	back.y = 0
	player.global_position = nape.global_position + back.normalized() * 4.0 + Vector3(0, 0.5, 0)
	player.velocity = Vector3.ZERO
	var assist := player.get_node("NapeAssist")
	assist.call("_retarget")
	await physics_frame
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	_check(bool(moves.call("is_executing")), "ejecución de nuca iniciada")
	victim.set_physics_process(true)
	await _frames(70)
	_check(bool(victim.get("is_dead")), "la ejecución mata al titán")
	await create_timer(1.2, true, false, true).timeout
	_check(not bool(moves.call("is_executing")) and player.is_physics_processing(), "Levi recupera el control")

	# ---------------- Diálogos contra el Bestia ----------------
	var quips := player.get_node("CharacterQuips")
	# Estado limpio: como si fuera la primera vez que Levi ve al Bestia.
	quips.call("_hide_bubble")
	quips.set("_gap_left", 0.0)
	quips.set("_boss_seen", false)
	(quips.get("_cooldowns") as Dictionary).clear()
	# Invulnerable: aquí solo se prueba el diálogo (los titanes ya caminan libres
	# y podían alcanzar a Levi antes de que el Bestia contestara).
	player.set("_invulnerability", 30.0)
	player.global_position = (boss as Node3D).global_position + Vector3(0, 2, 40)
	for i in 10:
		await physics_frame
	await create_timer(0.6).timeout
	var es := (quips.get("_es_label") as Label).text
	print("  Levi: ", es)
	_check(es.contains("Erwin") or es.contains("escuadrón"), "Levi le habla al Bestia de Erwin/su escuadrón")
	await create_timer(6.5).timeout
	var name_label := (quips.get("_name_label") as Label).text
	print("  responde: ", name_label, " — ", (quips.get("_es_label") as Label).text)
	_check(name_label.contains("BESTIA"), "el Bestia le responde")

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)


func _count(root: Node, name_prefix: String, script_hint: String = "") -> int:
	var c := 0
	for n in root.find_children("*", "", true, false):
		if script_hint != "":
			var s := n.get_script() as Script
			if s != null and s.resource_path.contains(script_hint) and n.is_inside_tree() and not n.is_queued_for_deletion():
				c += 1
		elif String(n.name).begins_with(name_prefix):
			c += 1
	return c

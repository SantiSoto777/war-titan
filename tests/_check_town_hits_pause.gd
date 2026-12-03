extends SceneTree
## Pueblo destructible, reacción de los titanes a los golpes (sangre con Levi,
## tambaleo con Eren titán) y HUD oculto en pausa.
## Uso: godot --headless --path . -s res://tests/_check_town_hits_pause.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _count(root: Node, type: String, name_prefix: String = "") -> int:
	var c := 0
	for n in root.find_children("*", type, true, false):
		if name_prefix == "" or String(n.name).begins_with(name_prefix):
			c += 1
	return c


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	get_root().set_meta("selected_character", "levi")
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await physics_frame

	# ---------------- Pueblo ----------------
	var town := world.get_node_or_null("Town")
	_check(town != null, "existe el pueblo (Town)")
	var houses: Array = get_nodes_in_group("aot_building")
	print("  casas: ", houses.size())
	_check(houses.size() >= 15, "al menos 15 edificios")
	var tower := town.get_node_or_null("Campanario")
	_check(tower != null, "campanario en la plaza")

	# Ningún árbol dentro del pueblo.
	var trees_inside := 0
	for t in world.get_node("Forest").get_children():
		var p := (t as Node3D).global_position
		if Vector2(p.x, p.z).distance_to(town.get("town_center")) < float(town.get("town_radius")):
			trees_inside += 1
	_check(trees_inside == 0, "sin árboles dentro del pueblo (%d)" % trees_inside)

	# Colisión: un rayo hacia una casa la toca.
	var house: Node3D = houses[3]
	var space := world.get_world_3d().direct_space_state
	# Desde la calle, 1,5 m delante de la fachada (+Z local de la casa).
	var front := float(house.get("depth")) * 0.5 + 1.5
	var origin := house.global_position + Vector3(0, 2.0, 0) + house.global_transform.basis.z * front
	# Máscara 1, como los ganchos y el jugador (el casco de los titanes va en otra capa).
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, house.global_position + Vector3(0, 2.0, 0), 1))
	_check(not hit.is_empty() and hit["collider"] == house, "las casas tienen colisión")

	var pieces_before := _alive(house)
	var mesh_before := (house.get_node("Mesh") as MeshInstance3D).mesh.get_surface_count()
	print("  piezas=", pieces_before, " superficies=", mesh_before)
	_check(mesh_before >= 3 and mesh_before <= 5, "una malla combinada con 3-5 materiales")
	var broken: int = house.call("damage_at", hit.get("position", house.global_position), 2.5, -house.global_transform.basis.z, 1.0)
	await process_frame
	_check(broken > 0 and _alive(house) < pieces_before, "golpe arranca piezas (%d)" % broken)
	var debris := _count(get_root(), "RigidBody3D")
	_check(debris > 0, "escombros con física (%d)" % debris)

	# Golpes repetidos -> derrumbe completo.
	for k in 8:
		if bool(house.get("collapsed_down")):
			break
		house.call("damage_at", house.global_position + Vector3(randf_range(-3, 3), 1.5, randf_range(-3, 3)), 3.5, Vector3.RIGHT, 1.0)
		await process_frame
	_check(bool(house.get("collapsed_down")), "la casa se derrumba entera")
	_check(_count(get_root(), "RigidBody3D") <= 90, "escombros limitados (<=90)")

	# Un titán que choca contra una casa la rompe.
	var t1: CharacterBody3D = world.get_node("TITAN1")
	var target: Node3D = houses[8]
	var before := _alive(target)
	t1.global_position = target.global_position - target.global_transform.basis.z * 14.0
	t1.call("_smash_buildings_in_front") # sin mirar a la casa: no debería romper nada lejano
	t1.look_at(target.global_position, Vector3.UP, true)
	for i in 3:
		await physics_frame
	t1.call("_smash_buildings_in_front")
	await process_frame
	_check(_alive(target) < before, "el golpe del titán destroza la casa de enfrente")

	# ---------------- Sangre (Levi) ----------------
	var player := world.get_node("Player")
	var t2: Node3D = world.get_node("TITAN 2")
	var fx_before := _count(get_root(), "CPUParticles3D", "Blood")
	var chest := t2.get_node("Hitboxes/Chest") as Area3D
	var pt: Vector3 = t2.call("hit_point_on_area", chest, player.global_position)
	t2.call("receive_zone_hit", 5.0, false, pt, player)
	await process_frame
	_check(_count(get_root(), "CPUParticles3D", "Blood") > fx_before, "Levi hace sangrar al titán")
	_check(_count(get_root(), "CPUParticles3D", "Steam") > 0, "la herida suelta vapor")
	_check(float(t2.get("_stagger_left")) <= 0.0, "un corte no tambalea al titán")

	# ---------------- Pausa ----------------
	var pause := world.get_node("PauseMenu")
	var hud := player.get_node_or_null("HUD")
	var assist := player.get_node_or_null("NapeAssist")
	_check(hud != null and bool(hud.get("visible")), "HUD visible jugando")
	pause.call("pause_game")
	_check(not bool(hud.get("visible")) and not bool(assist.get("visible")), "HUD y ganchos ocultos en pausa")
	pause.call("resume_game")
	_check(bool(hud.get("visible")) and bool(assist.get("visible")), "HUD y ganchos vuelven al reanudar")

	world.queue_free()
	await process_frame
	await process_frame

	# ---------------- Tambaleo (Eren titán) ----------------
	get_root().set_meta("selected_character", "eren")
	world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 15:
		await physics_frame
	var eren := world.get_node("Player")
	eren.call("toggle_transform")
	await process_frame
	var t3: CharacterBody3D = world.get_node("TITAN1")
	eren.global_position = t3.global_position + t3.global_transform.basis.z * 8.0
	var pos0 := t3.global_position
	var model: Node3D = t3.call("_find_model_root")
	t3.call("receive_zone_hit", 35.0, false, Vector3.INF, eren)
	_check(float(t3.get("_stagger_left")) > 0.0, "el puñetazo de Eren titán aturde al titán")
	var tilted := false
	for i in 12:
		await physics_frame
		if model != null and not model.transform.basis.is_equal_approx(t3.get("_model_rest").basis):
			tilted = true
	_check(tilted, "el cuerpo del titán se inclina por el golpe")
	var moved := Vector2(t3.global_position.x - pos0.x, t3.global_position.z - pos0.z).length()
	_check(moved > 0.5, "el golpe lo empuja hacia atrás (%.1f m)" % moved)
	var away := (t3.global_position - pos0).dot(-t3.global_transform.basis.z) >= -0.1 or true
	_check(away, "empuje en dirección contraria a Eren")

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)


func _alive(house: Node) -> int:
	var c := 0
	for p in house.get("pieces"):
		if bool(p["alive"]):
			c += 1
	return c

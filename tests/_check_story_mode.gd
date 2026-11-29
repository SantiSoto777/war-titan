extends SceneTree
## Partida automática del modo historia (arco de Trost) de principio a fin:
## salta la narración, cumple cada misión y comprueba que todo avanza.
## Uso: godot --headless --path . -s res://tests/_check_story_mode.gd

var _fails: int = 0
var _seen := {}
var _actors_seen := {}
var _players_seen := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("game_mode", "story")
	get_root().set_meta("selected_character", "eren_jaeger")
	get_root().set_meta("story_start_chapter", 0)
	var world: Node3D = load("res://scenes/historia/trost.tscn").instantiate()
	get_root().add_child(world)
	current_scene = world
	Engine.time_scale = 3.0
	await process_frame
	var director: Node = world.get_node_or_null("StoryDirector")
	_check(director != null, "el modo historia crea el director")
	if director == null:
		quit(1)
		return
	var ui: Node = director.get("ui")
	var t0 := Time.get_ticks_msec()
	var finished := false
	while Time.get_ticks_msec() - t0 < 600000:
		await process_frame
		if not is_instance_valid(director):
			finished = true
			break
		ui.emit_signal("advance_pressed")
		for id in (director.get("_actors") as Dictionary).keys():
			_actors_seen[id] = true
		var pl: Node = world.get_node_or_null("Player")
		if pl != null:
			var kind := String(pl.get("character_id")) if "character_id" in pl else ("eren_" + String(pl.call("get_form")) if pl.has_method("get_form") else "levi")
			if not _players_seen.has(kind):
				_players_seen[kind] = true
				print("  jugador: ", kind, "  (", (Time.get_ticks_msec() - t0) / 1000, " s)")
		var obj_panel: Control = ui.get("_obj_panel")
		var title := String((ui.get("_obj_title") as Label).text) if obj_panel != null and obj_panel.visible else ""
		if title != "" and not _seen.has(title):
			_seen[title] = true
			print("  misión: ", title, "  (", (Time.get_ticks_msec() - t0) / 1000, " s)")
		var player: Node3D = world.get_node_or_null("Player")
		if player == null or title == "":
			continue
		await _solve(title, director, player)
	Engine.time_scale = 1.0
	for m in ["ALCANZA LA NUCA DEL TITÁN COLOSAL", "DETÉN EL AVANCE EN LA VANGUARDIA",
			"LIBERA EL CUARTEL DE SUMINISTROS", "LLEVA LA ROCA HASTA LA BRECHA", "PROTEGE A EREN",
			"RESCATA A CONNIE", "RECUPERA EL GAS", "SALVA A JEAN"]:
		_check(_seen.has(m), "misión: " + m)
	for id in ["eren_jaeger", "armin", "jean", "connie", "sasha", "marco", "reiner", "bertholdt", "annie", "thomas", "pixis", "rico", "ian", "mitabi"]:
		_check(_actors_seen.has(id), "aparece en las cinemáticas: " + id)
	_check(_players_seen.has("eren_jaeger") and _players_seen.has("eren_titan") and _players_seen.has("levi"), "jugadores: Eren cadete, Eren titán y Levi")
	_check(not _players_seen.has("eren_base"), "nunca se juega con el Eren adulto (EREN BASE)")
	_check(finished or current_scene == null or not (current_scene is Node3D), "la historia termina y vuelve al menú")
	var total: Dictionary = director.get("_total") if is_instance_valid(director) else {}
	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)


## Cumple la misión activa "a lo bruto" (como un jugador perfecto).
func _solve(title: String, director: Node, player: Node3D) -> void:
	var titans: Array = director.get("_mission_titans")
	if title.contains("COLOSAL"):
		var colossal: Node3D = director.get("_colossal")
		if colossal != null:
			player.global_position = colossal.call("nape_point") + Vector3(0, 2, -6)
			(player as CharacterBody3D).velocity = Vector3.ZERO
	elif title.contains("GAS"):
		var tanks := current_scene.find_children("BombonaGas_*", "Node3D", true, false)
		var tank: Node3D = tanks[0] if not tanks.is_empty() else null
		if tank != null:
			player.global_position = tank.global_position + Vector3.UP
	elif title.contains("ROCA"):
		var boulder: Node3D = director.get("_boulder")
		if boulder.get("carrier") == null:
			player.global_position = boulder.global_position + Vector3(4, -3, 4)
		else:
			player.global_position = director.GATE + Vector3(0, 1, 10)
	else:
		for t in titans:
			if is_instance_valid(t) and not bool(t.get("is_dead")):
				var nape := t.get_node_or_null("Hitboxes/Nape") as Node3D
				t.call("receive_zone_hit", 0.0, true, nape.global_position if nape else Vector3.INF, player)
				break

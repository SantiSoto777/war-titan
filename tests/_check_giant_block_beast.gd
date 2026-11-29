extends SceneTree
## Árboles gigantes, pueblo grande/alto, guardia de Eren titán (F) y diálogos
## del Titán Bestia.
## Uso: godot --headless --path . -s res://tests/_check_giant_block_beast.gd

var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	print(("  OK   " if cond else "  FAIL ") + msg)
	if not cond:
		_fails += 1


func _run() -> void:
	get_root().set_meta("arcade_waves_off", true)
	get_root().set_meta("selected_character", "eren")
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 20:
		await physics_frame

	# ---------------- Árboles gigantes ----------------
	var forest := world.get_node("Forest")
	var giants := 0
	var min_h := INF
	var min_r := INF
	for t in forest.get_children():
		if not String(t.name).begins_with("Giant_"):
			continue
		giants += 1
		var s := (t as Node3D).transform.basis.get_scale().y
		var trunk = t.get("trunk_params")
		min_h = minf(min_h, float(trunk.height) * s)
		min_r = minf(min_r, float(trunk.radius_bottom) * s)
	print("  gigantes=", giants, " altura_min=%.0f m radio_tronco_min=%.1f m" % [min_h, min_r])
	_check(giants >= 40, "bosque de árboles gigantes (%d)" % giants)
	_check(min_h >= 70.0, "más altos que la muralla (>=70 m)")
	_check(min_r >= 3.0, "troncos de más de 6 m de diámetro")
	var first: Node = forest.get_child(0)
	var lvl0 = (first.get("branch_levels") as Array)[0]
	_check(float(lvl0.start) >= 0.5, "sin ramas en la mitad baja del tronco")

	# ---------------- Pueblo ----------------
	var houses: Array = get_nodes_in_group("aot_building")
	var max_floors := 0
	for h in houses:
		if not bool(h.get("is_tower")):
			max_floors = maxi(max_floors, int(h.get("floors")))
	var tower := world.get_node("Town/Campanario")
	print("  casas=", houses.size(), " plantas_max=", max_floors, " campanario=", tower.get("floors"))
	_check(houses.size() >= 45, "pueblo más grande (>=45 edificios)")
	_check(max_floors >= 5, "edificios más altos (5-6 plantas)")
	_check(int(tower.get("floors")) >= 8, "campanario de 8 plantas")
	var trees_in_town := 0
	var town := world.get_node("Town")
	for t in forest.get_children():
		var p := (t as Node3D).global_position
		if Vector2(p.x, p.z).distance_to(town.get("town_center")) < float(town.get("town_radius")) + 4.0:
			trees_in_town += 1
	_check(trees_in_town == 0, "ningún árbol dentro del pueblo")

	# ---------------- Guardia de Eren titán ----------------
	var eren := world.get_node("Player")
	var assist := eren.get_node("NapeAssist")
	eren.call("toggle_transform")
	for i in 5:
		await physics_frame
	var assist_before := bool(assist.get("enabled"))
	Input.action_press("assist")
	for i in 6:
		await physics_frame
	_check(bool(eren.call("is_blocking")), "F pone la guardia en forma titán")
	var ap: AnimationPlayer = eren.get("animation_player")
	_check(ap != null and ap.current_animation == &"Eren_Block", "animación de guardia (%s)" % (ap.current_animation if ap else "-"))
	_check(bool(assist.get("enabled")) == assist_before, "F no cambia la asistencia de nuca en titán")
	var hp := float(eren.get("health"))
	eren.set("_invulnerability", 0.0)
	eren.call("take_damage", 30.0, true)
	var lost := hp - float(eren.get("health"))
	_check(lost > 0.0 and lost < 6.0, "la guardia bloquea el 85 %% (pierde %.1f de 30)" % lost)
	_check(not bool(eren.get("dead")), "sin agarre/mordisco al bloquear")
	eren.call("attack")
	_check(float(eren.get("attack_timer")) <= 0.0, "no ataca con la guardia puesta")
	Input.action_release("assist")
	for i in 4:
		await physics_frame
	_check(not bool(eren.call("is_blocking")), "al soltar F baja la guardia")

	# ---------------- Titán Bestia ----------------
	var boss: Node = world.get_node("TITAN3")
	var quips := eren.get_node("CharacterQuips")
	quips.set("_gap_left", 0.0)
	boss.set("beast_dialogue_chance", 1.0)
	boss.set("_boss_awake", true)
	boss.call("_start_attack")
	await process_frame
	var name_label := quips.get("_name_label") as Label
	_check(bool(quips.call("is_showing")) and name_label.text.contains("BESTIA"), "el Titán Bestia habla al atacar (%s)" % name_label.text)
	var voice := quips.get("_voice") as AudioStreamPlayer
	_check(voice.playing and String(voice.stream.resource_path).contains("beast_titan/beast_"), "suena su voz real")
	var portrait := quips.get("_portrait") as TextureRect
	# Con la foto (assets/ui/retratos/TITAN BOSS DIALOGUES.jpg) se usa la
	# imagen recortada; sin ella, la cámara en directo.
	var has_photo := FileAccess.file_exists("res://assets/ui/retratos/TITAN BOSS DIALOGUES.jpg")
	if has_photo:
		_check(portrait.texture is AtlasTexture, "retrato del Titán Bestia (foto)")
	else:
		_check(portrait.texture is ViewportTexture, "retrato en directo de su cara")
	print("  frase: ", (quips.get("_es_label") as Label).text)
	# Pausa propia: no repite enseguida.
	quips.call("_hide_bubble")
	boss.call("_beast_say", "attack", 18.0)
	quips.call("_hide_bubble")
	boss.call("_beast_say", "attack", 18.0)
	_check(not bool(quips.call("is_showing")), "respeta la pausa entre frases")

	print("RESULTADO: ", "OK" if _fails == 0 else "%d fallos" % _fails)
	quit(1 if _fails > 0 else 0)

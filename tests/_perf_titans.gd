extends SceneTree
## Rendimiento con muchos titanes: N titanes (TITAN_COUNT, 12 por defecto)
## repartidos de 30 a 260 m del jugador en Trost; FPS medio durante 6 s y
## tiempo medio de física por frame. Ejecutar con ventana:
##   godot --path . --resolution 1280x720 -s res://tests/_perf_titans.gd

const SCENES := [
	"res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/TITAN2.tscn",
	"res://scenes/titanes/nuevos/TITAN_3.tscn", "res://scenes/titanes/nuevos/TITAN_4.tscn",
	"res://scenes/titanes/nuevos/TITAN_5.tscn", "res://scenes/titanes/nuevos/TITAN_6.tscn",
	"res://scenes/titanes/nuevos/TITAN_7.tscn", "res://scenes/titanes/nuevos/TITAN_8.tscn",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var n := int(OS.get_environment("TITAN_COUNT")) if OS.get_environment("TITAN_COUNT") != "" else 12
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	for i in 160:
		await process_frame
	var world := current_scene as Node3D
	var pm := world.get_node_or_null("PauseMenu")
	if pm:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	var p := world.get_node("Player") as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		var ts := Time.get_ticks_usec()
		var t := (load(SCENES[i % SCENES.size()]) as PackedScene).instantiate() as Node3D
		var a := rng.randf() * TAU
		var d := lerpf(30.0, 260.0, float(i) / maxf(n - 1, 1))
		var pos := p.global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), pos)
		world.add_child(t)
		t.set("player", p)
		if OS.get_environment("NO_SMASH") == "1":
			t.set("building_smash_radius", 0.0)
			t.set("_smash_cooldown_left", 99999.0)
		print("  titan ", i, " ", SCENES[i % SCENES.size()].get_file(), " creado en ", (Time.get_ticks_usec() - ts) / 1000, " ms")
	match OS.get_environment("EXP_MODE"):
		"sin_jugador":
			p.set_physics_process(false)
			p.set_process(false)
			for c in p.get_children():
				c.set_physics_process(false)
				c.set_process(false)
		"sin_brazos":
			for tt in get_nodes_in_group("titan"):
				for cs in (tt as Node).get_children():
					if cs is CollisionShape3D and cs != tt.get("body_collider"):
						(cs as CollisionShape3D).disabled = true
		"pocos_slides":
			for tt in get_nodes_in_group("titan"):
				(tt as CharacterBody3D).max_slides = 2
		"sin_colision":
			for tt in get_nodes_in_group("titan"):
				(tt as CharacterBody3D).collision_mask = 0
		"solo_mundo":
			for tt in get_nodes_in_group("titan"):
				(tt as CharacterBody3D).collision_mask = 1
		"solo_titanes":
			for tt in get_nodes_in_group("titan"):
				(tt as CharacterBody3D).collision_mask = 8
		"sin_muralla":
			for cs in root.find_children("*", "CollisionShape3D", true, false):
				if (cs as CollisionShape3D).shape is ConcavePolygonShape3D:
					(cs as CollisionShape3D).disabled = true
		"sin_terreno":
			for terr in root.find_children("*", "", true, false):
				if terr.get_script() != null and String(terr.get_script().resource_path).contains("world_terrain"):
					terr.set("collision_enabled", false)
					print("colision del terreno desactivada: ", terr.name)
			var floor_body := StaticBody3D.new()
			var fcs := CollisionShape3D.new()
			var fb := BoxShape3D.new()
			fb.size = Vector3(1000, 2, 1000)
			fcs.shape = fb
			floor_body.add_child(fcs)
			world.add_child(floor_body)
			floor_body.global_position = Vector3(p.global_position.x, p.global_position.y - 1.05, p.global_position.z)
		"sin_titanes":
			for tt in get_nodes_in_group("titan"):
				tt.set_physics_process(false)
	var tt0 := get_nodes_in_group("titan")
	if not tt0.is_empty():
		var shapes := 0
		for cs in (tt0[0] as Node).get_children():
			if cs is CollisionShape3D:
				shapes += 1
		print("nodos por titan: ", (tt0[0] as Node).find_children("*", "", true, false).size(), "  areas=", (tt0[0] as Node).find_children("*", "Area3D", true, false).size())
		print("formas por titan: ", shapes, "  max_slides=", (tt0[0] as CharacterBody3D).max_slides)
	print("titanes creados: ", n)
	for i in 120:
		var tf := Time.get_ticks_usec()
		await process_frame
		if i % 20 == 0:
			var rb := root.find_children("*", "RigidBody3D", true, false)
			var groups := {}
			for b in rb:
				var key := String(b.name).rstrip("0123456789@")
				groups[key] = int(groups.get(key, 0)) + 1
			print("  frame ", i, " ", (Time.get_ticks_usec() - tf) / 1000, " ms  fisica=", snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1), " ms  rigidos=", rb.size(), " ", groups, "  objetos_fisicos=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " pares=", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	print("empieza la medida")
	var t0 := Time.get_ticks_msec()
	var frames := 0
	var phys_sum := 0.0
	var beat := 0
	while Time.get_ticks_msec() - t0 < 6000:
		await process_frame
		frames += 1
		if (Time.get_ticks_msec() - t0) / 1000 > beat:
			beat += 1
			print("latido ", beat, " frames=", frames)
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("titanes=", n, "  FPS medio=", snappedf(frames / 6.0, 0.1), "  fisica/frame ms=", snappedf(phys_sum / frames * 1000.0, 0.01),
		"  draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()

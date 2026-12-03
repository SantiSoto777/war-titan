extends SceneTree
## Auditoría de colisiones de un mapa: formas cóncavas (trimesh) y su número
## de triángulos, por nodo y capa. Mapa: AUDIT_SCENE (Trost por defecto).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := OS.get_environment("AUDIT_SCENE") if OS.get_environment("AUDIT_SCENE") != "" else "res://scenes/historia/trost.tscn"
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file(path)
	for i in 120:
		await process_frame
	var rows := []
	var total := 0
	var counts := {}
	for cs in root.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape
		var kind := shape.get_class() if shape != null else "null"
		counts[kind] = int(counts.get(kind, 0)) + 1
		if shape is ConcavePolygonShape3D:
			var faces := (shape as ConcavePolygonShape3D).get_faces().size() / 3
			var body := cs.get_parent() as CollisionObject3D
			total += faces
			rows.append([faces, String(cs.get_path()).substr(0, 110), body.collision_layer if body else -1])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("formas por tipo: ", counts)
	print("triangulos de colision concava: ", total, "  en ", rows.size(), " formas")
	for r in rows.slice(0, 15):
		print("  ", r[0], " tri  capa=", r[2], "  ", r[1])
	quit()

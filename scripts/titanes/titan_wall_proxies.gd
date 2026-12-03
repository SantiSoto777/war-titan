extends RefCounted
## Colisión simplificada de las murallas para los titanes (rendimiento).
##
## Las murallas son mallas de colisión cóncavas enormes (hasta 41.000
## triángulos). La cápsula de un titán (~16 m) contra ellas costaba ~1,5 ms por
## move_and_slide y con 12 titanes cerca de la muralla el juego se colgaba
## (WAR_TITAN_AUDIT.md). Aquí cada malla grande se convierte UNA vez por mapa en
## cajas por columnas de una rejilla de CELL m (capa PROXY_LAYER, solo para
## titanes). Los titanes ignoran la malla original; el jugador la sigue usando.

const PROXY_LAYER := 4096
## Lado de la celda de la rejilla (m).
const CELL := 6.0
## Solo se simplifican las mallas con más triángulos que esto.
const MIN_FACES := 5000
const META := "titan_wall_proxies"


## Construye (si hace falta) las cajas del mapa actual y devuelve los cuerpos
## originales que los titanes deben ignorar.
static func ensure(tree: SceneTree) -> Array:
	var scene := tree.current_scene
	if scene == null:
		return []
	if scene.has_meta(META):
		return scene.get_meta(META)
	var originals: Array = []
	var columns := {}
	for cs in scene.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape as ConcavePolygonShape3D
		if shape == null or (cs as CollisionShape3D).disabled:
			continue
		var faces := shape.get_faces()
		if faces.size() / 3 < MIN_FACES:
			continue
		var body := cs.get_parent() as CollisionObject3D
		if body == null or (body.collision_layer & 1) == 0:
			continue
		var xf := (cs as Node3D).global_transform
		# Vóxeles de CELL m que tocan los triángulos.
		for i in range(0, faces.size(), 3):
			var a: Vector3 = xf * faces[i]
			var b: Vector3 = xf * faces[i + 1]
			var c3: Vector3 = xf * faces[i + 2]
			# Triángulos grandes: se muestrea su interior cada media celda.
			var edge := maxf(a.distance_to(b), maxf(b.distance_to(c3), c3.distance_to(a)))
			var n := clampi(ceili(edge / (CELL * 0.5)), 1, 40)
			for u in n + 1:
				for w in n + 1 - u:
					var fu := float(u) / n
					var fw := float(w) / n
					var p: Vector3 = a + (b - a) * fu + (c3 - a) * fw
					var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
					if not columns.has(key):
						columns[key] = {}
					(columns[key] as Dictionary)[floori(p.y / CELL)] = true
		if not originals.has(body):
			originals.append(body)
	if not columns.is_empty():
		var proxy := StaticBody3D.new()
		proxy.name = "MurallasParaTitanes"
		proxy.collision_layer = PROXY_LAYER
		proxy.collision_mask = 0
		var boxes := 0
		for key: Vector2i in columns:
			# Tramos verticales contiguos: los huecos (puertas, arcos) quedan libres.
			var levels: Array = (columns[key] as Dictionary).keys()
			levels.sort()
			var start: int = levels[0]
			var prev: int = levels[0]
			for li in range(1, levels.size() + 1):
				var cur: int = levels[li] if li < levels.size() else prev + 99
				if cur == prev + 1:
					prev = cur
					continue
				var h := (prev - start + 1) * CELL
				var box := BoxShape3D.new()
				box.size = Vector3(CELL, h, CELL)
				var c := CollisionShape3D.new()
				c.shape = box
				c.position = Vector3((key.x + 0.5) * CELL, start * CELL + h * 0.5, (key.y + 0.5) * CELL)
				proxy.add_child(c)
				boxes += 1
				start = cur
				prev = cur
		print("[TitanWallProxies] ", originals.size(), " murallas -> ", boxes, " cajas para titanes")
		scene.add_child(proxy)
	scene.set_meta(META, originals)
	return originals

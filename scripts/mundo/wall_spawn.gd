extends RefCounted
## Cálculo puro de spawns del modo arcade.
## Lo usa arcade_waves.gd; también se puede llamar desde pruebas sin instanciar
## ese nodo (evita el bloqueo de Object.call en headless).
##
## La zona segura es la intersección de:
##   · el arco norte de la muralla (centro 0,-312 / radio 478);
##   · un rectángulo dentro de la muralla sur y de la zona plana del terreno;
##   · suelo real a ras de tierra (ni tejados, ni cauce, ni colinas).
## Así ningún titán aparece fuera del mapa jugable ni se queda inalcanzable.

const WALL_CENTER := Vector2(0.0, -312.0)
const WALL_RADIUS := 478.0
const WALL_SPAWN_MARGIN := 32.0

## Dentro de ambos muros y de la zona plana. El margen norte lo impone
## `inside_walls`; este rectángulo cubre el resto (muro sur, rivera y colinas).
const SAFE_AREA := Rect2(-195.0, -230.0, 390.0, 365.0)

const MIN_GROUND_Y := -0.6
const MAX_GROUND_Y := 2.0


static func inside_walls(p: Vector2) -> bool:
	return p.distance_to(WALL_CENTER) <= WALL_RADIUS - WALL_SPAWN_MARGIN


static func inside_playable(p: Vector2) -> bool:
	return SAFE_AREA.has_point(p) and inside_walls(p)


static func ground_position(world: Node3D, x: float, z: float, origin: Vector3, min_d: float) -> Variant:
	if not inside_playable(Vector2(x, z)):
		return null
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300, z), Vector3(x, -50, z))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return null
	var y := float(hit["position"].y)
	# A ras de suelo: descarta tejados, colinas y el fondo del río/canal.
	if y < MIN_GROUND_Y or y > MAX_GROUND_Y:
		return null
	var pos := Vector3(x, y, z)
	if pos.distance_to(origin) < min_d:
		return null
	return pos


static func _safe_bounds(bounds: Rect2) -> Rect2:
	var min_x := maxf(bounds.position.x, SAFE_AREA.position.x)
	var min_z := maxf(bounds.position.y, SAFE_AREA.position.y)
	var max_x := minf(bounds.end.x, SAFE_AREA.end.x)
	var max_z := minf(bounds.end.y, SAFE_AREA.end.y)
	if max_x - min_x <= 0.0 or max_z - min_z <= 0.0:
		return SAFE_AREA
	return Rect2(min_x, min_z, max_x - min_x, max_z - min_z)


static func spawn_point(world: Node3D, player: Node3D, bounds: Rect2, min_d: float, max_d: float) -> Vector3:
	var origin := player.global_position if player != null else Vector3.ZERO
	var area := _safe_bounds(bounds)
	var best := Vector3(area.get_center().x, 0.0, area.get_center().y)
	var best_d := -1.0

	for i in 64:
		var a := randf() * TAU
		var d := randf_range(min_d, max_d)
		var x := clampf(origin.x + cos(a) * d, area.position.x, area.end.x)
		var z := clampf(origin.z + sin(a) * d, area.position.y, area.end.y)
		var pos: Variant = ground_position(world, x, z, origin, min_d)
		if pos == null:
			continue
		return pos

	# Respaldo: si el jugador está pegado a un muro, buscar hacia el centro de
	# la zona jugable (no hacia el centro del arco, que queda tras la muralla sur).
	var inward := area.get_center() - Vector2(origin.x, origin.z)
	if inward.length_squared() < 0.01:
		inward = Vector2.LEFT
	inward = inward.normalized()
	for i in 24:
		var d := min_d + float(i) * 6.0
		var x := clampf(origin.x + inward.x * d, area.position.x, area.end.x)
		var z := clampf(origin.z + inward.y * d, area.position.y, area.end.y)
		var pos: Variant = ground_position(world, x, z, origin, min_d)
		if pos == null:
			continue
		return pos

	# Rejilla de respaldo: se queda el punto válido más alejado del jugador.
	# Nunca se devuelve un punto sin suelo validado.
	const STEPS := 14
	for ix in range(STEPS + 1):
		for iz in range(STEPS + 1):
			var x := lerpf(area.position.x, area.end.x, float(ix) / float(STEPS))
			var z := lerpf(area.position.y, area.end.y, float(iz) / float(STEPS))
			var pos: Variant = ground_position(world, x, z, origin, 0.0)
			if pos == null:
				continue
			var d := (pos as Vector3).distance_to(origin)
			if d > best_d:
				best_d = d
				best = pos
	if best_d >= 0.0:
		return best

	# Último recurso: centro del área, con altura del suelo si es válida.
	var center := area.get_center()
	var last: Variant = ground_position(world, center.x, center.y, origin, 0.0)
	return last if last != null else Vector3(center.x, 0.0, center.y)

class_name SwordHitbox
extends Area3D
## Hitbox de ataque de una espada.
##
## El daño se aplica directamente desde esta Area3D: mientras dura el
## ataque se consultan las hitboxes de los titanes (capa `attack_mask`)
## y se llama a `receive_zone_hit(damage, is_nape)` en el titán.

@export var damage: float = 10.0
## Si el jugador define `attack_damage_override` (Eren, 35), manda sobre el
## daño por zona de la hitbox. Levi lo deja en 0 y conserva su daño por zonas.
@export var damage_override: float = 0.0
@export var attack_mask: int = 4
@export var attack_duration: float = 0.35

var _attacking: bool = false
var _time_left: float = 0.0
## Titanes ya golpeados en este ataque (un golpe por titán y por swing).
## Puede ser un diccionario compartido entre las dos espadas.
var _hit_titans: Dictionary = {}
## Una sola query por hitbox: antes se creaba un PhysicsShapeQueryParameters3D
## en cada tick del swing.
var _shape_query: PhysicsShapeQueryParameters3D = null
var _exclude: Array = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = attack_mask
	monitoring = false
	monitorable = false
	_shape_query = PhysicsShapeQueryParameters3D.new()
	_exclude = [get_rid()]
	_shape_query.exclude = _exclude
	add_to_group("sword_hitbox")


func start_attack(shared_hits: Dictionary = {}) -> void:
	_attacking = true
	_time_left = maxf(attack_duration, 0.05)
	if shared_hits.is_empty():
		_hit_titans = {}
	else:
		_hit_titans = shared_hits
	monitoring = true
	_hit_now()


func stop_attack() -> void:
	_attacking = false
	_time_left = 0.0
	monitoring = false


func _physics_process(delta: float) -> void:
	if not _attacking:
		return

	_time_left -= delta
	_hit_now()

	if _time_left <= 0.0:
		stop_attack()


func _hit_now() -> void:
	var areas: Array[Area3D] = []

	for area in get_overlapping_areas():
		if area is Area3D and not areas.has(area):
			areas.append(area)

	# Consulta inmediata: no espera al siguiente frame de física.
	var shape_node := _first_shape()
	var world := get_world_3d()
	if shape_node != null and shape_node.shape != null and world != null and _shape_query != null:
		_shape_query.shape = shape_node.shape
		_shape_query.transform = shape_node.global_transform
		_shape_query.collision_mask = attack_mask
		_shape_query.collide_with_areas = true
		_shape_query.collide_with_bodies = false

		for hit in world.direct_space_state.intersect_shape(_shape_query, 32):
			var area := hit.get("collider") as Area3D
			if area != null and not areas.has(area):
				areas.append(area)

	# Un swing = un solo titán. Antes se aplicaba el daño a TODOS los titanes
	# que tocaba la espada: con dos titanes juntos, cortar la nuca de uno
	# mataba también al otro. El objetivo queda fijado en el diccionario
	# compartido por las dos espadas para que la segunda no cambie de objetivo.
	var locked: Node = _hit_titans.get("target") as Node
	if locked != null and not is_instance_valid(locked):
		locked = null

	var best: Dictionary = {}
	var player := _find_player()

	for area in areas:
		var titan := _find_titan(area)
		if titan == null:
			continue
		if locked != null and titan != locked:
			continue

		# "nape" = ya se cobró el insta-kill en este swing; "body" = golpe
		# normal ya aplicado, pero aún se puede mejorar a nuca si la espada
		# llega a ella más adelante dentro del mismo swing.
		if String(_hit_titans.get(titan, "")) == "nape":
			continue

		var is_nape := bool(area.get_meta("is_nape", false))

		# La nuca solo cuenta si el jugador está detrás de ella. Se mide desde
		# la propia nuca (no desde el origen del titán): en titanes con la
		# cabeza adelantada, estar pegado a la nuca por detrás quedaba "delante"
		# del origen y el insta-kill nunca se activaba.
		if is_nape and titan is Node3D:
			if player is Node3D:
				var to_player: Vector3 = (player as Node3D).global_position - area.global_position
				to_player.y = 0.0
				var titan_forward: Vector3 = (titan as Node3D).global_transform.basis.z
				titan_forward.y = 0.0

				if to_player.length_squared() > 0.0001 and titan_forward.length_squared() > 0.0001:
					if to_player.normalized().dot(titan_forward.normalized()) > -0.1:
						is_nape = false

		var zone_damage := float(area.get_meta("zone_damage", damage))
		if damage_override > 0.0:
			zone_damage = damage_override
		elif zone_damage <= 0.0:
			zone_damage = damage
		# Habilidades de los cadetes (Furia de Eren, Sasha...) multiplican el daño.
		if player != null and "damage_multiplier" in player:
			zone_damage *= float(player.get("damage_multiplier"))

		var current: Dictionary = best.get(titan, {"damage": -1.0, "nape": false})

		if is_nape:
			current = {"damage": 0.0, "nape": true, "area": area}
		elif not bool(current["nape"]) and zone_damage > float(current["damage"]):
			current = {"damage": zone_damage, "nape": false, "area": area}

		best[titan] = current

	if best.is_empty():
		return

	# Prioridad: nuca > zona con más daño > titán más cercano al jugador.
	var chosen: Node = null
	var chosen_score := -INF
	var chosen_distance := INF
	for titan in best:
		var info: Dictionary = best[titan]
		var score := 10000.0 if bool(info["nape"]) else float(info["damage"])
		var distance := INF
		if player is Node3D and titan is Node3D:
			distance = (player as Node3D).global_position.distance_to((titan as Node3D).global_position)
		if chosen == null or score > chosen_score or (is_equal_approx(score, chosen_score) and distance < chosen_distance):
			chosen = titan
			chosen_score = score
			chosen_distance = distance

	if locked == null:
		_hit_titans["target"] = chosen

	var hit_info: Dictionary = best[chosen]
	var already := String(_hit_titans.get(chosen, ""))
	# Punto del corte: la superficie de la hitbox más cercana a la hoja (ahí
	# sale el chorro de sangre).
	var point := Vector3.INF
	var blade := _first_shape()
	if chosen.has_method("hit_point_on_area") and blade != null:
		point = chosen.call("hit_point_on_area", hit_info.get("area"), blade.global_position)
	# Zona cortada (brazo, antebrazo...): el titán puede perder ese brazo.
	if "last_hit_zone" in chosen and hit_info.get("area") is Node:
		chosen.set("last_hit_zone", String((hit_info["area"] as Node).name))
	if bool(hit_info["nape"]):
		# La nuca siempre gana: si el primer frame del swing rozó el pecho,
		# este frame que sí toca la nuca sigue contando como insta-kill.
		_hit_titans[chosen] = "nape"
		chosen.receive_zone_hit(0.0, true, point, player)
	elif already == "":
		_hit_titans[chosen] = "body"
		chosen.receive_zone_hit(float(hit_info["damage"]), false, point, player)


func _first_shape() -> CollisionShape3D:
	for child in get_children():
		if child is CollisionShape3D:
			return child
	return null


func _find_titan(area: Area3D) -> Node:
	var node: Node = area.get_parent()
	while node != null and not node.has_method("receive_zone_hit"):
		node = node.get_parent()
	return node


func _find_player() -> Node:
	var node: Node = get_parent()
	while node != null:
		if node.is_in_group("Player"):
			return node
		node = node.get_parent()
	return null

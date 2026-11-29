extends Node3D
## Roca lanzada por el Titán Bestia (su "bombardeo" del anime).
##
## Vuela en parábola hacia donde estará el jugador. Al chocar con el suelo,
## el agua, una casa o el jugador: daño en área, rompe casas, polvo/agua.

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")
const GRAVITY := Vector3(0.0, -25.0, 0.0)

var velocity: Vector3 = Vector3.ZERO
var damage: float = 18.0
var radius: float = 4.0
var thrower: CollisionObject3D = null
var _life: float = 7.0
var _spin: Vector3 = Vector3.ZERO
var _mesh: MeshInstance3D = null

static var _material: StandardMaterial3D = null


## Velocidad inicial para llegar a `target` en `flight_time` segundos.
static func launch_velocity(from: Vector3, target: Vector3, flight_time: float) -> Vector3:
	return (target - from) / flight_time - 0.5 * GRAVITY * flight_time


func setup(size: float) -> void:
	_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radial_segments = 7
	sphere.rings = 4
	sphere.radius = size * 0.5
	sphere.height = size
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.42, 0.39, 0.35)
		_material.roughness = 1.0
	sphere.material = _material
	_mesh.mesh = sphere
	_mesh.scale = Vector3(randf_range(0.8, 1.3), randf_range(0.6, 1.0), randf_range(0.8, 1.2))
	add_child(_mesh)
	radius = maxf(size * 2.2, 3.0)
	_spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var from := global_position
	velocity += GRAVITY * delta
	var to := from + velocity * delta
	if _mesh != null:
		_mesh.rotation += _spin * delta

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1 | 2 | 16
	if thrower != null and is_instance_valid(thrower):
		q.exclude = [thrower.get_rid()]
	var hit := space.intersect_ray(q)

	# El agua del río también lo frena (salpicadura).
	var river := get_tree().get_first_node_in_group("river_physics")
	if hit.is_empty() and river != null and bool(river.call("is_over_water", to)):
		var surface: float = river.call("surface_y")
		if from.y > surface and to.y <= surface:
			_impact(Vector3(to.x, surface, to.z), null, true)
			return

	if hit.is_empty():
		global_position = to
		return
	_impact(hit["position"], hit.get("collider") as Node, false)


func _impact(point: Vector3, collider: Node, water: bool) -> void:
	var tree := get_tree()
	if water:
		TitanFX.splash(tree, point, radius * 0.6)
	else:
		TitanFX.dust(tree, point, radius * 0.7, 16)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "impact_concrete", point, 4.0, 0.7, 0.1, 140.0)

	# Daño al jugador (golpe directo o dentro del área).
	for p in tree.get_nodes_in_group("Player"):
		var player := p as Node3D
		if player == null or not player.has_method("take_damage"):
			continue
		var d := (player.global_position + Vector3.UP).distance_to(point)
		if collider == player or d <= radius:
			var falloff := 1.0 if collider == player else clampf(1.0 - d / radius, 0.35, 1.0)
			player.call("take_damage", damage * falloff, false)

	# Las casas del pueblo se rompen donde cae.
	if collider != null and collider.is_in_group("aot_building"):
		collider.call("damage_at", point, radius * 0.6, velocity.normalized(), 1.0)
	queue_free()

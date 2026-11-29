extends Node
## Física del agua del río.
##
## - Consultas para otros scripts (nado, titanes, escombros):
##     river.surface_y()            -> altura de la lámina de agua
##     river.is_over_water(pos)     -> true si la posición está sobre el cauce
##     river.depth_at(pos)          -> metros de agua por encima de `pos` (0 fuera)
##     river.flow_at(pos)           -> corriente (m/s) en ese punto
## - Flotación: los RigidBody3D del grupo "floats" (escombros de las casas,
##   rocas pequeñas...) flotan, frenan y la corriente los arrastra río abajo.
##
## world_character_selector.gd lo crea; se encuentra con el grupo
## "river_physics" (get_tree().get_first_node_in_group("river_physics")).

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

@export var terrain_path: NodePath = ^"../Terrain"
@export var river_path: NodePath = ^"../River"
## Velocidad de la corriente en el centro del cauce (m/s, hacia el sur).
@export var flow_speed: float = 2.2
## Densidad relativa de los escombros: <1 flota.
@export var debris_density: float = 0.6
@export var water_drag: float = 1.8

var _terrain: Node = null
var _surface: float = -0.3
var _half_width: float = 13.0
var _splashed: Dictionary = {}


func _ready() -> void:
	add_to_group("river_physics")
	_terrain = get_node_or_null(terrain_path)
	var river := get_node_or_null(river_path)
	if river != null:
		var y = river.get("surface_y")
		if y is float:
			_surface = y
	if _terrain != null:
		var w = _terrain.get("river_width")
		if w is float:
			_half_width = w * 0.5


func surface_y() -> float:
	return _surface


func axis_x(z: float) -> float:
	if _terrain != null and _terrain.has_method("river_axis_x"):
		return float(_terrain.call("river_axis_x", z))
	return 0.0


func is_over_water(pos: Vector3) -> bool:
	return absf(pos.x - axis_x(pos.z)) < _half_width


func depth_at(pos: Vector3) -> float:
	if not is_over_water(pos):
		return 0.0
	return maxf(_surface - pos.y, 0.0)


## La corriente baja de norte a sur siguiendo el cauce; más lenta en la orilla.
func flow_at(pos: Vector3) -> Vector3:
	if not is_over_water(pos):
		return Vector3.ZERO
	var ahead := axis_x(pos.z - 2.0) - axis_x(pos.z + 2.0)
	var dir := Vector3(ahead, 0.0, -4.0).normalized()
	var edge := 1.0 - pow(absf(pos.x - axis_x(pos.z)) / _half_width, 2.0)
	return dir * flow_speed * clampf(edge, 0.15, 1.0)


func _physics_process(_delta: float) -> void:
	for body in get_tree().get_nodes_in_group("floats"):
		var rb := body as RigidBody3D
		if rb == null or not is_instance_valid(rb) or not rb.is_inside_tree():
			continue
		var pos := rb.global_position
		if not is_over_water(pos):
			continue
		var depth := _surface - pos.y
		if depth <= -0.5:
			continue
		var id := rb.get_instance_id()
		if not _splashed.has(id) and rb.linear_velocity.y < -3.0:
			_splashed[id] = true
			TitanFX.splash(get_tree(), Vector3(pos.x, _surface, pos.z), clampf(rb.mass * 0.15, 0.6, 3.0))
		# Flotación proporcional a lo sumergido (hasta 1 m).
		var submerged := clampf((depth + 0.5) / 1.0, 0.0, 1.0)
		var gravity := 9.8 * rb.gravity_scale
		rb.apply_central_force(Vector3.UP * rb.mass * gravity * submerged / debris_density)
		# Arrastre del agua y corriente.
		var rel := rb.linear_velocity - flow_at(pos)
		rb.apply_central_force(-rel * rb.mass * water_drag * submerged)
		rb.angular_velocity *= 1.0 - 0.04 * submerged

extends "res://scripts/mundo/river_physics.gd"
## Agua del canal de Trost (este-oeste). Misma interfaz que river_physics.gd,
## así el nado, los escombros que flotan y los titanes que vadean funcionan igual.

@export var canal_z: float = -200.0
@export var half_width: float = 8.0
@export var x_min: float = -205.0
@export var x_max: float = 205.0
@export var water_y: float = -0.9


func _ready() -> void:
	add_to_group("river_physics")
	_surface = water_y
	_half_width = half_width
	flow_speed = 0.8


func axis_x(_z: float) -> float:
	return 0.0


func is_over_water(pos: Vector3) -> bool:
	return pos.x > x_min and pos.x < x_max and absf(pos.z - canal_z) < half_width


func flow_at(pos: Vector3) -> Vector3:
	if not is_over_water(pos):
		return Vector3.ZERO
	var edge := 1.0 - pow(absf(pos.z - canal_z) / half_width, 2.0)
	return Vector3(flow_speed * clampf(edge, 0.15, 1.0), 0.0, 0.0)

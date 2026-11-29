extends "res://scripts/titanes/TITANS.gd"
## TITAN 2 — «El flanqueador».
## Más rápido y ágil que el TITAN 1. No carga de frente: rodea al jugador con
## un desplazamiento lateral alterno y ataca en cuanto tiene ángulo limpio.

const BASE_RUN_SPEED: float = 8.0
const BASE_ATTACK_COOLDOWN: float = 1.2

var _flank_sign: float = 1.0
var _flank_time: float = 0.0
var _flank_timer: float = 0.0


func _ready() -> void:
	walk_speed = 3.2
	run_speed = BASE_RUN_SPEED
	run_distance = 14.0
	turn_speed = 7.0
	attack_range = 3.6
	attack_cooldown = BASE_ATTACK_COOLDOWN
	attack_damage = 25.0
	obstacle_look_ahead = 20.0
	unstick_time = 0.35
	add_to_group("titan_flanqueador")
	super._ready()


func _physics_process(delta: float) -> void:
	_flank_time += delta
	_flank_timer -= delta
	if _flank_timer <= 0.0:
		_flank_timer = 1.4 + fmod(_flank_time, 1.1)
		_flank_sign = -_flank_sign
	super._physics_process(delta)


func _chase(to_player: Vector3, distance: float, delta: float) -> void:
	super._chase(to_player, distance, delta)
	if to_player.length_squared() <= 0.0001:
		return
	var side := Vector3(-to_player.z, 0.0, to_player.x).normalized()
	# Cuanto más lejos está, más se abre para rodear; al llegar se cierra.
	var openness := clampf((distance - attack_range) / 18.0, 0.0, 1.0)
	velocity += side * _flank_sign * 2.6 * openness

extends "res://scripts/titanes/TITANS.gd"
## TITAN 1 — «El emboscador».
## Comparte toda la base (animaciones, hitboxes,colisiones, nuca, muerte) pero
## caza en zig-zag y entra en rabia al perder vida: más velocidad y menos
## tiempo entre mordiscos que el resto.

const BASE_RUN_SPEED: float = 4.8
const BASE_ATTACK_COOLDOWN: float = 1.8

var _enraged: bool = false
var _weave_time: float = 0.0


func _ready() -> void:
	# El modelo es el más lento de los tres, pero el que mejor esquiva.
	walk_speed = 2.1
	run_speed = BASE_RUN_SPEED
	run_distance = 7.0
	turn_speed = 4.2
	attack_range = 4.5
	attack_cooldown = BASE_ATTACK_COOLDOWN
	# La escena traía 40. Se fija aquí también para que el daño base sea 30
	# aunque se reguarde el .tscn con el valor antiguo.
	attack_damage = 30.0
	obstacle_look_ahead = 26.0
	unstick_time = 0.4
	add_to_group("titan_emboscador")
	super._ready()


func _physics_process(delta: float) -> void:
	if not _enraged and not is_dead and current_health <= max_health * 0.45:
		_enraged = true
		run_speed = BASE_RUN_SPEED * 1.32
		attack_cooldown = BASE_ATTACK_COOLDOWN * 0.65
		_play_titan_sound("roar")
	_weave_time += delta
	super._physics_process(delta)


func _chase(to_player: Vector3, distance: float, delta: float) -> void:
	super._chase(to_player, distance, delta)
	# Zig-zag suave: intenta cortar el paso al jugador en vez de ir en línea
	# recta. Se limita a la componente horizontal para no alterar la gravedad.
	if to_player.length_squared() <= 0.0001:
		return
	var side := Vector3(-to_player.z, 0.0, to_player.x).normalized()
	var amplitude := 1.4 if _enraged else 0.9
	velocity += side * sin(_weave_time * 2.3) * amplitude

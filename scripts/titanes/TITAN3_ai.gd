extends "res://scripts/titanes/TITANS.gd"
## TITAN 3 — «El Titán Bestia / boss».
## Sigue quieto mirando al jugador hasta que muere o desaparece uno de los
## otros dos titanes (lo decide la base con is_boss). Después avanza despacio,
## gira con pesadez y pega muy fuerte.
##
## Acciones del anime cuando no está atacando:
## - BOMBARDEO: tritura una roca y la lanza como un pitcher, en abanico, hacia
##   donde va a estar el jugador (scripts/titanes/beast_rock.gd).
## - GRITO: echa la cabeza atrás y ruge; los demás titanes se enfurecen y
##   corren más durante un rato (como cuando ordena a los titanes puros).

const BASE_RUN_SPEED: float = 6.8
const BASE_ATTACK_COOLDOWN: float = 1.6
const ROCK_SCRIPT := preload("res://scripts/titanes/beast_rock.gd")

@export_group("Acciones del Titán Bestia")
## Segundos entre acciones especiales (mínimo/máximo).
@export var special_interval_min: float = 9.0
@export var special_interval_max: float = 15.0
## Distancia al jugador para el bombardeo.
@export var throw_min_distance: float = 30.0
@export var throw_max_distance: float = 170.0
@export var rocks_per_throw: int = 6
@export var rock_damage: float = 18.0
## Duración del enfurecimiento de los demás titanes tras el grito.
@export var scream_enrage_time: float = 10.0

var _special: String = ""
var _special_t: float = 0.0
var _special_len: float = 0.0
var _special_cd: float = 8.0
var _rocks_thrown: bool = false
var _scream_tween: Tween = null


func _ready() -> void:
	is_boss = true
	walk_speed = 2.6
	run_speed = BASE_RUN_SPEED
	run_distance = 11.0
	turn_speed = 3.4
	attack_range = 5.0
	attack_cooldown = BASE_ATTACK_COOLDOWN
	attack_damage = 30.0
	attack_animation_speed = 1.7
	attack_hit_moment = 0.42
	obstacle_look_ahead = 18.0
	add_to_group("titan_boss")
	super._ready()
	_special_cd = randf_range(special_interval_min, special_interval_max)


## El base ya comprueba la muerte de los otros titanes y ya ruge al despertar.
## El boss también despierta al ver a Eren Titan; no se repite el rugido.
func _wake_boss() -> void:
	super._wake_boss()


func _chase(to_player: Vector3, distance: float, delta: float) -> void:
	super._chase(to_player, distance, delta)
	# Inercia de masa: el boss no hace correcciones bruscas de rumbo.
	# Solo se suaviza el plano horizontal: antes se interpolaba el vector entero
	# hacia un rumbo con y=0 y se comía un 35 % de la gravedad cada frame (el
	# boss "flotaba" al bajar pendientes o caer de un desnivel).
	if _steer_dir.length_squared() > 0.0001:
		var flat := Vector3(velocity.x, 0.0, velocity.z)
		flat = flat.lerp(_steer_dir * flat.length(), 0.35)
		velocity.x = flat.x
		velocity.z = flat.z


func _physics_process(delta: float) -> void:
	if is_dead:
		_special = ""
		super._physics_process(delta)
		return
	if _special != "":
		# Un puñetazo de Eren Titan interrumpe la acción.
		if _stagger_left > 0.0:
			_end_special()
		else:
			_tick_special(delta)
			return
	super._physics_process(delta)
	_try_start_special(delta)


func _try_start_special(delta: float) -> void:
	if not _boss_awake or _attack_time_left > 0.0 or _stagger_left > 0.0:
		return
	if player == null or not is_instance_valid(player):
		return
	_special_cd -= delta
	if _special_cd > 0.0:
		return
	_special_cd = randf_range(special_interval_min, special_interval_max)
	var d := global_position.distance_to(player.global_position)
	var others_alive := false
	for t in _titan_cache:
		if t != self and is_instance_valid(t) and not bool(t.get("is_dead")):
			others_alive = true
	if d >= throw_min_distance and d <= throw_max_distance and (randf() < 0.65 or not others_alive):
		start_throw()
	elif others_alive and d <= 140.0:
		start_scream()


# ==========================================
# BOMBARDEO DE ROCAS
# ==========================================

func start_throw() -> void:
	if is_dead or _special != "":
		return
	_special = "throw"
	_special_t = 0.0
	_rocks_thrown = false
	var speed := 0.8
	var clip_len := 2.4
	if animation_player != null and attack_animation != &"" and animation_player.has_animation(attack_animation):
		clip_len = animation_player.get_animation(attack_animation).length
		animation_player.play(attack_animation)
		animation_player.speed_scale = speed
	_special_len = clip_len / speed + 0.3
	_beast_say("throw", 12.0)
	_play_voice("breath", 0.0)


func _throw_rocks() -> void:
	_rocks_thrown = true
	if player == null or not is_instance_valid(player):
		return
	var hand := _resolve_hitbox_bone("RightHand")
	var start := global_position + Vector3.UP * _model_aabb().end.y * _health_world_scale() * 0.8
	if hand >= 0:
		start = global_transform * _titan_bone_in_root(hand, false).origin
	var dist := start.distance_to(player.global_position)
	var flight := clampf(dist / 40.0, 1.0, 2.6)
	# Apunta a donde estará el jugador (adelanta su movimiento).
	var lead: Vector3 = player.global_position
	if player is CharacterBody3D:
		lead += (player as CharacterBody3D).velocity * flight * 0.6
	var root: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for i in rocks_per_throw:
		var spread := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * randf_range(0.0, 9.0)
		var rock := Node3D.new()
		rock.set_script(ROCK_SCRIPT)
		root.add_child(rock)
		rock.global_position = start + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
		rock.call("setup", randf_range(1.2, 2.6))
		rock.set("damage", rock_damage)
		rock.set("thrower", self)
		var t := flight * randf_range(0.9, 1.1)
		rock.set("velocity", ROCK_SCRIPT.launch_velocity(rock.global_position, lead + spread, t))
	TitanFX.dust(get_tree(), start, 3.0, 12)
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("play_3d", "sword_swing", start, 6.0, 0.35, 0.05, 160.0)
		_aot_sound().call("play_3d", "impact_concrete", start, 2.0, 0.6, 0.05, 160.0)


# ==========================================
# GRITO
# ==========================================

func start_scream() -> void:
	if is_dead or _special != "":
		return
	_special = "scream"
	_special_t = 0.0
	_special_len = 2.6
	if animation_player != null:
		_play_idle()
		animation_player.speed_scale = 0.3
	_scream_pose()
	_play_voice("roar", 4.0)
	# Ondas de polvo a sus pies.
	var s := _health_world_scale()
	TitanFX.dust(get_tree(), global_position + Vector3.UP * 1.0, s * 0.6, 28)
	for t in get_tree().get_nodes_in_group("titan"):
		if t != self and is_instance_valid(t) and t.has_method("enrage"):
			t.call("enrage", scream_enrage_time)


## Echa la cabeza y el torso hacia atrás mientras ruge y vuelve despacio.
func _scream_pose() -> void:
	var model := _find_model_root()
	if model == null:
		return
	# El modelo mira a +Z: girar sobre -X lleva la cabeza hacia atrás (-Z).
	var axis := Vector3.UP.cross(Vector3(0, 0, -1)).normalized()
	if _scream_tween != null and _scream_tween.is_valid():
		_scream_tween.kill()
	_scream_tween = create_tween()
	var apply := func(a: float) -> void:
		if is_instance_valid(model):
			model.transform = Transform3D(Basis(axis, a), Vector3.ZERO) * _model_rest
	var angle := deg_to_rad(14.0)
	_scream_tween.tween_method(apply, 0.0, angle, 0.35).set_ease(Tween.EASE_OUT)
	_scream_tween.tween_interval(1.5)
	_scream_tween.tween_method(apply, angle, 0.0, 0.6).set_ease(Tween.EASE_IN_OUT)


# ==========================================
# BUCLE DE LA ACCIÓN ESPECIAL
# ==========================================

func _tick_special(delta: float) -> void:
	_special_t += delta
	_sync_player_block()
	if not is_on_floor():
		velocity.y -= gravity * delta
	_slow_down(delta)
	if player != null and is_instance_valid(player):
		_face_direction(player.global_position - global_position, delta)
	if _special == "throw" and not _rocks_thrown and _special_t >= _special_len * 0.55:
		_throw_rocks()
	move_and_slide()
	# El titán ignora el mapa de alturas (rendimiento): se apoya en él aquí.
	_stand_on_terrain()
	if _special_t >= _special_len:
		_end_special()


func _end_special() -> void:
	_special = ""
	if animation_player != null:
		animation_player.speed_scale = 1.0
	_play_idle()


func is_doing_special() -> String:
	return _special

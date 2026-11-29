extends Node
## Nado en el río para Levi y Eren (forma humana).
##
## Se ejecuta ANTES de player.gd en cada frame de física y fija la velocidad
## que usará su move_and_slide: flotación con el pecho a ras de agua,
## velocidad de nado, arrastre y corriente. Mientras nada:
## - el cuerpo se tumba (crol) y los brazos usan el clip de correr despacio;
## - quieto, se mantiene vertical "pataleando" con un ligero balanceo;
## - salpicaduras al entrar, ondas y sonido de brazadas.
## Con los ganchos del ODM puestos no nada: el equipo lo saca del agua.
##
## Eren transformado mide 15 m: el río solo le llega a las rodillas (vadea).

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")
const STROKES := ["res://assets/audio/water/swim_stroke_1.wav", "res://assets/audio/water/swim_stroke_2.wav"]
const SPLASH_SMALL := "res://assets/audio/water/splash_small.wav"

@export var swim_speed: float = 4.5
@export var swim_sprint_speed: float = 7.0
## Altura del pecho sobre los pies (en forma humana).
@export var chest_height: float = 1.25
@export var buoyancy_strength: float = 5.0
@export var body_pitch_degrees: float = 72.0

var _player: CharacterBody3D = null
var _river: Node = null
var swimming: bool = false
var _enter_cooldown: float = 0.0
var _stroke_left: float = 0.0
var _ripple_left: float = 0.0
var _visual: Node3D = null
var _clean: Transform3D = Transform3D.IDENTITY
var _applied: bool = false
var _pose_k: float = 0.0
var _audio: AudioStreamPlayer3D = null
var _streams: Array = []
var _splash_stream: AudioStream = null
var _time: float = 0.0


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	# Física ANTES de player.gd (deshace la pose y fija la velocidad de nado
	# antes de su move_and_slide). LeviMoves (-100) deshace primero su giro,
	# que se aplica encima de esta pose (process 100 > 90).
	if "process_physics_priority" in self:
		set("process_physics_priority", -90)
	process_priority = 90
	_audio = AudioStreamPlayer3D.new()
	_audio.unit_size = 6.0
	_audio.max_distance = 60.0
	add_child(_audio)
	for p in STROKES:
		if ResourceLoader.exists(p):
			_streams.append(load(p))
	if ResourceLoader.exists(SPLASH_SMALL):
		_splash_stream = load(SPLASH_SMALL)


func _river_node() -> Node:
	if _river == null or not is_instance_valid(_river):
		_river = get_tree().get_first_node_in_group("river_physics")
	return _river


func _human_form() -> bool:
	return not (_player.has_method("get_form") and String(_player.call("get_form")) == "titan")


func _hooked() -> bool:
	return bool(_player.get("left_hook_active")) or bool(_player.get("right_hook_active"))


func _physics_process(delta: float) -> void:
	_restore()
	_time += delta
	_enter_cooldown = maxf(_enter_cooldown - delta, 0.0)
	var river := _river_node()
	if river == null or _player == null or bool(_player.get("dead")) or not _human_form():
		_set_swimming(false)
		return

	var chest := _player.global_position + Vector3.UP * chest_height
	var depth: float = river.call("depth_at", chest)
	var want := depth > 0.0 and not _hooked()
	if swimming and depth <= 0.0 and float(river.call("depth_at", chest + Vector3.DOWN * 0.4)) <= 0.0:
		want = false
	_set_swimming(want)
	if not swimming:
		return

	var surface: float = river.call("surface_y")
	# Flotación: el pecho busca la superficie (con un pequeño vaivén).
	# +0,35: player.gd suma gravedad después de esta corrección y el cuerpo
	# se quedaba medio metro por debajo de la superficie.
	var target_y := surface - chest_height + 0.35 + sin(_time * 2.2) * 0.06
	var dy := target_y - _player.global_position.y
	_player.velocity.y = lerpf(_player.velocity.y, clampf(dy * buoyancy_strength, -4.0, 4.0), clampf(delta * 8.0, 0.0, 1.0))

	# Nado: velocidad máxima, arrastre y corriente.
	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var max_speed := swim_sprint_speed if Input.is_action_pressed("sprint") else swim_speed
	if flat.length() > max_speed:
		flat = flat.normalized() * max_speed
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input.length_squared() < 0.01:
		flat = flat.move_toward(Vector3.ZERO, 6.0 * delta)
	flat += river.call("flow_at", _player.global_position) * delta * 1.5
	_player.velocity.x = flat.x
	_player.velocity.z = flat.z

	# Saltar desde el agua: impulso para salir a la orilla.
	if Input.is_action_just_pressed("jump") and dy > -0.5:
		_player.velocity.y = 6.5

	var moving := flat.length() > 1.0
	_stroke_left -= delta
	if moving and _stroke_left <= 0.0:
		_stroke_left = 0.7 if not Input.is_action_pressed("sprint") else 0.5
		if not _streams.is_empty():
			_audio.stream = _streams[randi() % _streams.size()]
			_audio.pitch_scale = randf_range(0.92, 1.08)
			_audio.play()
	_ripple_left -= delta
	if _ripple_left <= 0.0:
		_ripple_left = 0.45 if moving else 1.1
		TitanFX.ripple(get_tree(), Vector3(_player.global_position.x, surface, _player.global_position.z), 0.6)


func _set_swimming(value: bool) -> void:
	if value == swimming:
		return
	swimming = value
	if swimming and _enter_cooldown <= 0.0:
		_enter_cooldown = 1.0
		var river := _river_node()
		var y: float = river.call("surface_y") if river != null else _player.global_position.y
		TitanFX.splash(get_tree(), Vector3(_player.global_position.x, y, _player.global_position.z),
			clampf(absf(_player.velocity.y) * 0.12, 0.7, 2.0))
		if _splash_stream != null:
			_audio.stream = _splash_stream
			_audio.play()
	# Animación: player.gd respeta anim_override mientras no esté vacío.
	if "anim_override" in _player:
		_player.set("anim_override", &"" if not swimming else _player.get("run_animation"))


# ==========================================
# POSE DE NADO
# ==========================================

func _process(delta: float) -> void:
	_restore()
	if _player == null:
		return
	_visual = _player.get("visual") as Node3D
	if _visual == null:
		return
	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var moving := swimming and flat.length() > 1.0
	# Tumbado al nadar; vertical (pataleo) si está quieto.
	_pose_k = move_toward(_pose_k, 1.0 if moving else 0.0, delta * 3.0)
	if not swimming and _pose_k <= 0.0:
		return
	if "anim_override_speed" in _player:
		_player.set("anim_override_speed", 0.55 if moving else 0.3)

	_clean = _visual.transform
	var fwd_world := flat.normalized() if flat.length_squared() > 0.01 else -_player.global_transform.basis.z
	var fwd := (_player.global_transform.basis.inverse() * fwd_world)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var axis := Vector3.UP.cross(fwd).normalized()
	var angle := deg_to_rad(body_pitch_degrees) * _pose_k
	# Balanceo lateral de las brazadas.
	var roll := sin(_time * 5.0) * deg_to_rad(10.0) * _pose_k
	var r := Basis(fwd, roll) * Basis(axis, angle)
	var pivot := Vector3(0.0, chest_height, 0.0)
	_visual.transform = Transform3D(r, pivot - r * pivot) * _clean
	_applied = true


func _restore() -> void:
	if _applied and _visual != null and is_instance_valid(_visual):
		_visual.transform = _clean
	_applied = false

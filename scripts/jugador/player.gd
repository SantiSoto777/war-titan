extends CharacterBody3D
## =============================================================================
## JUGADOR — PORT COMPLETO DEL SISTEMA `Player` DE RAoTFG v0.2.0
## =============================================================================
## Este script sustituye íntegramente al jugador anterior. Ya no es una suma de
## parches: reproduce, en GDScript, los trece subsistemas que el juego original
## tenía en Assembly-CSharp.dll (Player, PlayerMovement, PlayerBursts,
## PlayerGasManagement, PlayerRotations, PlayerActions, PlayerAnimationController,
## PlayerAcceleration, PlayerAnimation, WallContactInteractions, LauncherControl,
## DrawHookCable y PlayerSoundController).
##
## Los valores y las fórmulas salen de `player_params.txt` (UTF-16) y del IL.
## La capa de escena (cámara, ganchos del addon, espadas, HUD y nuca) se conserva
## para no romper `world.tscn`, pero TODA la decisión de movimiento, gas, burst,
## selección de objetivo, paredes y estado del animator pasa por los subsistemas
## de abajo.
##
## Nota de conversión: `ForceMode=5` del original no existe en UnityEngine; se
## trata como aceleración continua y en Godot se integra como `velocity += F*dt`.
## `ForceMode=2` es Impulse y se aplica directamente a `velocity`.
## =============================================================================

## Parámetros literales del juego original. Se mantienen como constantes para
## que el port sea auditable contra el IL y no dependa de valores de escena.
class AotParams:
	# speed
	const RUN: float = 10.0
	const IDLE_JUMP: float = 35.0
	const RUN_JUMP: float = 40.0
	const WALL_SIDE_JUMP: float = 50.0
	const WALL_UP_JUMP: float = 25.0
	const TURN: float = 8.0
	const LOOK: float = 20.0
	const GAS_FREE: float = 40.0
	const REEL_DOUBLE: float = 3.1500000953674316
	const REEL_SINGLE: float = 2.700000047683716
	const REEL_GRAV_DOUBLE: float = 4.0
	const REEL_GRAV_SINGLE: float = 6.0
	const REEL_GRAV_BRAKE: float = 15.0
	const HORZ_BURST: float = 35.0

	# limit
	const MAX_HORIZONTAL: float = 60.0
	const MAX_VERTICAL: float = 50.0
	const MAX_FREE_GAS: float = 25.0
	const MIN_WALL_HORIZONTAL: float = 20.0
	const MIN_WALL_VERTICAL: float = 15.0
	const TAKE_OFF_HEIGHT: float = 1.0
	const ORIGINAL_HOOK_RANGE: float = 70.0
	const MAX_HOOK_DISTANCE: float = 140.0   # originalHookRange * 2
	const BURST_RATE_SECONDS: float = 0.75

	# gas
	const MAX_GAS: float = 1000.0
	const COST_AIR_MOVE: float = 2.0
	const COST_SINGLE_HOOK: float = 3.0
	const COST_DOUBLE_HOOK: float = 6.0
	const COST_HORZ_BURST: float = 10.0
	const COST_HOOK_FIRE: float = 1.0
	const COST_VERT_BURST: float = 20.0

	# CheckIfGrounded / Jump / stationary
	const GROUND_OFFSET: float = 0.25
	const GROUND_HEIGHT_CENTER: float = 1.1
	const GROUND_HEIGHT_SIDE: float = 1.5
	const GROUND_RAY_LONG: float = 500.0
	const GROUND_RAY_SHORT: float = 1.2
	const HEIGHT_CORRECTION: float = -0.025
	const STATIONARY_LIMIT: int = 10
	const STATIONARY_SPEED: float = 3.0
	const JUMP_FORCE_SCALE: float = 10.0

	# SpeedLerp / slide
	const RATE_DEFAULT: float = 0.01
	const RATE_WALK: float = 0.2
	const RATE_RUN: float = 0.1
	const RATE_SLOW: float = 0.04
	const RATE_START_DIVISOR: float = 4.0
	const SNAP_THRESHOLD: float = 1.0
	const MIN_RUN_SPEED: float = 10.0
	const MIN_SLIDE: Array[float] = [45.0, 37.5, 30.0]
	const EXIT_SLIDE: Array[float] = [25.0, 22.5, 20.0]
	const RATE_SLIDE: Array[float] = [0.0275, 0.0375, 0.06]
	const SNAP_ANGLE: float = 120.0
	const SCALE_VELOCITY: float = 0.99

	# PlayerAcceleration (curva continua deducida del IL)
	const ACCEL_INTERCEPT: float = 18.09640073710303
	const ACCEL_Q: float = 0.1125
	const ACCEL_A: float = -0.17083333333333334
	const ACCEL_B: float = -33.75

	static func get_acceleration(speed: float) -> float:
		var v: float = absf(speed)
		if v <= ACCEL_INTERCEPT:
			return 45.0 - ACCEL_Q * v * v
		return 11.25 + ACCEL_A * v


## PlayerAnimationController: espejo de los parámetros del Animator de Unity.
## Godot no tiene Animator Controller, así que el estado se mantiene aquí y
## `update_movement_animation()` lo traduce a clips (alias originales).
class AotAnimatorState:
	var is_grounded: bool = true
	var vert_velocity: float = 0.0
	var horz_velocity: float = 0.0
	var impact_vert_velocity: float = 0.0
	var impact_horz_velocity: float = 0.0
	var height: float = 0.0
	var is_grabbed: bool = false
	var is_grabbed_anim: bool = false
	var is_jumping: bool = false
	var is_saluting: bool = false
	var is_running: bool = false
	var airborne_angle: float = 0.0
	var velocity_angle: float = 0.0
	var cross_airborne: float = 0.0
	var is_sliding: bool = false
	var is_slide_anim: bool = false
	var slide_state: int = 0
	var is_hooked: bool = false
	var is_hook_anim: bool = false
	var reeling_in: bool = false
	var cross_hook: float = 0.0
	var hook_angle: float = 0.0
	var hook_low_pass: float = 0.05
	var reel_state: int = 0
	var acrobatics: float = 0.0
	var is_acrobatic_anim: bool = false
	var reload: float = 0.0
	var is_bursting: bool = false
	var is_wall_move_anim: bool = false
	var wall_move_state: int = 0
	var wall_run_vertical: float = 0.0
	var wall_run_side: float = 0.0
	var wall_run_speed: float = 0.0
	var grabbed_state: int = 0
	var attack_primed: float = 0.0
	var attack_released: float = 0.0
	var attack_side: float = -1.0
	var attack_height: float = -1.0
	var attack_facing: float = 1.0
	var attack_distance: float = 0.0

	func snapshot() -> Dictionary:
		return {
			"IsGrounded": is_grounded, "VertVelocity": vert_velocity,
			"HorzVelocity": horz_velocity, "Height": height,
			"IsRunning": is_running, "IsJumping": is_jumping,
			"IsSaluting": is_saluting, "IsSliding": is_sliding,
			"SlideState": slide_state, "IsHooked": is_hooked,
			"ReelingIn": reeling_in, "IsBursting": is_bursting,
			"WallMoveState": wall_move_state, "GrabbedState": grabbed_state,
			"IsGrabbed": is_grabbed, "Reload": reload,
			"AttackPrimed": attack_primed, "AttackReleased": attack_released,
		}


## PlayerBursts: depósito, mapa de 8 sectores y mascaras de dirección.
class AotBurst:
	const VERT_FRAMES: int = 24
	const VERT_FORCE: float = 70.0          # 35 * 2
	const VERT_PHASE2_FORCE: float = 52.5   # 35 * 1.5
	const VERT_SCALE_1: float = 0.97
	const VERT_SCALE_2: float = 0.975
	const HORZ_FORCE: float = 35.0
	const HORZ_FRAMES: int = 15
	const HORZ_TAIL_FRAMES: int = 22
	const DRAIN_PER_SECOND: float = 110.0
	const TANK_MAX: float = 100.0
	const TANK_REFUEL: float = 75.0
	const TANK_DELAY: float = 1.5
	const TRIGGER_WAIT: float = 0.2
	const HORZ_TYPE: Array[int] = [0, 1, 2, 3, 4, 3, 2, 1]

	##-sector derivado de 90° con ratios 0.2/0.7, igual que GetHorizontalBurstDirection.
	static func horizontal_type(camera_forward: Vector3, direction: Vector3) -> int:
		var f := Vector2(camera_forward.x, camera_forward.z)
		var d := Vector2(direction.x, direction.z)
		if f.length_squared() < 0.0001 or d.length_squared() < 0.0001:
			return 0
		f = f.normalized()
		d = d.normalized()
		var angle := rad_to_deg(acos(clampf(f.dot(d), -1.0, 1.0)))
		var cross := f.x * d.y - f.y * d.x
		if cross < 0.0:
			angle = -angle
		# Cuatro frentes (adelante/derecha/atras/izquierda) y dos desplazamientos
		# (0.2 y 0.7 de 90°) por frente => 8 sectores de 45°.
		var shifted := angle + 22.5
		var sector := int(floor(shifted / 45.0)) % 8
		return HORZ_TYPE[sector]


## LauncherControl: búsqueda original de 15 offsets (0.05 + 0.025*i).
class AotLauncher:
	const MAX_DISTANCE: float = 140.0
	const ANGLE_LIMIT: float = 110.0
	const X_LEFT_MIN: float = -0.9
	const X_LEFT_MAX: float = 1.0
	const X_RIGHT_MIN: float = -1.0
	const X_RIGHT_MAX: float = 0.9

	static func offset(i: int) -> float:
		return 0.05 + 0.025 * float(i)

	static func target_is_in_range(camera_forward: Vector3, delta: Vector3, is_left: bool) -> bool:
		var distance := delta.length()
		if distance > MAX_DISTANCE:
			return false
		if distance < 0.0001:
			return false
		var fwd_xz := Vector2(camera_forward.x, camera_forward.z)
		var delta_xz := Vector2(delta.x, delta.z)
		if fwd_xz.length_squared() < 0.0001 or delta_xz.length_squared() < 0.0001:
			return false
		fwd_xz = fwd_xz.normalized()
		delta_xz = delta_xz.normalized()
		if rad_to_deg(acos(clampf(fwd_xz.dot(delta_xz), -1.0, 1.0))) > ANGLE_LIMIT:
			return false
		var cross_y := delta_xz.x * fwd_xz.y - delta_xz.y * fwd_xz.x
		if is_left:
			return cross_y >= X_LEFT_MIN and cross_y <= X_LEFT_MAX
		return cross_y >= X_RIGHT_MIN and cross_y <= X_RIGHT_MAX


## Alias de los AnimationClip originales -> clip real dentro de LEVI ANIMACIONES.glb.
## Los clips humanoid del juego usan muscle clips que Godot no puede importar,
## por eso se reproducen clips equivalentes del modelo de Levi.
const ORIGINAL_ANIMATION_CLIPS: Dictionary = {
	# --- Base / movimiento ---
	&"Idle": "Idle",
	&"Run": "Fast Run",
	&"Walk": "Walking",
	&"Walk_New": "Walking",
	&"Jump": "Jumping",
	&"Idle_Jump": "Jumping",
	&"Run_Jump": "Jumping",
	&"Turn_00": "Idle",
	&"Turn_90": "Jumping",
	&"Turn_180": "Jumping",
	&"Backflip": "Jumping",
	&"Spin_Right": "Jumping",
	# --- Ganchos / vuelo ODM ---
	&"Hooked_Both": "Fall A Loop",
	&"Hooked_Right": "Fall A Loop",
	&"Hooked_Both_Fast": "Fall A Loop",
	&"Hooked_Right_Fast": "Fall A Loop",
	&"Hooked_Right_Lean": "Fall A Loop",
	&"Hooked_Right_Lean_Fast": "Fall A Loop",
	&"Hooked_Slide_Mid": "Fall A Loop",
	&"Hooked_Slide_Right": "Fall A Loop",
	&"Hook_Idle_Both": "Fall A Loop",
	&"Hook_Idle_Right": "Fall A Loop",
	&"Air_Brake_Full": "Fall A Loop",
	&"Air_Brake_Right": "Fall A Loop",
	&"Air_Gas": "Fall A Loop",
	&"Airborne_Neutral": "Fall A Loop",
	&"Airborne_Downward": "Fall A Loop",
	&"Airborne_Upward": "Fall A Loop",
	&"Burst": "Fall A Loop",
	&"Burst_Loop": "Fall A Loop",
	&"Burst_Forward": "Fall A Loop",
	&"Burst_Forward_Right": "Fall A Loop",
	&"Burst_Right": "Fall A Loop",
	&"Burst_Back_Right": "Fall A Loop",
	# --- Aterrizajes ---
	&"Hard_Land": "Fall A Land To Standing Idle 02",
	&"Fall_Land": "Fall A Land To Standing Idle 02",
	&"Soft_Land": "Fall A Land To Standing Idle 02",
	&"Fall_Rise": "Fall A Land To Standing Idle 02",
	&"Land_Front": "Fall A Land To Standing Idle 02",
	&"Land_Backward": "Fall A Land To Standing Idle 02",
	&"Land_Sideways": "Fall A Land To Standing Idle 02",
	&"Land_Front_To_Run": "Fall A Land To Standing Idle 02",
	&"Land_Back_To_Run": "Fall A Land To Standing Idle 02",
	&"Land_Side_To_Run": "Fall A Land To Standing Idle 02",
	# --- Recarga / saludo / equipo ---
	&"Idle_Reload": "Sword And Shield Attack",
	&"Run_Reload": "Sword And Shield Attack",
	&"Airborne_Reload": "Sword And Shield Attack",
	&"Salute_In": "Idle",
	&"Salute_Loop": "Idle",
	&"Salute_Out": "Idle",
	# --- Pared ---
	&"Wall_Run_Up": "Fall A Loop",
	&"Wall_Run_Right": "Fall A Loop",
	&"Wall_Run_Down": "Fall A Loop",
	&"Wall_Jump_Up": "Jumping",
	&"Wall_Jump_Right": "Jumping",
	&"Wall_Jump_Stop": "Jumping",
	&"Wall_Stop_Front": "Fall A Loop",
	# --- Ataque ---
	&"Attack_Release_High": "Sword And Shield Attack",
	&"Attack_Release_Low": "Sword And Shield Attack",
	&"Attack_Poised_High": "Sword And Shield Attack",
	&"Attack_Poised_High_Near": "Sword And Shield Attack",
	&"Attack_Poised_Low": "Sword And Shield Attack",
	&"Attack_Poised_Low_Near": "Sword And Shield Attack",
	&"Attack_Grab_Evade": "Fall A Loop",
	# --- Agarre / muerte / lesiones ---
	&"Caught_Eat": "Falling Back Death",
	&"Grab_Above": "Falling Back Death",
	&"Grab_Middle": "Falling Back Death",
	&"Grab_Under": "Falling Back Death",
	&"Grab_Nape": "Falling Back Death",
	&"Grab_Above_Inner": "Falling Back Death",
	&"Grab_Middle_Inner": "Falling Back Death",
	&"Grab_Under_Inner": "Falling Back Death",
	&"Grab_Behind_Above": "Falling Back Death",
	&"Grab_Behind_Middle": "Falling Back Death",
	&"Grab_Behind_Under": "Falling Back Death",
	&"Grab_Low_Side_Inner": "Falling Back Death",
	&"Grab_Low_Side_Outer": "Falling Back Death",
	&"Grab_Low_Front_Outer": "Falling Back Death",
	&"Grab_Low_Front_Inner_Near": "Falling Back Death",
	&"Grabbed_Struggle": "Falling Back Death",
	&"Grabbed_Slash": "Sword And Shield Attack",
	&"Grabbed_Freed": "Fall A Land To Standing Idle 02",
	&"Injured_Hand": "Falling Back Death",
	&"Injured_Knee_Fall_Left": "Falling Back Death",
	&"Injured_Knee_Idle_Left": "Falling Back Death",
	&"Injured_Knee_Rise_Left": "Falling Back Death",
}

## Alias que se mantienen en la pose final mientras dura el estado.
const ORIGINAL_HOLD_ANIMATIONS: Array[StringName] = [
	&"Hooked_Both", &"Hooked_Right", &"Hooked_Both_Fast", &"Hooked_Right_Fast",
	&"Hooked_Right_Lean", &"Hooked_Right_Lean_Fast", &"Hooked_Slide_Mid",
	&"Hooked_Slide_Right", &"Hook_Idle_Both", &"Hook_Idle_Right",
	&"Air_Brake_Full", &"Air_Brake_Right", &"Air_Gas", &"Burst", &"Burst_Loop",
	&"Hard_Land", &"Fall_Land", &"Soft_Land", &"Caught_Eat",
	&"Attack_Release_High", &"Attack_Release_Low", &"Jump",
]

# ==========================================
# CONFIGURACIÓN GENERAL
# ==========================================

@export_group("Modelo")
## Escala aplicada al modelo visual. 1.05 deja al personaje en ~2.0 m.
@export var model_scale: float = 1.05
## Corrección de orientación del modelo visual (grados). Ajusta si aparece inclinado/horizontal.
@export var model_rotation_offset_degrees: Vector3 = Vector3.ZERO
## Desplazamiento del modelo visual (metros). Útil si aparece hundido o flotando.
@export var model_position_offset: Vector3 = Vector3.ZERO

@export_group("Movimiento")
@export var walk_speed: float = 6.0
@export var run_speed: float = 10.0
@export var jump_velocity: float = 6.0
## 45 = maxAccel del PlayerMovement original.
@export var acceleration: float = 45.0
@export var gravity: float = 18.0
@export var turn_speed: float = 12.0

@export_group("Físicas originales (RAoTFG)")
## Valores leídos de Assembly-CSharp.dll y resources.assets del juego original.
## Se usan como límites y referencia; los de arriba son los ajustables en escena.
@export var original_run: float = 10.0
@export var original_idle_jump: float = 35.0
@export var original_run_jump: float = 40.0
@export var original_max_horizontal: float = 60.0
@export var original_max_vertical: float = 50.0
@export var original_hook_range: float = 70.0
@export var original_reel_single: float = 2.7
@export var original_reel_double: float = 3.15
@export var original_burst_rate_seconds: float = 0.75
@export var original_horz_burst: float = 35.0

@export_group("Gas ODM (RAoTFG)")
@export var gas_max: float = 1000.0
@export var gas_start: float = 1000.0
## Costes por segundo (air move / un gancho / dos ganchos).
@export var gas_cost_air_move: float = 2.0
@export var gas_cost_single_hook: float = 3.0
@export var gas_cost_double_hook: float = 6.0
@export var gas_cost_burst: float = 10.0
@export var gas_cost_hook_fire: float = 1.0
## Recarga en tierra (mantenido ajustable; el original no la serializa).
@export var gas_regen_ground: float = 60.0
@export var gas_label_path: NodePath = ^""

@export_group("Cámara")
@export var mouse_sensitivity: float = 0.002
@export var min_camera_angle: float = -60.0
@export var max_camera_angle: float = 60.0
@export var camera_distance: float = 4.0
@export var camera_height: float = 1.5
@export var invert_mouse_y: bool = false
@export var capture_mouse_on_start: bool = true
## Evita que la cámara atraviese el suelo, muros y árboles al mirar hacia abajo.
@export var camera_collision_enabled: bool = true
## Capa del mundo (terreno, murallas y árboles).
@export_flags_3d_physics var camera_collision_mask: int = 1
## Separación que se deja entre la cámara y la superficie golpeada.
@export var camera_collision_margin: float = 0.35
## Distancia mínima a la que puede acercarse la cámara al pivote.
@export var camera_min_distance: float = 0.4
## Cámara third person del plugin + temblor con Shaky Camera 3D cuando un titán
## está cerca. Los temblores se diseñan para ser sutiles y no marear.
@export var use_third_person_plugin: bool = true
@export var titan_shake_enabled: bool = true
@export var titan_shake_distance: float = 42.0
@export var titan_shake_shift: float = 0.075
@export var titan_shake_roll: float = 1.1

@export_group("Deslizamiento")
@export var slide_speed: float = 14.0
@export var slide_duration: float = 0.6
@export var slide_cooldown: float = 0.8

@export_group("Ganchos ODM")
## 70 m = originalHookRange del juego original.
@export var hook_range: float = 70.0
@export var hook_acceleration: float = 32.0
## 60 m/s = maxHorizontal del juego original.
@export var max_hook_speed: float = 60.0
## Capa 1 = mundo/murallas, capa 4 (valor 8) = cuerpos de titanes.
@export var hook_collision_mask: int = 9
@export var hook_camera_offset: float = 0.35
## Línea negra que marca dónde está enganchado cada gancho.
@export var hook_line_radius: float = 0.045
@export var hook_line_color: Color = Color.BLACK
## Tiempo (segundos) que tarda la cuerda en recogerse visualmente al soltarla.
## Cuanto más bajo, más rápida es la recogida.
@export var hook_retract_time: float = 0.08
## El gancho se recoge solo pasado este tiempo, arrastrando al jugador hacia
## el ancla. Es el comportamiento tipo ODM: no hace falta mantener/soltar Q/E.
@export var auto_reel_enabled: bool = true
@export var auto_reel_delay: float = 0.85
## Impulso final que se aplica hacia el ancla justo antes de recoger la cuerda.
@export var auto_reel_pull: float = 16.0
## Si el ancla queda más cerca que esto, se recoge de inmediato.
@export var auto_reel_arrival_distance: float = 2.4

@export_group("Impulso con gancho (espacio)")
## Al pulsar espacio con un gancho clavado, el reel acelera y sube el límite
## de velocidad. El doble espacio en la nuca sigue siendo el insta-kill.
@export var hook_boost_enabled: bool = true
@export var hook_boost_multiplier: float = 2.6
@export var hook_boost_max_speed: float = 110.0
@export var hook_boost_duration: float = 0.5
## Gas extra por segundo mientras dura el impulso con gancho.
@export var hook_boost_gas_per_second: float = 55.0

@export_group("Asistencia de nuca")
## Empuje extra hacia la nuca mientras el jugador va enganchado a un titán.
@export var assist_flight_acceleration: float = 9.0
## Distancia máxima a la que la asistencia corrige el vuelo hacia la nuca.
@export var assist_flight_max_distance: float = 45.0

@export_group("Impulso (doble espacio)")
## Impulso extra al pulsar dos veces salto/espacio en poco tiempo.
## Se aplica en la dirección a la que apunta la cámara.
@export var boost_impulse: float = 14.0
## Empuje vertical de apoyo que acompaña al impulso (especialmente si se apunta hacia abajo).
@export var boost_upward: float = 2.5
## Ventana de tiempo (segundos) para detectar el doble toque.
@export var double_tap_window: float = 0.32
## Tiempo mínimo entre impulsos.
## 0.75 s = burstRateSeconds del juego original.
@export var boost_cooldown: float = 0.75

@export_group("Impulso a la nuca (doble espacio)")
## Con algún gancho clavado en la nuca, el doble espacio lanza al jugador hasta
## la posición exacta del insta-kill en vez de dar el impulso normal.
@export var nape_burst_enabled: bool = true
## Distancia a la que se coloca al jugador DETRÁS de la nuca (metros).
@export var nape_burst_distance: float = 0.9
## Altura de los pies respecto a la nuca (negativo = por debajo de la nuca).
@export var nape_burst_height: float = -1.2
## Velocidad máxima del impulso a la nuca (m/s).
@export var nape_burst_max_speed: float = 26.0
## Tiempo máximo de seguridad del impulso (segundos). La duración real se
## adapta a la distancia para que el impulso siempre llegue a la nuca.
@export var nape_burst_duration: float = 3.0
## Tiempo que el jugador queda pegado a la nuca tras el impulso, para golpear.
@export var nape_burst_hold: float = 0.5
## El modelo original tiene las manos más separadas: la espada no siempre
## alcanza la nuca. Con esto la asistencia cobra el insta-kill directamente
## (ella ya comprobó que se está detrás) y el ataque queda para animación/sonido.
@export var nape_assist_direct_kill: bool = false

@export_group("Cámara - sensación de velocidad")
## Sin zoom de FOV: el usuario pidió quitar el efecto de burst de la cámara.
@export var speed_fov_boost: float = 0.0
@export var boost_fov_kick: float = 0.0
## Velocidad de referencia (se conserva por compatibilidad, sin efecto en FOV).
@export var speed_fov_ref: float = 24.0
@export var fov_lerp_speed: float = 6.0

@export_group("Audio ODM")
## Sonido de ataque (segundos 43-45 del MP3).
@export var odm_audio_path: String = "res://assets/audio/ODM/ODM SOUND EFFECT.mp3"
@export var attack_sound_start: float = 43.0
@export var attack_sound_end: float = 45.0
## Sonido de gancho (segundo 58 hasta el final del MP3 mientras esté enganchado).
@export var hook_sound_start: float = 58.0
## Sonido del impulso por doble espacio (segundos 8-9 del MP3).
@export var boost_sound_start: float = 8.0
@export var boost_sound_end: float = 9.0

@export_group("Audio original (RAoTFG)")
## Usa los clips WAV extraídos del juego en lugar del MP3 de ODM por offsets.
@export var use_original_sounds: bool = true
## Distancia recorrida entre pasos del jugador (metros).
@export var step_distance_walk: float = 2.0
@export var step_distance_run: float = 2.8
## Velocidad horizontal a partir de la cual se oye el viento.
@export var wind_sound_speed: float = 11.0

@export_group("Combate")
@export var attack_cooldown: float = 0.45
@export var attack_animation_speed: float = 1.8
## Alcance del golpe (desde el jugador) y radio del chequeo de respaldo.
@export var attack_reach: float = 4.0
@export var attack_radius: float = 2.0
## Altura del centro del golpe sobre los pies. Eren Titan la escala para
## alcanzar las hitboxes de los titanes cuando su cuerpo mide 9x.
@export var attack_hit_height: float = 1.0
## Capa física de las hitboxes de los titanes.
@export var attack_hitbox_mask: int = 4
## Si es mayor que 0, fuerza este daño en los golpes sin importar la zona.
## Se usa para que Eren haga 35 de daño; 0 = usar el metadata zone_damage.
@export var attack_damage_override: float = 0.0

@export_group("Vida")
@export var max_health: float = 100.0
@export var damage_invulnerability: float = 0.6
@export var respawn_delay: float = 2.0
@export var show_health_hud: bool = true
## Asset de HUD con retrato y barras. Abre `player_hud.tscn` para poner la foto
## del personaje en el nodo Portrait (TextureRect -> Texture).
@export var hud_scene: PackedScene = preload("res://scenes/ui/player_hud.tscn")

@export_group("Animaciones")
@export var animation_player_path: NodePath = ^"Visual/AnimationPlayer"
## Animaciones del personaje (se cargan desde clips externos si se indican rutas).
@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var run_animation: StringName = &"run"
@export var jump_animation: StringName = &"jump"
@export var slide_animation: StringName = &"slide"
@export var air_action_animation: StringName = &"air_hook_boost"
@export var land_animation: StringName = &"land"
@export var death_animation: StringName = &"death"
@export var left_attack_animation: StringName = &"attack"
@export var right_attack_animation: StringName = &"attack"

@export_group("Clips Externos")
## Clips externos (GLB/FBX convertidos). Si se indican, se cargan y se asignan a las animaciones.
@export var idle_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
@export var walk_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
@export var run_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
@export var jump_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
@export var slide_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
## Animación en aire con ganchos/doble impulso.
@export var air_action_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
## Animación al volver a tocar el piso.
@export var land_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
## Animación de muerte (por titán).
@export var death_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
## Ataque.
@export var attack_animation_path: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"

## Clip de respaldo cuando no existe un clip con el nombre pedido.
## Si se deja vacío y el modelo tiene un solo clip, se usa ese automáticamente.
@export var fallback_animation: StringName = &""

@export_group("Animaciones originales (RAoTFG)")
## Carga alias con los nombres de los AnimationClip del juego original.
## Los clips humanoid no se pueden convertir tal cual: se mapean a clips de Levi.
@export var use_original_animation_states: bool = true
## GLB con los clips de Levi usados como destino de los alias originales.
@export var original_animation_glb: String = "res://assets/characters/LEVI/LEVI ANIMACIONES.glb"
## Vuelo colgando de los ganchos (Hooked_Both).
@export var hooked_both_animation: StringName = &"Hooked_Both"
## Impulso en el aire / vuelo a la nuca (Burst). Vacío a propósito: el usuario
## pidió quitar la animación de burst que se veía desde la cámara.
@export var burst_animation: StringName = &""
## Frenado en el aire al soltar los ganchos (Air_Brake_Full).
@export var air_brake_animation: StringName = &"Air_Brake_Full"
## Aterrizaje fuerte (Hard_Land) y suave (Fall_Land).
@export var hard_land_animation: StringName = &"Hard_Land"
@export var fall_land_animation: StringName = &"Fall_Land"
## Muerte al ser atrapado y mordido por un titán (Caught_Eat).
@export var caught_eat_animation: StringName = &"Caught_Eat"
## Ataque cuerpo a cuerpo alto (Attack_Release_High).
@export var attack_release_high_animation: StringName = &"Attack_Release_High"
## Duración de los estados breves (frenado / aterrizaje).
@export var air_brake_anim_duration: float = 0.45
@export var hard_land_anim_duration: float = 0.5
@export var fall_land_anim_duration: float = 0.3
## Velocidad mínima para que soltar un gancho active el frenado.
@export var air_brake_min_speed: float = 8.0

# ==========================================
# EQUIPO DE MANIOBRAS ORIGINAL (recarga / saludo / burst tank)
# ==========================================
@export_group("Equipo de maniobras original")
## Animación y duración de la recarga de gas y hojas (R).
@export var reload_animation: StringName = &"Idle_Reload"
@export var reload_animation_run: StringName = &"Run_Reload"
@export var reload_animation_air: StringName = &"Airborne_Reload"
@export var reload_duration: float = 0.9
## Saludo del piloto (V), presente en el juego original.
@export var salute_animation: StringName = &"Salute_In"
@export var salute_duration: float = 1.2
## Depósito de impulsos: el original permite 3 ráfagas y se recarga con
## burstRateSeconds (0.75 s por nivel).
@export var burst_tank_max: int = 3
@export var burst_tank_start: int = 3
@export var burst_tank_regen_seconds: float = 0.75
@export var show_burst_hud: bool = true

@export_group("Port RAoTFG (valores del IL)")
## Escala del reel original. El IL usa 2.7/3.15 como aceleración continua;
## este multiplicador permite conservar la sensación de la escena existente
## (la librería de ganchos trabajaba con 32 u/s²).
@export var aot_hook_force_scale: float = 1.0
## Fuerza original del salto: 10 * jumpSpeed * fixedDeltaTime.
@export var aot_use_original_jump_impulse: bool = true
## Límites originales: |v.y| <= 50 y |v.xz| <= 60.
@export var aot_enforce_max_speeds: bool = true
## Depósito de burst original: 100 unidades, 75/s y 1.5 s de retardo.
@export var aot_burst_tank_enabled: bool = true
## Selección de objetivo de 15 offsets (X). El modo normal sigue usando el
## rayo de la cámara para no alterar el insta-kill.
@export var aot_launcher_split: bool = true
## Corrección de altura por frame del original (-0.025).
@export var aot_height_correction: bool = false
## Estado del animator original (expuesto para depuración).
@export var aot_show_animator_state: bool = false

## Grados que hay que girar el modelo para que su frente coincida con -Z.
## Este modelo mira hacia +Z, por eso el valor es 180.
@export var visual_yaw_offset: float = 180.0

@export_group("Animación Procedural")
@export var idle_bob: float = 0.012
@export var walk_bob: float = 0.035
@export var run_bob: float = 0.065
@export var idle_bob_speed: float = 2.0
@export var walk_bob_speed: float = 8.0
@export var run_bob_speed: float = 12.0
@export var walk_lean: float = 0.06
@export var run_lean: float = 0.12

## Sincroniza la velocidad de los clips con la velocidad real para reducir el
## deslizamiento de los pies. Los clips de Mixamo avanzan ~1.8 m/s (caminar)
## y ~5.7 m/s (correr); el juego se mueve más rápido, así que se acelera el clip.
@export var sync_animation_speed: bool = true
## Velocidad real de los clips (m/s). Ajustado a las animaciones de JUGADOR 1.
@export var walk_clip_speed: float = 1.8
@export var run_clip_speed: float = 5.7
@export var min_clip_speed_scale: float = 0.8
@export var max_clip_speed_scale: float = 3.5

# ==========================================
# NODOS
# ==========================================

@onready var camera_pivot: Node3D = _find_camera_pivot()
@onready var camera: Camera3D = _find_camera()
@onready var visual: Node3D = get_node_or_null(^"Visual")
@onready var animation_player: AnimationPlayer = _find_animation_player()
## Punto de la cintura desde el que salen las líneas negras de los ganchos.
@onready var hook_origin: Marker3D = get_node_or_null(^"HookOrigin")
## GameSettings se mira una sola vez: el input de ratón llega muy frecuente.
@onready var _game_settings_node: Node = get_node_or_null("/root/GameSettings")
var _left_hook_source: Marker3D = null
var _right_hook_source: Marker3D = null
const _HOOK_SCENE := preload("res://addons/grappling_hook_3d/src/hook.tscn")

# ==========================================
# VARIABLES
# ==========================================

var camera_pitch: float = 0.0

## Cámara del plugin Third Person Camera + cámara temblorosa de Shaky Camera 3D.
var _third_person_rig: Node = null
var _shake_rig: Node3D = null
var _shake_camera: Camera3D = null
var _base_camera: Camera3D = null
var _using_plugin_camera: bool = false
var _titan_cache: Array[Node] = []
var _titan_cache_left: float = 0.0

## Edad de cada gancho para la recogida automática.
var _left_hook_age: float = 0.0
var _right_hook_age: float = 0.0

var left_hook_active: bool = false
var right_hook_active: bool = false
var left_hook_position: Vector3 = Vector3.ZERO
var right_hook_position: Vector3 = Vector3.ZERO
## Nodo al que está enganchado cada gancho (para seguir a titanes en movimiento).
var _left_hook_target: Node3D = null
var _right_hook_target: Node3D = null
## Un nodo liberado compara igual que `null` en Godot, así que se guarda aparte
## si el gancho tenía un ancla viva para poder soltarlo al morir el titán.
var _left_hook_has_target: bool = false
var _right_hook_has_target: bool = false
## Recogida visual de la cuerda al soltar el gancho (segundos restantes).
var _left_hook_retract: float = 0.0
var _right_hook_retract: float = 0.0
var _left_hook_retract_point: Vector3 = Vector3.ZERO
var _right_hook_retract_point: Vector3 = Vector3.ZERO

var sliding: bool = false
var _slide_time_left: float = 0.0
var _slide_cooldown_left: float = 0.0
var _slide_dir: Vector3 = Vector3.ZERO
var _slide_state: int = 0
## ContinuousGasConsumption aplica el coste como máximo una vez por segundo.
var _gas_cost_timer: float = 0.0
var attack_timer: float = 0.0
var attack_side: bool = false

var _current_animation_state: StringName = &""
var _bob_time: float = 0.0
var _was_on_floor: bool = false
var _land_anim_timer: float = 0.0
var _boost_air_anim_timer: float = 0.0
## Estados de animación originales: frenado en aire y aterrizaje fuerte.
var _air_brake_anim_left: float = 0.0
var _hard_land: bool = false
var _caught_by_titan: bool = false

var health: float = 100.0
## Multiplicador de daño de las espadas (lo lee sword_hitbox.gd). Lo fijan
## las estadísticas de cada personaje y sus habilidades.
var damage_multiplier: float = 1.0
var dead: bool = false


## Estadísticas del personaje (aot_roster.gd): vida, velocidad, alcance de
## ganchos, gas y daño. Los cadetes las aplican en aot_cadet_player.gd; Levi y
## Eren las reciben al aparecer.
func apply_character_stats(s: Dictionary) -> void:
	max_health = 100.0 * float(s.get("health", 1.0))
	health = max_health
	walk_speed *= float(s.get("speed", 1.0))
	run_speed *= float(s.get("speed", 1.0))
	hook_range *= float(s.get("hook", 1.0))
	original_hook_range *= float(s.get("hook", 1.0))
	gas_max *= float(s.get("gas", 1.0))
	gas_start = gas_max
	gas = gas_max
	damage_multiplier = float(s.get("damage", 1.0))
	_update_health_hud()
	_update_gas_label()
var _invulnerability: float = 0.0
var _spawn_transform: Transform3D

var _health_bar: ProgressBar = null
var _health_label: Label = null
var _death_label: Label = null
## Evita reasignar text/value del HUD en cada tick cuando la vida no cambia.
var _last_hud_hp: int = -1
var _last_hud_max: int = -1

var _hook_line_material: StandardMaterial3D = null
var _left_hook_line: Node3D = null
var _right_hook_line: Node3D = null

## Nodo que sincroniza el ODM y las espadas con el personaje.
var _attachments: Node = null
## Objetivo único del ataque en curso (insta-kill de nuca). Evita que una
## sola pasada de las espadas se lleve por delante todos los titanes.
var _attack_forced_target: Node = null
## Asistencia de IA que guía los ganchos hasta la nuca del titán.
var _nape_assist: Node = null

## Queries y arrays reutilizados por los raycasts de suelo/pared. Antes se
## creaban hasta 11 PhysicsRayQueryParameters3D por tick solo en el jugador.
var _ground_offsets: Array[Vector3] = []
var _ground_query: PhysicsRayQueryParameters3D = null
var _ground_exclude: Array = []
var _wall_directions: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _wall_lengths: Array[float] = [0.0, 0.0]
var _wall_query: PhysicsRayQueryParameters3D = null
var _wall_exclude: Array = []

# Doble toque / impulso
var _last_jump_press_time: float = -100.0
var _boost_cooldown_left: float = 0.0
var _boost_fov_left: float = 0.0
## Impulso de reel mientras hay un gancho clavado y se pulsa espacio.
var _hook_boost_left: float = 0.0
var _base_fov: float = 75.0

# Impulso a la nuca con el doble espacio
var _nape_burst_left: float = 0.0
var _nape_burst_hold_left: float = 0.0
var _nape_burst_target: Vector3 = Vector3.ZERO

# Audio ODM
var _odm_stream: AudioStream = null
var _attack_sound_player: AudioStreamPlayer = null
var _hook_sound_player: AudioStreamPlayer = null
var _boost_sound_player: AudioStreamPlayer = null
var _attack_sound_timer: SceneTreeTimer = null
var _attack_sound_gen: int = 0
var _boost_sound_gen: int = 0

## Autoload con los sonidos originales (se busca de forma diferida).
var _aot_sound: Node = null
var _step_accum: float = 0.0
var _wind_loop_on: bool = false

## Gas ODM. Se consume al enganchar, reelar y impulsarse; se recarga en tierra.
var gas: float = 1000.0
var _gas_label: Label = null
var _gas_bar: ProgressBar = null

## Depósito de impulsos ODM (niveles enteros representados como float para
## poder regenerarse de forma continua).
var burst_tank: float = 3.0
var _burst_label: Label = null

## Estados del equipo de maniobras original.
var blades_ready: bool = true
var _reload_left: float = 0.0
var _salute_left: float = 0.0

# ==========================================
# ESTADO DE LOS SUBSISTEMAS DEL PORT
# ==========================================
## Espejo de los parámetros del Animator original.
var aot_animator: AotAnimatorState = AotAnimatorState.new()
## CheckIfGrounded / CheckIfStationary / CacheVelocityVariables.
var aot_grounded: bool = false
var aot_stationary: bool = false
var aot_stationary_count: int = 0
var aot_velocity_magnitude: float = 0.0
var aot_velocity_xz: float = 0.0
var aot_velocity_y: float = 0.0
var aot_walled_state: int = 0
var aot_wall_normal: Vector3 = Vector3.ZERO
var aot_hook_reel: float = 0.0
## BurstTankManager original.
var burst_tank_level: float = AotBurst.TANK_MAX
var burst_tank_refuel_at: float = 0.0
var burst_tank_draining: bool = false
## Coroutines de burst (frames a 60 Hz, como en el original).
var aot_burst_type: int = -1
var aot_burst_frames_left: int = 0
var aot_burst_tail_left: int = 0
var aot_burst_dir: Vector3 = Vector3.ZERO
var aot_burst_modifier: float = 1.0
var aot_last_burst_time: float = -100.0
## Cable (DrawHookCable: 25 * 10 unidades por segundo).
var aot_left_cable_length: float = 0.0
var aot_right_cable_length: float = 0.0

# ==========================================
# INICIO
# ==========================================

func _enter_tree() -> void:
	# Compatibilidad con escenas antiguas: quita el script de cámara de pelea
	# antes de que su _ready se ejecute y falle porque PJ1/PJ2 son nulos.
	for pivot_name in [^"CameraPivot", ^"cameraPivot"]:
		var pivot := get_node_or_null(pivot_name)
		if pivot == null:
			continue

		for child in pivot.get_children():
			if child is Camera3D and child.get_script() != null:
				child.set_script(null)


func _ready() -> void:
	if capture_mouse_on_start:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Guarda la transformada con la que el usuario ve el modelo en el editor.
	# Las espadas y el equipo se colocaron contra esa pose; el binding debe
	# usar esa misma referencia para que no se desalineen al animar.
	var scene_visual_transform := Transform3D.IDENTITY
	if visual:
		scene_visual_transform = visual.transform

	_spawn_transform = global_transform
	health = max_health

	# Queries de física reutilizables: la lógica de los rayos no cambia, solo
	# se dejan de crear Arrays/objetos desechables 60 veces por segundo.
	_ground_offsets = [
		Vector3.ZERO,
		Vector3(AotParams.GROUND_OFFSET, 0.0, 0.0),
		Vector3(-AotParams.GROUND_OFFSET, 0.0, 0.0),
		Vector3(0.0, 0.0, AotParams.GROUND_OFFSET),
		Vector3(0.0, 0.0, -AotParams.GROUND_OFFSET),
	]
	_ground_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN)
	_ground_query.collision_mask = 1
	_ground_exclude = [get_rid()]
	_ground_query.exclude = _ground_exclude
	_wall_query = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.FORWARD)
	_wall_query.collision_mask = 1
	_wall_exclude = [get_rid()]
	_wall_query.exclude = _wall_exclude

	_ensure_collision_shape()
	# Valor 16 = quinta capa física = cuerpo bloqueador de los titanes. El
	# jugador choca con él, pero los titanes no ven al jugador en su máscara
	# (no se suben a su cabeza).
	collision_mask |= 16
	_create_health_hud()
	_setup_attachments()
	_setup_nape_assist()
	if _attachments != null and _attachments.has_method("set_scene_visual_transform"):
		_attachments.call("set_scene_visual_transform", scene_visual_transform)

	if camera_pivot == null:
		push_error("CharacterBody3D: no se encontró CameraPivot ni cameraPivot en la escena.")
		set_physics_process(false)
		return

	camera_pivot.position = Vector3(0.0, camera_height * model_scale, 0.0)
	camera_pivot.rotation = Vector3.ZERO
	camera_pitch = 0.0

	if camera:
		camera.position = Vector3(0.0, 0.0, camera_distance * model_scale)
		camera.rotation = Vector3.ZERO
		camera.current = true
		_base_fov = camera.fov

	# La cámara del plugin debe existir antes de crear los raycasts de los
	# ganchos, porque estos se cuelgan de la cámara activa.
	_setup_camera_rig()
	_create_hook_lines()
	_setup_grappling_hook_addon()

	if visual:
		visual.rotation.y = deg_to_rad(visual_yaw_offset)
		visual.rotation.x = deg_to_rad(model_rotation_offset_degrees.x)
		visual.rotation.z = deg_to_rad(model_rotation_offset_degrees.z)
		visual.position = model_position_offset
		visual.scale = Vector3.ONE * model_scale

	if animation_player:
		animation_player.playback_default_blend_time = 0.15
		_load_external_animations()
		_prepare_locomotion_clips()
		if fallback_animation == &"" and animation_player.get_animation_list().size() == 1:
			fallback_animation = animation_player.get_animation_list()[0]
		_normalize_all_rotation_keys()
		_enter_base_pose()

	if odm_audio_path != "":
		_setup_odm_audio()

	gas = clampf(gas_start, 0.0, gas_max)
	burst_tank = clampf(float(burst_tank_start), 0.0, float(maxi(burst_tank_max, 1)))
	blades_ready = true
	if gas_label_path != NodePath("") and has_node(gas_label_path):
		_gas_label = get_node(gas_label_path) as Label
	_update_gas_label()
	_update_burst_label()


func _find_camera_pivot() -> Node3D:
	var node := get_node_or_null(^"CameraPivot")
	if node is Node3D:
		return node

	# Compatibilidad con escenas antiguas que usaban "cameraPivot".
	node = get_node_or_null(^"cameraPivot")
	if node is Node3D:
		return node

	for child in get_children():
		if child is Node3D and _has_camera_descendant(child):
			return child

	return null


func _find_camera() -> Camera3D:
	if camera_pivot == null:
		return null

	for child in camera_pivot.get_children():
		if child is Camera3D:
			# Quita scripts antiguos (por ejemplo Camera3DFighting) que puedan fallar.
			if child.get_script() != null:
				child.set_script(null)
			return child

	return null


func _has_camera_descendant(node: Node) -> bool:
	for child in node.get_children():
		if child is Camera3D or _has_camera_descendant(child):
			return true

	return false


## Monta la cámara del plugin Third Person Camera como cámara activa y aplica el
## temblor de Shaky Camera 3D directamente sobre ella. Shaky usa
## h_offset/v_offset (use_view_offset) para no pisar la posición que calcula el
## SpringArm3D del plugin.
func _setup_camera_rig() -> void:
	_base_camera = camera
	# Se usa la copia original (ya registrada como clase global) para no duplicar
	# el class_name ShakyCamera3D dentro de res://addons.
	var shaky_script: Script = load("res://addons/shaky_camera_3d/shaky_camera_3d.gd")
	if camera_pivot == null or shaky_script == null:
		return

	if use_third_person_plugin:
		var tpc_scene := load("res://addons/third-person-camera/third_person_camera/ThirdPersonCamera.tscn") as PackedScene
		if tpc_scene != null:
			var tpc := tpc_scene.instantiate()
			tpc.name = "ThirdPersonCamera"
			# Prioridad baja = se procesa antes que el jugador.
			tpc.process_priority = -20

			# PARENT: el yaw lo sigue el pivote del jugador (el mouse lo controla
			# player.gd). El pitch se sincroniza en _sync_camera_rig().
			tpc.set("follow_target", 2)
			tpc.set("distance_from_pivot", camera_distance * model_scale)
			tpc.set("spring_arm_collision_mask", camera_collision_mask)
			tpc.set("spring_arm_margin", camera_collision_margin)
			tpc.set("mouse_x_sensitiveness", 0.0)
			tpc.set("mouse_y_sensitiveness", 0.0)
			tpc.set("camera_speed", 0.35)
			tpc.set("FOV", _base_fov)
			tpc.set("tilt_lower_limit_deg", min_camera_angle)
			tpc.set("tilt_upper_limit_deg", max_camera_angle)

			var tpc_camera := tpc.get_camera() as Camera3D
			if tpc_camera != null:
				# Shaky se monta sobre la cámara del plugin: temblor como
				# desplazamiento de vista, sin sobrescribir `position`.
				tpc_camera.set_script(shaky_script)
				tpc_camera.set("use_view_offset", true)
				tpc_camera.set("shake_shift_intensity", 0.0)
				tpc_camera.set("shake_roll_intensity", 0.0)
				tpc_camera.set("shake_speed", 10.0)
				if _base_camera != null:
					tpc_camera.near = _base_camera.near
					tpc_camera.far = _base_camera.far
					tpc_camera.cull_mask = _base_camera.cull_mask

			camera_pivot.add_child(tpc)
			if tpc_camera != null:
				tpc_camera.current = true
			if _base_camera != null:
				_base_camera.current = false

			if tpc_camera != null:
				camera = tpc_camera
				_shake_camera = tpc_camera
				_third_person_rig = tpc
				_using_plugin_camera = true
				return

	# Fallback: si el plugin no carga, se mantiene la cámara base con el rig
	# tembloroso copiando su transformada.
	var rig := Node3D.new()
	rig.name = "ShakeRig"
	camera_pivot.add_child(rig)

	var shaky := shaky_script.new() as Camera3D
	if shaky == null:
		return
	shaky.name = "ShakeCamera"
	# El plugin trae valores de shake altos por defecto: se arranca en 0 y se
	# sube gradualmente solo cuando un titán entra en radio (ver _update_titan_shake).
	shaky.set("shake_shift_intensity", 0.0)
	shaky.set("shake_roll_intensity", 0.0)
	if _base_camera != null:
		shaky.fov = _base_camera.fov
		shaky.near = _base_camera.near
		shaky.far = _base_camera.far
		shaky.cull_mask = _base_camera.cull_mask
	rig.add_child(shaky)
	shaky.current = true
	if _base_camera != null:
		_base_camera.current = false

	_shake_rig = rig
	_shake_camera = shaky
	camera = shaky


## El plugin TPC ya mueve su cámara; aquí solo se le pasa el pitch del jugador.
func _sync_camera_rig() -> void:
	if _using_plugin_camera:
		if _third_person_rig != null:
			_third_person_rig.set("initial_dive_angle_deg", rad_to_deg(camera_pitch))
		return

	if _shake_rig == null or _base_camera == null:
		return
	_shake_rig.global_transform = _base_camera.global_transform


## Temblor suave cuando un titán entra en el radio. Se interpola para que no
## aparezca de golpe (el usuario pidió que no haya bursts visibles en cámara).
func _update_titan_shake(delta: float) -> void:
	if _shake_camera == null:
		return

	var target_shift := 0.0
	var target_roll := 0.0
	if titan_shake_enabled:
		_titan_cache_left -= delta
		if _titan_cache_left <= 0.0 or _titan_cache.is_empty():
			_titan_cache = get_tree().get_nodes_in_group("titan")
			_titan_cache_left = 0.25

		var nearest := INF
		for titan in _titan_cache:
			if not is_instance_valid(titan) or bool(titan.get("is_dead")):
				continue
			nearest = minf(nearest, global_position.distance_to(titan.global_position))

		if nearest < titan_shake_distance:
			var t := clampf(1.0 - (nearest - 6.0) / maxf(titan_shake_distance - 6.0, 0.01), 0.0, 1.0)
			target_shift = titan_shake_shift * t * t
			target_roll = titan_shake_roll * t * t

	var k := clampf(delta * 4.0, 0.0, 1.0)
	var shift := lerpf(float(_shake_camera.get("shake_shift_intensity")), target_shift, k)
	var roll := lerpf(float(_shake_camera.get("shake_roll_intensity")), target_roll, k)
	_shake_camera.set("shake_shift_intensity", shift)
	_shake_camera.set("shake_roll_intensity", roll)


func _ensure_collision_shape() -> void:
	var collision := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if collision == null:
		return

	if collision.shape == null:
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.42
		capsule.height = 2.0
		collision.shape = capsule

	var s := collision.scale
	if absf(s.x) < 0.001 and absf(s.y) < 0.001 and absf(s.z) < 0.001:
		collision.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0))


func _find_animation_player() -> AnimationPlayer:
	var node := get_node_or_null(animation_player_path)
	if node is AnimationPlayer:
		return node

	var visual_root := get_node_or_null(^"Visual")
	if visual_root:
		var found := _find_animation_player_recursive(visual_root)
		if found:
			return found

	# El modelo no incluye animaciones: se crea un AnimationPlayer propio.
	return _create_animation_player()


func _create_animation_player() -> AnimationPlayer:
	var parent := get_node_or_null(^"Visual/base_basic_shaded")
	if parent == null:
		parent = visual

	if parent == null:
		return null

	var created := AnimationPlayer.new()
	created.name = "AnimationPlayer"
	parent.add_child(created)
	return created


func _find_animation_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node

	for child in node.get_children():
		var found := _find_animation_player_recursive(child)
		if found:
			return found

	return null

# ==========================================
# CÁMARA
# ==========================================

func _unhandled_input(event: InputEvent) -> void:
	if camera_pivot == null:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sens := mouse_sensitivity
		if _game_settings_node != null:
			sens = _game_settings_node.mouse_sensitivity
		camera_pivot.rotation.y -= motion.relative.x * sens

		var mouse_y: float = motion.relative.y
		var invert := invert_mouse_y
		if _game_settings_node != null and bool(_game_settings_node.get("invert_camera_y")):
			invert = not invert
		if invert:
			mouse_y = -mouse_y

		camera_pitch = clampf(
			camera_pitch - mouse_y * sens,
			deg_to_rad(min_camera_angle),
			deg_to_rad(max_camera_angle)
		)
		camera_pivot.rotation.x = camera_pitch

	elif event.is_action_pressed("ui_cancel"):
		# Si hay un menú de pausa en la escena, él gestiona ESC.
		if get_tree().current_scene and get_tree().current_scene.get_node_or_null("PauseMenu") == null:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		if get_tree().paused:
			return
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ==========================================
# FÍSICA PRINCIPAL
# ==========================================

func _physics_process(delta: float) -> void:
	if camera_pivot == null:
		return

	if dead:
		velocity = Vector3.ZERO
		update_hook_lines()
		_sync_camera_rig()
		_update_titan_shake(delta)
		_update_camera_collision()
		update_movement_animation(Vector2.ZERO)
		update_procedural_animation(Vector3.ZERO, delta)
		return

	var was_on_floor := is_on_floor()

	attack_timer = maxf(attack_timer - delta, 0.0)
	_slide_cooldown_left = maxf(_slide_cooldown_left - delta, 0.0)
	_invulnerability = maxf(_invulnerability - delta, 0.0)
	_boost_cooldown_left = maxf(_boost_cooldown_left - delta, 0.0)
	_boost_fov_left = maxf(_boost_fov_left - delta, 0.0)
	_land_anim_timer = maxf(_land_anim_timer - delta, 0.0)
	_boost_air_anim_timer = maxf(_boost_air_anim_timer - delta, 0.0)
	_air_brake_anim_left = maxf(_air_brake_anim_left - delta, 0.0)
	_hook_boost_left = maxf(_hook_boost_left - delta, 0.0)
	_reload_left = maxf(_reload_left - delta, 0.0)
	_salute_left = maxf(_salute_left - delta, 0.0)
	_update_burst_tank(delta)

	# ---- Ciclo del Player original ---------------------------------------
	# Update(): CheckIfGrounded -> CheckIfJumping -> CheckIfStationary ->
	# CheckSliding -> CacheVelocityVariables.
	_aot_check_if_grounded()
	_aot_cache_velocity()
	_aot_check_if_stationary()
	_aot_wall_contact(delta)
	_aot_burst_tank_manager(delta)
	_aot_tick_bursts(delta)

	# Equipo de maniobras original: recarga, saludo y gancho separado.
	if Input.is_action_just_pressed("reload"):
		reload()
	if Input.is_action_just_pressed("salute"):
		salute()
	if Input.is_action_just_pressed("hook_split"):
		_hook_split()
	if Input.is_action_just_pressed("burst_vertical") and not is_on_floor():
		_apply_vertical_burst()

	# Doble espacio: impulso extra breve.
	if Input.is_action_just_pressed("jump"):
		_handle_jump_press()

	var input_direction := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var camera_forward := -camera_pivot.global_basis.z
	var camera_right := camera_pivot.global_basis.x

	camera_forward.y = 0.0
	camera_right.y = 0.0

	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()

	var direction := (
		camera_right * input_direction.x
		+ camera_forward * -input_direction.y
	).normalized()

	# DESLIZAMIENTO (antes: escalada)
	_update_slide(delta, direction)

	if sliding:
		slide_movement(delta)
	else:
		normal_movement(direction, delta)
		update_facing(direction, delta)

	# GANCHOS (HookCableActions + HookMovement + DrawHookCable)
	update_grapples(delta)
	_update_nape_burst(delta)
	# El bloqueador del titán se desactiva solo durante el vuelo/agarre a la
	# nuca; sin esto el jugador se quedaba a 5 m del cuerpo y nunca alcanzaba
	# la hitbox de insta-kill. Fuera de ese instante la colisión sigue activa.
	_set_titan_block_collision(_nape_burst_left <= 0.0 and _nape_burst_hold_left <= 0.0)
	update_hook_lines()

	# COMBATE (PlayerActions.Attack / ReleaseAttack)
	if Input.is_action_just_pressed("attack"):
		attack()
	_update_assist_auto_attack()

	# PlayerAnimationController.LateUpdate
	_update_animator_state(delta)
	update_movement_animation(input_direction)
	update_procedural_animation(direction, delta)

	_update_speed_camera(delta)
	_sync_camera_rig()
	_update_titan_shake(delta)
	_update_camera_collision()

	# LateUpdate(): EnforceMaxSpeeds y corrección de altura.
	_aot_enforce_max_speeds()
	if aot_height_correction and aot_grounded:
		global_position.y += AotParams.HEIGHT_CORRECTION

	var vy_before_land := velocity.y
	move_and_slide()

	# Aterrizaje detectado: se resetean estados de animación aérea.
	# (La animación GIVE UP queda disponible pero no se fuerza automáticamente
	# para evitar que el personaje quede en una pose tumbada en el piso).
	if not was_on_floor and is_on_floor():
		_boost_air_anim_timer = 0.0
		_air_brake_anim_left = 0.0
		_hard_land = vy_before_land < -12.0
		if vy_before_land < -6.0:
			_land_anim_timer = hard_land_anim_duration if _hard_land else fall_land_anim_duration
			_play_land_sound(vy_before_land)

	# Pasos por distancia recorrida (sincronizados con la animación de piernas).
	if is_on_floor() and not sliding and velocity.length() > 1.0:
		_step_accum += Vector2(velocity.x, velocity.z).length() * delta
		var needed := step_distance_run if Input.is_action_pressed("sprint") else step_distance_walk
		if _step_accum >= needed:
			_step_accum = 0.0
			_play_player_step()
	else:
		_step_accum = 0.0

	_update_wind_sound()
	_update_gas(delta)
	_was_on_floor = is_on_floor()
	_update_health_hud()

# ==========================================
# CAMINAR, CORRER Y SALTAR
# ==========================================

## GroundMovement / AirMovement del PlayerMovement original.
## En suelo: objetivo = DetermineMoveState()*speed.run, SpeedLerp con tasas
## 0.01/0.2/0.1/0.04, snap si |objetivo-vel| > 1, mínimo run y ScaleVelocity(0.99).
## En aire: AddForce(dir * 25 * clamp(1 - |v|/48 + ángulo/180, 0, 1)).
func normal_movement(direction: Vector3, delta: float) -> void:
	var horizontal := Vector2(velocity.x, velocity.z)
	var running := Input.is_action_pressed("sprint")
	var target_speed := run_speed if running else walk_speed
	var has_input := direction.length_squared() > 0.0001
	var has_movement_input := Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	).length_squared() > 0.01

	# DetermineMoveState: sin entrada el objetivo es 0 (frenado en suelo).
	var target := Vector2.ZERO if not has_input else Vector2(direction.x, direction.z) * target_speed

	if not is_on_floor():
		# AirMovement: factor con velocidad y ángulo, como en el IL.
		var speed_ratio: float = clampf(horizontal.length() / 48.0, 0.0, 1.0)
		var angle_ratio: float = 0.0
		if has_input and horizontal.length() > 0.001:
			var dir2 := Vector2(direction.x, direction.z).normalized()
			angle_ratio = acos(clampf(dir2.dot(horizontal.normalized()), -1.0, 1.0)) / PI
		var factor := AotParams.MAX_FREE_GAS * clampf(
			1.0 - speed_ratio + angle_ratio, 0.0, 1.0)
		velocity.x += direction.x * factor * delta
		velocity.z += direction.z * factor * delta

		# HookForces: gravedad reducida mientras se reela (4 doble / 6 simple).
		var hook_gravity := gravity
		if left_hook_active or right_hook_active:
			hook_gravity = AotParams.REEL_GRAV_DOUBLE if (left_hook_active and right_hook_active) else AotParams.REEL_GRAV_SINGLE
		elif _air_brake_anim_left > 0.0:
			# HookForces: brake = 15 al soltar los ganchos con inercia.
			hook_gravity = AotParams.REEL_GRAV_BRAKE
		velocity.y -= hook_gravity * delta
		return

	# PlayerAcceleration.GetAcceleration: curva continua 45 -> 1 en v=0..60.
	var accel := AotParams.get_acceleration(horizontal.length())
	var next := horizontal.move_toward(target, accel * delta)

	# SpeedLerp: la tasa original se aplica además de la aceleración para
	# conservar la respuesta de la escena (0.1 run / 0.2 walk / 0.04 frenado).
	var rate := AotParams.RATE_SLOW if not has_input else (AotParams.RATE_RUN if running else AotParams.RATE_WALK)
	next = next.lerp(target, clampf(rate, 0.0, 1.0))

	# GetSlideState / landing: si el cambio es mayor que 1 se aplica snap.
	if has_input and target.distance_to(next) > AotParams.SNAP_THRESHOLD:
		next = target

	# Mínimo de movimiento mientras haya entrada (run = 10 en el original).
	if has_movement_input and next.length() > 0.01:
		var minimum := minf(target_speed, AotParams.MIN_RUN_SPEED)
		if next.length() < minimum:
			next = next.normalized() * minimum

	# ScaleVelocity(0.99).
	next *= AotParams.SCALE_VELOCITY
	velocity.x = next.x
	velocity.z = next.y


## RotatePlayer del PlayerRotations original:
## Slerp(Δt*20) en suelo y Slerp(Δt*4) en aire (Δt*5 en modos de giro).
func update_facing(direction: Vector3, delta: float) -> void:
	if direction == Vector3.ZERO or visual == null:
		return

	var scene_rate: float = maxf(turn_speed, 0.01) / 12.0
	var rate := 20.0 if is_on_floor() else 4.0
	rate *= scene_rate

	var target_yaw := atan2(-direction.x, -direction.z) + deg_to_rad(visual_yaw_offset)
	visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, clampf(rate * delta, 0.0, 1.0))

# ==========================================
# DESLIZAMIENTO POR EL SUELO
# ==========================================

func _update_slide(delta: float, direction: Vector3) -> void:
	if sliding:
		_slide_time_left -= delta
		if _slide_time_left <= 0.0 or not is_on_floor():
			sliding = false
			_slide_cooldown_left = slide_cooldown
			var original := _get_aot_sound()
			if original != null:
				original.call("slide_stop")
		return

	if Input.is_action_just_pressed("climb") and is_on_floor() and _slide_cooldown_left <= 0.0 and not dead:
		var dir := direction
		if dir.length() < 0.1:
			if visual:
				dir = -visual.global_transform.basis.z
			else:
				dir = -global_transform.basis.z
		dir.y = 0.0
		if dir.length() > 0.01:
			_slide_dir = dir.normalized()
			sliding = true
			_slide_time_left = slide_duration
			var original := _get_aot_sound()
			if original != null:
				original.call("slide_start")


func slide_movement(_delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * _delta
	else:
		velocity.y = -0.1
	velocity.x = _slide_dir.x * slide_speed
	velocity.z = _slide_dir.z * slide_speed
	if visual:
		var target_yaw := atan2(-_slide_dir.x, -_slide_dir.z) + deg_to_rad(visual_yaw_offset)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, turn_speed * _delta)

# ==========================================
# GANCHOS ODM
# ==========================================

func shoot_hook(is_left: bool, forced_target: Dictionary = {}) -> void:
	if camera == null and forced_target.is_empty():
		return

	var was_hooked := left_hook_active or right_hook_active
	var hook_point: Vector3
	var direction := Vector3.FORWARD
	var ray_origin: Vector3 = global_position
	var collider: Node3D = null

	if not forced_target.is_empty():
		# LauncherControl (modo split): el objetivo ya fue validado con los
		# 15 offsets y el filtro de ángulo del juego original.
		hook_point = forced_target.get("position", Vector3.ZERO)
		if hook_point == Vector3.ZERO:
			return
		collider = forced_target.get("collider") as Node3D
		if camera != null:
			direction = (hook_point - camera.global_position).normalized()
	else:
		var camera_right := camera.global_basis.x
		var offset := -camera_right * hook_camera_offset if is_left else camera_right * hook_camera_offset
		ray_origin = camera.global_position + offset
		var aim := _assist_aim_point()
		direction = -camera.global_basis.z
		if aim != Vector3.ZERO and ray_origin.distance_to(aim) <= hook_range:
			direction = (aim - ray_origin).normalized()
		var target := ray_origin + direction * hook_range

		var query := PhysicsRayQueryParameters3D.create(ray_origin, target)
		query.exclude = [get_rid()]
		query.collision_mask = hook_collision_mask

		var result := get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty():
			return
		hook_point = result.position
		collider = result.get("collider") as Node3D

	# Si el rayo cayó sobre la cápsula de un titán, se afina el punto contra
	# sus hitboxes para que el gancho quede sobre el cuerpo visible.
	if collider != null and collider.get_node_or_null(^"Hitboxes") != null:
		var resolved := _resolve_hook_anchor(collider, ray_origin, direction, hook_point)
		if not resolved.is_empty():
			hook_point = resolved["position"]

	# Si la librería tenía un gancho lanzado en este lado, se recoge antes de
	# reenganchar con el raycast propio: así no quedan dos anclajes a la vez.
	var ctrl := get_node_or_null(^"LeftHookController") if is_left else get_node_or_null(^"RightHookController")
	if ctrl != null and ctrl.get("is_hook_launched"):
		ctrl.call("_retract_hook")

	if is_left:
		left_hook_position = hook_point
		left_hook_active = true
		_left_hook_target = null
		_left_hook_has_target = false
		_left_hook_retract = 0.0
		_left_hook_age = 0.0
	else:
		right_hook_position = hook_point
		right_hook_active = true
		_right_hook_target = null
		_right_hook_has_target = false
		_right_hook_retract = 0.0
		_right_hook_age = 0.0

	gas = maxf(gas - gas_cost_hook_fire, 0.0)
	if _attachments != null and _attachments.has_method("set_gas_emit"):
		_attachments.call("set_gas_emit", true, 0.25)

	# Al engancharse, suena desde el segundo 58 hasta que se suelten los ganchos.
	if not was_hooked:
		_play_hook_sound()


## Punto exacto donde se clavaría el gancho, sin lanzarlo. Lo usa el marcador
## de pantalla para enseñar dónde va a engancharse (árboles, muros, titanes…).
## Devuelve { "hit": bool, "position": Vector3, "is_titan": bool, "distance": float }.
func get_hook_aim_preview(is_left: bool = false) -> Dictionary:
	if camera == null:
		return {}

	var camera_right := camera.global_basis.x
	var offset := -camera_right * hook_camera_offset if is_left else camera_right * hook_camera_offset
	var origin := camera.global_position + offset

	var aim := _assist_aim_point()
	var direction := -camera.global_basis.z
	if aim != Vector3.ZERO and origin.distance_to(aim) <= hook_range:
		direction = (aim - origin).normalized()

	var target := origin + direction * hook_range
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [get_rid()]
	query.collision_mask = hook_collision_mask

	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return {
			"hit": false,
			"position": target,
			"is_titan": false,
			"distance": hook_range,
		}

	var point: Vector3 = result.position
	var collider := result.get("collider") as Node3D
	var is_titan := collider != null and collider.get_node_or_null(^"Hitboxes") != null
	if is_titan:
		var resolved := _resolve_hook_anchor(collider, origin, direction, point)
		if not resolved.is_empty():
			point = resolved["position"]

	return {
		"hit": true,
		"position": point,
		"is_titan": is_titan,
		"distance": origin.distance_to(point),
	}


func update_grapples(delta: float) -> void:
	if Input.is_action_just_pressed("hook_left"):
		_launch_addon_hook(true)

	if Input.is_action_just_pressed("hook_right"):
		_launch_addon_hook(false)

	if Input.is_action_just_released("hook_left"):
		_release_hook(true)

	if Input.is_action_just_released("hook_right"):
		_release_hook(false)

	if left_hook_active:
		_left_hook_age += delta
	if right_hook_active:
		_right_hook_age += delta

	# Avanza la recogida visual de las cuerdas.
	_left_hook_retract = maxf(_left_hook_retract - delta, 0.0)
	_right_hook_retract = maxf(_right_hook_retract - delta, 0.0)

	# Si el ancla desapareció (el titán murió o se liberó su nodo), el gancho se
	# suelta en vez de quedarse clavado en el aire con la cuerda estirada.
	if left_hook_active and _left_hook_has_target and not is_instance_valid(_left_hook_target):
		_set_hook_inactive(true)
	if right_hook_active and _right_hook_has_target and not is_instance_valid(_right_hook_target):
		_set_hook_inactive(false)

	if not left_hook_active and not right_hook_active:
		_stop_hook_sound()

	# Si el gancho está clavado en un titán que se mueve, el punto de anclaje
	# debe seguirlo (tanto para la tracción como para la cuerda visual).
	if left_hook_active and _left_hook_target != null and is_instance_valid(_left_hook_target):
		left_hook_position = _left_hook_target.global_position
	if right_hook_active and _right_hook_target != null and is_instance_valid(_right_hook_target):
		right_hook_position = _right_hook_target.global_position

	var pull_direction := Vector3.ZERO
	var active_hooks := 0

	if left_hook_active:
		pull_direction += (left_hook_position - global_position).normalized()
		active_hooks += 1

	if right_hook_active:
		pull_direction += (right_hook_position - global_position).normalized()
		active_hooks += 1

	if active_hooks > 0:
		pull_direction = pull_direction.normalized()

		# HookForces (ForceMode=5): reel 2.7/3.15 y gravedad 6/4.
		# Sin gas los ganchos siguen clavados pero ya no traccionan (original).
		if gas > 0.0:
			var reel := _aot_hook_reel_acceleration()
			if _hook_boost_left > 0.0:
				reel *= hook_boost_multiplier
			velocity += pull_direction * reel * delta

		# HookCableActions: maxLength = max(maxLength, distancia).
		if left_hook_active:
			aot_left_cable_length = maxf(aot_left_cable_length,
				global_position.distance_to(left_hook_position))
		if right_hook_active:
			aot_right_cable_length = maxf(aot_right_cable_length,
				global_position.distance_to(right_hook_position))

	_update_assist_flight(delta)

	if auto_reel_enabled:
		_maybe_auto_reel(true)
		_maybe_auto_reel(false)


## Recoge el gancho automáticamente y, antes de soltarlo, da un tirón corto
## hacia el ancla. Así Q/E funcionan como «disparar y olvidarse» estilo ODM.
func _maybe_auto_reel(is_left: bool) -> void:
	var active := left_hook_active if is_left else right_hook_active
	if not active or dead:
		return
	# Durante el impulso a la nuca no se suelta: se reserva el insta-kill.
	if _nape_burst_left > 0.0 or _nape_burst_hold_left > 0.0:
		return

	var anchor := left_hook_position if is_left else right_hook_position
	var age := _left_hook_age if is_left else _right_hook_age
	var target := _left_hook_target if is_left else _right_hook_target
	var delay := auto_reel_delay
	if target != null and is_instance_valid(target) and String(target.name) == "Nape":
		delay *= 2.2

	var distance := global_position.distance_to(anchor)
	var reached := age > 0.18 and distance <= auto_reel_arrival_distance
	if age < delay and not reached:
		return

	var pull := (anchor - global_position).normalized()
	velocity += pull * auto_reel_pull
	velocity = velocity.limit_length(_current_max_hook_speed() + auto_reel_pull)
	_release_hook(is_left)


## Corrige el vuelo hacia la nuca mientras el jugador va enganchado al titán.
func _update_assist_flight(delta: float) -> void:
	if not left_hook_active and not right_hook_active:
		return
	if not _assist_enabled() or is_on_floor():
		return

	var nape: Vector3 = _nape_assist.call("get_nape_point")
	if nape == Vector3.ZERO:
		return

	var to_nape := nape - global_position
	var distance := to_nape.length()
	var arrival := float(_nape_assist.get("nape_arrival_distance"))
	if distance <= arrival or distance > assist_flight_max_distance:
		return

	velocity += (to_nape / distance) * assist_flight_acceleration * delta
	velocity = velocity.limit_length(_current_max_hook_speed())


## Ataca solo cuando el jugador ya está en la nuca y por detrás del titán.
func _update_assist_auto_attack() -> void:
	if dead or attack_timer > 0.0:
		return
	if not _assist_enabled():
		return
	if not bool(_nape_assist.call("is_auto_attack_enabled")):
		return
	# Mientras vuela el impulso a la nuca no se ataca: el golpe se reserva para
	# el momento en que el jugador ya está pegado a la nuca (ventana de agarre).
	if _nape_burst_left > 0.0:
		return
	if not bool(_nape_assist.call("is_at_nape", global_position,
		float(_nape_assist.get("auto_attack_reach")))):
		return

	if nape_assist_direct_kill:
		# La asistencia ya verificó la nuca y que se está detrás del titán; con
		# el modelo original las espadas no siempre llegan, así que se cobra
		# aquí y `attack()` se encarga solo de animación y sonido.
		var victim := _nape_assist.call("get_target_titan") as Node
		if victim != null and victim.has_method("receive_zone_hit"):
			# Fija el objetivo del swing antes de atacar: las espadas solo
			# pueden golpear a este titán, nunca a los que tenga al lado.
			_attack_forced_target = victim
			var nape_point: Vector3 = _nape_assist.call("get_nape_point")
			victim.receive_zone_hit(0.0, true,
				nape_point if nape_point != Vector3.ZERO else Vector3.INF, self)

	attack()

# ==========================================
# ATAQUES CON ESPADAS DUALES
# ==========================================

func attack() -> void:
	if attack_timer > 0.0:
		return

	attack_side = not attack_side
	attack_timer = attack_cooldown

	# El daño se hace directamente desde las hitboxes de las espadas.
	var sword_hit := false
	if _attachments != null and _attachments.has_method("attack"):
		sword_hit = bool(_attachments.attack(_attack_forced_target))

	# Respaldo: si no hay espadas, se usa el volumen de ataque del jugador.
	if not sword_hit:
		_perform_attack_hit(_attack_forced_target)
	_attack_forced_target = null

	_play_attack_sound()

	if animation_player == null:
		return

	var animation_name := left_attack_animation if attack_side else right_attack_animation
	var resolved := _resolve_animation(animation_name)

	# El original usa Attack_Release_High/Low; se mapea al clip de espada de Levi.
	if use_original_animation_states and attack_release_high_animation != &"" \
			and animation_player.has_animation(attack_release_high_animation):
		resolved = attack_release_high_animation

	if resolved == &"":
		resolved = fallback_animation

	if resolved != &"":
		var clip := animation_player.get_animation(resolved)
		if clip:
			attack_timer = maxf(
				attack_cooldown,
				clip.length / maxf(attack_animation_speed, 0.01)
			)
		_play_clip(resolved, false, attack_animation_speed, true)

# ==========================================
# ANIMACIONES
# ==========================================

func _load_external_animations() -> void:
	if animation_player == null:
		return

	var clips := {
		idle_animation: idle_animation_path,
		walk_animation: walk_animation_path,
		run_animation: run_animation_path,
		jump_animation: jump_animation_path,
		slide_animation: slide_animation_path,
		air_action_animation: air_action_animation_path,
		land_animation: land_animation_path,
		death_animation: death_animation_path,
	}

	# Preferencias de clip dentro de GLB con varias animaciones.
	var preferred := {
		idle_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Idle", "")),
		walk_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Walk", "")),
		run_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Run", "")),
		jump_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Jump", "")),
		air_action_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Hooked_Both", "")),
		hard_land_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Hard_Land", "")),
		fall_land_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Fall_Land", "")),
		caught_eat_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Caught_Eat", "")),
		# Sin estas entradas se cogía el primer clip del GLB ("Armature|mixamo_com|
		# Layer0", una pose fija de 0,03 s): al morir o aterrizar el personaje se
		# quedaba congelado (auditoría WAR_TITAN_AUDIT.md).
		land_animation: "Fall A Land To Standing Idle 02",
		death_animation: "DEATH",
		slide_animation: String(ORIGINAL_ANIMATION_CLIPS.get(&"Slide", "dash")),
	}

	# Ataque: se registra si hay un clip disponible.
	if attack_animation_path != "" and not animation_player.has_animation(left_attack_animation):
		clips[left_attack_animation] = attack_animation_path
		preferred[left_attack_animation] = String(ORIGINAL_ANIMATION_CLIPS.get(&"Attack_Release_High", ""))

	for clip_name in clips:
		if clip_name == &"":
			continue
		if animation_player.has_animation(clip_name):
			continue

		var clip := _load_animation_from_glb(
			String(clips[clip_name]), String(preferred.get(clip_name, ""))
		)
		if clip == null:
			continue

		# El personaje se mueve por código: se elimina el desplazamiento
		# horizontal del clip para que no se deslice respecto al cuerpo.
		_flatten_hips_horizontal(clip)

		# Bucles según el tipo de clip.
		# air_action (FALLING en ganchos/doble impulso) se reproduce una vez y se
		# mantiene en su último frame mientras dure el estado aéreo.
		if clip_name in [jump_animation, left_attack_animation, right_attack_animation, land_animation, death_animation, air_action_animation]:
			clip.loop_mode = Animation.LOOP_NONE
		else:
			clip.loop_mode = Animation.LOOP_LINEAR

		clip.resource_name = String(clip_name)
		_add_animation(clip_name, clip)

	_load_original_animation_aliases()
	_register_attack_alias_from_scene_clip()
	_load_character_specific_animations()


## El clip "Sword And Shield Attack" mueve las espadas a una pose que no llega
## a la nuca. El ataque del juego usa el clip de espada ya validado, así que el
## alias original se registra apuntando a ese mismo clip para no perder el
## insta-kill.
func _register_attack_alias_from_scene_clip() -> void:
	if not use_original_animation_states or animation_player == null:
		return
	if left_attack_animation == &"" or attack_release_high_animation == &"":
		return
	if not animation_player.has_animation(left_attack_animation):
		return

	var source := animation_player.get_animation(left_attack_animation)
	if source == null:
		return
	# get_animation_library() imprime un ERROR si la librería no existe.
	var library: AnimationLibrary = animation_player.get_animation_library(&"") if animation_player.has_animation_library(&"") else null
	if library == null:
		return

	var clip := source.duplicate() as Animation
	if clip == null:
		return
	clip.loop_mode = Animation.LOOP_NONE
	clip.resource_name = String(attack_release_high_animation)
	if library.has_animation(attack_release_high_animation):
		library.remove_animation(attack_release_high_animation)
	library.add_animation(attack_release_high_animation, clip)


## Punto de extensión para escenas con otro modelo. La escena normal no añade nada.
func _load_character_specific_animations() -> void:
	pass


## Registra alias con los nombres de los clips del juego original. Se carga el
## GLB una sola vez y se extraen todos los clips destino de una pasada.
func _load_original_animation_aliases() -> void:
	if not use_original_animation_states or animation_player == null:
		return
	if original_animation_glb.is_empty():
		return

	var packed: PackedScene = null
	if ResourceLoader.exists(original_animation_glb):
		packed = load(original_animation_glb) as PackedScene
	if packed == null:
		packed = _load_packed_scene_runtime(original_animation_glb)
	if packed == null:
		return

	var instance := packed.instantiate()
	var source_player := _find_animation_player_recursive(instance)
	if source_player == null:
		instance.free()
		return

	var available := source_player.get_animation_list()
	for alias in ORIGINAL_ANIMATION_CLIPS.keys():
		var alias_name := alias as StringName
		if animation_player.has_animation(alias_name):
			continue
		var source_clip_name := String(ORIGINAL_ANIMATION_CLIPS[alias])
		if not available.has(StringName(source_clip_name)):
			continue
		var clip := source_player.get_animation(StringName(source_clip_name)).duplicate() as Animation
		if clip == null:
			continue

		_retarget_animation(clip)
		_flatten_hips_horizontal(clip)
		clip.loop_mode = Animation.LOOP_NONE if ORIGINAL_HOLD_ANIMATIONS.has(alias_name) else Animation.LOOP_LINEAR
		clip.resource_name = String(alias_name)
		_add_animation(alias_name, clip)

	instance.free()


func _prepare_locomotion_clips() -> void:
	# Los clips traen desplazamiento en la cadera. El jugador se mueve por
	# código, así que se anula el desplazamiento horizontal para que el modelo
	# no se separe del cuerpo de colisión.
	for clip_name in [idle_animation, walk_animation, run_animation, slide_animation]:
		if clip_name == &"" or not animation_player.has_animation(clip_name):
			continue

		var clip := animation_player.get_animation(clip_name)
		if clip == null:
			continue

		clip.loop_mode = Animation.LOOP_LINEAR
		_flatten_hips_horizontal(clip)

	# One-shots/hold: se mantienen en pose (FALLING se queda en su último frame).
	var one_shots: Array[StringName] = [
		jump_animation, land_animation, death_animation, air_action_animation,
		hooked_both_animation, burst_animation, air_brake_animation, hard_land_animation,
		fall_land_animation, caught_eat_animation, attack_release_high_animation,
	]
	for one_shot in one_shots:
		if one_shot != &"" and animation_player.has_animation(one_shot):
			var c := animation_player.get_animation(one_shot)
			if c:
				c.loop_mode = Animation.LOOP_NONE
				_flatten_hips_horizontal(c)


func _flatten_hips_horizontal(clip: Animation) -> void:
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).contains("Hips"):
			continue

		var count := clip.track_get_key_count(t)
		if count == 0:
			continue

		var first: Vector3 = clip.track_get_key_value(t, 0)
		for i in count:
			var value: Vector3 = clip.track_get_key_value(t, i)
			value.x = first.x
			value.z = first.z
			clip.track_set_key_value(t, i, value)


## Todos los clips (también los que trae el propio GLB, que no pasan por
## _retarget_animation) con rotaciones normalizadas: evita el aviso "The end
## quaternion must be normalized" al mezclar muerte -> reaparición, combos...
func _normalize_all_rotation_keys() -> void:
	if animation_player == null:
		return
	for clip_name in animation_player.get_animation_list():
		var clip := animation_player.get_animation(clip_name)
		if clip == null:
			continue
		for t in clip.get_track_count():
			if clip.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			for k in clip.track_get_key_count(t):
				var q: Quaternion = clip.track_get_key_value(t, k)
				if not q.is_normalized():
					clip.track_set_key_value(t, k, q.normalized() if q.length_squared() > 0.000001 else Quaternion.IDENTITY)


func _add_animation(clip_name: StringName, clip: Animation) -> void:
	# get_animation_library() imprime un ERROR si la librería no existe.
	var library: AnimationLibrary = animation_player.get_animation_library(&"") if animation_player.has_animation_library(&"") else null
	if library == null:
		library = AnimationLibrary.new()
		animation_player.add_animation_library(&"", library)

	library.add_animation(clip_name, clip)


func _load_animation_from_glb(path: String, preferred_clip: String = "") -> Animation:
	if path.is_empty():
		return null

	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path) as PackedScene

	# Fallback: carga directa de GLB/GLTF en tiempo de ejecución (útil si el
	# importador está desactivado o el recurso no se ha importado aún).
	if packed == null:
		packed = _load_packed_scene_runtime(path)
	if packed == null:
		return null

	var instance := packed.instantiate()
	var source_player := _find_animation_player_recursive(instance)

	if source_player == null or source_player.get_animation_list().is_empty():
		instance.free()
		return null

	var available := source_player.get_animation_list()
	var source_name: StringName = available[0]
	if preferred_clip != "" and available.has(StringName(preferred_clip)):
		source_name = StringName(preferred_clip)
	var clip := source_player.get_animation(source_name).duplicate() as Animation
	instance.free()

	if clip == null:
		return null

	_retarget_animation(clip)
	return clip


func _load_packed_scene_runtime(path: String) -> PackedScene:
	var lower := path.to_lower()
	if not (lower.ends_with(".glb") or lower.ends_with(".gltf")):
		return null

	var fs_path := path
	if path.begins_with("res://"):
		fs_path = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(fs_path):
		return null

	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_file(fs_path, state)
	if err != OK:
		push_warning("No se pudo cargar el GLB/GLTF en tiempo de ejecución: " + path)
		return null

	var scene := gltf.generate_scene(state)
	if scene == null:
		return null

	var packed := PackedScene.new()
	if packed.pack(scene) != OK:
		scene.free()
		return null

	scene.free()
	return packed


func _retarget_animation(clip: Animation) -> void:
	# Los clips externos (Mixamo/FBX/GLB) traen rutas y nombres de huesos que no
	# siempre coinciden con el esqueleto del modelo actual. Se remapean al
	# Skeleton3D real dentro de Visual para que las pistas puedan resolverse.
	var skel_path := _get_visual_skeleton_path()
	if skel_path.is_empty():
		skel_path = "Armature/Skeleton3D"

	var skel: Skeleton3D = null
	if visual:
		skel = _find_skeleton_recursive(visual)

	for i in clip.get_track_count():
		var path_str := String(clip.track_get_path(i))
		var separator := path_str.find(":")

		if separator == -1:
			continue

		var node_part := path_str.substr(0, separator)
		var property_part := path_str.substr(separator + 1)

		# Reemplaza el camino al Skeleton3D por el del modelo actual, soportando
		# variantes comunes (Armature, RootNode, rig, etc.).
		var skel_idx := node_part.rfind("/Skeleton3D")
		if skel_idx != -1:
			node_part = skel_path
		elif node_part.ends_with("Skeleton3D") or node_part == "Skeleton3D":
			node_part = skel_path
		else:
			node_part = node_part.replace("RootNode/Skeleton3D", skel_path)
			node_part = node_part.replace("Armature/Skeleton3D", skel_path)

		property_part = property_part.replace("mixamorig:", "mixamorig_")
		property_part = _match_bone_name(property_part, skel)

		clip.track_set_path(i, NodePath(node_part + ":" + property_part))

		# Algunos clips Mixamo traen rotaciones sin normalizar: al mezclar
		# (ataque, combos) Godot avisaba "The end quaternion must be normalized".
		if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			for k in clip.track_get_key_count(i):
				var q: Quaternion = clip.track_get_key_value(i, k)
				clip.track_set_key_value(i, k, q.normalized() if q.length_squared() > 0.000001 else Quaternion.IDENTITY)


func _match_bone_name(bone_name: String, skel: Skeleton3D) -> String:
	if skel == null:
		return bone_name.replace("mixamorig_", "")

	# Candidatos comunes: tal cual, con/sin prefijo mixamorig_, y variantes.
	var candidates: Array[String] = [bone_name]
	# Los GLB del jugador original usan `mixamorig:` (dos puntos) mientras que
	# los de Levi usan `mixamorig_` (guion bajo). El modelo original tiene huesos
	# sin prefijo, así que hay que probar las cuatro variantes.
	var stripped := bone_name.replace("mixamorig_", "").replace("mixamorig:", "")
	if stripped != bone_name:
		candidates.append(stripped)
		candidates.append("mixamorig_" + stripped)
		candidates.append("mixamorig:" + stripped)
	if not bone_name.begins_with("mixamorig_") and not bone_name.begins_with("mixamorig:"):
		candidates.append("mixamorig_" + bone_name)
		candidates.append("mixamorig:" + bone_name)

	for c in candidates:
		if skel.find_bone(c) != -1:
			return c

	# Último recurso: coincidencia por sufijo/nombre base (ignorando prefijos).
	var base := stripped
	for b in skel.get_bone_count():
		var n := skel.get_bone_name(b)
		if n == base or n.ends_with("_" + base) or n.ends_with(":" + base):
			return n

	return stripped if skel.find_bone(stripped) != -1 else bone_name


func _get_visual_skeleton_path() -> String:
	if visual == null:
		return ""

	var skel := _find_skeleton_recursive(visual)
	if skel == null:
		return ""

	return String(visual.get_path_to(skel))


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton_recursive(child)
		if found:
			return found
	return null


func _resolve_animation(animation_name: StringName) -> StringName:
	if animation_player == null or animation_name == &"":
		return &""

	if animation_player.has_animation(animation_name):
		return animation_name

	var key := String(animation_name).to_lower()

	for anim in animation_player.get_animation_list():
		if String(anim).to_lower().contains(key):
			return anim

	return &""


func _play_clip(animation_name: StringName, loop: bool, speed: float, force: bool = false) -> void:
	if animation_player == null:
		return

	var clip := animation_player.get_animation(animation_name)
	if clip:
		clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE

	animation_player.speed_scale = speed

	if force:
		animation_player.stop()

	animation_player.play(animation_name)
	_current_animation_state = animation_name


func _enter_base_pose() -> void:
	if _current_animation_state == &"base":
		return

	_current_animation_state = &"base"

	if animation_player == null:
		return

	var base := _resolve_animation(idle_animation)
	if base == &"":
		base = fallback_animation

	if base == &"":
		# Sin clip de idle: se vuelve a la pose base del esqueleto.
		animation_player.stop()
		return

	animation_player.speed_scale = 1.0
	animation_player.play(base)
	animation_player.seek(0.0, true)
	animation_player.pause()


func _hold_animation_at_end(animation_name: StringName) -> void:
	if animation_player == null or animation_name == &"":
		return
	if String(animation_player.current_animation) != String(animation_name):
		return
	if animation_player.is_playing():
		return
	var clip := animation_player.get_animation(animation_name)
	if clip == null:
		return
	# Mantiene la pose final (no reinicia la animación).
	animation_player.seek(clip.length, true)
	animation_player.pause()


func play_animation(animation_name: StringName, allow_fallback: bool = false, loop: bool = true) -> void:
	if animation_player == null:
		return

	var resolved := _resolve_animation(animation_name)

	if resolved == &"" and allow_fallback:
		resolved = fallback_animation

	if resolved == &"":
		_enter_base_pose()
		return

	if _current_animation_state != resolved:
		_play_clip(resolved, loop, 1.0)


## Clip que otro sistema impone mientras no esté vacío (p. ej. el nado de
## swim_controller.gd usa el clip de correr despacio como brazadas).
var anim_override: StringName = &""
var anim_override_speed: float = 1.0


func update_movement_animation(input_direction: Vector2) -> void:
	if dead:
		play_animation(death_animation, true, false)
		return

	if attack_timer > 0.0:
		return

	if anim_override != &"" and animation_player != null:
		var clip := _resolve_animation(anim_override)
		if clip != &"" and animation_player.has_animation(clip):
			if _current_animation_state != clip:
				_play_clip(clip, true, anim_override_speed)
			else:
				animation_player.speed_scale = anim_override_speed
			return

	# Recarga y saludo del equipo original (tienen prioridad sobre la posesión
	# normal para que se vea el gesto completo).
	if _salute_left > 0.0 and use_original_animation_states \
			and animation_player and animation_player.has_animation(salute_animation):
		play_animation(salute_animation, false, true)
		return
	if _reload_left > 0.0 and use_original_animation_states and animation_player:
		var reload_clip := reload_animation
		if not is_on_floor():
			reload_clip = reload_animation_air
		elif Input.is_action_pressed("sprint") or input_direction.length() > 0.1:
			reload_clip = reload_animation_run
		if animation_player.has_animation(reload_clip):
			play_animation(reload_clip, false, true)
			return

	if sliding:
		if slide_animation != &"" and animation_player and animation_player.has_animation(slide_animation):
			play_animation(slide_animation, false, true)
		else:
			play_animation(run_animation, false, true)
			_sync_clip_speed(run_clip_speed)
		return

	if not is_on_floor() or velocity.y > 0.1:
		# Impulso original (Burst): vuelo hacia la nuca del titán.
		if _nape_burst_left > 0.0 and use_original_animation_states \
				and burst_animation != &"" and animation_player \
				and animation_player.has_animation(burst_animation):
			play_animation(burst_animation, true, false)
			_hold_animation_at_end(burst_animation)
			return
		# Doble gancho: vuelo colgante original (Hooked_Both).
		if left_hook_active and right_hook_active and use_original_animation_states \
				and hooked_both_animation != &"" and animation_player \
				and animation_player.has_animation(hooked_both_animation):
			play_animation(hooked_both_animation, true, false)
			_hold_animation_at_end(hooked_both_animation)
			return
		if (left_hook_active or right_hook_active or _boost_air_anim_timer > 0.0) and air_action_animation != &"" and animation_player and animation_player.has_animation(air_action_animation):
			play_animation(air_action_animation, true, false)
			_hold_animation_at_end(air_action_animation)
			return
		# Frenado al soltar los ganchos con inercia (Air_Brake_Full).
		if _air_brake_anim_left > 0.0 and use_original_animation_states \
				and air_brake_animation != &"" and animation_player \
				and animation_player.has_animation(air_brake_animation):
			play_animation(air_brake_animation, true, false)
			_hold_animation_at_end(air_brake_animation)
			return
		play_animation(jump_animation, true, false)
		return

	# Animación breve de aterrizaje: se cancela si el jugador se mueve para
	# evitar que se quede "tirado" en el piso.
	if _land_anim_timer > 0.0 and animation_player:
		if input_direction.length() < 0.2 and not Input.is_action_pressed("sprint"):
			# Hard_Land para caídas fuertes, Fall_Land para caídas suaves.
			if use_original_animation_states:
				var land_clip := hard_land_animation if _hard_land else fall_land_animation
				if land_clip != &"" and animation_player.has_animation(land_clip):
					play_animation(land_clip, true, false)
					return
			if land_animation != &"" and animation_player.has_animation(land_animation):
				play_animation(land_animation, true, false)
				return
		_land_anim_timer = 0.0

	if input_direction.length() < 0.1:
		play_animation(idle_animation, false, true)

	elif Input.is_action_pressed("sprint"):
		play_animation(run_animation, false, true)
		_sync_clip_speed(run_clip_speed)

	else:
		play_animation(walk_animation, false, true)
		_sync_clip_speed(walk_clip_speed)


func _sync_clip_speed(clip_speed: float) -> void:
	if not sync_animation_speed or animation_player == null or clip_speed <= 0.01:
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var scale := clampf(
		horizontal_speed / clip_speed,
		min_clip_speed_scale,
		max_clip_speed_scale
	)
	animation_player.speed_scale = scale


func update_procedural_animation(direction: Vector3, delta: float) -> void:
	if visual == null:
		return

	var base_x := deg_to_rad(model_rotation_offset_degrees.x)
	var base_z := deg_to_rad(model_rotation_offset_degrees.z)

	var target_bob := 0.0
	var target_lean := base_x

	if sliding:
		_bob_time += delta * 10.0
		target_bob = -0.18
		target_lean = base_x - 0.55

	elif not is_on_floor() or velocity.y > 0.1:
		target_lean = base_x + clampf(-velocity.y * 0.015, -0.12, 0.12)

	elif direction.length() > 0.1:
		var running := Input.is_action_pressed("sprint")
		var speed := run_bob_speed if running else walk_bob_speed
		var amount := run_bob if running else walk_bob

		_bob_time += delta * speed
		target_bob = absf(sin(_bob_time)) * amount
		target_lean = base_x + (run_lean if running else walk_lean)

	else:
		_bob_time += delta * idle_bob_speed
		target_bob = sin(_bob_time) * idle_bob
		target_lean = base_x

	var target_y := model_position_offset.y + target_bob
	visual.position.x = model_position_offset.x
	visual.position.y = lerpf(visual.position.y, target_y, minf(1.0, 12.0 * delta))
	visual.position.z = model_position_offset.z
	visual.rotation.x = lerp_angle(visual.rotation.x, target_lean, minf(1.0, 8.0 * delta))
	visual.rotation.z = lerp_angle(visual.rotation.z, base_z, minf(1.0, 8.0 * delta))


# ==========================================
# COMBATE CONTRA TITANES
# ==========================================

func _perform_attack_hit(forced_target: Node = null) -> void:
	var world := get_world_3d()
	if world == null:
		return

	var forward := -global_transform.basis.z
	if camera_pivot:
		forward = -camera_pivot.global_basis.z

	forward.y = 0.0
	forward = forward.normalized()

	var hit_center := global_position + forward * attack_reach * 0.6 + Vector3.UP * attack_hit_height

	var sphere := SphereShape3D.new()
	sphere.radius = attack_radius

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, hit_center)
	query.collision_mask = attack_hitbox_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.exclude = [get_rid()]

	var hits := world.direct_space_state.intersect_shape(query, 16)

	# Para cada tit�n se queda con la zona que m�s da�o hace.
	var best: Dictionary = {}

	for hit in hits:
		var area := hit.get("collider") as Area3D
		if area == null:
			continue

		# Las hitboxes están dentro de un nodo "Hitboxes"; se sube por los
		# ancestros hasta encontrar el titán que tiene receive_zone_hit.
		var titan: Node = area.get_parent()
		while titan != null and not titan.has_method("receive_zone_hit"):
			titan = titan.get_parent()

		if titan == null or not titan.has_method("receive_zone_hit"):
			continue
		# Un solo objetivo por ataque: nunca se daña a los titanes vecinos.
		if forced_target != null and is_instance_valid(forced_target) and titan != forced_target:
			continue

		var is_nape := bool(area.get_meta("is_nape", false))

		# La nuca solo cuenta si el jugador está detrás del titán. Sin esto,
		# el volumen del ataque podía tocar la nuca incluso de frente.
		# Se mide desde la propia nuca (igual que SwordHitbox): en titanes con la
		# cabeza adelantada, estar pegado a la nuca por detrás quedaba "delante"
		# del origen del titán y el insta-kill no entraba.
		if is_nape and titan is Node3D:
			var to_player := global_position - area.global_position
			to_player.y = 0.0
			var titan_forward := (titan as Node3D).global_transform.basis.z
			titan_forward.y = 0.0

			if to_player.length_squared() > 0.0001 and titan_forward.length_squared() > 0.0001:
				if to_player.normalized().dot(titan_forward.normalized()) > -0.1:
					is_nape = false

		var damage := float(area.get_meta("zone_damage", 5.0))
		if attack_damage_override > 0.0:
			damage = attack_damage_override

		var current: Dictionary = best.get(titan, {"damage": -1.0, "nape": false})

		if is_nape:
			current = {"damage": 0.0, "nape": true, "area": area}
		elif not bool(current["nape"]) and damage > float(current["damage"]):
			current = {"damage": damage, "nape": false, "area": area}

		best[titan] = current

	# Eren transformado: el puñetazo también destroza las casas del pueblo.
	if attack_hit_height > 3.0:
		_smash_buildings(hit_center, attack_radius, forward)

	if best.is_empty():
		return

	# Prioridad: nuca > zona con más daño > titán más cercano. Un solo golpe.
	var chosen: Node = null
	var chosen_score := -INF
	var chosen_distance := INF
	for titan in best:
		var info: Dictionary = best[titan]
		var score := 10000.0 if bool(info["nape"]) else float(info["damage"])
		var distance := INF
		if titan is Node3D:
			distance = global_position.distance_to((titan as Node3D).global_position)
		if chosen == null or score > chosen_score or (is_equal_approx(score, chosen_score) and distance < chosen_distance):
			chosen = titan
			chosen_score = score
			chosen_distance = distance

	var hit_info: Dictionary = best[chosen]
	# Punto del impacto sobre la hitbox: ahí salen la sangre (espadas) o el
	# polvo del puñetazo (Eren titán).
	var point := Vector3.INF
	if chosen.has_method("hit_point_on_area"):
		point = chosen.call("hit_point_on_area", hit_info.get("area"), hit_center)
	chosen.receive_zone_hit(float(hit_info["damage"]), bool(hit_info["nape"]), point, self)


## Arranca trozos de las casas del pueblo (scripts/aot_building.gd).
func _smash_buildings(center: Vector3, radius: float, push: Vector3) -> void:
	var world := get_world_3d()
	if world == null:
		return
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.collision_mask = 1
	q.collide_with_areas = false
	q.exclude = [get_rid()]
	var done: Dictionary = {}
	for hit in world.direct_space_state.intersect_shape(q, 8):
		var body := hit.get("collider") as Node
		if body != null and not done.has(body) and body.is_in_group("aot_building"):
			done[body] = true
			body.call("damage_at", center, radius, push, 1.4)


# ==========================================
# VIDA, HUD Y MUERTE
# ==========================================

func take_damage(amount: float, from_grab: bool = false) -> void:
	if dead or amount <= 0.0:
		return

	if _invulnerability > 0.0:
		return

	_invulnerability = damage_invulnerability
	health = maxf(health - amount, 0.0)
	_update_health_hud()

	if health <= 0.0:
		_caught_by_titan = from_grab
		die()


func die() -> void:
	if dead:
		return

	dead = true
	_reset_transient_state()
	velocity = Vector3.ZERO
	_retract_addon_hook(true)
	_retract_addon_hook(false)
	_nape_burst_left = 0.0
	_land_anim_timer = 0.0
	_boost_air_anim_timer = 0.0
	_air_brake_anim_left = 0.0
	update_hook_lines()

	if _death_label:
		_death_label.visible = true

	_stop_hook_sound()
	var original := _get_aot_sound()
	if original != null:
		original.call("slide_stop")
		original.call("wind_stop")
		original.call("play", "blood_hit", -2.0, 1.0, 0.05)
	_wind_loop_on = false
	attack_timer = 0.0
	var death_clip := death_animation
	if _caught_by_titan and use_original_animation_states \
			and caught_eat_animation != &"" and animation_player \
			and animation_player.has_animation(caught_eat_animation):
		death_clip = caught_eat_animation
	if animation_player and death_clip != &"" and animation_player.has_animation(death_clip):
		_current_animation_state = &""
		_play_clip(death_clip, false, 1.0)

	player_died.emit()
	# El arcade muestra su pantalla de muerte (revivir / reintentar / menú) y
	# decide él cuándo reaparecer.
	if not auto_respawn:
		return
	await get_tree().create_timer(respawn_delay).timeout
	respawn()


signal player_died
## false: no reaparece solo al morir (lo gestiona la pantalla de muerte).
var auto_respawn: bool = true


## Revive en el sitio con una fracción de la vida (botón «Revivir»).
func revive_here(health_fraction: float = 0.5) -> void:
	var t := global_transform
	respawn()
	global_transform = t
	health = max_health * health_fraction
	_invulnerability = 3.0
	_update_health_hud()
	_current_animation_state = &""
	update_movement_animation(Vector2.ZERO)


## Los estados transitorios se congelan al morir (el physics loop sale pronto).
## Limpiarlos aquí evita que reaparecer arrastre un slide, una recarga, un
## gancho o un override de animación antiguo.
func _reset_transient_state() -> void:
	_reload_left = 0.0
	_salute_left = 0.0
	blades_ready = true
	sliding = false
	_slide_time_left = 0.0
	_slide_cooldown_left = 0.0
	_slide_dir = Vector3.ZERO
	_slide_state = 0
	_left_hook_retract = 0.0
	_right_hook_retract = 0.0
	_left_hook_retract_point = Vector3.ZERO
	_right_hook_retract_point = Vector3.ZERO
	_hook_boost_left = 0.0
	_boost_cooldown_left = 0.0
	_boost_fov_left = 0.0
	_nape_burst_left = 0.0
	_nape_burst_hold_left = 0.0
	_nape_burst_target = Vector3.ZERO
	_land_anim_timer = 0.0
	_boost_air_anim_timer = 0.0
	_air_brake_anim_left = 0.0
	_hard_land = false
	_wind_loop_on = false
	aot_burst_type = -1
	aot_burst_frames_left = 0
	aot_burst_tail_left = 0
	burst_tank_draining = false
	burst_tank_refuel_at = 0.0
	anim_override = &""
	anim_override_speed = 1.0
	_current_animation_state = &""


func respawn() -> void:
	_reset_transient_state()
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	gas = clampf(gas_start, 0.0, gas_max)
	_update_gas_label()
	health = max_health
	dead = false
	_invulnerability = 0.0
	attack_timer = 0.0
	_caught_by_titan = false
	_was_on_floor = true

	if _death_label:
		_death_label.visible = false

	update_hook_lines()
	update_movement_animation(Vector2.ZERO)
	_update_health_hud()


func _create_health_hud() -> void:
	if not show_health_hud:
		return

	# Asset editable: abre scenes/ui/player_hud.tscn y asigna una imagen al
	# nodo Portrait para poner la foto del personaje.
	if hud_scene != null:
		var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
		if hud != null:
			hud.name = "HUD"
			add_child(hud)
			_health_bar = hud.find_child("HealthBar", true, false) as ProgressBar
			_health_label = hud.find_child("HealthLabel", true, false) as Label
			_gas_bar = hud.find_child("GasBar", true, false) as ProgressBar
			_gas_label = hud.find_child("GasLabel", true, false) as Label
			_death_label = hud.find_child("DeathLabel", true, false) as Label
			_update_health_hud()
			_update_gas_label()
			return

	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	var title := Label.new()
	title.name = "HealthTitle"
	title.text = "VIDA"
	title.position = Vector2(24.0, 14.0)
	layer.add_child(title)

	_health_bar = ProgressBar.new()
	_health_bar.name = "HealthBar"
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_bar.show_percentage = false
	_health_bar.position = Vector2(24.0, 40.0)
	_health_bar.size = Vector2(260.0, 22.0)
	layer.add_child(_health_bar)

	# Indicador de gas ODM (mismo estilo que la barra de vida).
	if gas_label_path == NodePath(""):
		_gas_label = Label.new()
		_gas_label.name = "GasLabel"
		_gas_label.position = Vector2(24.0, 68.0)
		layer.add_child(_gas_label)

		_gas_bar = ProgressBar.new()
		_gas_bar.name = "GasBar"
		_gas_bar.max_value = gas_max
		_gas_bar.value = gas
		_gas_bar.show_percentage = false
		_gas_bar.position = Vector2(24.0, 92.0)
		_gas_bar.size = Vector2(260.0, 12.0)
		layer.add_child(_gas_bar)

	# Depósito de impulsos del ODM original (3 niveles).
	if show_burst_hud:
		_burst_label = Label.new()
		_burst_label.name = "BurstLabel"
		_burst_label.position = Vector2(24.0, 110.0)
		layer.add_child(_burst_label)

	_death_label = Label.new()
	_death_label.name = "DeathLabel"
	_death_label.text = "HAS CAÍDO"
	_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_label.add_theme_font_size_override("font_size", 44)
	_death_label.position = Vector2(0.0, 120.0)
	_death_label.size = Vector2(1280.0, 80.0)
	_death_label.visible = false
	layer.add_child(_death_label)


func _update_health_hud() -> void:
	if _health_bar == null:
		return

	var hp := int(health)
	var maximum := int(max_health)
	if hp == _last_hud_hp and maximum == _last_hud_max:
		return
	_last_hud_hp = hp
	_last_hud_max = maximum

	_health_bar.max_value = max_health
	_health_bar.value = health
	if _health_label != null:
		_health_label.text = "VIDA %d / %d" % [hp, maximum]


# ==========================================
# L�NEA NEGRA DE LOS GANCHOS
# ==========================================

func _create_hook_lines() -> void:
	# Puntos de salida en la cintura (izquierda/derecha), usando la librería grappling_hook_3d.
	_left_hook_source = Marker3D.new()
	_left_hook_source.name = "LeftHookSource"
	_right_hook_source = Marker3D.new()
	_right_hook_source.name = "RightHookSource"

	var waist_parent: Node3D = hook_origin if hook_origin else self
	waist_parent.add_child(_left_hook_source)
	waist_parent.add_child(_right_hook_source)
	_left_hook_source.position = Vector3(-0.22, 0.0, 0.0)
	_right_hook_source.position = Vector3(0.22, 0.0, 0.0)

	_left_hook_line = _make_hook_line("LeftHookRope")
	_right_hook_line = _make_hook_line("RightHookRope")


func _make_hook_line(line_name: String) -> Node3D:
	var line: Node3D = _HOOK_SCENE.instantiate()
	line.name = line_name
	line.visible = false

	# Las dos cuerdas comparten la escena base: si no se duplica la malla, la
	# altura de un cable sobrescribe la del otro y uno queda estirado o corto.
	var rope_mesh := line.get_node_or_null(^"Rope/Rope Mesh") as MeshInstance3D
	if rope_mesh != null and rope_mesh.mesh != null:
		rope_mesh.mesh = rope_mesh.mesh.duplicate()

	add_child(line)
	return line


func _setup_attachments() -> void:
	# Nodo que hace seguir el ODM y las espadas (manos) y crea sus hitboxes.
	if _attachments != null:
		return

	_attachments = get_node_or_null(^"PlayerAttachments")
	if _attachments == null:
		_attachments = preload("res://scripts/jugador/player_attachments.gd").new()
		_attachments.name = "PlayerAttachments"
		add_child(_attachments)


func _setup_nape_assist() -> void:
	# Nodo de asistencia que dibuja la guía de la nuca y auto-apunta los ganchos.
	_nape_assist = get_node_or_null(^"NapeAssist")
	if _nape_assist == null:
		_nape_assist = preload("res://scripts/jugador/nape_assist.gd").new()
		_nape_assist.name = "NapeAssist"
		add_child(_nape_assist)


func _assist_enabled() -> bool:
	if _nape_assist == null or not is_instance_valid(_nape_assist):
		return false
	return bool(_nape_assist.call("is_enabled"))


func _assist_aim_point() -> Vector3:
	if camera == null or not _assist_enabled():
		return Vector3.ZERO
	return _nape_assist.call("get_hook_aim_point", camera.global_position)


## True si alguno de los ganchos está clavado en la nuca del titán objetivo.
func is_hooked_to_nape() -> bool:
	if _nape_assist == null or not is_instance_valid(_nape_assist):
		return false
	if not left_hook_active and not right_hook_active:
		return false

	var nape: Vector3 = _nape_assist.call("get_nape_point")
	if nape == Vector3.ZERO:
		return false

	if left_hook_active and _is_hook_on_nape(true, nape):
		return true
	if right_hook_active and _is_hook_on_nape(false, nape):
		return true
	return false


func _is_hook_on_nape(is_left: bool, nape: Vector3) -> bool:
	var target: Node3D = _left_hook_target if is_left else _right_hook_target
	if target != null and is_instance_valid(target) and String(target.name) == "Nape":
		return true
	var hook_pos := left_hook_position if is_left else right_hook_position
	return hook_pos.distance_to(nape) <= 2.5


func _setup_grappling_hook_addon() -> void:
	# Conecta (o crea) los HookController de la librería grappling_hook_3d con
	# el sistema de ganchos del jugador (física/animaciones/audio propios).
	_setup_hook_controller(true)
	_setup_hook_controller(false)


func _setup_hook_controller(is_left: bool) -> void:
	var node_name := "LeftHookController" if is_left else "RightHookController"
	var ctrl := get_node_or_null(NodePath(node_name))

	if ctrl == null:
		if camera == null:
			return
		ctrl = preload("res://addons/grappling_hook_3d/src/hook_controller.gd").new()
		ctrl.name = node_name
		add_child(ctrl)

	# Raycast de la librería, hijo de la cámara (se crea si falta).
	var ray_name := "LeftHookRaycast" if is_left else "RightHookRaycast"
	var ray := camera.get_node_or_null(NodePath(ray_name)) as RayCast3D
	if ray == null:
		ray = RayCast3D.new()
		ray.name = ray_name
		ray.position = Vector3(-0.18 if is_left else 0.18, 0.0, 0.0)
		ray.target_position = Vector3(0.0, 0.0, -hook_range)
		camera.add_child(ray)

	ray.collision_mask = hook_collision_mask
	ray.collide_with_areas = false
	ray.collide_with_bodies = true
	# La cámara va detrás del jugador: sin esta excepción el rayo impacta
	# contra la propia cápsula del jugador y el gancho nunca engancha nada.
	ray.clear_exceptions()
	ray.add_exception(self)

	ctrl.set("hook_raycast", ray)
	ctrl.set("player_body", self)
	ctrl.set("launch_action_name", "hook_left" if is_left else "hook_right")
	ctrl.set("retract_action_name", "hook_left" if is_left else "hook_right")
	ctrl.set("hook_source", hook_origin)
	ctrl.set("create_visual_model", false)
	ctrl.set("player_handles_pull_physics", true)
	ctrl.set("handle_input", false)

	if ctrl.has_meta("_wt_connected"):
		return
	ctrl.set_meta("_wt_connected", true)

	if ctrl.has_signal("hook_attached"):
		ctrl.hook_attached.connect(func(_body): _on_addon_hook_launched(ctrl, is_left))
	if ctrl.has_signal("hook_detached"):
		ctrl.hook_detached.connect(func(): _on_addon_hook_detached(is_left))


func _launch_addon_hook(is_left: bool) -> void:
	var ctrl := get_node_or_null(^"LeftHookController") if is_left else get_node_or_null(^"RightHookController")

	# Segunda pulsación: recoger en vez de volver a lanzar. Así el gancho nunca
	# se queda clavado aunque el jugador use Q/E como «toggle» en vez de mantener.
	var already_active := left_hook_active if is_left else right_hook_active
	if already_active or (ctrl != null and bool(ctrl.get("is_hook_launched"))):
		_release_hook(is_left)
		return

	if ctrl and ctrl.has_method("_launch_hook"):
		if not ctrl.get("is_hook_launched"):
			# La asistencia apunta el rayo de la librería al ancla elegida
			# (nuca, pecho u hombro) antes de lanzar el gancho.
			var ray: RayCast3D = null
			if camera != null:
				var ray_name := "LeftHookRaycast" if is_left else "RightHookRaycast"
				ray = camera.get_node_or_null(NodePath(ray_name)) as RayCast3D

			var original_target := Vector3.ZERO
			var aimed := false
			if ray != null:
				var aim := _assist_aim_point()
				if aim != Vector3.ZERO and ray.global_position.distance_to(aim) <= hook_range:
					original_target = ray.target_position
					ray.target_position = ray.to_local(aim)
					ray.force_raycast_update()
					aimed = true

			ctrl.call("_launch_hook")

			if aimed and ray != null:
				ray.target_position = original_target
		# Si la librería no enganchó (sin superficie), se usa el raycast propio.
		if not ctrl.get("is_hook_launched"):
			shoot_hook(is_left)
		return
	shoot_hook(is_left)


## Soltar un gancho en pleno vuelo dispara la animación de frenado del juego
## original (Air_Brake_Full) mientras se conserva la inercia.
func _release_hook(is_left: bool) -> void:
	var was_active := left_hook_active if is_left else right_hook_active
	_retract_addon_hook(is_left)
	if was_active and not is_on_floor() and not dead:
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		if horizontal_speed >= air_brake_min_speed:
			_air_brake_anim_left = air_brake_anim_duration


func _retract_addon_hook(is_left: bool) -> void:
	var ctrl := get_node_or_null(^"LeftHookController") if is_left else get_node_or_null(^"RightHookController")
	if ctrl != null and ctrl.has_method("_retract_hook") and ctrl.get("is_hook_launched"):
		# La librería emite `hook_detached`, que desactiva el gancho y recoge
		# la cuerda a través de `_on_addon_hook_detached`.
		ctrl.call("_retract_hook")
		return
	# El disparo pudo resolverse con el raycast propio (por ejemplo, Hook Split
	# o cuando la librería no enganchó). En ese caso no hay nada que retraer en
	# la librería y el estado del jugador se limpia aquí.
	_set_hook_inactive(is_left)


## Desactiva un gancho del jugador y limpia todo lo que depende de él: ancla,
## longitud del cable y cuerda visual. Sin esto la cuerda se quedaba estirada.
func _set_hook_inactive(is_left: bool) -> void:
	if is_left:
		# Guarda el último punto para animar la recogida en vez de ocultar la
		# cuerda de golpe.
		if left_hook_active:
			_left_hook_retract_point = left_hook_position
			_left_hook_retract = hook_retract_time
		left_hook_active = false
		_left_hook_target = null
		_left_hook_has_target = false
		_left_hook_age = 0.0
		aot_left_cable_length = 0.0
	else:
		if right_hook_active:
			_right_hook_retract_point = right_hook_position
			_right_hook_retract = hook_retract_time
		right_hook_active = false
		_right_hook_target = null
		_right_hook_has_target = false
		_right_hook_age = 0.0
		aot_right_cable_length = 0.0
	if not left_hook_active and not right_hook_active:
		_hook_boost_left = 0.0
	update_hook_lines()


func _on_addon_hook_launched(controller: Node, is_left: bool) -> void:
	if controller == null:
		return
	var target_node: Node3D = controller.get("hook_target_node")
	if target_node == null:
		return

	# La cápsula física de los titanes es mucho más ancha que el cuerpo visible:
	# el rayo impacta en ella y el ancla quedaría flotando en el aire. Si el
	# gancho se enganchó a un titán, se mueve el ancla hasta su hitbox real y se
	# cuelga de ella para que además siga la animación del hueso.
	_snap_hook_to_body(controller, target_node)

	if is_left:
		left_hook_position = target_node.global_position
		left_hook_active = true
		_left_hook_target = target_node
		_left_hook_has_target = true
		_left_hook_retract = 0.0
		_left_hook_age = 0.0
	else:
		right_hook_position = target_node.global_position
		right_hook_active = true
		_right_hook_target = target_node
		_right_hook_has_target = true
		_right_hook_retract = 0.0
		_right_hook_age = 0.0

	gas = maxf(gas - gas_cost_hook_fire, 0.0)
	_play_hook_sound()
	update_hook_lines()


## Devuelve el impacto del rayo contra las hitboxes (capa 4) de los titanes.
func _raycast_titan_hitboxes(origin: Vector3, direction: Vector3, max_distance: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * max_distance)
	query.collision_mask = 4
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


## Busca el punto del cuerpo del titán donde debe quedar el gancho.
## Primero lanza un rayo solo contra sus hitboxes; si el rayo pasa de largo
## (la cápsula física es más ancha que el cuerpo), usa la hitbox más cercana.
func _resolve_hook_anchor(body: Node3D, origin: Vector3, direction: Vector3, fallback_point: Vector3) -> Dictionary:
	var hit := _raycast_titan_hitboxes(origin, direction, hook_range)
	if not hit.is_empty():
		var area := hit.get("collider") as Area3D
		if area != null and body.is_ancestor_of(area):
			return {"area": area, "position": hit.get("position", fallback_point)}
	return _nearest_titan_hitbox_point(body, fallback_point)


## Punto más cercano de la hitbox anclada al hueso más próxima a `world_point`.
func _nearest_titan_hitbox_point(body: Node3D, world_point: Vector3) -> Dictionary:
	var hitboxes := body.get_node_or_null(^"Hitboxes")
	if hitboxes == null:
		return {}

	var best_area: Area3D = null
	var best_point := world_point
	var best_dist := INF

	for child in hitboxes.get_children():
		var area := child as Area3D
		if area == null:
			continue
		var point := _closest_point_on_hitbox(area, world_point)
		var dist := point.distance_squared_to(world_point)
		if dist < best_dist:
			best_dist = dist
			best_area = area
			best_point = point

	if best_area == null:
		return {}
	return {"area": best_area, "position": best_point}


## Punto de la forma de colisión de una hitbox más cercano a un punto del mundo.
func _closest_point_on_hitbox(area: Area3D, world_point: Vector3) -> Vector3:
	var shape_node := area.get_node_or_null(^"Shape") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return area.global_position

	var xform := shape_node.global_transform
	var local := xform.affine_inverse() * world_point
	var shape := shape_node.shape
	var closest := local

	if shape is BoxShape3D:
		var box := shape as BoxShape3D
		var half: Vector3 = box.size * 0.5
		closest = Vector3(
			clampf(local.x, -half.x, half.x),
			clampf(local.y, -half.y, half.y),
			clampf(local.z, -half.z, half.z))
	elif shape is SphereShape3D:
		var sphere := shape as SphereShape3D
		if local.length_squared() > sphere.radius * sphere.radius:
			closest = local.normalized() * sphere.radius
	elif shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		var half_segment := maxf(capsule.height * 0.5 - capsule.radius, 0.0)
		var radial := Vector2(local.x, local.z)
		if radial.length() > capsule.radius:
			radial = radial.normalized() * capsule.radius
		closest = Vector3(radial.x, clampf(local.y, -half_segment, half_segment), radial.y)
	elif shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		var radial := Vector2(local.x, local.z)
		if radial.length() > cylinder.radius:
			radial = radial.normalized() * cylinder.radius
		closest = Vector3(radial.x, clampf(local.y, -cylinder.height * 0.5, cylinder.height * 0.5), radial.y)
	else:
		closest = Vector3.ZERO

	return xform * closest


## Mueve el ancla del gancho desde la cápsula física hasta la hitbox del titán
## más cercana al rayo, y la cuelga de esa hitbox (que va anclada al hueso)
## para que el gancho quede pegado al cuerpo animado.
func _snap_hook_to_body(controller: Node, anchor: Node3D) -> void:
	var body := anchor.get_parent() as Node3D
	if body == null or body.get_node_or_null(^"Hitboxes") == null:
		return

	var ray := controller.get("hook_raycast") as RayCast3D
	if ray == null:
		return

	var resolved := _resolve_hook_anchor(body, ray.global_position,
		(anchor.global_position - ray.global_position).normalized(), anchor.global_position)
	if resolved.is_empty():
		return

	var area: Area3D = resolved["area"]
	var point: Vector3 = resolved["position"]
	if anchor.get_parent() != area:
		anchor.reparent(area, false)
	anchor.global_position = point



func _on_addon_hook_detached(is_left: bool) -> void:
	_set_hook_inactive(is_left)


func _hook_origin() -> Vector3:
	if hook_origin:
		return hook_origin.global_position

	if camera:
		return camera.global_position

	return global_position + Vector3.UP * 1.2


func update_hook_lines() -> void:
	_update_hook_line(_left_hook_line, left_hook_active, left_hook_position,
		_left_hook_source, _left_hook_retract_point, _left_hook_retract)
	_update_hook_line(_right_hook_line, right_hook_active, right_hook_position,
		_right_hook_source, _right_hook_retract_point, _right_hook_retract)


func _hook_source_position(is_left: bool) -> Vector3:
	if is_left and _left_hook_source:
		return _left_hook_source.global_position
	if not is_left and _right_hook_source:
		return _right_hook_source.global_position
	return _hook_origin()


func _update_hook_line(line: Node3D, active: bool, target: Vector3, source: Marker3D,
		retract_point: Vector3 = Vector3.ZERO, retract_left: float = 0.0) -> void:
	if line == null:
		return

	var from := source.global_position if source else _hook_origin()
	var drawn_target := target

	if not active:
		if retract_left <= 0.0:
			line.visible = false
			return
		# La punta viaja del ancla a la cintura para que se vea la recogida.
		var t := 1.0 - retract_left / maxf(hook_retract_time, 0.001)
		drawn_target = retract_point.lerp(from, clampf(t, 0.0, 1.0))

	var offset := drawn_target - from
	if offset.length() < 0.01:
		line.visible = false
		return

	line.visible = true
	# Orientación hacia la superficie (la librería usa la normal para colocar la punta).
	var surface_normal := (from - drawn_target).normalized()
	if line.has_method("extend_from_to"):
		line.extend_from_to(from, drawn_target, surface_normal)

# ==========================================
# AUDIO ODM
# ==========================================

func _setup_odm_audio() -> void:
	if odm_audio_path == "":
		return

	if not ResourceLoader.exists(odm_audio_path):
		push_warning("No se encontró el audio ODM en: " + odm_audio_path)
		return

	if _odm_stream == null:
		_odm_stream = load(odm_audio_path)
	if _odm_stream == null:
		return

	if _attack_sound_player == null:
		_attack_sound_player = AudioStreamPlayer.new()
		_attack_sound_player.name = "ODM_AttackSound"
		_attack_sound_player.stream = _odm_stream
		add_child(_attack_sound_player)

	if _hook_sound_player == null:
		_hook_sound_player = AudioStreamPlayer.new()
		_hook_sound_player.name = "ODM_HookSound"
		_hook_sound_player.stream = _odm_stream
		add_child(_hook_sound_player)

	if _boost_sound_player == null:
		_boost_sound_player = AudioStreamPlayer.new()
		_boost_sound_player.name = "ODM_BoostSound"
		_boost_sound_player.stream = _odm_stream
		add_child(_boost_sound_player)


## Devuelve el autoload de sonidos originales (buscado de forma diferida para
## que los tests con --script no dependan del orden de arranque).
func _get_aot_sound() -> Node:
	if _aot_sound == null:
		_aot_sound = get_node_or_null("/root/AotSound")
	return _aot_sound


func _play_attack_sound() -> void:
	var original := _get_aot_sound()
	if use_original_sounds and original != null:
		original.call("swing")
		return

	if _attack_sound_player == null or _odm_stream == null:
		return

	_attack_sound_gen += 1
	var gen := _attack_sound_gen

	_attack_sound_player.stop()
	_attack_sound_player.play(attack_sound_start)

	var duration: float = maxf(attack_sound_end - attack_sound_start, 0.05)
	var tree := get_tree()
	if tree == null:
		return
	var timer := tree.create_timer(duration)
	timer.timeout.connect(func():
		if gen == _attack_sound_gen and is_instance_valid(_attack_sound_player):
			_attack_sound_player.stop()
	)


func _play_boost_sound() -> void:
	var original := _get_aot_sound()
	if use_original_sounds and original != null:
		original.call("gas_burst")
		return

	if _boost_sound_player == null or _odm_stream == null:
		return

	_boost_sound_gen += 1
	var gen := _boost_sound_gen

	_boost_sound_player.stop()
	_boost_sound_player.play(boost_sound_start)

	var duration: float = maxf(boost_sound_end - boost_sound_start, 0.05)
	var tree := get_tree()
	if tree == null:
		return
	var timer := tree.create_timer(duration)
	timer.timeout.connect(func():
		if gen == _boost_sound_gen and is_instance_valid(_boost_sound_player):
			_boost_sound_player.stop()
	)


func _play_hook_sound() -> void:
	var original := _get_aot_sound()
	if use_original_sounds and original != null:
		# Disparo + zumbido de enrolado + gas mientras el gancho está clavado.
		if not bool(original.call("is_loop_playing", "hook")):
			original.call("hook_fire")
			original.call("hook_reel_start")
			original.call("gas_loop_start")
		return

	if _hook_sound_player == null or _odm_stream == null:
		return
	if _hook_sound_player.playing:
		return

	_hook_sound_player.play(hook_sound_start)


func _stop_hook_sound() -> void:
	var original := _get_aot_sound()
	if use_original_sounds and original != null:
		original.call("hook_reel_stop")
		original.call("gas_loop_stop")
		return

	if _hook_sound_player and _hook_sound_player.playing:
		_hook_sound_player.stop()


# ============================================================
# SONIDOS DE MOVIMIENTO (originales)
# ============================================================

func _play_player_step() -> void:
	var original := _get_aot_sound()
	if original != null:
		original.call("play_step")


func _play_land_sound(fall_speed: float) -> void:
	var original := _get_aot_sound()
	if original != null:
		# footStep=0.2 del original, con un pequeño refuerzo en caídas fuertes.
		var volume := clampf(-17.0 + (absf(fall_speed) - 6.0) * 0.4, -17.0, -10.0)
		original.call("land", volume)


func _update_wind_sound() -> void:
	var original := _get_aot_sound()
	if original == null:
		return
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var should_play: bool = horizontal_speed >= wind_sound_speed and not dead
	if should_play and not _wind_loop_on:
		original.call("wind_start")
		_wind_loop_on = true
	elif not should_play and _wind_loop_on:
		original.call("wind_stop")
		_wind_loop_on = false
	elif _wind_loop_on:
		var pitch := 0.9 + clampf(horizontal_speed / maxf(speed_fov_ref, 1.0), 0.0, 1.0) * 0.5
		original.call("set_loop_pitch", "wind", pitch)


# ============================================================
# GAS ODM (valores del juego original)
# ============================================================

func _update_gas(delta: float) -> void:
	var before := gas

	# PlayerGasManagement.GasConsumptionControl: estado 2 + JumpReelKeyDown
	# => costAirMove (2); estado 4 => costSingleHook (3) o costDoubleHook (6).
	# ContinuousGasConsumption usa maxWaitTime = 1 s en el original; aquí se
	# integra por frame para que la barra responda igual que en el juego actual.
	if is_on_floor() and not left_hook_active and not right_hook_active:
		gas += gas_regen_ground * delta
	else:
		if not is_on_floor():
			gas -= AotParams.COST_AIR_MOVE * delta
		if left_hook_active and right_hook_active:
			gas -= AotParams.COST_DOUBLE_HOOK * delta
		elif left_hook_active or right_hook_active:
			gas -= AotParams.COST_SINGLE_HOOK * delta

	# Espacio con gancho clavado: acelera el reel y quema gas extra.
	if _hook_boost_left > 0.0 and (left_hook_active or right_hook_active):
		gas -= hook_boost_gas_per_second * delta

	# BurstForceVert/Horz drenan 110 unidades por segundo.
	if aot_burst_type != -1 and burst_tank_draining:
		gas -= AotBurst.DRAIN_PER_SECOND * delta

	gas = clampf(gas, 0.0, gas_max)
	if not is_equal_approx(before, gas):
		_update_gas_label()


func _update_gas_label() -> void:
	if _gas_bar != null:
		_gas_bar.max_value = gas_max
		_gas_bar.value = gas
	if _gas_label == null:
		return
	var pct: int = int(roundf(100.0 * gas / maxf(gas_max, 1.0)))
	_gas_label.text = "GAS %d%%" % pct
	if _gas_bar == null:
		_gas_label.visible = gas > 0.0 or pct < 100


func has_gas(cost: float) -> bool:
	return gas >= cost


# ==========================================
# EQUIPO DE MANIOBRAS ORIGINAL
# ==========================================

## El depósito de impulsos se recarga con el mismo intervalo que el juego
## original (burstRateSeconds = 0.75 s por nivel).
func _update_burst_tank(delta: float) -> void:
	var before := burst_tank
	burst_tank = minf(
		burst_tank + delta / maxf(burst_tank_regen_seconds, 0.05),
		float(maxi(burst_tank_max, 1))
	)
	if int(before) != int(burst_tank):
		_update_burst_label()


func _update_burst_label() -> void:
	if not show_burst_hud or _burst_label == null:
		return
	var full := mini(int(burst_tank), maxi(burst_tank_max, 1))
	var blocks := ""
	for i in maxi(burst_tank_max, 1):
		blocks += "▮" if i < full else "▯"
	_burst_label.text = "BURST %s" % blocks


## Recarga (R): repone gas y hojas. El original solo permite recargar en tierra
## o colgado de los ganchos, con animación específica para cada caso.
func reload() -> void:
	if dead or _reload_left > 0.0 or _salute_left > 0.0:
		return
	if not is_on_floor() and not (left_hook_active or right_hook_active):
		return
	if gas >= gas_max and blades_ready:
		return

	_reload_left = reload_duration
	gas = gas_max
	blades_ready = true

	var sound := _get_aot_sound()
	if sound != null:
		sound.call("play", "sword_eject")
		sound.call("play", "scabbard_scrape")
	if _attachments != null and _attachments.has_method("flash_reload_sparks"):
		_attachments.call("flash_reload_sparks")
	_update_gas_label()


## Saludo (V): gesto del piloto antes de empezar una carrera.
func salute() -> void:
	if dead or _salute_left > 0.0 or _reload_left > 0.0:
		return
	_salute_left = salute_duration
	var sound := _get_aot_sound()
	if sound != null:
		sound.call("play", "sword_draw")


## Gancho separado (X): dispara los dos lados a la vez. Es el "Hook Split"
## del juego original, útil para frenar o girar en el aire.
func _hook_split() -> void:
	if dead:
		return
	if not has_gas(AotParams.COST_HOOK_FIRE * 2.0):
		return

	if aot_launcher_split:
		# LauncherControl.LateUpdate con 15 offsets para cada mano.
		for is_left in [true, false]:
			var target := _aot_launcher_find_target(is_left)
			if not target.is_empty():
				shoot_hook(is_left, target)
		return

	shoot_hook(true)
	shoot_hook(false)


## Impulso vertical (C): usa una unidad del depósito y añade fuerza hacia
## arriba. Es el "Vertical Burst" del original.
func _apply_vertical_burst() -> void:
	if not has_gas(AotParams.COST_VERT_BURST) or burst_tank < 1.0:
		return
	if aot_burst_tank_enabled and burst_tank_level < 1.0:
		return
	burst_tank -= 1.0
	_boost_cooldown_left = minf(_boost_cooldown_left, boost_cooldown * 0.5)

	# BurstForceVert: 24 frames a 35*2=70 y fase 2 a 35*1.5=52.5,
	# con escalado 0.97/0.975 y drenaje de 110 unidades de gas por segundo.
	_aot_start_vertical_burst()

	velocity.y = maxf(velocity.y, 0.0) + original_horz_burst * 0.8
	_boost_fov_left = 0.3
	_boost_air_anim_timer = 0.8
	_update_burst_label()
	_play_boost_sound()
	if _attachments != null and _attachments.has_method("set_gas_emit"):
		_attachments.call("set_gas_emit", true, 0.5)


# ==========================================
# IMPULSO (DOBLE ESPACIO) Y CÁMARA DE VELOCIDAD
# ==========================================

func _handle_jump_press() -> void:
	if sliding or dead:
		return

	var now: float = Time.get_ticks_msec() / 1000.0
	var is_double: bool = (now - _last_jump_press_time) <= double_tap_window
	_last_jump_press_time = now

	# Espacio con gancho clavado: acelera el reel y quema gas. El doble espacio
	# en la nuca se reserva para el impulso del insta-kill.
	if hook_boost_enabled and (left_hook_active or right_hook_active) and gas > 0.0:
		if not (is_double and is_hooked_to_nape() and nape_burst_enabled):
			_start_hook_boost()
			return

	# Doble espacio con un gancho clavado en la nuca: impulso corto y preciso
	# que deja al jugador en la posición del insta-kill.
	if (is_double and _boost_cooldown_left <= 0.0 and nape_burst_enabled
			and is_hooked_to_nape() and _apply_nape_burst()):
		return

	if is_on_floor():
		# Jump(): idleJump=35 / runJump=40 -> 5.833 / 6.667 u/s.
		var base := AotParams.RUN_JUMP if aot_velocity_xz > 0.1 else AotParams.IDLE_JUMP
		_aot_jump_impulse(base)
		aot_animator.is_jumping = true
		return

	# WallJump: wallSideJump=50 / wallUpJump=25.
	if aot_walled_state != 0:
		var base := AotParams.WALL_SIDE_JUMP if aot_walled_state == 2 else AotParams.WALL_UP_JUMP
		_aot_jump_impulse(base)
		if aot_wall_normal.length_squared() > 0.01:
			velocity += aot_wall_normal * 3.0
		aot_walled_state = 0
		return

	# En el aire: segundo toque rápido = impulso extra breve.
	if is_double and _boost_cooldown_left <= 0.0:
		_apply_air_boost()


## Impulso rápido mientras se va enganchado: no consume el depósito de bursts,
## solo gas (el doble espacio sigue siendo el burst normal).
func _start_hook_boost() -> void:
	_hook_boost_left = hook_boost_duration
	_boost_fov_left = maxf(_boost_fov_left, 0.4)
	_boost_air_anim_timer = maxf(_boost_air_anim_timer, 0.8)
	gas = maxf(gas - 6.0, 0.0)
	_update_gas_label()
	_play_boost_sound()
	if _attachments != null and _attachments.has_method("set_gas_emit"):
		_attachments.call("set_gas_emit", true, 0.5)


func _apply_air_boost() -> void:
	if not has_gas(AotParams.COST_HORZ_BURST) or burst_tank < 1.0:
		return
	if aot_burst_tank_enabled and burst_tank_level < 1.0:
		return
	burst_tank -= 1.0
	_update_burst_label()
	_boost_cooldown_left = boost_cooldown

	# Impulso en la dirección exacta a la que apunta la cámara.
	var boost_dir := Vector3.ZERO
	if camera:
		boost_dir = -camera.global_basis.z
	elif camera_pivot:
		boost_dir = -camera_pivot.global_basis.z
	else:
		boost_dir = -global_transform.basis.z

	if boost_dir.length_squared() < 0.001:
		boost_dir = -global_transform.basis.z
	boost_dir = boost_dir.normalized()

	# BurstCounterValid -> BurstCycle -> ActivateBurstRoutines. La coroutine
	# BurstForceHorz aplica 35*4*(1-|v.xz|/60) durante 15 frames y 22 de cola.
	_aot_start_horizontal_burst(boost_dir)

	# El "kick" inmediato conserva la respuesta de la escena anterior.
	velocity += boost_dir * boost_impulse
	if boost_dir.y < 0.0:
		velocity.y += boost_upward * 0.5
	else:
		velocity.y = maxf(velocity.y, boost_upward * 0.35)

	_boost_fov_left = 0.35
	_boost_air_anim_timer = 1.0

	_play_boost_sound()
	if _attachments != null and _attachments.has_method("set_gas_emit"):
		_attachments.call("set_gas_emit", true, 0.45)


## Titán cuyo Nape tiene clavado alguno de los ganchos (null si ninguno).
func _get_hooked_nape_titan() -> Node3D:
	for is_left in [true, false]:
		if not (left_hook_active if is_left else right_hook_active):
			continue
		var anchor: Node3D = _left_hook_target if is_left else _right_hook_target
		if anchor == null or not is_instance_valid(anchor):
			continue
		if String(anchor.name) != "Nape":
			continue
		var node: Node = anchor
		while node != null and not node.has_method("receive_zone_hit"):
			node = node.get_parent()
		if node is Node3D:
			return node as Node3D
	return null


## Punto de destino del impulso: justo detrás y un poco por debajo de la nuca,
## que es donde el golpe cuenta como insta-kill.
## Activa/desactiva únicamente el bit de colisión con el bloqueador de titán
## (capa 16). El resto de máscaras del jugador no se tocan.
func _set_titan_block_collision(enabled: bool) -> void:
	const BLOCK_BIT: int = 16
	if enabled:
		if (collision_mask & BLOCK_BIT) == 0:
			collision_mask |= BLOCK_BIT
	elif (collision_mask & BLOCK_BIT) != 0:
		collision_mask &= ~BLOCK_BIT


func _nape_burst_target_point() -> Vector3:
	if _nape_assist == null or not is_instance_valid(_nape_assist):
		return Vector3.ZERO

	# Prioriza el titán al que está clavado el gancho; si el ancla no expone su
	# titán (gancho simulado o addon), usa el objetivo de la asistencia.
	var titan := _get_hooked_nape_titan()
	var nape := Vector3.ZERO
	if titan != null:
		var area := titan.get_node_or_null(^"Hitboxes/Nape") as Node3D
		if area != null:
			nape = area.global_position
	if nape == Vector3.ZERO or titan == null:
		titan = _nape_assist.call("get_target_titan") as Node3D
		nape = _nape_assist.call("get_nape_point")
	if nape == Vector3.ZERO or titan == null:
		return Vector3.ZERO

	var forward := titan.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return Vector3.ZERO
	forward = forward.normalized()

	return nape - forward * nape_burst_distance + Vector3.UP * nape_burst_height


## Impulso corto y preciso hacia la nuca. Devuelve false si no hay destino.
func _apply_nape_burst() -> bool:
	if not has_gas(gas_cost_burst):
		return false
	var target := _nape_burst_target_point()
	if target == Vector3.ZERO:
		return false

	gas = maxf(gas - gas_cost_burst, 0.0)
	_nape_burst_target = target
	# Se atraviesa el bloqueador solo mientras dura el impulso.
	_set_titan_block_collision(false)
	# Duración adaptada a la distancia: el impulso siempre llega, aunque el
	# jugador esté lejos, pero se corta en cuanto toca la nuca.
	var travel := global_position.distance_to(target)
	_nape_burst_left = clampf(
		travel / 14.0 + 0.4, 0.5, maxf(nape_burst_duration, 0.5))
	_nape_burst_hold_left = 0.0
	_boost_cooldown_left = boost_cooldown
	_boost_fov_left = 0.35
	_boost_air_anim_timer = 1.0
	_play_boost_sound()

	# Arranque inmediato hacia la nuca.
	var to_target := target - global_position
	var distance := to_target.length()
	if distance > 0.001:
		velocity = to_target / distance * clampf(distance / 0.15, 6.0, nape_burst_max_speed)
	return true


## Mientras dura el impulso, corrige la trayectoria para llegar exacto a la nuca
## (la gravedad y el tirón del gancho no lo desvían).
func _update_nape_burst(delta: float) -> void:
	if dead:
		return
	# Ventana de agarre: mantiene al jugador pegado a la nuca un instante para
	# que el golpe de insta-kill entre (los ganchos siguen clavados). Se sigue
	# el destino vivo porque la nuca se mueve con la animación del titán.
	if _nape_burst_hold_left > 0.0:
		_nape_burst_hold_left -= delta
		velocity = Vector3.ZERO
		var hold_target := _nape_burst_target_point()
		if hold_target != Vector3.ZERO:
			_nape_burst_target = hold_target
			global_position = hold_target
		return

	if _nape_burst_left <= 0.0:
		return

	_nape_burst_left -= delta

	# El titán se mueve: se recalcula el destino cada frame para no fallar.
	var target := _nape_burst_target_point()
	if target == Vector3.ZERO:
		_nape_burst_left = 0.0
		return
	_nape_burst_target = target

	var to_target := _nape_burst_target - global_position
	var distance := to_target.length()

	if distance <= 0.35 or _nape_burst_left <= 0.0:
		_nape_burst_left = 0.0
		_nape_burst_hold_left = nape_burst_hold
		velocity = Vector3.ZERO
		return

	var speed := clampf(distance / 0.12, 5.0, nape_burst_max_speed)
	velocity = to_target / distance * speed


func _update_speed_camera(delta: float) -> void:
	if camera == null:
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var speed_t: float = clampf(horizontal_speed / maxf(speed_fov_ref, 0.01), 0.0, 1.0)

	# Cámara estable: sin zoom por velocidad, sin "kick" de burst y sin
	# ensanchamiento al enganchar. El FOV se mantiene en el valor base.
	var target_fov: float = _base_fov

	camera.fov = lerpf(camera.fov, target_fov, clampf(fov_lerp_speed * delta, 0.0, 1.0))


## Acerca la cámara al pivote si hay terreno, muro o árbol entre ambos. Antes,
## al bajar la cámara (pitch positivo) se colaba por debajo del suelo.
func _update_camera_collision() -> void:
	# El SpringArm3D del plugin ya se encarga de separar la cámara del terreno.
	if _using_plugin_camera:
		return
	if not camera_collision_enabled or camera == null or camera_pivot == null:
		return

	var pivot := camera_pivot.global_position
	var distance: float = camera_distance * model_scale
	var desired := camera_pivot.global_transform * Vector3(0.0, 0.0, distance)

	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(pivot, desired)
		query.collision_mask = camera_collision_mask
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var hit_distance: float = pivot.distance_to(hit.get("position", desired))
			distance = clampf(hit_distance - camera_collision_margin,
				camera_min_distance, distance)

	camera.position = Vector3(0.0, 0.0, distance)

# =============================================================================
# SUBSISTEMAS PORTADOS DE RAoTFG
# =============================================================================

## Player.CheckIfGrounded: 5 rayos (centro + ±0.25 en X/Z), umbrales 1.1 y 1.5.
## `is_on_floor()` se conserva como respaldo para plataformas con otras capas.
func _aot_check_if_grounded() -> void:
	var grounded := is_on_floor()
	var world := get_world_3d()
	if world != null and _ground_query != null:
		for i in _ground_offsets.size():
			var origin := global_position + _ground_offsets[i]
			_ground_query.from = origin
			_ground_query.to = origin + Vector3.DOWN * AotParams.GROUND_RAY_LONG
			var hit := world.direct_space_state.intersect_ray(_ground_query)
			if hit.is_empty():
				continue
			var threshold := AotParams.GROUND_HEIGHT_CENTER if i == 0 else AotParams.GROUND_HEIGHT_SIDE
			if float(hit.get("distance", AotParams.GROUND_RAY_LONG)) <= threshold:
				grounded = true
				break
	aot_grounded = grounded


## Player.CacheVelocityVariables.
func _aot_cache_velocity() -> void:
	aot_velocity_magnitude = velocity.length()
	aot_velocity_xz = Vector2(velocity.x, velocity.z).length()
	aot_velocity_y = velocity.y


## Player.CheckIfStationary: 10 frames por debajo de |v| redondeado <= 3.
func _aot_check_if_stationary() -> void:
	if roundf(aot_velocity_magnitude) > AotParams.STATIONARY_SPEED:
		aot_stationary_count = 0
		aot_stationary = false
		return
	aot_stationary_count += 1
	aot_stationary = aot_stationary_count >= AotParams.STATIONARY_LIMIT


## Player.EnforceMaxSpeeds (LateUpdate): |v.y| <= 50 y |v.xz| <= 60.
func _aot_enforce_max_speeds() -> void:
	if not aot_enforce_max_speeds:
		return
	if absf(velocity.y) > AotParams.MAX_VERTICAL:
		velocity.y = signf(velocity.y) * AotParams.MAX_VERTICAL
	var horizontal := Vector2(velocity.x, velocity.z)
	var limit := AotParams.MAX_HORIZONTAL
	if _hook_boost_left > 0.0 and (left_hook_active or right_hook_active):
		limit = maxf(limit, hook_boost_max_speed)
	if horizontal.length() > limit:
		horizontal = horizontal.normalized() * limit
		velocity.x = horizontal.x
		velocity.z = horizontal.y


## WallContactInteractions: 3 rayos, WALL_STOP a 160° y escalado de velocidad.
func _aot_wall_contact(delta: float) -> void:
	aot_walled_state = 0
	aot_wall_normal = Vector3.ZERO
	if aot_grounded or left_hook_active or right_hook_active or camera_pivot == null or _wall_query == null:
		return

	var world := get_world_3d()
	if world == null:
		return

	var traveled := velocity.length() * delta
	var forward := -camera_pivot.global_basis.z
	var right := camera_pivot.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	_wall_directions[0] = forward.normalized()
	_wall_directions[1] = right.normalized()
	_wall_directions[2] = -right.normalized()
	_wall_lengths[0] = 0.9375 + traveled
	_wall_lengths[1] = 1.25 + traveled

	for direction in _wall_directions:
		for ray_length in _wall_lengths:
			var origin := global_position + Vector3.UP * 0.7
			_wall_query.from = origin
			_wall_query.to = origin + direction * ray_length
			var hit := world.direct_space_state.intersect_ray(_wall_query)
			if hit.is_empty():
				continue
			var normal: Vector3 = hit.get("normal", Vector3.ZERO)
			normal.y = 0.0
			if normal.length_squared() < 0.0001:
				continue
			aot_wall_normal = normal.normalized()
			var toward_wall := velocity
			toward_wall.y = 0.0
			if toward_wall.length_squared() > 0.0001:
				var angle := rad_to_deg(acos(clampf(
					toward_wall.normalized().dot(aot_wall_normal), -1.0, 1.0)))
				aot_walled_state = 3 if angle >= 160.0 else 1
			else:
				aot_walled_state = 1
			# ScaleVelocity: 0.99 - 0.02 * speedSlowCurve(t).
			var t: float = clampf(aot_velocity_xz / AotParams.MAX_HORIZONTAL, 0.0, 1.0)
			var scale := 0.99 - 0.02 * t
			velocity.x *= scale
			velocity.z *= scale
			return


## BurstTankManager: nivel 100, recarga 75/s, retardo 1.5 s y drenaje 110/s.
func _aot_burst_tank_manager(delta: float) -> void:
	if not aot_burst_tank_enabled:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if burst_tank_draining:
		burst_tank_level = maxf(0.0, burst_tank_level - AotBurst.DRAIN_PER_SECOND * delta)
		if burst_tank_level <= 0.0:
			burst_tank_draining = false
			burst_tank_refuel_at = now + AotBurst.TANK_DELAY
	elif now >= burst_tank_refuel_at:
		burst_tank_level = minf(AotBurst.TANK_MAX,
			burst_tank_level + AotBurst.TANK_REFUEL * delta)


## Coroutines de BurstForceVert / BurstForceHorz, integradas a 60 Hz.
func _aot_tick_bursts(delta: float) -> void:
	if aot_burst_type == -1:
		return
	var steps := maxi(1, int(roundf(delta * 60.0)))
	var dt: float = 1.0 / 60.0

	if aot_burst_type == -2:
		for _i in steps:
			if aot_burst_frames_left <= 0:
				aot_burst_type = -1
				break
			var phase2 := aot_burst_modifier >= 1.5
			velocity *= AotBurst.VERT_SCALE_2 if phase2 else AotBurst.VERT_SCALE_1
			var force := AotBurst.VERT_PHASE2_FORCE if phase2 else AotBurst.VERT_FORCE
			if phase2 and (left_hook_active or right_hook_active):
				force *= 0.5
			velocity += aot_burst_dir * force * dt
			burst_tank_draining = true
			aot_burst_frames_left -= 1
			if aot_burst_frames_left <= 0 and not phase2:
				aot_burst_frames_left = AotBurst.VERT_FRAMES
				aot_burst_modifier = 1.5
		return

	for _i in steps:
		if aot_burst_type == -1:
			break
		if aot_burst_frames_left > 0:
			var speed_ratio: float = clampf(1.0 - aot_velocity_xz / AotParams.MAX_HORIZONTAL, 0.0, 1.0)
			var loop_mod: float = float(aot_burst_frames_left) / float(AotBurst.HORZ_FRAMES)
			var force := AotBurst.HORZ_FORCE * 4.0 * speed_ratio * loop_mod * aot_burst_modifier
			velocity += aot_burst_dir * force * dt
			if aot_burst_type == 0:
				velocity.y /= 3.0
			burst_tank_draining = true
			aot_burst_frames_left -= 1
			if aot_burst_frames_left <= 0:
				aot_burst_tail_left = AotBurst.HORZ_TAIL_FRAMES
		elif aot_burst_tail_left > 0:
			var frame_mod: float = clampf(
				float(aot_burst_tail_left) / float(AotBurst.HORZ_TAIL_FRAMES), 0.33, 1.0)
			var speed_mod: float = 1.0 - clampf(
				(aot_velocity_xz - AotParams.RUN) /
				(AotParams.MAX_HORIZONTAL - AotParams.RUN), 0.0, 1.0)
			velocity += aot_burst_dir * AotBurst.HORZ_FORCE * 2.0 * frame_mod * (
				speed_mod + 0.33) * dt
			aot_burst_tail_left -= 1
		else:
			aot_burst_type = -1
			aot_animator.is_bursting = false
			burst_tank_refuel_at = Time.get_ticks_msec() / 1000.0 + AotBurst.TANK_DELAY


## ActivateBurstRoutines (bits 1..8 => horizontal, coste 10 de gas).
func _aot_start_horizontal_burst(direction: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - aot_last_burst_time < AotBurst.TRIGGER_WAIT:
		return
	if aot_walled_state == 3:  # WALL_STOP bloquea los bursts.
		return
	if not has_gas(AotParams.COST_HORZ_BURST):
		return

	aot_last_burst_time = now
	gas = maxf(gas - AotParams.COST_HORZ_BURST, 0.0)
	var camera_forward := Vector3.FORWARD
	if camera_pivot != null:
		camera_forward = -camera_pivot.global_basis.z
	aot_burst_type = AotBurst.horizontal_type(camera_forward, direction)
	aot_burst_dir = direction.normalized()
	aot_burst_frames_left = AotBurst.HORZ_FRAMES
	aot_burst_tail_left = 0
	aot_burst_modifier = 1.0 if aot_burst_type == 0 else 2.5
	burst_tank_draining = aot_burst_tank_enabled
	aot_animator.is_bursting = true
	_update_gas_label()


## ActivateBurstRoutines (bits 16/32 => burst vertical, coste 20 de gas).
func _aot_start_vertical_burst() -> void:
	if not has_gas(AotParams.COST_VERT_BURST):
		return
	gas = maxf(gas - AotParams.COST_VERT_BURST, 0.0)
	aot_burst_type = -2
	aot_burst_dir = Vector3.UP
	aot_burst_frames_left = AotBurst.VERT_FRAMES
	aot_burst_tail_left = 0
	aot_burst_modifier = 1.0
	burst_tank_draining = aot_burst_tank_enabled
	aot_animator.is_bursting = true
	_update_gas_label()


## HookForces: reel 2.7 simple / 3.15 doble, escalado por el multiplicador
## de la escena para conservar la respuesta del addon.
func _aot_hook_reel_acceleration() -> float:
	var reel := AotParams.REEL_SINGLE
	if left_hook_active and right_hook_active:
		reel = AotParams.REEL_DOUBLE
	elif right_hook_active and not left_hook_active:
		reel = AotParams.REEL_SINGLE
	return reel * maxf(aot_hook_force_scale, 0.0) * maxf(hook_acceleration, 1.0) / 10.0


## Límite de velocidad mientras se va enganchado (sube con el impulso de espacio).
func _current_max_hook_speed() -> float:
	if _hook_boost_left > 0.0:
		return maxf(max_hook_speed, hook_boost_max_speed)
	return max_hook_speed


## LauncherControl: búsqueda de 15 offsets (0.05 + 0.025*i), distancia 140,
## ángulo XZ <= 110° y filtro de lado. En este proyecto los titanes están en la
## capa 8 y el mundo en la 1; el "layerNoHook" del original se simula probando
## primero la capa de titanes y después la del mundo.
func _aot_launcher_find_target(is_left: bool) -> Dictionary:
	if camera == null:
		return {}
	var camera_forward := -camera.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	var camera_right := camera.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()

	var sign: float = -1.0 if is_left else 1.0
	var world := get_world_3d()
	if world == null:
		return {}

	for i in 15:
		var direction := (camera_forward + camera_right * AotLauncher.offset(i) * sign).normalized()
		for mask in [8, 1]:
			var query := PhysicsRayQueryParameters3D.create(
				global_position, global_position + direction * AotLauncher.MAX_DISTANCE)
			query.collision_mask = mask
			query.collide_with_areas = mask == 8
			query.collide_with_bodies = true
			query.exclude = [get_rid()]
			var hit := world.direct_space_state.intersect_ray(query)
			if hit.is_empty():
				continue
			var point: Vector3 = hit.get("position", Vector3.ZERO)
			if not AotLauncher.target_is_in_range(camera_forward, point - global_position, is_left):
				continue
			return {
				"hit": true,
				"position": point,
				"is_titan": mask == 8,
				"distance": global_position.distance_to(point),
				"collider": hit.get("collider"),
			}
	return {}


## PlayerAnimationController.LateUpdate: vuelca el estado cacheado al espejo
## del animator original. Godot no tiene parámetros de Animator, así que el
## estado se conserva en `aot_animator` y se usa al elegir el clip.
func _update_animator_state(_delta: float) -> void:
	var anim := aot_animator
	anim.is_grounded = is_on_floor()
	anim.vert_velocity = velocity.y
	anim.horz_velocity = aot_velocity_xz
	anim.height = global_position.y * 0.01
	anim.is_running = Input.is_action_pressed("sprint") and aot_velocity_xz >= 1.0
	anim.is_jumping = velocity.y > 0.0 and not is_on_floor()
	anim.is_saluting = _salute_left > 0.0
	anim.is_sliding = sliding
	anim.is_slide_anim = sliding
	anim.slide_state = 1 if sliding else 0
	anim.is_hooked = left_hook_active or right_hook_active
	anim.is_hook_anim = anim.is_hooked
	anim.reeling_in = anim.is_hooked and gas > 0.0
	anim.reel_state = 2 if (left_hook_active and right_hook_active) else (1 if anim.is_hooked else 0)
	anim.cross_hook = clampf(velocity.x / maxf(AotParams.MAX_HORIZONTAL, 1.0), -1.0, 1.0)
	anim.hook_angle = atan(velocity.x) if anim.is_hooked else 0.0
	anim.hook_low_pass = 0.05 if anim.reel_state == 0 else (0.1 if anim.reel_state == 1 else 0.15)
	anim.is_grabbed = _caught_by_titan
	anim.is_bursting = aot_burst_type != -1
	anim.wall_move_state = aot_walled_state
	anim.is_wall_move_anim = aot_walled_state != 0
	anim.wall_run_vertical = velocity.y
	anim.wall_run_side = velocity.x
	anim.wall_run_speed = aot_velocity_xz
	anim.reload = clampf(_reload_left / maxf(reload_duration, 0.01), 0.0, 1.0)
	anim.attack_primed = 1.0 if attack_timer > 0.0 else 0.0
	anim.attack_side = 1.0 if attack_side else -1.0
	if aot_show_animator_state and Engine.get_process_frames() % 30 == 0:
		print("AotAnimator=", anim.snapshot())


## Player.Jump: AddForce(up * 10 * jumpSpeed * fixedDeltaTime, ForceMode=2).
func _aot_jump_impulse(base_speed: float) -> void:
	if aot_use_original_jump_impulse:
		velocity.y = AotParams.JUMP_FORCE_SCALE * base_speed * (1.0 / 60.0)
	else:
		velocity.y = jump_velocity


## Devuelve el estado actual del Animator original (útil para tests y debug).
func aot_animator_snapshot() -> Dictionary:
	return aot_animator.snapshot()

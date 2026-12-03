extends "res://scripts/jugador/player.gd"
class_name ErenPlayer

## Eren Jaeger comparte el controlador de movimiento/cámara con Levi, pero NO
## usa ODM: los ganchos, gas, espadas y recarga quedan desactivados aquí.
## Con H alterna entre Eren humano y Eren Titan, recargando el mapa de clips
## para que correr, caminar, saltar y golpear sigan funcionando en ambos estados.
## Ya transformado, G ruge y detiene a los titanes cercanos.
## En titán: clic izquierdo = Boxing 1/2, clic derecho = Drop Kick/Mma Kick.

const GLB_BASE := "res://assets/characters/EREN BASE/EREN BASE.glb"
const GLB_TITAN := "res://assets/characters/EREN TITAN/EREN TITAN.glb"

const BASE_ALIASES := {
	&"Idle": "Idle",
	&"Run": "Fast Run",
	&"Walk": "Walking",
	&"Walk_New": "Walking",
	&"Jump": "Jumping",
	&"Idle_Jump": "Jumping",
	&"Run_Jump": "Jumping",
	&"Turn_00": "Idle",
	&"Turn_90": "Idle",
	&"Turn_180": "Idle",
	&"Backflip": "Jumping",
	&"Spin_Right": "dash",
	&"Hooked_Both": "dash",
	&"Hooked_Right": "dash",
	&"Hooked_Both_Fast": "dash",
	&"Hooked_Right_Fast": "dash",
	&"Hooked_Right_Lean": "dash",
	&"Hooked_Right_Lean_Fast": "dash",
	&"Hooked_Slide_Mid": "dash",
	&"Hooked_Slide_Right": "dash",
	&"Hook_Idle_Both": "dash",
	&"Hook_Idle_Right": "dash",
	&"Air_Brake_Full": "dash",
	&"Air_Brake_Right": "dash",
	&"Air_Gas": "dash",
	&"Airborne_Neutral": "dash",
	&"Airborne_Downward": "dash",
	&"Airborne_Upward": "dash",
	&"Burst": "dash",
	&"Burst_Loop": "dash",
	&"Burst_Forward": "dash",
	&"Burst_Forward_Right": "dash",
	&"Burst_Right": "dash",
	&"Burst_Back_Right": "dash",
	&"Hard_Land": "Idle",
	&"Fall_Land": "Idle",
	&"Soft_Land": "Idle",
	&"Fall_Rise": "Idle",
	&"Land_Front": "Idle",
	&"Land_Backward": "Idle",
	&"Land_Sideways": "Idle",
	&"Land_Front_To_Run": "Fast Run",
	&"Land_Back_To_Run": "Fast Run",
	&"Land_Side_To_Run": "Fast Run",
	&"Idle_Reload": "Idle",
	&"Run_Reload": "Walking",
	&"Airborne_Reload": "dash",
	&"Salute_In": "Idle",
	&"Salute_Loop": "Idle",
	&"Salute_Out": "Idle",
	&"Wall_Run_Up": "dash",
	&"Wall_Run_Right": "dash",
	&"Wall_Run_Down": "dash",
	&"Wall_Jump_Up": "Jumping",
	&"Wall_Jump_Right": "Jumping",
	&"Wall_Jump_Stop": "Jumping",
	&"Wall_Stop_Front": "dash",
	&"Attack_Release_High": "Punching Bag",
	&"Attack_Release_Low": "Punching Bag",
	&"Attack_Poised_High": "Punching Bag",
	&"Attack_Poised_High_Near": "Punching Bag",
	&"Attack_Poised_Low": "Punching Bag",
	&"Attack_Poised_Low_Near": "Punching Bag",
	&"Attack_Grab_Evade": "dash",
	&"Eren_Attack_1": "Punching Bag",
	&"Caught_Eat": "DEATH",
	&"Grab_Above": "DEATH",
	&"Grab_Middle": "DEATH",
	&"Grab_Under": "DEATH",
	&"Grab_Nape": "DEATH",
	&"Grab_Above_Inner": "DEATH",
	&"Grab_Middle_Inner": "DEATH",
	&"Grab_Under_Inner": "DEATH",
	&"Grab_Behind_Above": "DEATH",
	&"Grab_Behind_Middle": "DEATH",
	&"Grab_Behind_Under": "DEATH",
	&"Grab_Low_Side_Inner": "DEATH",
	&"Grab_Low_Side_Outer": "DEATH",
	&"Grab_Low_Front_Outer": "DEATH",
	&"Grab_Low_Front_Inner_Near": "DEATH",
	&"Grabbed_Struggle": "DEATH",
	&"Grabbed_Slash": "Punching Bag",
	&"Grabbed_Freed": "Idle",
	&"Injured_Hand": "DEATH",
	&"Injured_Knee_Fall_Left": "DEATH",
	&"Injured_Knee_Idle_Left": "DEATH",
	&"Injured_Knee_Rise_Left": "DEATH",
}

const TITAN_ALIASES := {
	&"Idle": "Idle",
	&"Run": "Running",
	&"Walk": "Walk",
	&"Walk_New": "Walk",
	&"Jump": "Drop Kick",
	&"Idle_Jump": "Drop Kick",
	&"Run_Jump": "Drop Kick",
	&"Turn_00": "Idle",
	&"Turn_90": "Idle",
	&"Turn_180": "Idle",
	&"Backflip": "Drop Kick",
	&"Spin_Right": "Mma Kick",
	&"Hooked_Both": "Mma Kick",
	&"Hooked_Right": "Mma Kick",
	&"Hooked_Both_Fast": "Mma Kick",
	&"Hooked_Right_Fast": "Mma Kick",
	&"Hooked_Right_Lean": "Mma Kick",
	&"Hooked_Right_Lean_Fast": "Mma Kick",
	&"Hooked_Slide_Mid": "Mma Kick",
	&"Hooked_Slide_Right": "Mma Kick",
	&"Hook_Idle_Both": "Mma Kick",
	&"Hook_Idle_Right": "Mma Kick",
	&"Air_Brake_Full": "Mma Kick",
	&"Air_Brake_Right": "Mma Kick",
	&"Air_Gas": "Mma Kick",
	&"Airborne_Neutral": "Mma Kick",
	&"Airborne_Downward": "Drop Kick",
	&"Airborne_Upward": "Drop Kick",
	&"Burst": "Mma Kick",
	&"Burst_Loop": "Mma Kick",
	&"Burst_Forward": "Mma Kick",
	&"Burst_Forward_Right": "Mma Kick",
	&"Burst_Right": "Mma Kick",
	&"Burst_Back_Right": "Mma Kick",
	&"Hard_Land": "Idle",
	&"Fall_Land": "Idle",
	&"Soft_Land": "Idle",
	&"Fall_Rise": "Idle",
	&"Land_Front": "Idle",
	&"Land_Backward": "Idle",
	&"Land_Sideways": "Idle",
	&"Land_Front_To_Run": "Running",
	&"Land_Back_To_Run": "Running",
	&"Land_Side_To_Run": "Running",
	&"Idle_Reload": "Idle",
	&"Run_Reload": "Walk",
	&"Airborne_Reload": "Mma Kick",
	&"Salute_In": "Idle",
	&"Salute_Loop": "Idle",
	&"Salute_Out": "Idle",
	&"Wall_Run_Up": "Mma Kick",
	&"Wall_Run_Right": "Mma Kick",
	&"Wall_Run_Down": "Mma Kick",
	&"Wall_Jump_Up": "Drop Kick",
	&"Wall_Jump_Right": "Drop Kick",
	&"Wall_Jump_Stop": "Drop Kick",
	&"Wall_Stop_Front": "Mma Kick",
	&"Attack_Release_High": "Boxing 1",
	&"Attack_Release_Low": "Boxing 2",
	&"Attack_Poised_High": "Boxing 1",
	&"Attack_Poised_High_Near": "Boxing 1",
	&"Attack_Poised_Low": "Boxing 2",
	&"Attack_Poised_Low_Near": "Boxing 2",
	&"Attack_Grab_Evade": "Mma Kick",
	&"Eren_Attack_1": "Boxing 1",
	&"Eren_Attack_2": "Boxing 2",
	&"Eren_Attack_3": "Drop Kick",
	&"Eren_Attack_4": "Mma Kick",
	&"Caught_Eat": "Hit To Body",
	&"Grab_Above": "Hit To Body",
	&"Grab_Middle": "Hit To Body",
	&"Grab_Under": "Hit To Body",
	&"Grab_Nape": "Hit To Body",
	&"Grab_Above_Inner": "Hit To Body",
	&"Grab_Middle_Inner": "Hit To Body",
	&"Grab_Under_Inner": "Hit To Body",
	&"Grab_Behind_Above": "Hit To Body",
	&"Grab_Behind_Middle": "Hit To Body",
	&"Grab_Behind_Under": "Hit To Body",
	&"Grab_Low_Side_Inner": "Hit To Body",
	&"Grab_Low_Side_Outer": "Hit To Body",
	&"Grab_Low_Front_Outer": "Hit To Body",
	&"Grab_Low_Front_Inner_Near": "Hit To Body",
	&"Grabbed_Struggle": "Hit To Body",
	&"Grabbed_Slash": "Boxing 1",
	&"Grabbed_Freed": "Idle",
	&"Injured_Hand": "Hit To Body",
	&"Injured_Knee_Fall_Left": "Hit To Body",
	&"Injured_Knee_Idle_Left": "Hit To Body",
	&"Injured_Knee_Rise_Left": "Hit To Body",
}

## Mapas usados en tiempo de ejecución. Los mapas grandes de arriba se dejan
## como referencia, pero Eren no usa ODM y generar ~100 alias por transformación
## provocaba picos de 300 ms. Aquí solo están los estados que realmente puede
## alcanzar Eren; todos siguen apuntando a clips del GLB activo.
const RUNTIME_BASE_ALIASES := {
	&"Idle": "Idle",
	&"Walk": "Walking",
	&"Walk_New": "Walking",
	&"Run": "Fast Run",
	&"Jump": "Jumping",
	&"Idle_Jump": "Jumping",
	&"Run_Jump": "Jumping",
	&"Backflip": "Jumping",
	&"Turn_00": "Idle",
	&"Turn_90": "Idle",
	&"Turn_180": "Idle",
	&"Slide": "dash",
	&"Land_Front": "Idle",
	&"Land_Backward": "Idle",
	&"Land_Sideways": "Idle",
	&"Hard_Land": "Idle",
	&"Fall_Land": "Idle",
	&"Soft_Land": "Idle",
	&"Fall_Rise": "Idle",
	&"Hooked_Both": "dash",
	&"Air_Brake_Full": "dash",
	&"Burst": "dash",
	&"Attack_Release_High": "Punching Bag",
	&"Attack_Release_Low": "Punching Bag",
	&"Attack_Poised_High": "Punching Bag",
	&"Attack_Poised_Low": "Punching Bag",
	&"Eren_Attack_1": "Punching Bag",
	&"Caught_Eat": "DEATH",
	&"Grabbed_Struggle": "DEATH",
	&"Injured_Hand": "DEATH",
	&"Injured_Knee_Idle_Left": "DEATH",
	&"Idle_Reload": "Idle",
	&"Run_Reload": "Walking",
	&"Airborne_Reload": "dash",
	&"Salute_In": "Idle",
	&"Salute_Loop": "Idle",
	&"Salute_Out": "Idle",
}

const RUNTIME_TITAN_ALIASES := {
	&"Idle": "Idle",
	&"Walk": "Walk",
	&"Walk_New": "Walk",
	&"Run": "Running",
	&"Jump": "Drop Kick",
	&"Idle_Jump": "Drop Kick",
	&"Run_Jump": "Drop Kick",
	&"Backflip": "Drop Kick",
	&"Turn_00": "Idle",
	&"Turn_90": "Idle",
	&"Turn_180": "Idle",
	&"Slide": "Mma Kick",
	&"Land_Front": "Idle",
	&"Land_Backward": "Idle",
	&"Land_Sideways": "Idle",
	&"Hard_Land": "Idle",
	&"Fall_Land": "Idle",
	&"Soft_Land": "Idle",
	&"Fall_Rise": "Idle",
	&"Hooked_Both": "Mma Kick",
	&"Air_Brake_Full": "Mma Kick",
	&"Burst": "Mma Kick",
	&"Attack_Release_High": "Boxing 1",
	&"Attack_Release_Low": "Boxing 2",
	&"Attack_Poised_High": "Boxing 1",
	&"Attack_Poised_Low": "Boxing 2",
	&"Eren_Attack_1": "Boxing 1",
	&"Eren_Attack_2": "Boxing 2",
	&"Eren_Attack_3": "Drop Kick",
	&"Eren_Attack_4": "Mma Kick",
	&"Caught_Eat": "Hit To Body",
	&"Grabbed_Struggle": "Hit To Body",
	&"Injured_Hand": "Hit To Body",
	&"Injured_Knee_Idle_Left": "Hit To Body",
	&"Idle_Reload": "Idle",
	&"Run_Reload": "Walk",
	&"Airborne_Reload": "Mma Kick",
	&"Salute_In": "Idle",
	&"Salute_Loop": "Idle",
	&"Salute_Out": "Idle",
}

const HOLD_ALIASES: Array[StringName] = [
	&"Hooked_Both", &"Hooked_Right", &"Hooked_Both_Fast", &"Hooked_Right_Fast",
	&"Hooked_Right_Lean", &"Hooked_Right_Lean_Fast", &"Hooked_Slide_Mid",
	&"Hooked_Slide_Right", &"Hook_Idle_Both", &"Hook_Idle_Right",
	&"Air_Brake_Full", &"Air_Brake_Right", &"Air_Gas", &"Burst", &"Burst_Loop",
	&"Hard_Land", &"Fall_Land", &"Soft_Land", &"Caught_Eat",
	&"Attack_Release_High", &"Attack_Release_Low", &"Jump",
]

const BASE_ATTACK_ALIASES: Array[StringName] = [&"Eren_Attack_1"]
## Clic izquierdo en forma titán.
const TITAN_LIGHT_ATTACK_ALIASES: Array[StringName] = [
	&"Eren_Attack_1", &"Eren_Attack_2",
]
## Clic derecho en forma titán.
const TITAN_HEAVY_ATTACK_ALIASES: Array[StringName] = [
	&"Eren_Attack_3", &"Eren_Attack_4",
]

## Tamaño del titán: los TITAN1/3 del mundo usan scale 9-10.
const TITAN_BODY_SCALE: float = 9.0

## El GLB base trae el esqueleto en metros pero la raíz importada con escala
## 0.01 (Levi/Titán traen centímetros con esa misma raíz). Este factor corrige
## solo el nodo Visual: la cámara y la colisión se quedan en escala humana.
const BASE_GLB_SCALE_FIX: float = 100.0

## Video de transformación: solo el segmento 2:23-2:27 del MP4 original,
## con audio, convertido a Theora porque Godot 4.2 no importa MP4/WebM.
const TRANSFORMATION_VIDEO_PATH := "res://assets/video/eren_transformation.ogv"
const TRANSFORMATION_THEME_PATH := "res://assets/audio/eren_transformation_theme.mp3"
const ROAR_SOUND_PATH := "res://assets/audio/titans/titan_roar_1.wav"
const FX := preload("res://scripts/efectos/titan_fx.gd")

## Rugido de Eren Titán (G en forma titán): detiene a los titanes cercanos.
@export var roar_radius: float = 70.0
@export var roar_duration: float = 5.0
## El Titán Bestia aguanta menos tiempo detenido.
@export var roar_boss_duration_factor: float = 0.5
@export var roar_cooldown: float = 12.0

var _roar_cooldown_left: float = 0.0
var _form: String = "base"
var _transformation_layer: CanvasLayer = null
var _transformation_video: VideoStreamPlayer = null
var _background_music: AudioStreamPlayer = null
var _theme_player: AudioStreamPlayer = null
var _video_paused_background: bool = false
var _clip_aliases: Dictionary = {}
var _visual_scene_path: String = GLB_BASE
var _light_attack_index: int = 0
var _heavy_attack_index: int = 0

# Los clips se toman del AnimationPlayer del Visual ya instanciado. Antes se
# volvía a instanciar el GLB completo por cada clip y eso causaba picos de lag.
var _cached_form_clips: Dictionary = {}
var _cached_form_clip_names: Array[StringName] = []

# Ambos modelos se mantienen instanciados. Cambiar de forma solo alterna
# visibilidad: instanciar el GLB dentro de _switch_form era el pico de lag.
var _visual_nodes: Dictionary = {}
var _animation_players: Dictionary = {}


func _init() -> void:
	_apply_profile("base")


func _ready() -> void:
	# Se capturan los clips antes de que Player._ready añada alias: así no se
	# vuelve a cargar el GLB desde disco.
	_cache_form_animations()
	super._ready()
	# Player._ready deja el Visual a model_scale. Se reaplica el factor del GLB
	# base para que Eren aparezca a tamaño real sin escalar cámara ni colisión.
	_apply_visual_pose()
	_apply_hud_identity()

	# Se registra el Visual base y se prepara el titán una sola vez. Así pulsar
	# H no vuelve a instanciar un GLB de 9 MB.
	_visual_nodes["base"] = get_node_or_null(^"Visual")
	_animation_players["base"] = animation_player
	_prebuild_inactive_visual()
	_setup_transformation_video()


func _physics_process(delta: float) -> void:
	# F en forma titán: guardia (se mantiene pulsada). En forma humana F sigue
	# siendo la asistencia de nuca.
	var want_block := _form == "titan" and not dead and Input.is_action_pressed("assist")
	_set_blocking(want_block and (attack_timer <= 0.0 or _blocking))
	_block_flash_left = maxf(_block_flash_left - delta, 0.0)
	# El padre ya dispara attack() con el clic izquierdo.
	super._physics_process(delta)
	_roar_cooldown_left = maxf(_roar_cooldown_left - delta, 0.0)
	if dead:
		return
	# H alterna entre humano y titán; G solo ruge cuando ya es titán.
	if Input.is_action_just_pressed("eren_transform"):
		toggle_transform()
	elif Input.is_action_just_pressed("roar") and _form == "titan":
		roar()
	if Input.is_action_just_pressed("attack_heavy"):
		heavy_attack()


## Modo historia (Trost): Eren se queda en forma titán; H no le devuelve a la
## forma humana (en ese arco se juega el Eren cadete por separado).
var lock_form: bool = false


## H alterna humano/titán (con vídeo al transformarse). G llama a `roar()`.
func toggle_transform() -> void:
	if dead or (lock_form and _form == "titan"):
		return
	var going_to_titan := _form == "base"
	if going_to_titan:
		_play_transformation_video()
	else:
		_hide_transformation_video()
	_switch_form("titan" if going_to_titan else "base")


## G en forma titán: rugido que inmoviliza a los titanes cercanos. Respeta la
## distancia y reduce el tiempo sobre el jefe, para que no sea absoluto.
func roar() -> void:
	if dead or _form != "titan" or _roar_cooldown_left > 0.0:
		return
	_roar_cooldown_left = roar_cooldown
	_play_roar_sound()
	FX.steam(get_tree(), global_position + Vector3.UP * 2.0, 12.0, 1.8, 2.0)
	var quips := get_node_or_null(^"CharacterQuips")
	if quips != null and quips.has_method("say_text"):
		quips.call("say_text", "eren", "¡RUGIDO!", "", self)
	for titan in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(titan):
			continue
		var t := titan as Node3D
		if t == null:
			continue
		var dead_flag: Variant = t.get("is_dead")
		if dead_flag != null and bool(dead_flag):
			continue
		if global_position.distance_to(t.global_position) > roar_radius:
			continue
		var duration := roar_duration
		var boss_flag: Variant = t.get("is_boss")
		if boss_flag != null and bool(boss_flag):
			duration *= roar_boss_duration_factor
		if t.has_method("freeze"):
			t.call("freeze", duration)
		elif t.has_method("apply_hit_reaction"):
			t.call("apply_hit_reaction", t.global_position - global_position, 1.5)


func _play_roar_sound() -> void:
	var snd := get_node_or_null(^"ErenRoarPlayer") as AudioStreamPlayer3D
	if snd == null and ResourceLoader.exists(ROAR_SOUND_PATH):
		snd = AudioStreamPlayer3D.new()
		snd.name = "ErenRoarPlayer"
		snd.stream = load(ROAR_SOUND_PATH) as AudioStream
		snd.volume_db = -2.0
		snd.max_distance = 140.0
		add_child(snd)
	if snd != null:
		snd.global_position = global_position
		snd.play()


## Crea una capa a pantalla completa para el vídeo de transformación. Se hace
## por código para no depender de escenas extra ni cambiar el HUD de Levi.
func _setup_transformation_video() -> void:
	_background_music = get_node_or_null(^"AudioStreamPlayer") as AudioStreamPlayer
	_theme_player = get_node_or_null(^"TransformationThemePlayer") as AudioStreamPlayer
	if _theme_player == null and ResourceLoader.exists(TRANSFORMATION_THEME_PATH):
		_theme_player = AudioStreamPlayer.new()
		_theme_player.name = "TransformationThemePlayer"
		_theme_player.stream = load(TRANSFORMATION_THEME_PATH) as AudioStream
		add_child(_theme_player)

	if not ResourceLoader.exists(TRANSFORMATION_VIDEO_PATH):
		return

	_transformation_layer = CanvasLayer.new()
	_transformation_layer.name = "TransformationVideoLayer"
	_transformation_layer.layer = 100
	add_child(_transformation_layer)

	_transformation_video = VideoStreamPlayer.new()
	_transformation_video.name = "TransformationVideo"
	_transformation_video.stream = load(TRANSFORMATION_VIDEO_PATH) as VideoStream
	_transformation_video.expand = true
	# El OGV conserva el audio original del fragmento 2:23-2:27.
	_transformation_video.audio_track = 0
	_transformation_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transformation_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transformation_layer.add_child(_transformation_video)
	_transformation_video.finished.connect(_on_transformation_video_finished)
	_transformation_layer.visible = false


func _play_transformation_video() -> void:
	if _transformation_video == null or _transformation_layer == null:
		return
	# En headless no hay decodificador de vídeo; la partida real sí lo tiene.
	if DisplayServer.get_name() == "headless":
		return
	# Se corta la música de fondo para que se escuche el audio del video.
	_video_paused_background = _background_music != null and _background_music.playing
	if _video_paused_background:
		_background_music.stop()
	if _theme_player != null:
		_theme_player.stop()
	_transformation_layer.visible = true
	_transformation_video.stop()
	_transformation_video.play()


func _hide_transformation_video() -> void:
	# Si se interrumpe (volver a base antes del final), `stop()` no emite
	# `finished`: hay que devolver la música que se silenció al empezar.
	# VideoStreamPlayer no expone la propiedad `playing`: hay que preguntar con
	# is_playing(). Usar `.playing` lanzaba "Invalid get index 'playing'" al
	# volver a humano o al terminar el vídeo.
	var interrupted: bool = _transformation_video != null and _transformation_video.is_playing()
	if _transformation_layer != null:
		_transformation_layer.visible = false
	if _transformation_video != null:
		_transformation_video.stop()
	if interrupted:
		_restore_background_after_video()


func _restore_background_after_video() -> void:
	if _video_paused_background and _background_music != null:
		_background_music.play()
	_video_paused_background = false


func _on_transformation_video_finished() -> void:
	_hide_transformation_video()
	# Al terminar el video entra el tema que añadiste.
	if _theme_player != null and DisplayServer.get_name() != "headless":
		_theme_player.play()


func get_form() -> String:
	return _form


# ==========================================
# GUARDIA DE EREN TITÁN (tecla F)
# ==========================================

## Clip de guardia: la pose de boxeo con las dos manos a la altura de la cara.
## El GLB no trae animación de bloqueo; se mide (tests/_measure) que en
## "Boxing 1" a los 2,0 s ambas manos quedan junto a la barbilla.
const BLOCK_CLIP := &"Eren_Block"
const BLOCK_SOURCE_ALIAS := &"Eren_Attack_1"
const BLOCK_POSE_TIME: float = 2.0

## Parte del daño que pasa con la guardia levantada (0,15 = bloquea el 85 %).
@export var block_damage_factor: float = 0.15
## Velocidad máxima andando con la guardia puesta.
@export var block_move_speed: float = 3.0

var _blocking: bool = false
var _block_flash_left: float = 0.0


func is_blocking() -> bool:
	return _blocking


func _set_blocking(value: bool) -> void:
	if value == _blocking:
		return
	_blocking = value
	if _blocking:
		_ensure_block_clip()
		_play_clip(BLOCK_CLIP, true, 1.0)
		var snd := get_node_or_null("/root/AotSound")
		if snd != null:
			snd.call("play", "scabbard_scrape", -10.0, 0.6, 0.05)
	else:
		# Fuerza a la animación de movimiento a elegir de nuevo su clip.
		_current_animation_state = &""


## Crea (una vez por forma) un clip quieto con la pose de guardia, muestreando
## cada pista de "Boxing 1" en BLOCK_POSE_TIME. Con dos claves iguales y bucle
## se mantiene la pose mientras F siga pulsada.
func _ensure_block_clip() -> void:
	if animation_player == null or animation_player.has_animation(BLOCK_CLIP):
		return
	if not animation_player.has_animation(BLOCK_SOURCE_ALIAS):
		return
	var src := animation_player.get_animation(BLOCK_SOURCE_ALIAS)
	var t := minf(BLOCK_POSE_TIME, src.length)
	var clip := Animation.new()
	clip.length = 1.0
	clip.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var value: Variant = null
		match type:
			Animation.TYPE_ROTATION_3D:
				value = src.rotation_track_interpolate(i, t).normalized()
			Animation.TYPE_POSITION_3D:
				value = src.position_track_interpolate(i, t)
			Animation.TYPE_SCALE_3D:
				value = src.scale_track_interpolate(i, t)
			_:
				continue
		var track := clip.add_track(type)
		clip.track_set_path(track, src.track_get_path(i))
		clip.track_insert_key(track, 0.0, value)
		clip.track_insert_key(track, 1.0, value)
	_add_animation(BLOCK_CLIP, clip)


func update_movement_animation(input_direction: Vector2) -> void:
	if _blocking and not dead:
		_ensure_block_clip()
		if animation_player != null and animation_player.has_animation(BLOCK_CLIP):
			if _current_animation_state != BLOCK_CLIP:
				_play_clip(BLOCK_CLIP, true, 1.0)
			return
	super.update_movement_animation(input_direction)


## Con la guardia puesta solo se puede avanzar despacio.
func normal_movement(direction: Vector3, delta: float) -> void:
	super.normal_movement(direction, delta)
	if _blocking:
		var flat := Vector2(velocity.x, velocity.z)
		if flat.length() > block_move_speed:
			flat = flat.normalized() * block_move_speed
			velocity.x = flat.x
			velocity.z = flat.y


## El golpe bloqueado apenas hace daño, no te agarra y hace retroceder al
## titán que lo lanzó.
func take_damage(amount: float, from_grab: bool = false) -> void:
	if _blocking and not dead and amount > 0.0:
		amount *= block_damage_factor
		from_grab = false
		_on_attack_blocked()
	super.take_damage(amount, from_grab)


func _on_attack_blocked() -> void:
	if _block_flash_left > 0.0:
		return
	_block_flash_left = 0.3
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "impact_flesh", 0.0, 0.7, 0.05)
		snd.call("play", "stomp", -6.0, 0.8, 0.05)
	# El titán más cercano rebota contra la guardia.
	var nearest: Node3D = null
	var best := 40.0
	for titan in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(titan) or bool(titan.get("is_dead")):
			continue
		var d := global_position.distance_to((titan as Node3D).global_position)
		if d < best:
			best = d
			nearest = titan
	if nearest != null and nearest.has_method("apply_hit_reaction"):
		nearest.call("apply_hit_reaction", nearest.global_position - global_position, 0.5)


## Clic izquierdo: Boxing 1 / Boxing 2 en titán, Punching Bag en Eren base.
func attack() -> void:
	if _blocking:
		return
	if attack_timer > 0.0:
		return
	var attacks := TITAN_LIGHT_ATTACK_ALIASES if _form == "titan" else BASE_ATTACK_ALIASES
	if not attacks.is_empty():
		attack_release_high_animation = attacks[_light_attack_index % attacks.size()]
		_light_attack_index += 1
	super.attack()


## Clic derecho: Drop Kick / Mma Kick solo en forma titán.
func heavy_attack() -> void:
	if dead or _form != "titan" or attack_timer > 0.0 or _blocking:
		return
	if TITAN_HEAVY_ATTACK_ALIASES.is_empty():
		return
	attack_release_high_animation = TITAN_HEAVY_ATTACK_ALIASES[
		_heavy_attack_index % TITAN_HEAVY_ATTACK_ALIASES.size()
	]
	_heavy_attack_index += 1
	super.attack()


## Los clips de locomoción del titán tienen saltos enormes en la cadera (Y)
## entre el primer y el último key. El desplazamiento ya lo hace el código, así
## que se fija la cadera a la misma posición del Idle en todos los keyframes.
func _prepare_locomotion_clips() -> void:
	super._prepare_locomotion_clips()
	if animation_player == null:
		return
	# Los GLB de Eren traen quaternions sin normalizar: Godot llenaba la
	# consola de "The end quaternion must be normalized" y deformaba huesos.
	for clip_name in animation_player.get_animation_list():
		_normalize_rotation_keys(animation_player.get_animation(clip_name))

	var reference_clip: Animation = null
	if _form == "base":
		# El Idle del GLB base tiene la cadera en +Z: con la escala visual 105
		# eso deja el modelo detrás de la cámara y solo se ve el clip de golpe
		# (Punching Bag, en -Z). Se usa ese clip como referencia visible.
		reference_clip = _get_animation_if_exists(&"Eren_Attack_1")
	if reference_clip == null:
		reference_clip = _get_animation_if_exists(&"Idle")
	if reference_clip == null:
		reference_clip = _get_animation_if_exists(idle_animation)
	if reference_clip == null:
		return
	var reference := _first_hips_position(reference_clip)

	var locomotion_sources: Array[String] = []
	if _form == "titan":
		locomotion_sources = ["Idle", "Walk", "Running"]
	else:
		locomotion_sources = ["Idle", "Walking", "Fast Run"]
	# Los saltos también tienen root motion: sin normalizar, la cadera del
	# clip de salto se separa ~7 m de la cámara (base) y el modelo desaparece.
	var jump_sources: Array[String] = ["Jumping", "Drop Kick"]

	var clip_names: Array[StringName] = [
		idle_animation, walk_animation, run_animation, slide_animation,
		jump_animation,
	]
	for alias in _clip_aliases.keys():
		var alias_name := alias as StringName
		var source := String(_clip_aliases[alias])
		if locomotion_sources.has(source) or jump_sources.has(source):
			clip_names.append(alias_name)

	var normalized: Dictionary = {}
	for clip_name in clip_names:
		if clip_name == &"" or normalized.has(clip_name):
			continue
		normalized[clip_name] = true
		var clip := _get_animation_if_exists(clip_name)
		if clip != null:
			_normalize_hips_position(clip, reference)


func _normalize_rotation_keys(clip: Animation) -> void:
	if clip == null or clip.has_meta("quats_normalized"):
		return
	clip.set_meta("quats_normalized", true)
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		for i in clip.track_get_key_count(t):
			var q: Quaternion = clip.track_get_key_value(t, i)
			if q.length_squared() < 0.000001:
				clip.track_set_key_value(t, i, Quaternion.IDENTITY)
			elif absf(q.length_squared() - 1.0) > 0.00001:
				clip.track_set_key_value(t, i, q.normalized())


func _get_animation_if_exists(clip_name: StringName) -> Animation:
	if (clip_name == &"" or animation_player == null
			or not animation_player.has_animation(clip_name)):
		return null
	return animation_player.get_animation(clip_name)


func _first_hips_position(clip: Animation) -> Vector3:
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).contains("Hips"):
			continue
		if clip.track_get_key_count(t) > 0:
			return clip.track_get_key_value(t, 0)
	return Vector3.ZERO


func _normalize_hips_position(clip: Animation, reference: Vector3) -> void:
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).contains("Hips"):
			continue
		for i in clip.track_get_key_count(t):
			clip.track_set_key_value(t, i, reference)


func _apply_profile(form: String) -> void:
	_form = form
	var is_titan := form == "titan"
	var glb := GLB_TITAN if is_titan else GLB_BASE
	_visual_scene_path = glb

	original_animation_glb = glb
	idle_animation_path = glb
	walk_animation_path = glb
	run_animation_path = glb
	jump_animation_path = glb
	slide_animation_path = glb
	air_action_animation_path = glb
	land_animation_path = glb
	death_animation_path = glb
	attack_animation_path = glb

	model_scale = TITAN_BODY_SCALE if is_titan else 1.05
	attack_damage_override = 35.0
	# El titán golpea más alto y con un volumen mayor; si se dejan los valores
	# humanos el puño queda a la altura de los tobillos y no toca hitboxes.
	attack_reach = 6.0 if is_titan else 4.0
	attack_radius = 3.0 if is_titan else 2.0
	attack_hit_height = TITAN_BODY_SCALE if is_titan else 1.0
	_light_attack_index = 0
	_heavy_attack_index = 0
	var attacks := TITAN_LIGHT_ATTACK_ALIASES if is_titan else BASE_ATTACK_ALIASES
	if not attacks.is_empty():
		attack_release_high_animation = attacks[0]

	_clip_aliases = (RUNTIME_TITAN_ALIASES if is_titan else RUNTIME_BASE_ALIASES).duplicate(true)


func _switch_form(form: String) -> void:
	if form == _form and animation_player != null:
		return

	var previous_form := _form
	_apply_profile(form)
	if not _visual_nodes.has(form):
		_prebuild_form_visual(form)
	if not _visual_nodes.has(form) or not _animation_players.has(form):
		push_error("ErenPlayer: no se pudo preparar la forma %s" % form)
		return

	var old_visual := visual
	if old_visual != null and is_instance_valid(old_visual):
		old_visual.visible = false
		var old_ap := _animation_players.get(previous_form) as AnimationPlayer
		if old_ap != null:
			old_ap.stop()

	# No arrastrar estados del controlador base (recarga, slide, gancho,
	# override de animación) de una forma a la otra.
	_reset_transient_state()
	visual = _visual_nodes[form] as Node3D
	visual.visible = true
	animation_player = _animation_players[form] as AnimationPlayer
	_apply_visual_pose()
	_apply_body_scaling()

	if animation_player != null:
		animation_player.play(idle_animation)


## Prepara el modelo que todavía no está en pantalla. Se llama al entrar en
## _ready (para el titán) y como respaldo si alguna forma no se pudo preparar.
func _prebuild_inactive_visual() -> void:
	if not _visual_nodes.has("titan"):
		_prebuild_form_visual("titan")


func _prebuild_form_visual(form: String) -> void:
	var glb := GLB_TITAN if form == "titan" else GLB_BASE
	var packed := load(glb) as PackedScene
	if packed == null:
		push_error("ErenPlayer: no se pudo cargar %s" % glb)
		return

	var instance := packed.instantiate()
	instance.name = "VisualTitan" if form == "titan" else "VisualBase"
	instance.visible = false
	add_child(instance)

	var form_ap := _find_animation_player_recursive(instance)
	if form_ap == null:
		push_error("ErenPlayer: GLB sin AnimationPlayer: %s" % glb)
		instance.queue_free()
		return

	_visual_nodes[form] = instance
	_animation_players[form] = form_ap
	_setup_form_animations(form, form_ap, instance)


## Configura la librería de una forma sin alterar el estado de la otra. Los
## clips se cachean antes de limpiar la librería para no reabrir el GLB.
func _setup_form_animations(form: String, form_ap: AnimationPlayer, form_visual: Node3D) -> void:
	var saved_ap := animation_player
	var saved_visual := visual
	var saved_aliases := _clip_aliases.duplicate(true)
	var saved_form := _form

	animation_player = form_ap
	visual = form_visual
	_form = form
	_clip_aliases = (RUNTIME_TITAN_ALIASES if form == "titan" else RUNTIME_BASE_ALIASES).duplicate(true)

	_cache_form_animations()
	animation_player.playback_default_blend_time = 0.15
	_clear_animation_library()
	_load_external_animations()
	_prepare_locomotion_clips()
	animation_player.stop()

	animation_player = saved_ap
	visual = saved_visual
	_clip_aliases = saved_aliases
	_form = saved_form


func _apply_visual_pose() -> void:
	if visual == null:
		return
	visual.rotation.y = deg_to_rad(visual_yaw_offset)
	visual.rotation.x = deg_to_rad(model_rotation_offset_degrees.x)
	visual.rotation.z = deg_to_rad(model_rotation_offset_degrees.z)
	visual.position = model_position_offset
	visual.scale = Vector3.ONE * _visual_scale()


## Al transformarse, el cuerpo pasa al tamaño de los titanes del mundo y la
## cámara/colisión se alejan para que no quede dentro del modelo gigante.
func _apply_body_scaling() -> void:
	if visual != null:
		visual.scale = Vector3.ONE * _visual_scale()

	var distance_scale := model_scale
	var height_scale := model_scale
	if _form == "titan":
		distance_scale *= TITAN_CAMERA_DISTANCE_FACTOR
		height_scale *= TITAN_CAMERA_HEIGHT_FACTOR

	if camera_pivot != null:
		camera_pivot.position = Vector3(0.0, camera_height * height_scale, 0.0)
	if camera != null:
		camera.position = Vector3(0.0, 0.0, camera_distance * distance_scale)
	if _third_person_rig != null:
		_third_person_rig.set("distance_from_pivot", camera_distance * distance_scale)

	var collision := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if collision != null and collision.shape is CapsuleShape3D:
		var capsule := collision.shape as CapsuleShape3D
		if _form == "titan":
			# Medido sobre el modelo animado: Eren Titan mide ~15 m y su torso
			# ~5 m de ancho. La cápsula humana x9 (18 m x 3,8 m de radio)
			# sobresalía 3 m por encima de la cabeza y chocaba antes de tiempo.
			capsule.radius = TITAN_CAPSULE_RADIUS
			capsule.height = TITAN_CAPSULE_HEIGHT
			collision.position = Vector3(0.0, TITAN_CAPSULE_HEIGHT * 0.5, 0.0)
		else:
			capsule.radius = 0.42
			capsule.height = 2.0
			collision.position = Vector3(0.0, 1.0, 0.0)


const TITAN_CAPSULE_RADIUS: float = 2.5
const TITAN_CAPSULE_HEIGHT: float = 15.0


## La cámara del titán se acerca respecto al escalado 9x literal (36 m a ~22 m).
const TITAN_CAMERA_DISTANCE_FACTOR: float = 0.62
const TITAN_CAMERA_HEIGHT_FACTOR: float = 0.9

## Identidad del HUD. El Eren transformable usa el retrato adulto; el cadete
## `eren_jaeger` usa EREN CHILD CHARACTER en el roster arcade.
@export var hud_character_name: String = "EREN JAEGER"
@export var hud_portrait_path: String = "res://assets/ui/retratos/EREN CHARACTER.jpg"

const HUD_PORTRAIT_CANDIDATES: Array[String] = [
	"res://assets/ui/retratos/EREN CHARACTER.jpg",
	"res://assets/ui/retratos/EREN CHARACTER.png",
	"res://assets/ui/retratos/EREN BASE.jpg",
	"res://assets/ui/retratos/EREN BASE.png",
]

## Escala aplicada únicamente al modelo visible. En base se compensa el GLB
## importado a 0.01; en titán se usa tal cual (model_scale = 9).
func _visual_scale() -> float:
	return model_scale * (BASE_GLB_SCALE_FIX if _form == "base" else 1.0)


## Cambia el nombre del HUD y deja el retrato apuntado a Eren. Si el usuario
## coloca su imagen en una de las rutas candidatas, se carga sola al entrar.
func _apply_hud_identity() -> void:
	if not show_health_hud:
		return
	var hud := get_node_or_null(^"HUD")
	if hud == null:
		return

	var name_label := hud.find_child("NameLabel", true, false) as Label
	if name_label != null:
		name_label.text = hud_character_name

	var portrait := hud.find_child("Portrait", true, false) as TextureRect
	if portrait == null:
		return

	var paths: Array[String] = [hud_portrait_path]
	paths.append_array(HUD_PORTRAIT_CANDIDATES)
	for path in paths:
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var texture := load(path) as Texture2D
		if texture != null:
			portrait.texture = texture
			return
	portrait.texture = null


## Guarda solo los clips del GLB que realmente se usan en esta forma. Se llama
## antes de limpiar la librería, tanto al entrar en _ready como al transformar.
func _cache_form_animations() -> void:
	_cached_form_clips.clear()
	_cached_form_clip_names.clear()
	if animation_player == null:
		return

	var wanted: Dictionary = {}
	for source in _clip_aliases.values():
		wanted[String(source)] = true

	for clip_name in animation_player.get_animation_list():
		if not wanted.has(String(clip_name)):
			continue
		var clip := animation_player.get_animation(clip_name)
		if clip == null:
			continue
		_cached_form_clips[clip_name] = clip.duplicate()
		_cached_form_clip_names.append(clip_name)

	# Respaldo por si el GLB cambió y no aparece ninguno de los esperados.
	if _cached_form_clips.is_empty():
		var names := animation_player.get_animation_list()
		if not names.is_empty():
			var first_name := names[0]
			var first_clip := animation_player.get_animation(first_name)
			if first_clip != null:
				_cached_form_clips[first_name] = first_clip.duplicate()
				_cached_form_clip_names.append(first_name)


## Igual que la base, pero sin volver a instanciar el GLB: se duplica el clip
## cacheado y se re-apunta al Skeleton3D del Visual actual.
func _load_animation_from_glb(_path: String, preferred_clip: String = "") -> Animation:
	if _cached_form_clips.is_empty():
		return null

	var source_name := StringName(preferred_clip)
	if preferred_clip.is_empty() or not _cached_form_clips.has(source_name):
		if _cached_form_clip_names.is_empty():
			return null
		source_name = _closest_form_clip(preferred_clip)

	var clip := (_cached_form_clips[source_name] as Animation).duplicate() as Animation
	if clip == null:
		return null
	_retarget_animation(clip)
	return clip


## El GLB de Eren no trae todos los clips del de Levi. Antes, si faltaba uno se
## usaba el PRIMERO del archivo (DEATH): Eren "moría" al aterrizar o deslizarse.
## Ahora se busca el clip más parecido por tipo de acción.
func _closest_form_clip(preferred: String) -> StringName:
	var p := preferred.to_lower()
	var wanted: Array = []
	if p.contains("land") or p.contains("rise"):
		wanted = ["land", "idle"]
	elif p.contains("dash") or p.contains("slide"):
		wanted = ["slide", "dash", "run"]
	elif p.contains("loop") or p.contains("fall"):
		wanted = ["fall", "jump"]
	elif p.contains("death") or p.contains("die"):
		wanted = ["death", "hit", "fall"]
	elif p.contains("attack") or p.contains("punch"):
		wanted = ["attack", "punch"]
	else:
		wanted = ["idle"]
	for w: String in wanted:
		for n in _cached_form_clip_names:
			if String(n).to_lower().contains(w):
				return n
	for n in _cached_form_clip_names:
		if String(n).to_lower().contains("idle"):
			return n
	return _cached_form_clip_names[0]


func _clear_animation_library() -> void:
	if animation_player == null:
		return
	for lib_name in animation_player.get_animation_library_list():
		animation_player.remove_animation_library(lib_name)


## Igual que Player._load_external_animations, pero eligiendo clips del GLB
## activo (base o titán) en lugar de los alias fijos de Levi.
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
	var preferred := {
		idle_animation: String(_clip_aliases.get(&"Idle", "")),
		walk_animation: String(_clip_aliases.get(&"Walk", "")),
		run_animation: String(_clip_aliases.get(&"Run", "")),
		jump_animation: String(_clip_aliases.get(&"Jump", "")),
		air_action_animation: String(_clip_aliases.get(&"Hooked_Both", "")),
		hard_land_animation: String(_clip_aliases.get(&"Hard_Land", "")),
		fall_land_animation: String(_clip_aliases.get(&"Fall_Land", "")),
		caught_eat_animation: String(_clip_aliases.get(&"Caught_Eat", "")),
	}

	if attack_animation_path != "" and not animation_player.has_animation(left_attack_animation):
		clips[left_attack_animation] = attack_animation_path
		preferred[left_attack_animation] = String(_clip_aliases.get(&"Attack_Release_High", ""))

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
		_flatten_hips_horizontal(clip)
		if clip_name in [jump_animation, left_attack_animation, right_attack_animation,
				land_animation, death_animation, air_action_animation]:
			clip.loop_mode = Animation.LOOP_NONE
		else:
			clip.loop_mode = Animation.LOOP_LINEAR
		clip.resource_name = String(clip_name)
		_add_animation(clip_name, clip)

	_load_original_animation_aliases()
	_register_attack_alias_from_scene_clip()
	_load_character_specific_animations()


## Alias con los nombres del controlador original, pero apuntando a los clips
## reales del GLB de Eren base o Eren Titan.
func _load_original_animation_aliases() -> void:
	if not use_original_animation_states or animation_player == null:
		return
	if _cached_form_clips.is_empty():
		return

	for alias in _clip_aliases.keys():
		var alias_name := alias as StringName
		if animation_player.has_animation(alias_name):
			continue
		var source_name := StringName(String(_clip_aliases[alias]))
		if not _cached_form_clips.has(source_name):
			continue
		var clip := (_cached_form_clips[source_name] as Animation).duplicate() as Animation
		if clip == null:
			continue
		_retarget_animation(clip)
		_flatten_hips_horizontal(clip)
		clip.loop_mode = Animation.LOOP_NONE if HOLD_ALIASES.has(alias_name) else Animation.LOOP_LINEAR
		clip.resource_name = String(alias_name)
		_add_animation(alias_name, clip)


# ==========================================
# EREN SIN ODM
# ==========================================
# El controlador base sigue gestionando movimiento, cámara y daño, pero Eren
# no tiene ganchos, gas, espadas ni equipo ODM. Estos overrides cortan todas
# las entradas y la creación de nodos relacionados.

func _setup_attachments() -> void:
	pass


func _create_hook_lines() -> void:
	pass


func _setup_grappling_hook_addon() -> void:
	pass


func _setup_odm_audio() -> void:
	pass


func update_grapples(_delta: float) -> void:
	pass


func _update_nape_burst(_delta: float) -> void:
	pass


func update_hook_lines() -> void:
	pass


func reload() -> void:
	pass


func salute() -> void:
	pass


func _hook_split() -> void:
	pass


func _apply_vertical_burst() -> void:
	pass


## Salto normal: sin doble salto a gas ni impulsos de ODM.
func _handle_jump_press() -> void:
	if sliding or dead or not is_on_floor():
		return
	var base := original_run_jump if aot_velocity_xz > 0.1 else original_idle_jump
	_aot_jump_impulse(base)
	aot_animator.is_jumping = true

extends CharacterBody3D

# ==========================================
# CONFIGURACIÓN
# ==========================================

## Vida del titán: 150 puntos.
@export var max_health: float = 150.0
@export var attack_damage: float = 30.0

@export_group("Movimiento")
@export var walk_speed: float = 2.4
@export var run_speed: float = 6.5
## A partir de esta distancia el titán corre en vez de caminar.
@export var run_distance: float = 9.0
@export var turn_speed: float = 5.0
@export var gravity: float = 18.0

@export_group("Agresividad ante Eren Titan")
## Cuando el jugador se transforma en Eren Titan, los titanes aceleran, giran
## antes y atacan más seguido. Se aplica como multiplicador sobre los valores
## de cada IA (incluida la rabia del Titan 1), no sobrescribiéndolos.
@export var eren_titan_speed_multiplier: float = 1.25
@export var eren_titan_turn_multiplier: float = 1.35
@export var eren_titan_range_multiplier: float = 1.20
@export var eren_titan_cooldown_multiplier: float = 0.65
@export var eren_titan_attack_animation_multiplier: float = 1.15

@export_group("Esquiva")
## Esquiva árboles y muros al perseguir al jugador en lugar de empujarlos de frente.
@export var avoid_obstacles: bool = true
## Tiempo que rodea hacia un lado cuando se queda trabado (troncos, esquinas,
## otro titán). Se mantiene corto para que el giro no parezca un "retorno".
@export var unstick_time: float = 0.5
## Distancia a la que el titán empieza a esquivar troncos, muros y otros titanes.
@export var obstacle_look_ahead: float = 22.0
## Margen extra para no pegarse a los obstáculos al rodearlos.
@export var obstacle_side_margin: float = 7.0
## Cada cuánto se recalculan los sensores de obstáculos. Antes se lanzaban
## 21 rayos POR FRAME y por titán; ahora 6 rayos 10 veces por segundo.
@export var steer_interval: float = 0.1
## Frecuencia a la que se recolocan hitboxes y coliders de brazos siguiendo
## la animación. 30 Hz es suficiente para la nuca y reduce el coste por frame.
@export var hitbox_update_fps: float = 30.0

@export_group("Colisión")
## Ajusta automáticamente la cápsula corporal al modelo al iniciar.
## Desactívalo si quieres editar la CollisionShape3D manualmente en la escena.
@export var auto_fit_body_collider: bool = true
## Capas de colisión físicas del titán (por defecto: capa de titanes).
@export_flags_3d_physics var titan_collision_layer: int = 8
## Máscaras de colisión físicas del titán (por defecto: mundo + titanes).
## El jugador vive en la capa 2 y NO está en esta máscara a propósito: si la
## cápsula gigante del titán choca con la del jugador, la trata como una rampa
## y acaba subiéndose encima de su cabeza.
@export_flags_3d_physics var titan_collision_mask: int = 9
## Colliders secundarios para que brazos y hombros no atraviesen los árboles.
@export var add_arm_colliders: bool = true
## Capa exclusiva del cuerpo que bloquea al jugador (bit 16). El titán NO la
## ve en su máscara, así que no intenta subirse encima del jugador.
@export_flags_3d_physics var player_block_layer: int = 16
## El bloqueador llega hasta el pecho/hombros; la nuca queda por encima para
## que el jugador tenga que rodear y subir hasta ella.
@export var player_block_height_ratio: float = 0.72

@export_group("Comportamiento del boss")
## El boss se queda observando hasta que muere uno de los otros dos titanes.
@export var is_boss: bool = false

@export_group("Sonido")
## Usa los clips WAV extraídos del juego original en vez de los sonidos de escena.
@export var use_original_sounds: bool = true
## Reproductores editables en la escena (si existen se usan; si no, se crean).
@export var steps_player_path: NodePath = ^"TitanSound_Steps"
@export var bite_player_path: NodePath = ^"TitanSound_Bite"
@export var roar_player_path: NodePath = ^"TitanSound_Roar"
@export var death_player_path: NodePath = ^"TitanSound_Death"
@export var walk_step_sound: AudioStream
@export var run_step_sound: AudioStream
@export var bite_sound: AudioStream
@export var roar_sound: AudioStream
@export var death_sound: AudioStream
@export var walk_step_interval: float = 0.72
@export var run_step_interval: float = 0.42
## Alcance de los sonidos en metros del mundo (los titanes miden 15-20 m).
@export var sound_distance: float = 160.0
## Distancia a la que el volumen empieza a caer (AudioStreamPlayer3D.unit_size).
@export var sound_unit_size: float = 22.0
## Volumen de la voz (gemidos, rugidos, dolor, muerte).
@export var voice_volume_db: float = 4.0
## Volumen de las pisadas.
@export var step_volume_db: float = 2.0
## 0 = tono automático según el tamaño (el boss suena más grave).
@export var voice_pitch: float = 0.0
## Rango de segundos entre gemidos guturales.
@export var groan_interval_min: float = 6.0
@export var groan_interval_max: float = 13.0
## Distancia a la que el titán ruge al detectar al jugador.
@export var spot_distance: float = 75.0
## Distancia a la que se oye su respiración pesada.
@export var breath_distance: float = 35.0
## Tiempo mínimo entre gruñidos de dolor.
@export var hurt_sound_cooldown: float = 0.8

@export_group("Combate")
@export var attack_range: float = 4.0
## Tiempo mínimo entre ataques (se cuenta desde que empieza el ataque).
@export var attack_cooldown: float = 1.8
## El clip de ataque se acelera para que no sea tan lento.
@export var attack_animation_speed: float = 1.6
## Momento del clip (0-1) en el que el golpe hace daño.
@export var attack_hit_moment: float = 0.45

@export_group("Hitboxes")
## Ancla las hitboxes (cabeza, nuca, torso, brazos, piernas) a los huesos del
## esqueleto para que sigan las animaciones. Se calcula el offset contra la
## pose de reposo, que es la pose con la que están colocadas en la escena.
@export var attach_hitboxes_to_bones: bool = true
## Reconstruye cada hitbox a partir de los vértices skinneados del modelo. Los
## modelos nuevos tienen proporciones distintas a los de cuando se crearon las
## cajas de `scenes/hitboxes`, así que esas cajas ya no coincidían con la malla.
@export var rebuild_hitboxes_from_model: bool = true
## Margen sobre la caja calculada (1.0 = ajustada justo a los vértices).
@export_range(1.0, 2.0, 0.01) var hitbox_fit_margin: float = 1.08

@export_group("Animaciones")
## Librería con los clips que comparten todos los titanes (correr y atacar).
@export var shared_animation_library: AnimationLibrary = null
@export var idle_animation: StringName = &""
@export var walk_animation: StringName = &""
## Se conserva por compatibilidad, pero los titanes nuevos solo tienen clip de
## caminar: la persecución acelera ese mismo clip en lugar de usar otro.
@export var run_animation: StringName = &""
@export var attack_animation: StringName = &""
@export var death_animation: StringName = &""
## Algunos GLB exportan cada clip sobre una armadura distinta y dejan Idle/
## Walking como poses estáticas. Con esta escena se copian esos clips desde
## otro titán Mixamo y se reapuntan a la armadura visible.
@export var fallback_animation_scene: PackedScene = null
@export var fallback_animation_names: PackedStringArray = PackedStringArray()
## Ajusta la altura de la cadera de los clips prestados (titanes 3-8).
@export var fallback_fix_hips: bool = false
## Ajusta la velocidad de los clips de caminar/correr a la velocidad real del
## titán para que los pies no patinen.
@export var sync_locomotion_speed: bool = true
## Velocidad natural de la zancada de cada clip, en unidades del MODELO por
## segundo (se multiplica por la escala del titán en el mundo).
## Se mide una vez con `tests/_measure_clips.gd`; 0 = no sincronizar ese clip.
## TITAN1: caminar 0.58 · correr 1.52
@export var walk_clip_speed: float = 0.0
@export var run_clip_speed: float = 0.0
@export var min_clip_speed_scale: float = 0.25
@export var max_clip_speed_scale: float = 2.0

# ==========================================
# NODOS
# ==========================================

@onready var animation_player: AnimationPlayer = _find_animation_player()
@onready var hitboxes: Node3D = get_node_or_null(^"Hitboxes")
@onready var body_collider: CollisionShape3D = get_node_or_null(^"CollisionShape3D")
## Autoload resuelto una vez: los pasos de varios titanes lo buscaban por ruta
## cada vez que sonaban.
@onready var _aot_sound_node: Node = get_node_or_null("/root/AotSound")

# ==========================================
# VARIABLES
# ==========================================

var current_health: float = 150.0
var player: Node3D = null
var is_dead: bool = false

var _attack_cooldown_left: float = 0.0
var _attack_time_left: float = 0.0
var _attack_hit_delay: float = 0.0
var _attack_hit_pending: bool = false

var _health_label: Label3D = null
## Barra de vida 3D del addon progress_bar_3d (flotando sobre la nuca).
var _health_bar_3d: Node = null
var _step_timer: float = 0.0
## True cuando el clip de locomoción se está acelerando/frenando para cuadrar
## la zancada (entonces los pasos suenan al ritmo real del clip).
var _locomotion_synced: bool = false
var _roar_timer: float = 0.0
var _sound_players: Dictionary = {}

var _avoid_time_left: float = 0.0
var _avoid_sign: float = 1.0
var _stuck_time: float = 0.0

## Rendimiento: el grupo de titanes se consulta 2 veces por segundo, no en
## cada frame, y el rumbo elegido se reutiliza entre recálculos.
var _titan_cache: Array[Node] = []
var _titan_cache_left: float = 0.0
var _steer_dir: Vector3 = Vector3.ZERO
var _steer_left: float = 0.0
var _hitbox_update_left: float = 0.0
var _hitbox_root_inverse: Transform3D = Transform3D.IDENTITY

## El boss no ataca ni persigue mientras sigan vivos los otros dos titanes.
var _boss_awake: bool = false
## Se recalcula una vez por frame: true mientras el jugador sea Eren Titan.
var _aggro_active: bool = false

## Capa física de las hitboxes (3ª capa = valor 4). El jugador ataca esta capa.
const HITBOX_LAYER: int = 4
## Capa de render de la vida flotante (la cámara normal ve todas las capas).
const HUD_LAYER: int = 1 << 19
const SHARED_LIBRARY_PATH := "res://assets/animations/titan_shared.tres"

## Hitbox de la escena -> hueso del esqueleto del titán.
const HITBOX_BONE_MAP := {
	"Head": "Head",
	"Nape": "Head",
	"Neck": "Neck",
	"Chest": "Spine2",
	"Abdomen": "Spine1",
	"Pelvis": "Hips",
	"UpperArmL": "LeftArm",
	"UpperArmR": "RightArm",
	"ForearmL": "LeftForeArm",
	"ForearmR": "RightForeArm",
	"HandL": "LeftHand",
	"HandR": "RightHand",
	"ThighL": "LeftUpLeg",
	"ThighR": "RightUpLeg",
	"ShinL": "LeftLeg",
	"ShinR": "RightLeg",
	"FootL": "LeftFoot",
	"FootR": "RightFoot",
}

## Daño por zona. Se conservan los valores de las escenas de hitboxes para no
## cambiar el balance del juego (la nuca sigue siendo un insta-kill).
const HITBOX_ZONE_DAMAGE := {
	"Head": 15.0,
	"Nape": 0.0,
	"Neck": 10.0,
	"Chest": 5.0,
	"Abdomen": 5.0,
	"Pelvis": 5.0,
	"UpperArmL": 5.0,
	"UpperArmR": 5.0,
	"ForearmL": 5.0,
	"ForearmR": 5.0,
	"HandL": 5.0,
	## Coincide con el metadata de las tres escenas de hitboxes (5, no 10).
	"HandR": 5.0,
	"ThighL": 10.0,
	"ThighR": 10.0,
	"ShinL": 10.0,
	"ShinR": 10.0,
	"FootL": 10.0,
	"FootR": 10.0,
}

## Cada entrada: { "area": Area3D, "bone": int, "offset": Transform3D }
var _hitbox_anchors: Array[Dictionary] = []
## Offsets calculados al reconstruir las hitboxes desde el modelo. Se guardan
## aquí para no depender de `global_transform` durante `_ready` (la escala del
## nodo instanciado todavía no se ha propagado).
var _rebuilt_hitbox_offsets: Dictionary = {}
var _titan_skeleton: Skeleton3D = null
## La caja del modelo skinneado solo se mide una vez (son ~15-20k vértices).
var _cached_model_aabb: AABB = AABB()
var _cached_model_aabb_valid: bool = false
## Colliders secundarios que siguen a los brazos/hombros: la cápsula del torso
## no cubre toda la envergadura y los brazos atravesaban los troncos.
var _arm_colliders: Array[Dictionary] = []
## Cuerpo independiente en otra capa para que el jugador choque con el titán
## sin que el titán trate al jugador como una rampa.
var _block_body: AnimatableBody3D = null


func _find_animation_player() -> AnimationPlayer:
	if has_node(^"base_basic_pbr"):
		var ap = get_node(^"base_basic_pbr").find_child("AnimationPlayer", true, false)
		if ap is AnimationPlayer:
			return ap
	return find_child("AnimationPlayer", true, false)


func _ready() -> void:
	current_health = max_health
	velocity = Vector3.ZERO
	add_to_group("titan")

	var players := get_tree().get_nodes_in_group("Player")
	if players.size() > 0:
		player = players[0]
	else:
		print("ADVERTENCIA: El titán no encuentra al jugador en el grupo 'Player'.")

	_titan_skeleton = _find_visible_skeleton()
	_expand_skinned_mesh_aabbs()
	_setup_animations()
	_setup_body_collision()
	_rebuild_hitboxes_from_model()
	_setup_hitbox_anchors()
	_setup_titan_audio()
	_create_health_label()
	_play_idle()


# ==========================================
# ANIMACIONES
# ==========================================

func _setup_animations() -> void:
	if animation_player == null:
		return

	# Los titanes nuevos traen Idle/Walking/Attack/Death propios. NO cargar
	# tit_shared.tres automáticamente: inyectaba titan_run y titan_attack de
	# modelos antiguos con proporciones distintas y deformaba el esqueleto.
	if shared_animation_library:
		_merge_shared_library(shared_animation_library)

	# Sustituye Idle/Walking/Death estáticos por los de otro GLB del mismo set.
	_borrow_missing_animations()

	animation_player.playback_default_blend_time = 0.2
	# Sin mezclar con la pose de reposo de los huesos que falten en un clip:
	# los GLB traen reposos sin normalizar y Godot avisaba "The end quaternion
	# must be normalized" al cambiar de animación.
	animation_player.deterministic = false

	# Los GLB exportan algunos quaternions sin normalizar, lo que hace que
	# Godot escupa "The end quaternion must be normalized" y deforme huesos.
	for clip_name in animation_player.get_animation_list():
		_normalize_clip_quaternions(animation_player.get_animation(clip_name))

	# Los GLB con varias armaduras (TITAN1 trae 5 esqueletos) dejan pistas que
	# animan esqueletos vacíos. Se quitan para que no peleen con el visible.
	_strip_foreign_skeleton_tracks()

	# Los clips de caminar/correr traen ROOT MOTION en la cadera. Como el titán
	# se mueve por código (move_and_slide), ese desplazamiento hacía que la malla
	# se adelantara ~11 m del cuerpo de colisión y al repetir el clip saltara
	# hacia atrás. Se anula en TODOS los ejes con variación grande.
	for clip_name in [idle_animation, walk_animation, run_animation, attack_animation]:
		_prepare_locomotion_clip(clip_name)

	if death_animation != &"" and animation_player.has_animation(death_animation):
		animation_player.get_animation(death_animation).loop_mode = Animation.LOOP_NONE


func _merge_shared_library(library: AnimationLibrary) -> void:
	# get_animation_library() imprime un ERROR si la librería no existe.
	var default_lib: AnimationLibrary = animation_player.get_animation_library(&"") if animation_player.has_animation_library(&"") else null
	if default_lib == null:
		default_lib = AnimationLibrary.new()
		animation_player.add_animation_library(&"", default_lib)

	for anim_name in library.get_animation_list():
		if not default_lib.has_animation(anim_name):
			default_lib.add_animation(anim_name, library.get_animation(anim_name))


## Esqueleto que realmente mueve la malla visible (los GLB con varias
## armaduras dejan las demás vacías).
func _find_visible_skeleton() -> Skeleton3D:
	for node in find_children("*", "MeshInstance3D", true, false):
		var parent := node.get_parent()
		while parent != null:
			if parent is Skeleton3D:
				return parent as Skeleton3D
			parent = parent.get_parent()
	return find_child("Skeleton3D", true, false) as Skeleton3D


## Copia clips de otra escena de titán cuando el GLB propio los dejó como una
## pose con una sola clave (algunos exportadores separan cada animación en una
## armadura distinta y la malla solo cuelga de la primera).
func _borrow_missing_animations() -> void:
	if fallback_animation_scene == null or animation_player == null:
		return

	var template: Node = fallback_animation_scene.instantiate()
	var source_player := template.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if source_player == null:
		template.free()
		return

	var skeleton_path := _skeleton_track_path()
	# get_animation_library() imprime un ERROR si la librería no existe.
	var library: AnimationLibrary = animation_player.get_animation_library(&"") if animation_player.has_animation_library(&"") else null
	if library == null:
		library = AnimationLibrary.new()
		animation_player.add_animation_library(&"", library)

	for anim_name in fallback_animation_names:
		var clip_id := StringName(anim_name)
		if not source_player.has_animation(clip_id):
			continue
		if animation_player.has_animation(clip_id) \
				and not _clip_is_static(animation_player.get_animation(clip_id)):
			continue

		var clip := source_player.get_animation(clip_id).duplicate() as Animation
		clip.resource_name = anim_name
		_retarget_clip(clip, skeleton_path)
		if fallback_fix_hips:
			_fix_borrowed_hips(clip, template)
		if library.has_animation(clip_id):
			library.remove_animation(clip_id)
		library.add_animation(clip_id, clip)

	template.free()


## Corrige la altura de la cadera de un clip prestado: cada modelo tiene la
## cadera a otra altura en reposo y, sin esto, el titán flotaba o se hundía.
func _fix_borrowed_hips(clip: Animation, template: Node) -> void:
	var src := template.find_child("Skeleton3D", true, false) as Skeleton3D
	if src == null or _titan_skeleton == null:
		return
	var si := src.find_bone("mixamorig_Hips")
	var di := _titan_skeleton.find_bone("mixamorig_Hips")
	if si < 0 or di < 0:
		return
	var delta := _titan_skeleton.get_bone_rest(di).origin - src.get_bone_rest(si).origin
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).ends_with(":mixamorig_Hips"):
			continue
		for k in clip.track_get_key_count(t):
			clip.track_set_key_value(t, k, (clip.track_get_key_value(t, k) as Vector3) + delta)


## Un clip estático tiene como máximo una clave por pista (no hay movimiento).
func _clip_is_static(clip: Animation) -> bool:
	if clip == null:
		return true
	for t in clip.get_track_count():
		if clip.track_get_key_count(t) > 1:
			return false
	return true


func _retarget_clip(clip: Animation, skeleton_path: NodePath) -> void:
	if skeleton_path.is_empty():
		return
	for t in clip.get_track_count():
		var path := String(clip.track_get_path(t))
		var colon := path.find(":")
		if colon < 0:
			continue
		var property_path := path.substr(colon + 1)
		clip.track_set_path(t, NodePath(String(skeleton_path) + ":" + property_path))


## Ruta del Skeleton3D visible respecto a la raíz del AnimationPlayer.
func _skeleton_track_path() -> NodePath:
	if animation_player == null or _titan_skeleton == null:
		return NodePath("")
	var root := animation_player.get_node_or_null(animation_player.root_node)
	if root == null:
		root = animation_player.get_parent()
	if root == null:
		return NodePath("")
	return root.get_path_to(_titan_skeleton)


## Quita de todos los clips las pistas que apuntan a esqueletos que no mueven
## la malla visible (TITAN1 tiene 5 Skeleton3D y el clip Attack animaba los 5).
func _strip_foreign_skeleton_tracks() -> void:
	if animation_player == null or _titan_skeleton == null:
		return
	var root := animation_player.get_node_or_null(animation_player.root_node)
	if root == null:
		root = animation_player.get_parent()
	if root == null:
		return

	var valid_prefix := String(root.get_path_to(_titan_skeleton)) + ":"
	for clip_name in animation_player.get_animation_list():
		var clip := animation_player.get_animation(clip_name)
		if clip == null:
			continue
		var t := clip.get_track_count() - 1
		while t >= 0:
			var path := String(clip.track_get_path(t))
			if path.contains("Skeleton3D") and not path.begins_with(valid_prefix):
				clip.remove_track(t)
			t -= 1


func _normalize_clip_quaternions(clip: Animation) -> void:
	if clip == null:
		return
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		for i in clip.track_get_key_count(t):
			var q: Quaternion = clip.track_get_key_value(t, i)
			if q.length_squared() < 0.000001:
				clip.track_set_key_value(t, i, Quaternion.IDENTITY)
			else:
				clip.track_set_key_value(t, i, q.normalized())


func _prepare_locomotion_clip(clip_name: StringName) -> void:
	if clip_name == &"" or not animation_player.has_animation(clip_name):
		return

	var clip := animation_player.get_animation(clip_name)
	if clip == null:
		return

	if clip_name == idle_animation or clip_name == walk_animation or clip_name == run_animation:
		clip.loop_mode = Animation.LOOP_LINEAR
	else:
		clip.loop_mode = Animation.LOOP_NONE

	_flatten_hips_horizontal(clip)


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
		var lo := first
		var hi := first
		for i in count:
			var value: Vector3 = clip.track_get_key_value(t, i)
			lo = Vector3(minf(lo.x, value.x), minf(lo.y, value.y), minf(lo.z, value.z))
			hi = Vector3(maxf(hi.x, value.x), maxf(hi.y, value.y), maxf(hi.z, value.z))

		# En estos GLB el armature está girado -90° en X: el root motion viaja
		# en la componente Y del clip (0.87 -> 129.55, o sea ~11 m en el mundo)
		# y al hacer loop el modelo volvía de golpe. Fijamos solo los ejes que
		# se desplazan de verdad para conservar el pequeño balanceo al caminar.
		var fix_x: bool = hi.x - lo.x > 20.0
		var fix_y: bool = hi.y - lo.y > 20.0
		var fix_z: bool = hi.z - lo.z > 20.0
		if not fix_x and not fix_y and not fix_z:
			continue

		for i in count:
			var value: Vector3 = clip.track_get_key_value(t, i)
			if fix_x:
				value.x = first.x
			if fix_y:
				value.y = first.y
			if fix_z:
				value.z = first.z
			clip.track_set_key_value(t, i, value)


func _play_animation(clip_name: StringName, speed: float = 1.0) -> void:
	if animation_player == null or clip_name == &"":
		return
	if not animation_player.has_animation(clip_name):
		return

	if animation_player.current_animation == clip_name and animation_player.is_playing():
		animation_player.speed_scale = speed
		return

	animation_player.speed_scale = speed
	animation_player.play(clip_name)


func _play_idle() -> void:
	_play_animation(idle_animation)


## Acelera o frena el clip de locomoción para que su zancada avance a la
## velocidad real del cuerpo (sin patinar).
func _apply_locomotion_speed(actual_speed: float, clip_name: StringName) -> void:
	if not sync_locomotion_speed or animation_player == null:
		return

	var clip_speed := 0.0
	if clip_name == walk_animation:
		clip_speed = walk_clip_speed
	elif clip_name == run_animation:
		clip_speed = run_clip_speed
	# Si no hay dato de correr, el clip de caminar se acelera igualmente.
	if clip_speed <= 0.001 and walk_clip_speed > 0.001:
		clip_speed = walk_clip_speed

	# Sin dato medido del clip, se deja la animación a velocidad normal.
	if clip_speed <= 0.001:
		return

	var natural := clip_speed * _model_scale()
	if natural <= 0.001:
		return

	animation_player.speed_scale = clampf(
		actual_speed / natural, min_clip_speed_scale, max_clip_speed_scale)
	_locomotion_synced = true


## Escala del modelo en el mundo (los clips están en unidades del modelo).
func _model_scale() -> float:
	var basis_scale := global_transform.basis.get_scale()
	return maxf(absf(basis_scale.y), 0.001)


# ==========================================
# AGRESIVIDAD ANTE EREN TITAN
# ==========================================

func _sees_eren_titan() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return (player.has_method("get_form")
		and String(player.call("get_form")) == "titan")


func _aggro_mul(normal: float, titan_form: float) -> float:
	return maxf(normal * (titan_form if _aggro_active else 1.0), 0.01)


func _effective_walk_speed() -> float:
	return _aggro_mul(walk_speed, eren_titan_speed_multiplier)


func _effective_run_speed() -> float:
	return _aggro_mul(run_speed, eren_titan_speed_multiplier)


func _effective_turn_speed() -> float:
	return _aggro_mul(turn_speed, eren_titan_turn_multiplier)


func _effective_attack_range() -> float:
	return _aggro_mul(attack_range, eren_titan_range_multiplier)


func _effective_attack_cooldown() -> float:
	return _aggro_mul(attack_cooldown, eren_titan_cooldown_multiplier)


func _effective_attack_animation_speed() -> float:
	return _aggro_mul(attack_animation_speed, eren_titan_attack_animation_multiplier)


# ==========================================
# FÍSICA / IA
# ==========================================

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if _grabbed != null:
		_hold_grabbed()
		return
	# LOD de IA: lejos del jugador, sin atacar ni perseguir a Eren titán, el
	# titán piensa 1 de cada `lod_far_interval` pasos de física (con el tiempo
	# acumulado, para moverse a la misma velocidad real). Con 12 titanes la
	# física superaba el paso y el juego se colgaba (WAR_TITAN_AUDIT.md).
	if not _lod_should_think(delta):
		return
	delta = _lod_delta

	# Detección barata: `get_form()` solo existe en Eren y devuelve "titan"
	# mientras está transformado. El resto del juego conserva su ritmo normal.
	_aggro_active = _sees_eren_titan()

	_refresh_titan_cache(delta)
	_sync_player_block()
	_attack_cooldown_left = maxf(_attack_cooldown_left - delta, 0.0)
	_update_titan_audio(delta)

	if not is_on_floor():
		velocity.y -= gravity * delta

	_smash_cooldown_left = maxf(_smash_cooldown_left - delta, 0.0)
	_enrage_left = maxf(_enrage_left - delta, 0.0)
	# Detenido por el rugido de Eren Titán: ni persigue ni ataca.
	if _update_freeze(delta):
		return
	# Aturdido por un puñetazo de Eren Titan: no persigue ni ataca.
	if _update_stagger(delta):
		return

	# El boss se queda observando mientras sigan vivos los otros dos titanes.
	# En cuanto uno muere (o desaparece), ruge y entra en combate.
	if is_boss and not _boss_awake:
		_update_boss_state()
		if not _boss_awake:
			_slow_down(delta)
			if player != null and is_instance_valid(player):
				_face_direction(player.global_position - global_position, delta)
			_play_idle()
			_lod_move()
			return

	# Durante el ataque el titán se queda quieto y el daño sale a mitad del clip.
	if _attack_time_left > 0.0:
		_advance_attack(delta)
		_lod_move()
		return

	if player == null or not is_instance_valid(player):
		_slow_down(delta)
		_play_idle()
		_lod_move()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	# Se mide hasta la superficie del jugador, no hasta su centro: con Eren
	# Titan (cápsula de ~2,6 m de radio) el titán se metía dentro de él.
	var chasing := _horizontal_gap_to_player() > _effective_attack_range()
	var start_pos := global_position

	if chasing:
		_chase(to_player, distance, delta)
	else:
		_slow_down(delta)
		_face_direction(to_player, delta)

		# No se lanza el mordisco si el jugador está volando muy por encima.
		if _attack_cooldown_left <= 0.0 and _player_in_attack_reach():
			_start_attack()
		else:
			_play_idle()

	_lod_move()

	if chasing:
		# Si se topa con una casa del pueblo, la atraviesa rompiéndola.
		_smash_slide_collisions()
		_update_stuck(delta, start_pos)


## Cachea el grupo de titanes. Recorrer el árbol 3 veces por frame y por titán
## era una de las causas del lag en el bosque.
## --- LOD de IA por distancia (rendimiento con muchos titanes) ---
@export_group("Rendimiento")
## Distancia (m) a partir de la cual el titán piensa menos a menudo.
@export var lod_far_distance: float = 110.0
## Cada cuántos pasos de física piensa un titán lejano.
@export var lod_far_interval: int = 4
@export_group("")
var _lod_skip: int = 0
var _lod_acc: float = 0.0
var _lod_delta: float = 0.0
var _lod_steps: int = 1


func _lod_should_think(delta: float) -> bool:
	_lod_acc += delta
	_lod_skip += 1
	var far := false
	if lod_far_interval > 1 and not is_boss and _attack_time_left <= 0.0 and not _aggro_active:
		var ref: Node3D = player as Node3D if player != null and is_instance_valid(player) else null
		if ref != null:
			far = global_position.distance_squared_to(ref.global_position) > lod_far_distance * lod_far_distance
	if far and _lod_skip < lod_far_interval:
		return false
	_lod_steps = _lod_skip
	_lod_delta = _lod_acc
	_lod_skip = 0
	_lod_acc = 0.0
	return true


## move_and_slide() cubriendo los pasos que el titán lejano se ha saltado.
func _lod_move() -> void:
	if _lod_steps <= 1:
		move_and_slide()
		_stand_on_terrain()
		return
	var v := velocity
	velocity = Vector3(v.x * _lod_steps, v.y * _lod_steps, v.z * _lod_steps)
	move_and_slide()
	velocity = velocity / float(_lod_steps)
	_stand_on_terrain()


## --- Suelo: el terreno HTerrain no se usa en la colisión del titán ---
## Una cápsula de ~16 m contra el mapa de alturas (celdas de 1,25 m) era el
## 90 % del coste de física: con 12 titanes el juego se colgaba. El titán
## ignora el cuerpo del terreno y se apoya en su altura con un rayo (barato).
## Murallas, casas (casco), puentes y otros titanes siguen chocando igual.
var _terrain: Node = null
var _terrain_rid := RID()


func _ignore_terrain() -> void:
	if not is_inside_tree():
		return
	for n in get_tree().root.find_children("*", "", true, false):
		var col: Variant = n.get("_collider")
		if col is Object and (col as Object).get("_body_rid") is RID:
			_terrain = n
			_terrain_rid = (col as Object).get("_body_rid")
			PhysicsServer3D.body_add_collision_exception(get_rid(), _terrain_rid)
			return


## Altura del terreno bajo `pos` (NAN si no hay terreno debajo).
func _terrain_height(pos: Vector3) -> float:
	if _terrain == null or not is_instance_valid(_terrain):
		return NAN
	# Lectura directa del mapa de alturas: sin rayos, así árboles, farolas o
	# casas encima no confunden la altura del suelo.
	if _terrain.has_method("world_to_map") and _terrain.has_method("get_data"):
		var data: Object = _terrain.call("get_data")
		if data != null:
			var mp: Vector3 = _terrain.call("world_to_map", pos)
			var h := float(data.call("get_interpolated_height_at", mp))
			var it: Transform3D = _terrain.call("get_internal_transform")
			return (it * Vector3(mp.x, h, mp.z)).y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 40.0, pos + Vector3.DOWN * 80.0, 1)
	var exclude: Array[RID] = [get_rid()]
	for i in 4:
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return NAN
		if hit.get("collider") == _terrain or hit.get("rid") == _terrain_rid:
			return float(hit["position"].y)
		exclude.append(hit["rid"])
	return NAN


func _stand_on_terrain() -> void:
	if _terrain_rid == RID() or is_on_floor():
		return
	var gy := _terrain_height(global_position)
	if is_nan(gy):
		return
	if global_position.y <= gy + 0.02:
		global_position.y = gy
		velocity.y = 0.0


func _refresh_titan_cache(delta: float) -> void:
	_titan_cache_left -= delta
	if _titan_cache_left > 0.0 and not _titan_cache.is_empty():
		return
	_titan_cache_left = 0.5
	_titan_cache = get_tree().get_nodes_in_group("titan")


## El boss pasa a la acción cuando cae otro titán o cuando Eren se transforma:
## ver al Titan obliga al centinela a entrar en combate.
func _update_boss_state() -> void:
	if _sees_eren_titan():
		_wake_boss()
		return

	for other in _titan_cache:
		if other == self:
			continue
		if not is_instance_valid(other) or bool(other.get("is_dead")):
			_wake_boss()
			return


func _wake_boss() -> void:
	if _boss_awake:
		return
	_boss_awake = true
	_play_titan_sound("roar")
	# Tras el rugido, el Titán Bestia habla.
	get_tree().create_timer(2.5, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and not is_dead:
			_beast_say("eren" if _sees_eren_titan() else "wake", 0.0))
	print("Titan Boss: ha caído uno de los otros titanes. Entra en combate.")


var _wade_streams: Array = []
var _river_node: Node = null


func _river_physics() -> Node:
	if _river_node == null or not is_instance_valid(_river_node):
		_river_node = get_tree().get_first_node_in_group("river_physics")
	return _river_node


## Dentro del río el agua frena al titán (vadea).
func _water_slowdown() -> float:
	var river := _river_physics()
	if river == null:
		return 1.0
	return 0.7 if float(river.call("depth_at", global_position + Vector3.UP * 0.2)) > 0.0 else 1.0


func _chase(to_player: Vector3, distance: float, delta: float) -> void:
	var direction := _steer_around_obstacles(to_player.normalized(), delta)
	var speed := _effective_run_speed() if distance > run_distance else _effective_walk_speed()
	speed *= _water_slowdown() * _enrage_factor()

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	_play_steps(speed, delta)

	# Mira hacia donde realmente camina (con la esquiva aplicada). Antes miraba
	# siempre al jugador y al esquivar parecía que retrocedía de golpe.
	_face_direction(direction, delta)

	# Los titanes nuevos solo tienen clip de caminar: al perseguir lejos se
	# acelera ese mismo clip en vez de cambiar a una animación de carrera.
	if walk_animation != &"":
		_play_animation(walk_animation)
		_apply_locomotion_speed(speed, walk_animation)
	else:
		_play_idle()


func _face_direction(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001:
		return

	# Los modelos de los titanes miran hacia +Z.
	var target_yaw := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(
		rotation.y, target_yaw, clampf(_effective_turn_speed() * delta, 0.0, 1.0))


func _slow_down(delta: float) -> void:
	var brake := maxf(_effective_walk_speed(), 1.0) * 4.0
	velocity.x = move_toward(velocity.x, 0.0, brake * delta)
	velocity.z = move_toward(velocity.z, 0.0, brake * delta)


## Esquiva árboles, muros y esquinas con varios rayos y sondas laterales.
## Con una persecución recta, un titán ancho empujaba el mismo tronco y se
## quedaba clavado; ahora elige el ángulo con más hueco antes de chocar.
func _steer_around_obstacles(direction: Vector3, delta: float) -> Vector3:
	var right := direction.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()

	# Tras quedarse trabado, rodea suavemente hacia el lado libre. El giro se
	# apaga poco a poco: antes daba un tirón de 60° y al acabar volvía de golpe,
	# lo que parecía un bug que "devolvía" al titán.
	if _avoid_time_left > 0.0:
		_avoid_time_left -= delta
		var fade: float = clampf(_avoid_time_left / maxf(unstick_time, 0.01), 0.0, 1.0)
		fade = smoothstep(0.0, 1.0, fade)
		return (direction + right * _avoid_sign * 0.9 * fade).normalized()

	if not avoid_obstacles:
		return _separate_from_titans(direction)

	# El sensado costoso (rayos contra terreno/árboles) se hace a 10 Hz y se
	# reutiliza entre frames. Mientras tanto solo se aparta de otros titanes.
	_steer_left -= delta
	if _steer_left <= 0.0 or _steer_dir == Vector3.ZERO:
		_steer_left = maxf(steer_interval, 0.016)
		_steer_dir = _compute_steer(direction, right)
	else:
		_steer_dir = (_steer_dir + direction * 0.25).normalized()

	return _separate_from_titans(_steer_dir)


func _compute_steer(direction: Vector3, right: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var reach := obstacle_look_ahead
	var heights := _probe_heights()
	var exclude: Array[RID] = [get_rid()]

	# Tres rumbos y dos alturas bastan para esquivar troncos y muros. Antes
	# eran 7 rumbos x 3 alturas = 21 rayos cada frame.
	var best := direction
	var best_score := -INF
	for offset in [0.0, 0.6, -0.6]:
		var probe := (direction + right * float(offset)).normalized()
		var clear := reach
		for height in heights:
			var origin := global_position + Vector3.UP * height
			var query := PhysicsRayQueryParameters3D.create(
				origin, origin + probe * reach)
			# Incluye la capa de titanes (8) para rodear también a otros titanes.
			query.collision_mask = titan_collision_mask
			query.exclude = exclude
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				continue
			var normal: Vector3 = hit.get("normal", Vector3.UP)
			if normal.y > 0.55:
				continue  # Suelo inclinado, no un obstáculo.
			clear = minf(clear, origin.distance_to(hit["position"]))

		var score := clear - absf(float(offset)) * obstacle_side_margin * 0.25
		if clear >= reach * 0.95:
			score += reach * 0.2
		if score > best_score:
			best_score = score
			best = probe
			if offset > 0.0:
				_avoid_sign = 1.0
			elif offset < 0.0:
				_avoid_sign = -1.0

	return best


## Alturas de los sensores en metros del mundo (la caja del modelo está en
## unidades del modelo y hay que escalarla por el tamaño del titán).
func _probe_heights() -> Array[float]:
	var heights: Array[float] = []
	var box := _model_aabb()
	var h := maxf(box.size.y * _model_scale(), 4.0)
	heights.append(h * 0.35)
	heights.append(h * 0.75)
	return heights


## Separación suave entre titanes para que no se apilen ni se bloqueen.
func _separate_from_titans(direction: Vector3) -> Vector3:
	var result := direction
	var radius := maxf(_model_scale() * 2.0, 6.0)
	for other in _titan_cache:
		if other == self or not is_instance_valid(other):
			continue
		var away: Vector3 = global_position - (other as Node3D).global_position
		away.y = 0.0
		var d := away.length()
		if d <= 0.001 or d >= radius:
			continue
		result += away.normalized() * ((radius - d) / radius) * 0.8

	if result.length_squared() < 0.0001:
		return direction
	return result.normalized()


func _ray_height() -> float:
	if body_collider != null:
		return maxf(body_collider.position.y * global_transform.basis.get_scale().y, 2.0)
	return 6.0


func _ray_reach() -> float:
	var radius := 2.0
	if body_collider != null:
		var capsule := body_collider.shape as CapsuleShape3D
		if capsule != null:
			radius = capsule.radius * global_transform.basis.get_scale().x
	return maxf(radius + 6.0, 10.0)


## Detecta que quiere avanzar pero no se mueve (tronco, esquina u otro titán) y
## lo hace rodear hacia un lado durante un momento.
func _update_stuck(delta: float, start_pos: Vector3) -> void:
	var moved := global_position.distance_to(start_pos)
	var expected := maxf(_effective_walk_speed(), 1.0) * delta * 0.35
	if moved < expected:
		_stuck_time += delta
	else:
		_stuck_time = maxf(_stuck_time - delta * 0.5, 0.0)

	if _stuck_time >= 1.2:
		_stuck_time = 0.0
		_avoid_time_left = unstick_time
		# El steering ya eligió el lado con más hueco: no lo cambiemos al azar.


# ==========================================
# ATAQUE
# ==========================================

func _start_attack() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_attack_cooldown_left = _effective_attack_cooldown()
	# Toma aire antes de lanzarse; el chasquido de mandíbulas suena al golpear.
	_play_voice("breath", -2.0)
	# El Titán Bestia se burla de vez en cuando al atacar.
	if is_boss and randf() < beast_dialogue_chance:
		_beast_say("eren" if _aggro_active and randf() < 0.4 else "attack", beast_dialogue_cooldown)

	# Con Eren Titan el mordisco sale un poco más rápido, además de repetirse
	# antes. El daño por golpe NO cambia: se mantiene en 25 / 30 / 30.
	var attack_speed := _effective_attack_animation_speed()

	if attack_animation == &"" or not animation_player.has_animation(attack_animation):
		# Sin clip de ataque: golpea de inmediato.
		_deal_attack_damage()
		return

	var clip := animation_player.get_animation(attack_animation)
	var duration: float = clip.length / maxf(attack_speed, 0.01)

	_attack_time_left = duration
	_attack_hit_delay = duration * clampf(attack_hit_moment, 0.05, 0.95)
	_attack_hit_pending = true

	_play_animation(attack_animation, attack_speed)


func _advance_attack(delta: float) -> void:
	_attack_time_left = maxf(_attack_time_left - delta, 0.0)

	if _attack_hit_pending:
		_attack_hit_delay -= delta
		if _attack_hit_delay <= 0.0:
			_attack_hit_pending = false
			_deal_attack_damage()

	if _attack_time_left <= 0.0 and animation_player:
		animation_player.speed_scale = 1.0


func _deal_attack_damage() -> void:
	_play_titan_sound("bite")
	# El golpe también se lleva por delante la casa que tenga enfrente.
	_smash_buildings_in_front()
	if player == null or not is_instance_valid(player):
		return
	if not player.has_method("take_damage"):
		return
	if _player_in_attack_reach(1.4):
		# Agarre con escape por teclas (RAoTFG); si no, mordisco directo.
		if _try_grab():
			return
		# El golpe de un titán es un agarre/mordisco: el jugador usa Caught_Eat.
		player.take_damage(attack_damage, true)


## Radio horizontal de la cápsula del jugador (Eren Titan mide ~2,6 m de radio
## y antes el titán se metía dentro de él antes de llegar a "rango").
func _player_body_radius() -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	var shape_node := player.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return 0.0
	var capsule := shape_node.shape as CapsuleShape3D
	if capsule == null:
		return 0.0
	return capsule.radius * absf(shape_node.global_transform.basis.get_scale().x)


## Distancia horizontal desde el titán hasta la superficie del jugador.
func _horizontal_gap_to_player() -> float:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	return maxf(to_player.length() - _player_body_radius(), 0.0)


## El mordisco solo alcanza al jugador si está en rango horizontal Y a una
## altura que el titán pueda agarrar. Antes solo se medía la distancia en el
## plano: un jugador colgado 30 m por encima de la cabeza era "mordido".
func _player_in_attack_reach(range_margin: float = 1.0) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if _horizontal_gap_to_player() > _effective_attack_range() * range_margin:
		return false
	var box := _model_aabb()
	var titan_height := maxf(box.end.y * _health_world_scale(), 4.0)
	var height := player.global_position.y - global_position.y
	return height >= -2.0 and height <= titan_height * 1.1


# ==========================================
# DAÑO POR ZONAS
# ==========================================

## `hit_point` (opcional) es dónde tocó el arma y `attacker` quién golpea:
## - Eren transformado en titán -> el titán se tambalea (empuje + inclinación).
## - Espadas (Levi) -> chorro de sangre y vapor en el corte.
func receive_zone_hit(damage: float, is_nape: bool, hit_point: Vector3 = Vector3.INF,
		attacker: Node = null) -> void:
	if is_dead:
		return

	if attacker == null:
		attacker = player
	var style := _hit_style(attacker)
	if hit_point == Vector3.INF:
		hit_point = _default_hit_point(attacker, is_nape)
	var from_dir := Vector3.ZERO
	if attacker is Node3D and is_instance_valid(attacker):
		from_dir = hit_point - (attacker as Node3D).global_position

	match style:
		"blade":
			_spawn_blood(hit_point, -from_dir, is_nape)
			if not is_nape:
				_register_arm_cut(hit_point, from_dir)
				_register_leg_cut()
				if _is_player(attacker):
					ScoreSystem.report(get_tree(), "hit", self, attacker)
			elif _too_slow_for_nape(attacker):
				# Corte de nuca sin velocidad: solo hiere (RAoTFG: NapeCutSpeed).
				ScoreSystem.report(get_tree(), "weak", self, attacker)
				last_hit_zone = ""
				take_damage(max_health * 0.2)
				return
		"titan":
			apply_hit_reaction(from_dir, _punch_strength(attacker), hit_point)
		"punch":
			apply_hit_reaction(from_dir, 0.35, hit_point)
	last_hit_zone = ""

	if is_nape:
		_kill_style = style
		_killer = attacker
		if style == "blade" and _is_player(attacker):
			ScoreSystem.report(get_tree(), "nape", self, attacker)
		insta_kill()
		return

	take_damage(damage)


## "titan" = Eren transformado, "punch" = Eren humano, "blade" = espadas.
func _hit_style(attacker: Node) -> String:
	if attacker == null or not is_instance_valid(attacker):
		return "blade"
	if attacker.has_method("get_form"):
		return "titan" if String(attacker.call("get_form")) == "titan" else "punch"
	return "blade"


## Las patadas (Eren_Attack_3/4, clic derecho) empujan más que los puñetazos.
func _punch_strength(attacker: Node) -> float:
	var clip := String(attacker.get("attack_release_high_animation"))
	return 1.6 if (clip.ends_with("_3") or clip.ends_with("_4")) else 1.0


func _default_hit_point(attacker: Node, is_nape: bool) -> Vector3:
	if is_nape and hitboxes != null:
		var nape := hitboxes.get_node_or_null(^"Nape") as Node3D
		if nape != null:
			return nape.global_position
	var center := global_position + Vector3.UP * _model_aabb().get_center().y * _health_world_scale()
	if attacker is Node3D and is_instance_valid(attacker):
		var to := (attacker as Node3D).global_position - center
		to.y = clampf(to.y, -center.y + global_position.y, 4.0)
		var radius := 2.0
		var cap: CapsuleShape3D = (body_collider.shape as CapsuleShape3D) if body_collider != null else null
		if cap != null:
			radius = cap.radius * _health_world_scale()
		return center + to.normalized() * radius
	return center


## Punto de la superficie de una hitbox más cercano a `from` (para que la
## sangre salga del borde del corte y no del interior del cuerpo).
func hit_point_on_area(area: Area3D, from: Vector3) -> Vector3:
	if area == null:
		return Vector3.INF
	var shape_node := area.get_node_or_null(^"Shape") as CollisionShape3D
	var box: BoxShape3D = (shape_node.shape as BoxShape3D) if shape_node != null else null
	if box == null:
		return area.global_position
	var xf := shape_node.global_transform
	var local := xf.affine_inverse() * from
	var h := box.size * 0.5
	local = Vector3(clampf(local.x, -h.x, h.x), clampf(local.y, -h.y, h.y), clampf(local.z, -h.z, h.z))
	return xf * local


# ==========================================
# REACCIONES: SANGRE Y TAMBALEO
# ==========================================

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

@export_group("Reacción a golpes")
## Tiempo que el titán queda aturdido tras un puñetazo de Eren Titan.
@export var stagger_time: float = 0.6
## Velocidad de empuje (m/s) de un puñetazo normal.
@export var knockback_speed: float = 9.0
## Inclinación máxima del cuerpo al recibir el golpe (grados).
@export var hit_tilt_degrees: float = 16.0

## Grito del Titán Bestia: los demás titanes corren más durante un rato.
var _enrage_left: float = 0.0


func enrage(seconds: float) -> void:
	if is_dead:
		return
	_enrage_left = maxf(_enrage_left, seconds)
	_play_titan_sound("roar")


func _enrage_factor() -> float:
	return 1.4 if _enrage_left > 0.0 else 1.0


## Rugido de Eren Titán: el titán se queda quieto (sin perseguir ni atacar)
## durante `seconds`. No empuja ni cambia la animación de muerte/daño.
var _freeze_left: float = 0.0


func freeze(seconds: float) -> void:
	if is_dead or seconds <= 0.0:
		return
	_freeze_left = maxf(_freeze_left, seconds)
	_attack_time_left = 0.0
	_attack_hit_pending = false
	velocity.x = 0.0
	velocity.z = 0.0


var _stagger_left: float = 0.0
var _knockback: Vector3 = Vector3.ZERO
var _model_root: Node3D = null
var _model_rest: Transform3D = Transform3D.IDENTITY
var _tilt_tween: Tween = null
var _death_steam: CPUParticles3D = null


func _spawn_blood(point: Vector3, outward: Vector3, big: bool) -> void:
	var dir := outward
	if dir.length_squared() < 0.0001:
		dir = Vector3.UP
	dir = (dir.normalized() + Vector3.UP * 0.35).normalized()
	TitanFX.blood(get_tree(), point, dir, _health_world_scale(), big)
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("play_3d", "blood_hit", point, -4.0 if not big else 0.0, 1.0, 0.08, 90.0)


## Tambaleo: interrumpe el ataque, empuja al titán y lo inclina hacia atrás.
func apply_hit_reaction(from_dir: Vector3, strength: float = 1.0, point: Vector3 = Vector3.INF) -> void:
	if is_dead:
		return
	var dir := Vector3(from_dir.x, 0.0, from_dir.z)
	if dir.length_squared() < 0.0001:
		dir = -global_transform.basis.z
	dir = dir.normalized()

	# El boss pesa casi el doble: se mueve menos.
	var mass_factor := clampf(10.0 / _health_world_scale(), 0.45, 1.2)
	_stagger_left = maxf(_stagger_left, stagger_time * clampf(strength, 0.3, 1.8))
	_knockback = dir * knockback_speed * strength * mass_factor
	_attack_time_left = 0.0
	_attack_hit_pending = false
	if animation_player != null:
		# Golpe seco: la animación casi se congela un instante.
		animation_player.speed_scale = 0.15
	_tilt_model(dir, strength * mass_factor)

	if point != Vector3.INF:
		TitanFX.dust(get_tree(), point, 2.0 * clampf(strength, 0.5, 1.6), 8)
	if use_original_sounds and _aot_sound() != null:
		var p := point if point != Vector3.INF else global_position
		_aot_sound().call("play_3d", "impact_flesh", p, 2.0, 0.7, 0.08, 120.0)
		_aot_sound().call("play_3d", "stomp", global_position, -4.0, 0.9, 0.08, 120.0)


func _find_model_root() -> Node3D:
	if _model_root != null and is_instance_valid(_model_root):
		return _model_root
	if _titan_skeleton == null:
		return null
	var node: Node = _titan_skeleton
	while node != null and node.get_parent() != self:
		node = node.get_parent()
	_model_root = node as Node3D
	if _model_root != null:
		_model_rest = _model_root.transform
	return _model_root


## Inclina el modelo alejándose del golpe y lo devuelve a su sitio. Solo toca
## el nodo visual: colisión, hitboxes y nuca siguen al esqueleto como siempre.
func _tilt_model(dir: Vector3, amount: float) -> void:
	var model := _find_model_root()
	if model == null:
		return
	var local_dir := global_transform.basis.inverse() * dir
	local_dir.y = 0.0
	if local_dir.length_squared() < 0.0001:
		return
	local_dir = local_dir.normalized()
	var axis := Vector3.UP.cross(local_dir).normalized()
	var max_angle := deg_to_rad(hit_tilt_degrees) * clampf(amount, 0.3, 1.6)
	if _tilt_tween != null and _tilt_tween.is_valid():
		_tilt_tween.kill()
	_tilt_tween = create_tween()
	var apply := func(t: float) -> void:
		if is_instance_valid(model):
			# Gira alrededor de los pies para que no se hunda en el suelo.
			model.transform = Transform3D(Basis(axis, max_angle * t), Vector3.ZERO) * _model_rest
	_tilt_tween.tween_method(apply, 0.0, 1.0, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_tilt_tween.tween_method(apply, 1.0, -0.15, stagger_time * 0.7).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_tilt_tween.tween_method(apply, -0.15, 0.0, 0.25)


## Durante el tambaleo el titán no persigue ni ataca: se deja llevar.
func _update_stagger(delta: float) -> bool:
	if _stagger_left <= 0.0:
		return false
	_stagger_left -= delta
	velocity.x = _knockback.x
	velocity.z = _knockback.z
	_knockback = _knockback.move_toward(Vector3.ZERO, knockback_speed * 2.2 * delta)
	if animation_player != null:
		animation_player.speed_scale = lerpf(animation_player.speed_scale, 1.0, clampf(delta * 3.0, 0.0, 1.0))
	if _stagger_left <= 0.0 and animation_player != null:
		animation_player.speed_scale = 1.0
	move_and_slide()
	_stand_on_terrain()
	_smash_slide_collisions()
	return true


## Mantiene al titán inmóvil mientras dura el rugido. La gravedad ya se aplicó
## arriba, así que aquí solo se anula la velocidad horizontal.
func _update_freeze(delta: float) -> bool:
	if _freeze_left <= 0.0:
		return false
	_freeze_left = maxf(_freeze_left - delta, 0.0)
	velocity.x = 0.0
	velocity.z = 0.0
	if animation_player != null:
		animation_player.speed_scale = 0.0
	_play_idle()
	move_and_slide()
	_stand_on_terrain()
	if _freeze_left <= 0.0 and animation_player != null:
		animation_player.speed_scale = 1.0
	return true


# ==========================================
# EDIFICIOS DESTRUCTIBLES
# ==========================================

@export_group("Destrucción de edificios")
## Radio (m) de destrozo cuando el titán golpea un edificio.
@export var building_smash_radius: float = 2.6
var _smash_cooldown_left: float = 0.0


## Mordisco/manotazo: si delante hay una casa, arranca el trozo golpeado.
func _smash_buildings_in_front() -> void:
	var box := _model_aabb()
	var s := _health_world_scale()
	var forward := global_transform.basis.z.normalized()
	var radius := building_smash_radius * clampf(s / 10.0, 0.8, 2.0)
	var reach := _effective_attack_range() + radius
	for h: float in [0.3, 0.55, 0.8]:
		var point := global_position + forward * reach + Vector3.UP * box.end.y * s * h
		_damage_buildings_at(point, radius, forward)


## Titán abriéndose paso: si choca con una casa mientras camina, la rompe.
func _smash_slide_collisions() -> void:
	if _smash_cooldown_left > 0.0:
		return
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var other := col.get_collider() as Node
		# El titán choca con el casco de la casa (una caja); el daño va a la casa.
		if other != null and other.has_meta("building"):
			other = other.get_meta("building") as Node
		if other == null or not is_instance_valid(other) or not other.is_in_group("aot_building"):
			continue
		var s := _health_world_scale()
		var radius := building_smash_radius * clampf(s / 10.0, 0.8, 2.0)
		var p := col.get_position()
		var push := -col.get_normal()
		push.y = 0.0
		# Golpea a la altura de rodillas y de pecho (donde chocaría el cuerpo).
		for h: float in [0.25, 0.6]:
			var point := Vector3(p.x, global_position.y + _model_aabb().end.y * s * h, p.z)
			other.call("damage_at", point, radius, push, 1.0)
		_smash_cooldown_left = 0.45
		return


func _damage_buildings_at(point: Vector3, radius: float, push: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, point)
	q.collision_mask = 1
	q.collide_with_areas = false
	var done: Dictionary = {}
	for hit in space.intersect_shape(q, 8):
		var body := hit.get("collider") as Node
		if body == null or done.has(body) or not body.is_in_group("aot_building"):
			continue
		done[body] = true
		body.call("damage_at", point, radius, push, 1.2)


func take_damage(amount: float) -> void:
	if is_dead:
		return

	current_health -= amount
	_update_health_label()

	if current_health <= 0.0:
		die()
	else:
		_play_hurt_sound()
		if is_boss and randf() < 0.3:
			_beast_say("hurt", beast_dialogue_cooldown * 1.5)


@export_group("Diálogos del Titán Bestia")
## Probabilidad de que el boss hable al lanzar un ataque.
@export_range(0.0, 1.0) var beast_dialogue_chance: float = 0.45
## Segundos mínimos entre dos frases del mismo tipo.
@export var beast_dialogue_cooldown: float = 18.0


## El boss habla por la burbuja del jugador (voz real + cámara a su cara).
func _beast_say(event: String, cooldown: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var quips := player.get_node_or_null(^"CharacterQuips")
	if quips != null and quips.has_method("say_external"):
		quips.call("say_external", "beast_titan", event, self, cooldown)


func insta_kill() -> void:
	if is_dead:
		return
	current_health = 0.0
	_update_health_label()
	print("¡Nuca cortada! Insta-kill.")
	die()


func die() -> void:
	if is_dead:
		return

	is_dead = true
	velocity = Vector3.ZERO
	_attack_time_left = 0.0
	_attack_hit_pending = false

	_disable_hitboxes()
	if _block_body != null and is_instance_valid(_block_body):
		_block_body.queue_free()
	_play_death_sounds()
	# Corte de nuca con las espadas: cinemática del golpe final.
	if _kill_style == "blade" and _killer is Node3D and is_instance_valid(_killer):
		KillCam.play(get_tree(), self, _killer as Node3D)

	if _health_label:
		_health_label.visible = false
	if _health_bar_3d != null and is_instance_valid(_health_bar_3d):
		_health_bar_3d.visible = false

	# Sin colisión física: el cadáver no debe seguir bloqueando al jugador ni a
	# los otros titanes mientras se reproduce la animación de muerte.
	set_deferred("collision_layer", 0)
	for entry in _arm_colliders:
		var arm := entry.get("shape") as CollisionShape3D
		if arm != null and is_instance_valid(arm):
			arm.set_deferred("disabled", true)

	if animation_player:
		animation_player.speed_scale = 1.0

	if animation_player and death_animation != &"" and animation_player.has_animation(death_animation):
		animation_player.play(death_animation)
		# El cuerpo toca el suelo hacia el 70 % del clip.
		var clip_length := animation_player.get_animation(death_animation).length
		await get_tree().create_timer(maxf(clip_length * 0.7, 0.3)).timeout
		if not is_inside_tree():
			return
		_play_bodyfall_sound()
		await get_tree().create_timer(maxf(clip_length * 0.3, 0.1) + 1.5).timeout
	else:
		await get_tree().create_timer(0.6).timeout
		if not is_inside_tree():
			return
		_play_bodyfall_sound()
		await get_tree().create_timer(1.0).timeout

	if not is_inside_tree():
		return
	# Deja que el vapor se apague antes de liberar el nodo.
	if _death_steam != null and is_instance_valid(_death_steam):
		var steam := _death_steam
		steam.emitting = false
		get_tree().create_timer(steam.lifetime + 0.5, false).timeout.connect(steam.queue_free)
	if _steam_player != null and is_instance_valid(_steam_player):
		var tween := create_tween()
		tween.tween_property(_steam_player, "volume_db", -40.0, 1.0)
		await tween.finished
	queue_free()


func _disable_hitboxes() -> void:
	if hitboxes == null:
		return

	for area in hitboxes.get_children():
		if area is Area3D:
			area.set_deferred("monitorable", false)
			area.set_deferred("collision_layer", 0)


# ==========================================
# HITBOXES RECONSTRUIDAS DESDE EL MODELO
# ==========================================

## Recrea las zonas de daño usando los vértices dominados por cada hueso. Las
## hitboxes de la escena se conservan como nombres/metadatos, pero sus cajas se
## recalculan y se colocan en el espacio de reposo del hueso; después
## `_setup_hitbox_anchors()` las hace seguir la animación como siempre.
func _rebuild_hitboxes_from_model() -> void:
	if not rebuild_hitboxes_from_model or hitboxes == null:
		return
	if _titan_skeleton == null:
		_titan_skeleton = _find_visible_skeleton()
	if _titan_skeleton == null:
		return

	_rebuilt_hitbox_offsets.clear()
	var bone_aabbs := _collect_bone_aabbs()
	if bone_aabbs.is_empty():
		return

	# Las hitboxes son hijas directas del titán; dejar el nodo raíz sin
	# transformación evita que su transform se aplique dos veces al calcular
	# el offset contra el hueso.
	hitboxes.transform = Transform3D.IDENTITY

	for zone_name in HITBOX_BONE_MAP.keys():
		var zone: String = String(zone_name)
		if zone == "Nape":
			continue
		# BUG corregido: antes se buscaba el hueso con el nombre de la ZONA
		# ("Chest", "Abdomen", "Pelvis", "UpperArmL"...), que no existe en los
		# esqueletos Mixamo. Solo coincidían Head y Neck, así que el resto de
		# zonas se quedaba con las cajas antiguas del .tscn (en el Titan 3,
		# además, con la escala 0.6 del modelo anterior).
		var bone_name := String(HITBOX_BONE_MAP.get(zone, zone))
		var bone_idx := _resolve_hitbox_bone(bone_name)
		if bone_idx < 0:
			continue
		var aabb_root: AABB = bone_aabbs.get(bone_idx, AABB())
		if aabb_root.size.length_squared() < 0.00000001:
			continue

		var bone_rest := _titan_bone_in_root(bone_idx, true)
		var local_aabb := _aabb_in_bone_space(bone_rest, aabb_root)
		_apply_hitbox_zone(zone, bone_rest, local_aabb, false)

	var head_idx := _resolve_hitbox_bone("Head")

	# El GLB del boss no tiene vértices con peso dominante en `mixamorig_Neck`:
	# la cabeza absorbe esa zona. Si no hay caja propia, se deriva entre la
	# cabeza y el pecho para que la hitbox del cuello no siga en la posición del
	# modelo anterior.
	var neck_idx := _resolve_hitbox_bone("Neck")
	if neck_idx >= 0 and not _neck_box_is_valid(bone_aabbs, neck_idx, head_idx):
		var spine_idx := _resolve_hitbox_bone("Spine2")
		if spine_idx >= 0:
			var head_box: AABB = bone_aabbs.get(head_idx, AABB())
			var chest_box: AABB = bone_aabbs.get(spine_idx, AABB())
			if head_box.size.length_squared() > 0.00000001 and chest_box.size.length_squared() > 0.00000001:
				var neck_top := head_box.position.y + head_box.size.y * 0.15
				var neck_bottom := chest_box.end.y
				var neck_center := Vector3(
					(head_box.get_center().x + chest_box.get_center().x) * 0.5,
					(neck_top + neck_bottom) * 0.5,
					(head_box.get_center().z + chest_box.get_center().z) * 0.5)
				var neck_size := Vector3(
					minf(head_box.size.x, chest_box.size.x) * 0.75,
					maxf(neck_top - neck_bottom, 0.02),
					minf(head_box.size.z, chest_box.size.z) * 0.75)
				var neck_rest := _titan_bone_in_root(neck_idx, true)
				_apply_hitbox_zone("Neck", neck_rest,
					_aabb_in_bone_space(neck_rest, AABB(neck_center - neck_size * 0.5, neck_size)), false)

	# La nuca es una zona pequeña en la cara trasera de la cabeza, no el centro
	# del hueso `Head`. Se deriva de la caja skinneada de la cabeza para que
	# quede pegada al modelo nuevo.
	if head_idx >= 0:
		var head_root: AABB = bone_aabbs.get(head_idx, AABB())
		if head_root.size.length_squared() > 0.00000001:
			var head_center := head_root.get_center()
			var nape_center := head_center + Vector3(
				0.0,
				-head_root.size.y * 0.20,
				-head_root.size.z * 0.45)
			var nape_size := Vector3(
				maxf(head_root.size.x * 0.68, 0.02),
				maxf(head_root.size.y * 0.52, 0.02),
				maxf(head_root.size.z * 0.34, 0.015))
			var nape_root := AABB(nape_center - nape_size * 0.5, nape_size)
			var head_rest := _titan_bone_in_root(head_idx, true)
			_apply_hitbox_zone("Nape", head_rest, _aabb_in_bone_space(head_rest, nape_root), true)


## La caja del cuello solo vale si tiene volumen y está alineada con la cabeza.
## En el TITAN1 los pocos vértices dominados por `Neck` son un mechón lateral:
## la hitbox salía de 0,4 x 0,1 m y desplazada 2,4 m hacia el hombro.
func _neck_box_is_valid(bone_aabbs: Dictionary, neck_idx: int, head_idx: int) -> bool:
	if not bone_aabbs.has(neck_idx):
		return false
	var neck: AABB = bone_aabbs[neck_idx]
	var head: AABB = bone_aabbs.get(head_idx, AABB())
	if head.size.length_squared() < 0.00000001:
		return neck.size.length_squared() > 0.00000001
	var min_dim := minf(head.size.x, head.size.z) * 0.3
	if neck.size.x < min_dim or neck.size.z < min_dim or neck.size.y < head.size.y * 0.08:
		return false
	var offset := neck.get_center() - head.get_center()
	offset.y = 0.0
	return offset.length() <= maxf(head.size.x, head.size.z) * 0.35


## AABB (en espacio local del titán) de los vértices controlados por cada hueso.
## Solo se cuentan vértices con peso dominante >= 0.5 para que cada zona cubra
## su parte del cuerpo sin solaparse con las articulaciones vecinas.
## Se cachea: lo usan tanto las hitboxes como la cápsula del cuerpo.
var _bone_aabbs_cache: Dictionary = {}
var _bone_aabbs_cached: bool = false

func _collect_bone_aabbs() -> Dictionary:
	if _bone_aabbs_cached:
		return _bone_aabbs_cache
	_bone_aabbs_cached = true
	_bone_aabbs_cache = _measure_bone_aabbs()
	return _bone_aabbs_cache


func _measure_bone_aabbs() -> Dictionary:
	var result: Dictionary = {}
	if _titan_skeleton == null:
		return result
	var root_inverse := global_transform.affine_inverse()

	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null or mi.skin == null:
			continue

		var mesh_to_root := root_inverse * mi.global_transform
		# `rest * bind` lleva el vértice desde el espacio del mesh al espacio del
		# esqueleto en pose de reposo. Se cachea por hueso y malla (son ~20k
		# vértices por titán).
		var skin_transforms: Dictionary = {}
		for surface in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(surface)
			if arrays.size() <= Mesh.ARRAY_WEIGHTS:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]

			for i in verts.size():
				for k in 4:
					var bone_idx := bones[i * 4 + k]
					if bone_idx < 0 or weights[i * 4 + k] < 0.5:
						continue
					if not skin_transforms.has(bone_idx):
						skin_transforms[bone_idx] = (
							_titan_skeleton.get_bone_global_rest(bone_idx)
							* mi.skin.get_bind_pose(bone_idx)
						)
					var to_skeleton: Transform3D = skin_transforms[bone_idx]
					var point := mesh_to_root * (to_skeleton * verts[i])
					if result.has(bone_idx):
						result[bone_idx] = (result[bone_idx] as AABB).expand(point)
					else:
						result[bone_idx] = AABB(point, Vector3.ZERO)

	return result


func _resolve_hitbox_bone(bone_name: String) -> int:
	if _titan_skeleton == null:
		return -1
	var idx := _titan_skeleton.find_bone(bone_name)
	if idx < 0:
		idx = _find_titan_bone_by_suffix(bone_name)
	return idx


## Transforma los 8 vértices de una caja a otro espacio (Transform3D * AABB no
## está disponible en todas las versiones de Godot 4.2).
func _aabb_in_bone_space(bone_rest: Transform3D, aabb_root: AABB) -> AABB:
	var inverse := bone_rest.affine_inverse()
	var minimum := Vector3(INF, INF, INF)
	var maximum := Vector3(-INF, -INF, -INF)
	for i in 8:
		var corner := aabb_root.position + Vector3(
			aabb_root.size.x if (i & 1) != 0 else 0.0,
			aabb_root.size.y if (i & 2) != 0 else 0.0,
			aabb_root.size.z if (i & 4) != 0 else 0.0)
		var p := inverse * corner
		minimum = Vector3(
			minf(minimum.x, p.x), minf(minimum.y, p.y), minf(minimum.z, p.z))
		maximum = Vector3(
			maxf(maximum.x, p.x), maxf(maximum.y, p.y), maxf(maximum.z, p.z))
	return AABB(minimum, maximum - minimum)


## Crea (o reutiliza) un Area3D con el mismo contrato que las hitboxes de la
## escena: hijo `Shape`, capa 4, sin máscara y metadatos de daño/nuca.
func _apply_hitbox_zone(
	zone_name: String,
	bone_rest: Transform3D,
	local_aabb: AABB,
	is_nape: bool
) -> void:
	var area := hitboxes.get_node_or_null(NodePath(zone_name)) as Area3D
	if area == null:
		area = Area3D.new()
		area.name = zone_name
		hitboxes.add_child(area)
	area.collision_layer = HITBOX_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("zone_damage", float(HITBOX_ZONE_DAMAGE.get(zone_name, 5.0)))
	area.set_meta("is_nape", is_nape)

	var shape_node := area.get_node_or_null(^"Shape") as CollisionShape3D
	if shape_node == null:
		shape_node = CollisionShape3D.new()
		shape_node.name = "Shape"
		area.add_child(shape_node)
	var box := shape_node.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
		shape_node.shape = box
	box.size = Vector3(
		maxf(local_aabb.size.x * hitbox_fit_margin, 0.02),
		maxf(local_aabb.size.y * hitbox_fit_margin, 0.02),
		maxf(local_aabb.size.z * hitbox_fit_margin, 0.02))

	# `bone_rest` incluye la escala 0.01 del Armature; el offsets se calcula en
	# ese mismo espacio y `_process()` vuelve a aplicar la pose del hueso.
	var center := local_aabb.position + local_aabb.size * 0.5
	var offset := Transform3D(Basis.IDENTITY, center)
	_rebuilt_hitbox_offsets[zone_name] = offset
	area.transform = bone_rest * offset


## Guarda, para cada hitbox, el offset respecto al hueso en la pose de reposo.
## En cada frame se recoloca con la pose animada, así el pecho/nuca/brazos
## siguen al modelo en lugar de quedarse flotando en la pose original.
func _setup_hitbox_anchors() -> void:
	if not attach_hitboxes_to_bones or hitboxes == null:
		return

	if _titan_skeleton == null:
		_titan_skeleton = _find_visible_skeleton()
	if _titan_skeleton == null:
		return

	# Las hitboxes son hijas directas de `hitboxes`; guardar esta inversa evita
	# recalcularla (y la inversa del padre) en cada actualización.
	_hitbox_root_inverse = hitboxes.transform.affine_inverse()

	for area_node in hitboxes.get_children():
		var area := area_node as Area3D
		if area == null:
			continue

		var bone_name: String = HITBOX_BONE_MAP.get(String(area.name), "")
		if bone_name == "":
			continue

		var bone_idx := _titan_skeleton.find_bone(bone_name)
		if bone_idx < 0:
			bone_idx = _find_titan_bone_by_suffix(bone_name)
		if bone_idx < 0:
			continue

		# Si la hitbox se reconstruyó desde el modelo, su offset ya se calculó
		# contra la pose de reposo del hueso y no hay que volver a derivarlo de
		# transformadas globales (que en `_ready` pueden no tener la escala de
		# la instancia aplicada).
		var stored: Variant = _rebuilt_hitbox_offsets.get(String(area.name))
		var offset: Transform3D
		if stored is Transform3D:
			offset = stored
		else:
			var rest_bone_root := _titan_bone_in_root(bone_idx, true)
			var area_root := global_transform.affine_inverse() * area.global_transform
			offset = rest_bone_root.affine_inverse() * area_root
		_hitbox_anchors.append({
			"area": area,
			"bone": bone_idx,
			"offset": offset,
		})

	# Las animaciones se aplican en el proceso idle; este nodo debe correr
	# después para recolocar las hitboxes con la pose ya actualizada.
	process_priority = 100
	set_process(true)


func _process(delta: float) -> void:
	if not _severed.is_empty():
		_tick_severed(delta)
	# Los huesos ya se han animado en este frame, pero no hace falta mover
	# todas las hitboxes/coliders a 60-144 Hz. Se agrupan en un único update
	# a ~30 Hz; el servidor físico usa la última pose conocida entre updates.
	_hitbox_update_left -= delta
	if _hitbox_update_left > 0.0:
		return
	_hitbox_update_left = 1.0 / maxf(hitbox_update_fps, 1.0)

	_update_arm_colliders()
	if _hitbox_anchors.is_empty():
		return

	for entry in _hitbox_anchors:
		var area: Area3D = entry.get("area")
		if not is_instance_valid(area):
			continue

		var bone_idx := int(entry.get("bone", -1))
		if bone_idx < 0:
			continue

		var offset: Transform3D = entry.get("offset", Transform3D.IDENTITY)
		# `hitboxes` es hijo directo del titán, así que basta con expresar la
		# pose del hueso en el espacio local de ese nodo. Antes se escribía
		# `area.global_transform`, que obligaba a recalcular la matriz inversa
		# global del padre por cada hitbox y cada frame.
		area.transform = _hitbox_root_inverse * (_titan_bone_in_root(bone_idx, false) * offset)


## Transformada del hueso expresada en el espacio local del titán.
## Usar el espacio local evita que los cambios de escala/rotación del nodo
## del modelo (Armature) desplacen las hitboxes.
func _titan_bone_in_root(bone_idx: int, rest: bool) -> Transform3D:
	if _titan_skeleton == null or bone_idx < 0:
		return Transform3D.IDENTITY

	var skeleton_to_root := _skeleton_transform_in_root()
	var local := _titan_skeleton.get_bone_global_rest(bone_idx) if rest else _titan_skeleton.get_bone_global_pose(bone_idx)
	return skeleton_to_root * local


## Cadena de transformadas LOCALES desde el esqueleto hasta este titán.
## No usar global_transform: durante `_ready` todavía no se ha propagado la
## escala del nodo instanciado en world.tscn.
func _skeleton_transform_in_root() -> Transform3D:
	if _titan_skeleton == null:
		return Transform3D.IDENTITY
	return _node_transform_in_root(_titan_skeleton)


func _find_titan_bone_by_suffix(bone_name: String) -> int:
	if _titan_skeleton == null:
		return -1

	var wanted := bone_name.to_lower().replace("_", "").replace("-", "")
	for i in _titan_skeleton.get_bone_count():
		var current := _titan_skeleton.get_bone_name(i).to_lower().replace("_", "").replace("-", "")
		if current.ends_with(wanted):
			return i

	return -1


# ==========================================
# VIDA FLOTANTE
# ==========================================

## Escala del titán en el mundo. Durante `_ready` `global_transform` todavía
## puede estar sin propagar, así que se lee la transformación LOCAL del nodo
## instanciado (world.tscn escala los titanes a 9 / 10 / 19).
func _health_world_scale() -> float:
	var local_scale: float = transform.basis.get_scale().y
	if local_scale <= 1.001:
		local_scale = _model_scale()
	return maxf(local_scale, 0.001)


func _create_health_label() -> void:
	var box := _model_aabb()
	var scale := _health_world_scale()

	_health_label = Label3D.new()
	_health_label.name = "HealthLabel"
	_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_health_label.no_depth_test = true
	_health_label.font_size = 64
	# La etiqueta hereda la escala del titán: se compensa para que el texto
	# mida ~0.83 m en el mundo tanto en el Titan 1 como en el boss.
	_health_label.pixel_size = 0.013
	_health_label.scale = Vector3.ONE / scale
	_health_label.outline_size = 12
	_health_label.modulate = Color.WHITE
	_health_label.outline_modulate = Color(0.0, 0.0, 0.0, 1.0)
	_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# 1,55 m sobre la cabeza del modelo, con la conversión a unidades locales.
	_health_label.position = Vector3(0.0, box.end.y + 1.55 / scale, 0.0)
	# Capa 20: la cámara del retrato en directo no la dibuja (HUD_LAYER).
	_health_label.layers = HUD_LAYER
	add_child(_health_label)
	_create_health_bar_3d(box, scale)
	_update_health_label()


## Barra flotante del addon progress_bar_3d. Se crea por código (en vez de
## guardarla en la escena) para que los tres titanes compartan el mismo recurso.
## El shader billboard ignora la escala del nodo y usa `MODEL_MATRIX[3]`: el
## tamaño del quad se especifica DIRECTAMENTE en metros del mundo, mientras que
## la altura se convierte a unidades locales para no volar 30 m sobre el modelo.
func _create_health_bar_3d(box: AABB, scale: float) -> void:
	var bar_script: Script = load("res://addons/progress_bar_3d/progress_bar_3d.gd")
	if bar_script == null:
		return

	var bar: Node = bar_script.new()
	bar.name = "HealthBar3D"

	var quad := QuadMesh.new()
	var bar_width := clampf(box.size.x * scale * 0.35, 3.6, 7.0)
	var bar_height := clampf(bar_width * 0.13, 0.45, 0.85)
	quad.size = Vector2(bar_width, bar_height)
	var mat := ShaderMaterial.new()
	var shader: Shader = load("res://addons/progress_bar_3d/progress_bar_3d_unshaded_no_shadows_no_depth_test.gdshader")
	if shader != null:
		mat.shader = shader
	quad.material = mat
	bar.mesh = quad

	bar.set("size", Vector2(bar_width, bar_height))
	bar.set("min_value", 0.0)
	bar.set("max_value", max_health)
	bar.set("value", current_health)
	bar.set("background_color", Color(0.0, 0.0, 0.0, 1.0))
	bar.set("progress_color", Color(0.85, 0.12, 0.12, 1.0))
	# BILLBOARD_ENABLED: siempre de frente a la cámara del jugador.
	bar.set("billboard_mode", 1)
	# 0,95 m sobre la cabeza (barra) y 1,55 m (texto), en unidades del modelo.
	bar.position = Vector3(0.0, box.end.y + 0.95 / scale, 0.0)
	if bar is VisualInstance3D:
		(bar as VisualInstance3D).layers = HUD_LAYER
	add_child(bar)
	_health_bar_3d = bar


func _update_health_label() -> void:
	if _health_label == null:
		return

	_health_label.text = "%d / %d" % [int(ceil(current_health)), int(max_health)]

	if _health_bar_3d == null or not is_instance_valid(_health_bar_3d):
		return

	_health_bar_3d.set("max_value", max_health)
	_health_bar_3d.set("value", current_health)
	var ratio := clampf(current_health / maxf(max_health, 0.01), 0.0, 1.0)
	var color := Color(1.0, 0.16, 0.12, 1.0)
	if ratio > 0.6:
		color = Color(0.14, 1.0, 0.32, 1.0)
	elif ratio > 0.3:
		color = Color(1.0, 0.78, 0.10, 1.0)
	_health_bar_3d.set("progress_color", color)


## Caja real del modelo ya deformado por los huesos. El AABB de `mesh.get_aabb()`
## NO sirve aquí: estos GLB traen el Armature con escala 0.01 y rotación -90º en
## X, y el skin compensa ambas cosas. Medir el AABB en crudo daba una cápsula
## tumbada de 1,1 m mientras el modelo medía 1,9 m de alto.
func _model_aabb() -> AABB:
	if _cached_model_aabb_valid:
		return _cached_model_aabb

	var world_box := AABB()
	var has_mesh := false

	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue

		var skeleton := mesh_instance.get_parent() as Skeleton3D
		if skeleton == null or mesh_instance.skin == null:
			var plain_box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
			world_box = plain_box if not has_mesh else world_box.merge(plain_box)
			has_mesh = true
			continue

		for surface in mesh_instance.mesh.get_surface_count():
			var arrays := mesh_instance.mesh.surface_get_arrays(surface)
			if arrays.size() <= Mesh.ARRAY_WEIGHTS:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for i in verts.size():
				var vertex := Vector3.ZERO
				for k in 4:
					var weight: float = weights[i * 4 + k]
					if weight <= 0.0001:
						continue
					var bone_index: int = bones[i * 4 + k]
					if bone_index < 0 or bone_index >= skeleton.get_bone_count():
						continue
					var pose := skeleton.get_bone_global_pose(bone_index)
					var bind := mesh_instance.skin.get_bind_pose(bone_index)
					vertex += ((pose * bind) * verts[i]) * weight
				var point: Vector3 = mesh_instance.global_transform * vertex
				var point_box := AABB(point, Vector3.ZERO)
				world_box = point_box if not has_mesh else world_box.merge(point_box)
				has_mesh = true

	if not has_mesh:
		return AABB()

	_cached_model_aabb = global_transform.affine_inverse() * world_box
	_cached_model_aabb_valid = true
	return _cached_model_aabb


## Capa del casco de las casas (aot_building.gd TITAN_HULL_LAYER).
const BUILDING_HULL_LAYER := 2048
const WALL_PROXY_SCRIPT := preload("res://scripts/titanes/titan_wall_proxies.gd")


## Murallas: el titán choca con sus cajas simplificadas, no con la malla.
func _use_wall_proxies() -> void:
	if not is_inside_tree():
		return
	for body in WALL_PROXY_SCRIPT.ensure(get_tree()):
		if is_instance_valid(body) and body is PhysicsBody3D:
			add_collision_exception_with(body)


## El titán ignora las piezas detalladas de las casas (siguen ahí para el
## jugador y los ganchos) y choca con su casco: mucho más barato.
func _ignore_building_detail() -> void:
	if not is_inside_tree():
		return
	for b in get_tree().get_nodes_in_group("aot_building"):
		var body := b as PhysicsBody3D
		if body != null and body.get("titan_hull") != null:
			add_collision_exception_with(body)


# Configura el collider físico. Por defecto se ajusta al modelo, pero se puede
# desactivar (auto_fit_body_collider=false) para editarlo libremente en la escena.
func _setup_body_collision() -> void:
	# Asegura colisión entre titanes y con el mundo.
	collision_layer = titan_collision_layer
	# + capa 12: el casco de cada casa (una caja) en lugar de sus ~30 piezas.
	collision_mask = titan_collision_mask | BUILDING_HULL_LAYER | WALL_PROXY_SCRIPT.PROXY_LAYER
	_ignore_building_detail.call_deferred()
	_ignore_terrain.call_deferred()
	_use_wall_proxies.call_deferred()

	# Primero la cápsula: el bloqueador del jugador copia su radio. Antes se
	# creaba el bloqueador con el radio viejo de la escena y luego se cambiaba.
	_fit_body_capsule()
	_setup_arm_colliders()
	_setup_player_block(_model_aabb())


func _fit_body_capsule() -> void:
	if body_collider == null or not auto_fit_body_collider:
		return

	var bounds := _model_aabb()
	if bounds.size.length_squared() < 0.001:
		return
	var capsule := body_collider.shape as CapsuleShape3D
	if capsule == null:
		capsule = CapsuleShape3D.new()
	else:
		capsule = capsule.duplicate() as CapsuleShape3D
	body_collider.shape = capsule
	capsule.height = maxf(bounds.size.y * 0.92, 1.0)

	# El radio sale del TORSO (pecho, abdomen, cadera), no de la caja de todo el
	# modelo: esa incluye los brazos abiertos y daba cápsulas de 4,7 m (TITAN1),
	# 5,3 m (TITAN2) y 10 m (boss) de radio, el doble del cuerpo real. El
	# jugador chocaba con un muro invisible antes de llegar a brazos y piernas.
	# Los brazos tienen sus propios colliders para no atravesar árboles.
	var torso_half := _torso_half_width()
	if torso_half > 0.0:
		capsule.radius = clampf(torso_half * 1.05, 0.12, 0.6)
	else:
		capsule.radius = clampf(maxf(bounds.size.x, bounds.size.z) * 0.2, 0.12, 0.6)
	capsule.height = maxf(capsule.height, capsule.radius * 2.0 + 0.05)

	# Centro horizontal en la cadera (la caja del modelo se desplaza con los
	# brazos); la base se apoya en la planta de los pies.
	var center := bounds.get_center()
	var hips := _resolve_hitbox_bone("Hips")
	if hips >= 0:
		var hips_pos := _titan_bone_in_root(hips, true).origin
		center.x = hips_pos.x
		center.z = hips_pos.z
	body_collider.position = Vector3(
		center.x,
		bounds.position.y + capsule.height * 0.5,
		center.z
	)


## Media anchura del torso (en unidades del modelo) según los vértices de
## pecho/abdomen/cadera. 0 si no se puede medir.
func _torso_half_width() -> float:
	if _titan_skeleton == null:
		return 0.0
	var boxes := _collect_bone_aabbs()
	var half := 0.0
	for bone_name in ["Spine2", "Spine1", "Hips"]:
		var idx := _resolve_hitbox_bone(bone_name)
		if idx < 0 or not boxes.has(idx):
			continue
		var box: AABB = boxes[idx]
		half = maxf(half, maxf(box.size.x, box.size.z) * 0.5)
	return half


# ==========================================
# CULLING DEL MODELO SKINNEADO
# ==========================================

## Estos GLB tienen el Armature con escala 0,01 y el skin compensa con escala
## 100. El AABB que Godot usa para culling es el del mesh sin skinnear (~1,9 x
## 1,6 en unidades del GLB), así que el modelo desaparece en cuanto el centro
## del titán sale de la cámara aunque el cuerpo siga en pantalla. Se amplía el
## AABB con la caja skinneada real y un margen para los extremos de animación.
func _expand_skinned_mesh_aabbs() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		if mesh_instance.skin == null:
			continue

		# Un AABB calculado contra la pose de reposo se quedaba corto cuando los
		# huesos se estiran en la animación y el modelo volvía a desaparecer.
		# Con solo tres titanes en escena, un AABB fijo gigante garantiza que
		# ningún fotograma sea cullingado por error.
		mesh_instance.custom_aabb = AABB(
			Vector3(-10000.0, -10000.0, -10000.0),
			Vector3(20000.0, 20000.0, 20000.0)
		)


## Cadena de transformadas LOCALES desde un nodo hasta la raíz del titán.
## No usar global_transform: en `_ready` la escala del nodo instanciado todavía
## no se ha propagado.
func _node_transform_in_root(node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != self:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


# ==========================================
# COLISIONES SECUNDARIAS DE BRAZOS
# ==========================================

func _setup_arm_colliders() -> void:
	_arm_colliders.clear()
	if not add_arm_colliders or _titan_skeleton == null:
		return

	for bone_name in ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm"]:
		var bone_idx := _titan_skeleton.find_bone(bone_name)
		if bone_idx < 0:
			bone_idx = _find_titan_bone_by_suffix(bone_name)
		if bone_idx < 0:
			continue

		var tip_idx := _bone_child(bone_idx)
		var rest_pose := _titan_bone_in_root(bone_idx, true)
		var rest_head: Vector3 = rest_pose.origin
		var rest_tail: Vector3 = rest_head + rest_pose.basis.y * 0.5
		if tip_idx >= 0:
			rest_tail = _titan_bone_in_root(tip_idx, true).origin
		var length: float = maxf(rest_head.distance_to(rest_tail), 0.2)

		var shape := CapsuleShape3D.new()
		shape.radius = 0.16 if bone_name.contains("Fore") else 0.2
		shape.height = maxf(length + shape.radius * 2.0, shape.radius * 2.0 + 0.05)

		var collider := CollisionShape3D.new()
		collider.name = "ArmCollider_" + bone_name
		collider.shape = shape
		add_child(collider)
		_arm_colliders.append({
			"shape": collider,
			"bone": bone_idx,
			"tip": tip_idx,
		})

	# Las animaciones se aplican en idle; este proceso recoloca los coliders
	# después para que la física del siguiente frame use la pose actual.
	set_process(true)


## Cuerpo en una capa exclusiva (16) que solo el jugador tiene en su máscara.
## Así el jugador choca con el torso del titán, pero el titán sigue sin ver al
## jugador como obstáculo (no intenta subirse a su cabeza).
func _setup_player_block(bounds: AABB) -> void:
	if _block_body != null and is_instance_valid(_block_body):
		_block_body.queue_free()
	_block_body = null

	if bounds.size.length_squared() < 0.001:
		return

	var main_shape: CapsuleShape3D = null
	if body_collider != null:
		main_shape = body_collider.shape as CapsuleShape3D
	var radius: float = main_shape.radius if main_shape != null else 0.5
	var height: float = maxf(bounds.size.y * player_block_height_ratio, radius * 2.0 + 0.05)

	var block := AnimatableBody3D.new()
	block.name = "PlayerBlock"
	block.top_level = true
	# Se sincroniza a mano en _physics_process; la interpolación interna de
	# AnimatableBody3D peleaba con ese sync y hacía que el jugador "rebote".
	block.sync_to_physics = false
	block.collision_layer = player_block_layer
	block.collision_mask = 0

	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height

	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(
		bounds.position.x + bounds.size.x * 0.5,
		bounds.position.y + height * 0.5,
		bounds.position.z + bounds.size.z * 0.5
	)
	block.add_child(collider)
	add_child(block)
	block.global_transform = global_transform
	_block_body = block


## El bloqueador es top_level para que el servidor físico lo registre; se
## sigue manualmente al titán en cada frame.
func _sync_player_block() -> void:
	if _block_body != null and is_instance_valid(_block_body):
		_block_body.global_transform = global_transform


func _bone_child(bone_idx: int) -> int:
	if _titan_skeleton == null:
		return -1
	for i in _titan_skeleton.get_bone_count():
		if _titan_skeleton.get_bone_parent(i) == bone_idx:
			return i
	return -1


func _update_arm_colliders() -> void:
	if _arm_colliders.is_empty() or _titan_skeleton == null:
		return

	for entry in _arm_colliders:
		var collider := entry.get("shape") as CollisionShape3D
		if collider == null or not is_instance_valid(collider):
			continue
		var bone_idx := int(entry.get("bone", -1))
		var tip_idx := int(entry.get("tip", -1))
		var pose := _titan_bone_in_root(bone_idx, false)
		var head: Vector3 = pose.origin
		var tail: Vector3 = head + pose.basis.y * 0.5
		if tip_idx >= 0:
			tail = _titan_bone_in_root(tip_idx, false).origin
		var axis: Vector3 = tail - head
		if axis.length_squared() < 0.0001:
			continue

		var y_axis := axis.normalized()
		var x_axis := y_axis.cross(Vector3.FORWARD)
		if x_axis.length_squared() < 0.0001:
			x_axis = y_axis.cross(Vector3.RIGHT)
		x_axis = x_axis.normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		collider.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (head + tail) * 0.5)


# ==========================================
# SONIDO
# ==========================================

## Voces y efectos sintetizados para los titanes (ver
## tools/generate_titan_sounds.py). Varios archivos = variación aleatoria.
const TITAN_SFX_DIR := "res://assets/audio/titans/"
const TITAN_SFX := {
	"groan": ["titan_groan_1.wav", "titan_groan_2.wav", "titan_groan_3.wav"],
	"roar": ["titan_roar_1.wav", "titan_roar_2.wav"],
	"hurt": ["titan_hurt_1.wav", "titan_hurt_2.wav", "titan_hurt_3.wav"],
	"death": ["titan_death_scream.wav"],
	"bodyfall": ["titan_bodyfall.wav"],
	"chomp": ["titan_chomp_1.wav", "titan_chomp_2.wav"],
	"step": ["titan_footstep_1.wav", "titan_footstep_2.wav", "titan_footstep_3.wav"],
	"breath": ["titan_breath.wav"],
}
const STEAM_SOUND_PATH := "res://assets/audio/aot/steam_loop.wav"

## Prioridad de la voz: un gemido nunca corta un rugido o el grito de muerte.
const VOICE_PRIORITY := {
	"breath": 0,
	"groan": 0,
	# Un espadazo corta el rugido (misma prioridad), pero no el grito de muerte.
	"hurt": 2,
	"roar": 2,
	"death": 3,
}

## Caché compartida entre los tres titanes (se carga una sola vez).
static var _sfx_cache: Dictionary = {}

var _voice_player: AudioStreamPlayer3D = null
var _steam_player: AudioStreamPlayer3D = null
var _voice_priority: int = -1
var _last_sfx: Dictionary = {}
var _groan_timer: float = 0.0
var _breath_timer: float = 0.0
var _hurt_cooldown_left: float = 0.0
var _spotted_player: bool = false
var _step_foot_left: bool = false


func _setup_titan_audio() -> void:
	_ensure_sound_player("steps", steps_player_path, "TitanSound_Steps", walk_step_sound)
	_ensure_sound_player("bite", bite_player_path, "TitanSound_Bite", bite_sound)
	_ensure_sound_player("roar", roar_player_path, "TitanSound_Roar", roar_sound)
	_ensure_sound_player("death", death_player_path, "TitanSound_Death", death_sound)

	# La voz sale de la cabeza, no de los pies: con titanes de 15-20 m la
	# diferencia se nota al volar a su alrededor.
	_voice_player = _sound_players.get("roar") as AudioStreamPlayer3D
	var box := _model_aabb()
	if box.size.length_squared() > 0.0001:
		var head := Vector3(box.get_center().x, box.end.y * 0.9, box.get_center().z)
		if _voice_player != null:
			_voice_player.position = head
		var bite_node := _sound_players.get("bite") as AudioStreamPlayer3D
		if bite_node != null:
			bite_node.position = head
	if _voice_player != null:
		_voice_player.finished.connect(func() -> void: _voice_priority = -1)

	_groan_timer = randf_range(3.0, 9.0)
	_breath_timer = randf_range(2.0, 5.0)
	_roar_timer = randf_range(9.0, 18.0)


func _ensure_sound_player(key: String, path: NodePath, default_name: String, default_stream: AudioStream) -> void:
	var player_node: AudioStreamPlayer3D = null
	if path != NodePath("") and has_node(path):
		player_node = get_node(path) as AudioStreamPlayer3D
	if player_node == null:
		player_node = get_node_or_null(default_name) as AudioStreamPlayer3D
	if player_node == null:
		player_node = AudioStreamPlayer3D.new()
		player_node.name = default_name
		add_child(player_node)

	# Un titán de 15-20 m tiene que oírse desde lejos. Las escenas traían 55 m
	# de alcance y `unit_size` 8, así que fuera del claro no se oía nada.
	player_node.max_distance = maxf(player_node.max_distance, sound_distance)
	player_node.unit_size = maxf(player_node.unit_size, sound_unit_size)
	player_node.attenuation_filter_cutoff_hz = 9000.0
	if player_node.stream == null and default_stream != null:
		player_node.stream = default_stream
	_sound_players[key] = player_node


## Carga (una vez) y devuelve un clip aleatorio de la categoría, sin repetir
## el último que sonó en este titán.
func _pick_titan_sfx(key: String) -> AudioStream:
	if not TITAN_SFX.has(key):
		return null
	if not _sfx_cache.has(key):
		var loaded: Array[AudioStream] = []
		for file in TITAN_SFX[key]:
			var path: String = TITAN_SFX_DIR + String(file)
			if ResourceLoader.exists(path):
				var stream := load(path) as AudioStream
				if stream != null:
					loaded.append(stream)
		_sfx_cache[key] = loaded
	var streams: Array = _sfx_cache[key]
	if streams.is_empty():
		return null
	var index := randi() % streams.size()
	if streams.size() > 1 and _last_sfx.get(key, -1) == index:
		index = (index + 1 + randi() % (streams.size() - 1)) % streams.size()
	_last_sfx[key] = index
	return streams[index] as AudioStream


## Tono de voz según el tamaño: el boss (escala 19) suena más grave que los
## titanes de 9-10 m.
func _voice_pitch() -> float:
	if voice_pitch > 0.0:
		return voice_pitch
	return clampf(pow(10.0 / _health_world_scale(), 0.3), 0.7, 1.25)


## Reproduce una voz (gemido, rugido, dolor, muerte) desde la cabeza.
func _play_voice(key: String, volume_offset_db: float = 0.0) -> bool:
	if _voice_player == null:
		return false
	var priority := int(VOICE_PRIORITY.get(key, 0))
	if _voice_player.playing and priority < _voice_priority:
		return false
	var stream := _pick_titan_sfx(key)
	if stream == null:
		return false
	_voice_player.stream = stream
	_voice_player.volume_db = voice_volume_db + volume_offset_db
	_voice_player.pitch_scale = _voice_pitch() * randf_range(0.94, 1.06)
	_voice_player.play()
	_voice_priority = priority
	return true


## Efecto puntual en uno de los reproductores del titán (pasos, mordisco...).
func _play_sfx_on(player_key: String, sfx_key: String, volume_db: float, pitch: float = 1.0) -> void:
	var node := _sound_players.get(player_key) as AudioStreamPlayer3D
	if node == null:
		return
	var stream := _pick_titan_sfx(sfx_key)
	if stream == null:
		return
	node.stream = stream
	node.volume_db = volume_db
	node.pitch_scale = pitch * randf_range(0.93, 1.07)
	node.play()


func _aot_sound() -> Node:
	if _aot_sound_node == null or not is_instance_valid(_aot_sound_node):
		_aot_sound_node = get_node_or_null("/root/AotSound")
	return _aot_sound_node


func _play_titan_sound(key: String, stream_override: AudioStream = null) -> void:
	match key:
		"roar", "groan", "hurt", "breath", "death":
			if _play_voice(key):
				return
		"bite":
			_play_sfx_on("bite", "chomp", voice_volume_db - 2.0, _voice_pitch())
			if use_original_sounds and _aot_sound() != null:
				_aot_sound().call("titan_bite", global_position)
			return
		"steps":
			_play_step_sound()
			return

	# Respaldo: los clips asignados en la escena.
	var sound_player := _sound_players.get(key) as AudioStreamPlayer3D
	if sound_player == null:
		return
	if stream_override != null:
		sound_player.stream = stream_override
	if sound_player.stream == null:
		return
	sound_player.pitch_scale = randf_range(0.92, 1.08)
	sound_player.play()


## Pisada: golpe grave sintetizado en el pie que apoya + la pisada original
## del juego como capa de textura.
func _play_step_sound() -> void:
	var node := _sound_players.get("steps") as AudioStreamPlayer3D
	var foot_pos := global_position
	if _titan_skeleton != null:
		_step_foot_left = not _step_foot_left
		var foot := _resolve_hitbox_bone("LeftFoot" if _step_foot_left else "RightFoot")
		if foot >= 0:
			var local := _titan_bone_in_root(foot, false).origin
			foot_pos = global_transform * Vector3(local.x, 0.0, local.z)
			if node != null:
				node.global_position = foot_pos
	var scale_boost := clampf((_health_world_scale() - 9.0) * 0.35, 0.0, 4.0)
	# Pisada dentro del río: salpicadura y chapoteo en vez de solo el golpe.
	var river := _river_physics()
	if river != null and float(river.call("depth_at", Vector3(foot_pos.x, global_position.y + 0.2, foot_pos.z))) > 0.0:
		var surface: float = river.call("surface_y")
		TitanFX.splash(get_tree(), Vector3(foot_pos.x, surface, foot_pos.z), _health_world_scale() * 0.45)
		if _wade_streams.is_empty():
			for p in ["res://assets/audio/water/titan_wade_1.wav", "res://assets/audio/water/titan_wade_2.wav"]:
				if ResourceLoader.exists(p):
					_wade_streams.append(load(p))
		if node != null and not _wade_streams.is_empty():
			node.stream = _wade_streams[randi() % _wade_streams.size()]
			node.volume_db = step_volume_db + scale_boost
			node.pitch_scale = _voice_pitch() * randf_range(0.9, 1.05)
			node.play()
		return
	_play_sfx_on("steps", "step", step_volume_db + scale_boost, _voice_pitch())
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("titan_step", foot_pos, step_volume_db - 6.0 + scale_boost)


func _play_steps(speed: float, delta: float) -> void:
	_step_timer -= delta
	if _step_timer > 0.0:
		return
	var running := speed >= _effective_run_speed() * 0.9
	_play_titan_sound("steps")
	_step_timer = _step_interval(running)


## Intervalo entre pasos. Si el clip va sincronizado con la zancada, se usa el
## ritmo real del clip (dos pasos por ciclo) para que el sonido cuadre.
func _step_interval(running: bool) -> float:
	var base := run_step_interval if running else walk_step_interval
	if not _locomotion_synced or animation_player == null:
		return base

	var clip_name := animation_player.current_animation
	if clip_name == &"" or not animation_player.has_animation(clip_name):
		return base

	var clip := animation_player.get_animation(clip_name)
	var clip_scale := animation_player.speed_scale
	if clip == null or clip_scale <= 0.01:
		return base

	return (clip.length * 0.5) / clip_scale


func _distance_to_player() -> float:
	if player == null or not is_instance_valid(player):
		return INF
	return global_position.distance_to(player.global_position)


func _update_titan_audio(delta: float) -> void:
	if is_dead:
		return
	_hurt_cooldown_left = maxf(_hurt_cooldown_left - delta, 0.0)
	var distance := _distance_to_player()
	var dormant := is_boss and not _boss_awake

	# Rugido al detectar al jugador por primera vez (se rearma cuando se aleja).
	if not dormant:
		if not _spotted_player and distance <= spot_distance:
			_spotted_player = true
			_play_titan_sound("roar")
			_roar_timer = randf_range(14.0, 27.0)
		elif _spotted_player and distance > spot_distance * 1.6:
			_spotted_player = false

	# Rugido de caza de vez en cuando mientras persigue.
	_roar_timer -= delta
	if _roar_timer <= 0.0:
		_roar_timer = randf_range(14.0, 27.0)
		if not dormant and _attack_time_left <= 0.0 and distance <= sound_distance:
			_play_titan_sound("roar")

	# Gemidos guturales constantes (el sonido característico de los titanes).
	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_groan_timer = randf_range(groan_interval_min, groan_interval_max)
		if distance <= sound_distance:
			_play_voice("groan", -3.0)

	# Respiración pesada cuando el jugador está cerca.
	_breath_timer -= delta
	if _breath_timer <= 0.0:
		_breath_timer = randf_range(4.0, 7.0)
		if distance <= breath_distance:
			_play_voice("breath", -5.0)


## Gruñido de dolor al recibir un golpe que no lo mata.
func _play_hurt_sound() -> void:
	if _hurt_cooldown_left > 0.0:
		return
	_hurt_cooldown_left = hurt_sound_cooldown
	_play_voice("hurt")


## Muerte estilo AoT: grito, el cuerpo se desploma y se evapora con vapor.
func _play_death_sounds() -> void:
	_play_voice("death", 2.0)
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("titan_death", global_position)
	_start_steam()
	# El cadáver se evapora: columna de vapor sobre el cuerpo.
	var s := _health_world_scale()
	var box := _model_aabb()
	_death_steam = TitanFX.steam_column(get_tree(),
		global_position + Vector3.UP * box.get_center().y * s, s, maxf(box.size.x, box.size.z) * s * 0.3)


func _play_bodyfall_sound() -> void:
	var node := _sound_players.get("death") as AudioStreamPlayer3D
	if node != null:
		node.global_position = global_position
	_play_sfx_on("death", "bodyfall", step_volume_db + 4.0, _voice_pitch())


func _start_steam() -> void:
	if not ResourceLoader.exists(STEAM_SOUND_PATH):
		return
	var stream := load(STEAM_SOUND_PATH) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var looped := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		var channels := 2 if looped.stereo else 1
		looped.loop_end = looped.data.size() / (2 * channels)
		stream = looped
	_steam_player = AudioStreamPlayer3D.new()
	_steam_player.name = "TitanSound_Steam"
	_steam_player.stream = stream
	_steam_player.max_distance = sound_distance
	_steam_player.unit_size = sound_unit_size
	_steam_player.volume_db = -30.0
	_steam_player.position = _model_aabb().get_center()
	add_child(_steam_player)
	_steam_player.play()
	var tween := create_tween()
	tween.tween_property(_steam_player, "volume_db", -4.0, 1.2)


# ==========================================
# BRAZOS CORTADOS QUE VUELVEN A CRECER
# ==========================================

const KillCam := preload("res://scripts/efectos/kill_cam.gd")

## Zona de hitbox -> [lado, hueso donde se corta].
const ARM_CUT_ZONES := {
	"UpperArmL": ["L", "LeftArm"], "ForearmL": ["L", "LeftForeArm"], "HandL": ["L", "LeftForeArm"],
	"UpperArmR": ["R", "RightArm"], "ForearmR": ["R", "RightForeArm"], "HandR": ["R", "RightForeArm"],
}
const ARM_SIDE_ZONES := {
	"L": ["UpperArmL", "ForearmL", "HandL"],
	"R": ["UpperArmR", "ForearmR", "HandR"],
}

@export_group("Brazos cortados")
## Cortes en el mismo brazo para arrancarlo.
@export var arm_cut_hits: int = 2
## Segundos hasta que el brazo empieza a regenerarse (10-12 según el titán).
@export var arm_regrow_delay: float = 11.0
## Segundos que tarda en volver a crecer del todo.
@export var arm_regrow_duration: float = 3.5

## Zona de la última estocada (la pone sword_hitbox.gd antes de golpear).
var last_hit_zone: String = ""
var _kill_style: String = ""
var _killer: Node = null
var _arm_hits: Dictionary = {"L": 0, "R": 0}
## lado -> {bone, wait, grow, steam_left, layers}
var _severed: Dictionary = {}
var _scale_tracks_stripped: Dictionary = {}


func has_arm(side: String) -> bool:
	return not _severed.has(side)


func _register_arm_cut(hit_point: Vector3, from_dir: Vector3) -> void:
	if is_dead or not ARM_CUT_ZONES.has(last_hit_zone):
		return
	var info: Array = ARM_CUT_ZONES[last_hit_zone]
	var side := String(info[0])
	if _severed.has(side):
		return
	_arm_hits[side] = int(_arm_hits[side]) + 1
	if int(_arm_hits[side]) >= arm_cut_hits:
		_arm_hits[side] = 0
		sever_arm(side, String(info[1]), hit_point, from_dir)


## Arranca el brazo desde `bone_name`: el trozo cae al suelo y el muñón echa
## sangre y vapor. A los `arm_regrow_delay` s vuelve a crecer poco a poco.
func sever_arm(side: String, bone_name: String, hit_point: Vector3 = Vector3.INF, from_dir: Vector3 = Vector3.ZERO) -> void:
	if _titan_skeleton == null or _severed.has(side):
		return
	var idx := _resolve_hitbox_bone(bone_name)
	if idx < 0:
		return
	_strip_scale_tracks(idx)
	var hand_idx := _resolve_hitbox_bone("LeftHand" if side == "L" else "RightHand")
	var a := _titan_skeleton.global_transform * _titan_skeleton.get_bone_global_pose(idx).origin
	var b := a + Vector3.DOWN * 3.0
	if hand_idx >= 0:
		b = _titan_skeleton.global_transform * _titan_skeleton.get_bone_global_pose(hand_idx).origin
	_spawn_fallen_arm(a, b, from_dir)
	_titan_skeleton.set_bone_pose_scale(idx, Vector3.ONE * 0.02)
	# Sin hitboxes en el brazo que ya no está.
	var layers := {}
	if hitboxes != null:
		for zone: String in ARM_SIDE_ZONES[side]:
			var area := hitboxes.get_node_or_null(NodePath(zone)) as Area3D
			if area != null:
				layers[zone] = area.collision_layer
				area.set_deferred("collision_layer", 0)
	_severed[side] = {"bone": idx, "wait": arm_regrow_delay, "grow": 0.0, "steam_left": 0.0, "layers": layers}
	var p := hit_point if hit_point != Vector3.INF else a
	TitanFX.blood(get_tree(), p, (from_dir.normalized() if from_dir.length_squared() > 0.01 else Vector3.UP) + Vector3.UP * 0.5, _health_world_scale() * 1.4, true)
	TitanFX.steam(get_tree(), a, _health_world_scale(), 1.6)
	_play_hurt_sound()
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("play_3d", "blood_hit", a, 4.0, 0.8, 0.05, 120.0)
	if _is_player(player) and from_dir != Vector3.ZERO:
		ScoreSystem.report(get_tree(), "arm", self, player)
	# Pierde fuerza mientras le falta el brazo.
	take_damage(max_health * 0.08)


## Quita las pistas de escala de ese hueso para que la animación no le
## devuelva el tamaño mientras el brazo no está.
func _strip_scale_tracks(bone_idx: int) -> void:
	if _scale_tracks_stripped.has(bone_idx) or animation_player == null:
		return
	_scale_tracks_stripped[bone_idx] = true
	var bone_name := _titan_skeleton.get_bone_name(bone_idx)
	for clip_name in animation_player.get_animation_list():
		var clip := animation_player.get_animation(clip_name)
		var t := clip.get_track_count() - 1
		while t >= 0:
			if clip.track_get_type(t) == Animation.TYPE_SCALE_3D and String(clip.track_get_path(t)).ends_with(":" + bone_name):
				clip.remove_track(t)
			t -= 1


func _tick_severed(delta: float) -> void:
	if _titan_skeleton == null:
		return
	for side in _severed.keys():
		var s: Dictionary = _severed[side]
		var idx := int(s["bone"])
		s["steam_left"] = float(s["steam_left"]) - delta
		var stump := _titan_skeleton.global_transform * _titan_skeleton.get_bone_global_pose(idx).origin
		if float(s["wait"]) > 0.0:
			s["wait"] = float(s["wait"]) - delta
			_titan_skeleton.set_bone_pose_scale(idx, Vector3.ONE * 0.02)
			if float(s["steam_left"]) <= 0.0 and not is_dead:
				s["steam_left"] = 1.4
				TitanFX.steam(get_tree(), stump, _health_world_scale() * 0.6, 0.7)
			continue
		# Regeneración: crece poco a poco entre vapor.
		var g := minf(float(s["grow"]) + delta / maxf(arm_regrow_duration, 0.1), 1.0)
		s["grow"] = g
		var k := lerpf(0.02, 1.0, smoothstep(0.0, 1.0, g))
		_titan_skeleton.set_bone_pose_scale(idx, Vector3.ONE * k)
		if float(s["steam_left"]) <= 0.0:
			s["steam_left"] = 0.45
			TitanFX.steam(get_tree(), stump, _health_world_scale() * 0.9, 1.4)
		if g >= 1.0:
			_titan_skeleton.set_bone_pose_scale(idx, Vector3.ONE)
			if hitboxes != null and not is_dead:
				var layers: Dictionary = s["layers"]
				for zone in layers.keys():
					var area := hitboxes.get_node_or_null(NodePath(String(zone))) as Area3D
					if area != null:
						area.collision_layer = int(layers[zone])
			_severed.erase(side)


## El trozo de brazo cae con física, sangra y se evapora como en el anime.
func _spawn_fallen_arm(a: Vector3, b: Vector3, from_dir: Vector3) -> void:
	var length := maxf(a.distance_to(b), 1.0)
	var radius := clampf(length * 0.19, 0.4, 4.0)
	var body := RigidBody3D.new()
	body.name = "BrazoCortado"
	body.add_to_group("floats")
	body.collision_layer = 32
	body.collision_mask = 1 | 32
	body.mass = 40.0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = length + radius * 2.0
	cs.shape = cap
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = length + radius * 2.0
	cm.radial_segments = 12
	cm.rings = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = _skin_color()
	m.roughness = 0.7
	cm.material = m
	mi.mesh = cm
	body.add_child(mi)
	# Extremo del corte (rojo).
	var cut := MeshInstance3D.new()
	var cutm := SphereMesh.new()
	cutm.radius = radius * 1.02
	cutm.height = radius * 0.6
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.55, 0.05, 0.04)
	cutm.material = red
	cut.mesh = cutm
	cut.position = Vector3(0, length * 0.5 + radius * 0.6, 0)
	body.add_child(cut)
	var root: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	root.add_child(body)
	var mid := (a + b) * 0.5
	var axis := (a - b).normalized()
	var basis := Basis(Quaternion(Vector3.UP, axis)) if axis.length_squared() > 0.01 and absf(axis.dot(Vector3.UP)) < 0.999 else Basis.IDENTITY
	body.global_transform = Transform3D(basis, mid)
	var push := Vector3(from_dir.x, 0.0, from_dir.z)
	body.linear_velocity = (push.normalized() * 4.0 if push.length_squared() > 0.01 else Vector3.ZERO) + Vector3.DOWN * 2.0
	body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.5
	var tree := get_tree()
	# Temporizador hijo del brazo: si el brazo desaparece antes, se va con él.
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = 7.0
	t.autostart = true
	body.add_child(t)
	t.timeout.connect(func() -> void:
		if is_instance_valid(body):
			TitanFX.steam(tree, body.global_position, radius * 4.0, 2.0)
			var tw := body.create_tween()
			tw.tween_property(body, "scale", Vector3.ONE * 0.05, 2.5)
			tw.tween_callback(body.queue_free))


func _skin_color() -> Color:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var mat := mi.get_active_material(0) as BaseMaterial3D
		if mat != null:
			var c := mat.albedo_color
			# Con textura, el color base suele ser blanco: tono de piel de titán.
			return Color(0.78, 0.55, 0.46) if c.r > 0.95 and c.g > 0.95 else c
	return Color(0.78, 0.55, 0.46)

# ==========================================
# AGARRE, RODILLAS Y CORTE SEGÚN VELOCIDAD (como RAoTFG)
# ==========================================

const ScoreSystem := preload("res://scripts/sistema/score_system.gd")
const GRAB_ESCAPE := preload("res://scripts/efectos/grab_escape.gd")

const LEG_CUT_ZONES := {
	"ThighL": "L", "ShinL": "L", "FootL": "L",
	"ThighR": "R", "ShinR": "R", "FootR": "R",
}

@export_group("Agarre y cortes (RAoTFG)")
## Probabilidad de que un golpe sea un agarre (con escape por teclas).
@export_range(0.0, 1.0) var grab_chance: float = 0.5
## Velocidad mínima (m/s) para cortar la nuca de un tajo. 0 = sin mínimo.
@export var nape_min_speed: float = 0.0
## Cortes en la misma pierna para tumbarlo de rodillas.
@export var knee_cut_hits: int = 2
## Segundos de rodillas antes de levantarse.
@export var cripple_time: float = 7.0

var _grabbed: Node3D = null
var _leg_hits: Dictionary = {"L": 0, "R": 0}
var _crippled_left: float = 0.0
var _cripple_tween: Tween = null


func _is_player(n: Node) -> bool:
	return n is CharacterBody3D and is_instance_valid(n) and "camera" in n and "dead" in n


func is_crippled() -> bool:
	return _crippled_left > 0.0


func _too_slow_for_nape(attacker: Node) -> bool:
	if nape_min_speed <= 0.0 or is_crippled() or not _is_player(attacker):
		return false
	# Levi (marcado al aparecer) corta la nuca aunque llegue despacio. El resto
	# de jugadores sí deben cumplir la velocidad mínima del game.
	if attacker.has_meta("nape_speed_exempt") and bool(attacker.get_meta("nape_speed_exempt")):
		return false
	return (attacker as CharacterBody3D).velocity.length() < nape_min_speed


# ---------- Rodillas ----------

func _register_leg_cut() -> void:
	if is_dead or not LEG_CUT_ZONES.has(last_hit_zone) or is_crippled():
		return
	var side := String(LEG_CUT_ZONES[last_hit_zone])
	_leg_hits[side] = int(_leg_hits[side]) + 1
	if int(_leg_hits[side]) >= knee_cut_hits:
		_leg_hits = {"L": 0, "R": 0}
		cripple()


## Cae de rodillas: se queda quieto, más bajo y con la nuca a tiro.
func cripple() -> void:
	if is_dead:
		return
	_crippled_left = cripple_time
	_stagger_left = maxf(_stagger_left, cripple_time)
	_attack_time_left = 0.0
	_attack_hit_pending = false
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	var model := _find_model_root()
	if model != null:
		if _tilt_tween != null and _tilt_tween.is_valid():
			_tilt_tween.kill()
		var drop := _model_aabb().end.y * 0.3
		var down := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(18.0)), Vector3(0, -drop, 0)) * _model_rest
		if _cripple_tween != null and _cripple_tween.is_valid():
			_cripple_tween.kill()
		_cripple_tween = create_tween()
		_cripple_tween.tween_property(model, "transform", down, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_cripple_tween.tween_interval(maxf(cripple_time - 1.6, 0.5))
		_cripple_tween.tween_property(model, "transform", _model_rest, 1.1).set_ease(Tween.EASE_IN_OUT)
	TitanFX.dust(get_tree(), global_position, _health_world_scale() * 0.7, 26)
	_play_titan_sound("roar")
	if use_original_sounds and _aot_sound() != null:
		_aot_sound().call("play_3d", "stomp", global_position, 6.0, 0.6, 0.05, 160.0)
	if _is_player(player):
		ScoreSystem.report(get_tree(), "knee", self, player)
	get_tree().create_timer(cripple_time, false).timeout.connect(func() -> void:
		_crippled_left = 0.0)


# ---------- Agarre ----------

func _try_grab() -> bool:
	if not _is_player(player) or bool(player.get("dead")):
		return false
	if player.has_method("get_form") and String(player.call("get_form")) == "titan":
		return false
	if get_tree().get_first_node_in_group("grab_escape") != null:
		return false
	if randf() > grab_chance:
		return false
	_start_grab(player)
	return true


func _grab_hand_point() -> Vector3:
	var hand := _resolve_hitbox_bone("RightHand" if has_arm("R") else "LeftHand")
	if _titan_skeleton != null and hand >= 0:
		return _titan_skeleton.global_transform * _titan_skeleton.get_bone_global_pose(hand).origin
	return global_position + Vector3.UP * _model_aabb().end.y * _health_world_scale() * 0.6 + global_transform.basis.z * 3.0


func _start_grab(victim: Node3D) -> void:
	_grabbed = victim
	victim.process_mode = Node.PROCESS_MODE_DISABLED
	(victim as CharacterBody3D).velocity = Vector3.ZERO
	_play_voice("breath", 2.0)
	var ui := CanvasLayer.new()
	ui.set_script(GRAB_ESCAPE)
	ui.set("titan", self)
	ui.set("victim", victim)
	# Los titanes grandes aprietan más rápido.
	ui.set("time_limit", 3.6 if not is_boss else 3.0)
	ui.connect("finished", _on_grab_finished)
	get_tree().current_scene.add_child(ui)


func _hold_grabbed() -> void:
	if not is_instance_valid(_grabbed):
		_grabbed = null
		return
	velocity = Vector3.ZERO
	_grabbed.global_position = _grab_hand_point() + Vector3.DOWN * 0.8
	if player != null and is_instance_valid(player):
		_face_direction(player.global_position - global_position, get_physics_process_delta_time())


func _on_grab_finished(escaped: bool) -> void:
	var victim := _grabbed
	_grabbed = null
	if victim == null or not is_instance_valid(victim):
		return
	victim.process_mode = Node.PROCESS_MODE_INHERIT
	if escaped:
		# Se libera girando con las espadas y le corta la mano (HandContact).
		var away := (victim.global_position - global_position)
		away.y = 0.0
		(victim as CharacterBody3D).velocity = away.normalized() * 16.0 + Vector3.UP * 12.0
		victim.set("_invulnerability", 2.0)
		var side := "R" if has_arm("R") else "L"
		sever_arm(side, "RightForeArm" if side == "R" else "LeftForeArm", victim.global_position, away)
		ScoreSystem.report(get_tree(), "escape", self, victim)
		_attack_cooldown_left = 2.5
	else:
		# Devorado.
		TitanFX.blood(get_tree(), victim.global_position, Vector3.UP, _health_world_scale(), true)
		_play_titan_sound("bite")
		if use_original_sounds and _aot_sound() != null:
			_aot_sound().call("play_3d", "blood_eat", victim.global_position, 4.0, 1.0, 0.05, 120.0)
		victim.set("_invulnerability", 0.0)
		victim.call("take_damage", 99999.0, true)


# ==========================================
# CINEMÁTICAS (las llama story_director.gd fotograma a fotograma, también
# con el titán congelado): puntos de los huesos y un brazo guiado.
# ==========================================

func bone_point(bone_name: String) -> Vector3:
	var b := _resolve_hitbox_bone(bone_name)
	if _titan_skeleton != null and b >= 0:
		return _titan_skeleton.global_transform * _titan_skeleton.get_bone_global_pose(b).origin
	return global_position


func hand_point() -> Vector3:
	return _grab_hand_point()


## Boca: un poco por delante y por debajo del centro de la cabeza.
func mouth_point() -> Vector3:
	var head := bone_point("Head")
	var unit := maxf(head.distance_to(bone_point("Neck")), 0.3)
	var fwd := global_transform.basis.z.normalized()
	return head + fwd * unit * 0.9 - Vector3.UP * unit * 0.35


func _cine_side() -> String:
	return "Right" if has_arm("R") else "Left"


## Gira un hueso (pose global) para que su hijo apunte en `world_dir`.
func _cine_aim(idx: int, cidx: int, world_dir: Vector3, weight: float, parent_g: Transform3D) -> Transform3D:
	var sk := _titan_skeleton
	var g := parent_g * sk.get_bone_pose(idx)
	var cur := (g.basis * sk.get_bone_pose(cidx).origin).normalized()
	var target := (sk.global_transform.basis.inverse() * world_dir).normalized()
	var axis := cur.cross(target)
	if axis.length_squared() > 0.000001:
		g.basis = Basis(axis.normalized(), cur.angle_to(target)) * g.basis
	sk.set_bone_global_pose_override(idx, g, weight, true)
	return g


## Lleva la mano (con el codo doblado hacia abajo) hacia `target`.
func cine_reach(target: Vector3, weight: float) -> void:
	if _titan_skeleton == null:
		return
	var side := _cine_side()
	var ua := _resolve_hitbox_bone(side + "Arm")
	var fa := _resolve_hitbox_bone(side + "ForeArm")
	var hd := _resolve_hitbox_bone(side + "Hand")
	if ua < 0 or fa < 0 or hd < 0:
		return
	var sk := _titan_skeleton
	var parent := sk.get_bone_parent(ua)
	var parent_g := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var shoulder := sk.global_transform * (parent_g * sk.get_bone_pose(ua)).origin
	var to := target - shoulder
	var elbow := shoulder + to * 0.5 + Vector3.DOWN * to.length() * 0.28
	var g_ua := _cine_aim(ua, fa, elbow - shoulder, weight, parent_g)
	var elbow_real := sk.global_transform * (g_ua * sk.get_bone_pose(fa)).origin
	_cine_aim(fa, hd, target - elbow_real, weight, g_ua)


func cine_release() -> void:
	if _titan_skeleton == null:
		return
	for n: String in ["Arm", "ForeArm"]:
		var idx := _resolve_hitbox_bone(_cine_side() + n)
		if idx >= 0:
			_titan_skeleton.set_bone_global_pose_override(idx, Transform3D.IDENTITY, 0.0, false)

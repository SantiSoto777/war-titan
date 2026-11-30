extends Node
## MODO HISTORIA — El arco de Trost (escena propia: scenes/historia/trost.tscn).
##
## Prólogo + 5 capítulos. Cada capítulo alterna cinemáticas (cámara propia,
## franjas de cine, narrador japonés con subtítulos, personajes del reparto
## con sus poses y diálogos) con misiones interactivas al estilo de los
## juegos de acción de AoT: objetivo, cronómetro, enemigos y tarjeta de
## resultados con rango. Si una misión falla, se repite desde su inicio.
##
##   Prólogo  — Año 850: cien años tras las murallas; graduación de la 104.
##   Cap. 1   — El regreso del Titán Colosal (Eren cadete en la muralla).
##   Cap. 2   — La caída de Trost (escuadrón 34, Thomas, Armin).
##   Cap. 3   — El titán que caza titanes (cadetes en el cuartel).
##   Cap. 4   — Operación: sellar la brecha (Pixis, Ian, Rico, Mitabi).
##   Cap. 5   — Las alas de la libertad (Levi protege a Eren).
##
## Eren humano es el cadete (EREN JAEGER.glb). En el arco no aparece el Eren
## adulto: la forma titán se juega con eren.tscn, bloqueada en titán.
##
## Textos: assets/story/trost_story.json · Voz del narrador:
## assets/audio/story/heygen/ja/<id>.wav primero, y luego el respaldo local.

const UI_SCRIPT := preload("res://scripts/historia/story_ui.gd")
const COLOSSAL_SCRIPT := preload("res://scripts/historia/colossal_titan.gd")
const BOULDER_SCRIPT := preload("res://scripts/historia/boulder.gd")
const TitanFX := preload("res://scripts/efectos/titan_fx.gd")
const ACTOR := preload("res://scripts/personajes/aot_character.gd")
const ACTOR_DIR := "res://scenes/personajes/cast/actores/"
const STORY_JSON := "res://assets/story/trost_story.json"
const NARRATION_DIR := "res://assets/audio/story/"
const TITAN_SCENES := ["res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/TITAN2.tscn",
	"res://scenes/titanes/nuevos/TITAN_3.tscn", "res://scenes/titanes/nuevos/TITAN_4.tscn",
	"res://scenes/titanes/nuevos/TITAN_5.tscn", "res://scenes/titanes/nuevos/TITAN_6.tscn",
	"res://scenes/titanes/nuevos/TITAN_7.tscn", "res://scenes/titanes/nuevos/TITAN_8.tscn"]
const EREN_TITAN_GLB := "res://assets/characters/EREN TITAN/EREN TITAN.glb"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const MUSIC_TENSE := "res://assets/audio/UI MUSIC/Shingeki no Kyojin - Attack on Titan Fight Theme.mp3"

## Valores por defecto (si la escena no trae StoryPoints).
var GATE := Vector3(6.0, 0.0, -226.0)
var GATE_OUTSIDE := Vector3(6.0, 0.0, -310.0)
var EREN_START := Vector3(6.0, 0.0, -245.9)
var VANGUARD := Vector3(6.0, 0.0, -175.0)
var HQ := Vector3(54.0, 0.0, -45.0)
var BOULDER_START := Vector3(6.0, 0.0, -120.0)
var REAR_GUARD := Vector3(6.0, 0.0, -20.0)

## Saltar capítulos (para probar): 0 = desde el prólogo.
@export var start_chapter: int = 0

var ui: UI_SCRIPT
var _data: Dictionary = {}
var _narr_player: AudioStreamPlayer
var _music: AudioStreamPlayer
var _cam: Camera3D
var _world: Node3D
var _player: CharacterBody3D
var _in_cinematic: bool = false
var _colossal: COLOSSAL_SCRIPT = null
var _boulder: BOULDER_SCRIPT = null
var _eren_prop_pos: Vector3 = Vector3.ZERO
var _props: Array = []
var _actors: Dictionary = {}
var _titan_counter: int = 0
var _mission_titans: Array = []
var _total := {"time": 0.0, "kills": 0, "damage": 0.0, "ranks": []}
var _shot_from_pos: Vector3
var _shot_from_look: Vector3
var _shot_to_pos: Vector3
var _shot_to_look: Vector3


func _ready() -> void:
	_world = get_parent() as Node3D
	_data = _load_json()
	_read_story_points()
	ui = UI_SCRIPT.new()
	ui.name = "StoryUI"
	add_child(ui)
	_narr_player = AudioStreamPlayer.new()
	_narr_player.volume_db = 2.0
	add_child(_narr_player)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -12.0
	add_child(_music)
	_cam = Camera3D.new()
	_cam.name = "StoryCamera"
	_cam.far = 2500.0
	_cam.fov = 62.0
	_world.add_child.call_deferred(_cam)
	start_chapter = int(get_tree().root.get_meta("story_start_chapter", start_chapter))
	_run.call_deferred()


func _load_json() -> Dictionary:
	var res: Variant = load(STORY_JSON) if ResourceLoader.exists(STORY_JSON) else null
	if res is JSON and (res as JSON).data is Dictionary:
		return (res as JSON).data
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORY_JSON))
	return parsed if parsed is Dictionary else {}


## Los puntos clave del mapa vienen de los Marker3D de StoryPoints.
func _read_story_points() -> void:
	var pts := _world.get_node_or_null(^"StoryPoints")
	if pts == null:
		return
	GATE = _marker(pts, "Gate", GATE)
	GATE_OUTSIDE = _marker(pts, "GateOutside", GATE_OUTSIDE)
	EREN_START = _marker(pts, "ErenStart", EREN_START)
	VANGUARD = _marker(pts, "Vanguard", VANGUARD)
	HQ = _marker(pts, "HQ", HQ)
	BOULDER_START = _marker(pts, "BoulderStart", BOULDER_START)
	REAR_GUARD = _marker(pts, "RearGuard", REAR_GUARD)


## Punto de StoryPoints (Marker3D en trost.tscn, movible en el editor).
func _point(marker_name: String, fallback: Vector3) -> Vector3:
	var pts := _world.get_node_or_null(^"StoryPoints")
	return _marker(pts, marker_name, fallback) if pts != null else fallback


func _marker(pts: Node, marker_name: String, fallback: Vector3) -> Vector3:
	var m := pts.get_node_or_null(NodePath(marker_name)) as Node3D
	return m.position if m != null else fallback


# ==========================================
# SECUENCIA
# ==========================================

func _run() -> void:
	await get_tree().process_frame
	# Espera a que las murallas y el distrito tengan colisión (se crea diferida).
	for i in 4:
		await get_tree().physics_frame
	_prepare_world()
	ui.fade_to(1.0, 0.01)
	# Pruebas: ejecuta solo una escena (tests/_shots_story_scenes.gd).
	var only := String(get_tree().root.get_meta("story_test_scene", ""))
	if only != "":
		await _test_scene(only)
		return
	if start_chapter <= 0:
		await _prologue()
	if start_chapter <= 1:
		await _chapter_1()
	if start_chapter <= 2:
		await _chapter_2()
	if start_chapter <= 3:
		await _chapter_3()
	if start_chapter <= 4:
		await _chapter_4()
	if start_chapter <= 5:
		await _chapter_5()
	await _ending()


func _test_scene(which: String) -> void:
	match which:
		"intro":
			await _intro()
		"thomas":
			await _use_player("eren_jaeger", VANGUARD + Vector3(0, 0, 10), GATE)
			_cinematic(true)
			await ui.fade_to(0.0, 0.3)
			var thomas := _actor("thomas", VANGUARD + Vector3(-3, 0, 12), GATE)
			await (thomas as ACTOR).odm_fly(_on_ground(VANGUARD + Vector3(-16, 0, -6)), 1.0, 11.0, 1.5)
			var away := thomas.global_position - _player.global_position
			away.y = 0.0
			var abnormal := _spawn_titan(thomas.global_position + away.normalized() * 6.0 + Vector3(2, 0, 0), 1)
			_freeze_titan(abnormal, true)
			await _titan_eats(abnormal, thomas, "thomas_c2b")
		"marco":
			await _use_player("eren_jaeger", VANGUARD + Vector3(0, 0, 10), GATE)
			await _marco_betrayal()
		"armin":
			await _use_player("eren_jaeger", VANGUARD + Vector3(0, 0, 10), GATE)
			_cinematic(true)
			await _eren_saves_armin()
		"roca":
			await _use_player("eren_titan", BOULDER_START + Vector3(0, 0, 30), BOULDER_START)
			_cinematic(true)
			_boulder = BOULDER_SCRIPT.new()
			_boulder.name = "RocaDeTrost"
			_world.add_child(_boulder)
			_boulder.global_position = _on_ground(BOULDER_START) + Vector3.UP * 4.5
			_boulder.target = GATE
			await _wait(0.5)
			await _titan_lifts_rock()
	get_tree().root.set_meta("story_test_done", true)


func _prepare_world() -> void:
	# Ningún titán del arcade (ni el Bestia) en Trost.
	for t in get_tree().get_nodes_in_group("titan"):
		t.queue_free()
	_player = _world.get_node_or_null(^"Player") as CharacterBody3D
	_setup_player_for_story()
	# Puntos y rachas como en el arcade (cada misión suma y da bonificaciones).
	_score = CanvasLayer.new()
	_score.set_script(SCORE_SCRIPT)
	_score.name = "Puntuacion"
	add_child(_score)


func _setup_player_for_story() -> void:
	if _player == null:
		return
	_set_player_blades_deployed(not _in_cinematic)
	# Al morir: pantalla de muerte (revivir / reintentar misión / menú).
	_player.set("auto_respawn", false)
	if _player.has_signal("player_died") and not _player.is_connected("player_died", _on_player_died):
		_player.connect("player_died", _on_player_died)
	var quips := _player.get_node_or_null(^"CharacterQuips")
	if quips != null:
		quips.set("story_mode", true)
		quips.process_mode = Node.PROCESS_MODE_ALWAYS


func _set_player_blades_deployed(value: bool) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var attachments := _player.get_node_or_null(^"PlayerAttachments")
	if attachments != null and attachments.has_method("set_blades_deployed"):
		attachments.call("set_blades_deployed", value)


## Cambia de personaje jugable: "eren_jaeger" (cadete), "eren_titan" o "levi".
func _use_player(kind: String, pos: Vector3, face_to: Vector3) -> void:
	var current := ""
	if _player != null and is_instance_valid(_player):
		if "character_id" in _player:
			current = String(_player.get("character_id"))
		elif _player.has_method("get_form"):
			current = "eren_titan"
		else:
			current = "levi"
	if current != kind and _world.has_method("spawn_player"):
		var choice := "eren" if kind == "eren_titan" else kind
		var xf := Transform3D(Basis.IDENTITY, _on_ground(pos) + Vector3.UP * 1.0)
		_player = _world.call("spawn_player", choice, xf) as CharacterBody3D
		if kind == "eren_titan" and _player != null:
			# Directo a la forma titán en el mismo frame: no se ve ningún Eren humano.
			_player.call("toggle_transform")
			_player.call("_hide_transformation_video")
			_player.set("lock_form", true)
		await get_tree().process_frame
		_setup_player_for_story()
		_silence_player_music()
	_place_player(pos, face_to)


# ==========================================
# UTILIDADES DE CINE
# ==========================================

func _ground(x: float, z: float) -> float:
	var space := _world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300, z), Vector3(x, -50, z))
	q.collision_mask = 1
	if _player != null and is_instance_valid(_player):
		q.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else 0.0


## Punto a la altura real del suelo (o de lo alto de la muralla).
func _g(p: Vector3) -> Vector3:
	return _on_ground(p)


func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, _ground(p.x, p.z), p.z)


func _overlay_nodes() -> Array:
	var out := []
	if _player == null or not is_instance_valid(_player):
		return out
	for n in ["HUD", "NapeAssist"]:
		var node := _player.get_node_or_null(NodePath(n))
		if node != null:
			out.append(node)
	if _score != null and is_instance_valid(_score):
		out.append(_score)
	return out


## Modo cine: cámara propia, franjas negras, sin HUD y el jugador congelado.
func _cinematic(on: bool) -> void:
	_in_cinematic = on
	ui.letterbox(on)
	# Fuera de cámara los personajes viven: suben a tejados, miran, señalan...
	for a in _actors.values():
		if is_instance_valid(a) and a.has_method("set_swords_visible"):
			a.call("set_swords_visible", not on)
		if is_instance_valid(a) and a.has_method("set_ambient"):
			a.call("set_ambient", not on)
	for node in _overlay_nodes():
		node.set("visible", not on)
	if _player != null and is_instance_valid(_player):
		_set_player_blades_deployed(not on)
		# Quieto pero respirando en su animación de reposo (si no, pose T).
		var ap := _player.get("animation_player") as AnimationPlayer
		if on and _player.has_method("update_movement_animation") and _player.is_physics_processing():
			_player.call("update_movement_animation", Vector2.ZERO)
		if ap != null:
			ap.process_mode = Node.PROCESS_MODE_PAUSABLE if on else Node.PROCESS_MODE_INHERIT
		# Congelar el cuerpo físico mantiene al AnimationPlayer y a los adjuntos
		# activos; desactivar process_mode en todo el jugador dejaba a los actores
		# congelados en una pose rígida durante las cinemáticas.
		_player.process_mode = Node.PROCESS_MODE_INHERIT
		_player.set_physics_process(not on)
		var quips := _player.get_node_or_null(^"CharacterQuips")
		if quips != null:
			quips.process_mode = Node.PROCESS_MODE_ALWAYS
		if not on:
			_player.velocity = Vector3.ZERO
	if on:
		_cam.current = true
		return
	_cam.current = false
	var pc: Camera3D = null
	if _player != null and is_instance_valid(_player):
		pc = _player.get("camera") as Camera3D
	if pc != null:
		pc.current = true
	ui.hide_narration()


## Plano de cámara: se coloca (o viaja en `travel` s) hasta `pos` mirando a `look`.
var _shot_tween: Tween = null


func _shot(pos: Vector3, look: Vector3, travel: float = 0.0) -> void:
	# Un plano nuevo corta el travelling anterior (si no, lo seguía moviendo).
	if _shot_tween != null and _shot_tween.is_valid():
		_shot_tween.kill()
	_shot_tween = null
	if travel <= 0.0 or not _cam.is_inside_tree():
		_cam.global_position = pos
		_cam.look_at(look, Vector3.UP)
		return
	_shot_from_pos = _cam.global_position
	_shot_from_look = _shot_from_pos - _cam.global_transform.basis.z * 30.0
	_shot_to_pos = pos
	_shot_to_look = look
	var tw := create_tween()
	_shot_tween = tw
	tw.tween_method(_shot_step, 0.0, 1.0, travel).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


func _shot_step(k: float) -> void:
	_cam.global_position = _shot_from_pos.lerp(_shot_to_pos, k)
	var look := _shot_from_look.lerp(_shot_to_look, k)
	if _cam.global_position.distance_squared_to(look) > 0.01:
		_cam.look_at(look, Vector3.UP)


## Primer plano de un personaje (cara a cámara).
func _close_up(actor: Node3D, dist: float = 2.4, side: float = 0.6) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var head := actor.global_position + Vector3.UP * 1.55
	var fwd := actor.global_transform.basis.z.normalized()
	var right := actor.global_transform.basis.x.normalized()
	_shot(head + fwd * dist + right * side + Vector3.UP * 0.15, head)


## Temblor de cámara con h_offset/v_offset: no toca su posición, así un plano
## nuevo puesto mientras tiembla no se pierde.
func _shake(strength: float, time: float) -> void:
	var t := 0.0
	while t < time:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := strength * (1.0 - t / time)
		_cam.h_offset = randf_range(-k, k)
		_cam.v_offset = randf_range(-k, k)
	_cam.h_offset = 0.0
	_cam.v_offset = 0.0


func _narration_line(id: String) -> Dictionary:
	var v: Variant = (_data.get("narration", {}) as Dictionary).get(id, id)
	if v is Dictionary:
		return v
	return {"es": String(v), "ja": ""}


## Prioridad: HeyGen en japonés, luego voces japonesas locales, y por último
## la pista española anterior. El subtítulo siempre permanece en español.
func _narration_voice(id: String) -> Array:
	# Fragmentos HeyGen con la misma voz y tiempos del guion original.
	var heygen_path := NARRATION_DIR + "heygen/ja/" + id + ".wav"
	if ResourceLoader.exists(heygen_path):
		return [load(heygen_path), true]
	# Voz japonesa ElevenLabs (un archivo por frase para mantener sincronía).
	for ext: String in ["ogg", "mp3", "wav"]:
		var elevenlabs_path := NARRATION_DIR + "elevenlabs/ja/" + id + "." + ext
		if ResourceLoader.exists(elevenlabs_path):
			return [load(elevenlabs_path), true]
	# Respaldo: voz japonesa local; el texto en pantalla sigue en español.
	for ext: String in ["ogg", "mp3", "wav"]:
		var ja_path := NARRATION_DIR + "ja/" + id + "." + ext
		if ResourceLoader.exists(ja_path):
			return [load(ja_path), true]
	# Último respaldo: la pista española anterior.
	var own := NARRATION_DIR + "narrador/" + id + ".wav"
	if ResourceLoader.exists(own):
		return [load(own), false]
	var path := NARRATION_DIR + id + ".wav"
	return [load(path) if ResourceLoader.exists(path) else null, false]


func _narrate(id: String) -> void:
	var line := _narration_line(id)
	var voice := _narration_voice(id)
	var ja := String(line.get("ja", "")) if bool(voice[1]) else ""
	await ui.narrate(String(line.get("es", id)), voice[0] as AudioStream, _narr_player, 2.5, ja)


## Diálogo de un personaje (burbuja con retrato, japonés + subtítulo).
func _dialogue(key: String, speaker: Node3D = null, profile_override: String = "") -> void:
	if _player == null or not is_instance_valid(_player):
		return
	ui.hide_narration()
	var quips := _player.get_node_or_null(^"CharacterQuips")
	if quips == null:
		return
	var v: Variant = (_data.get("dialogue", {}) as Dictionary).get(key, key)
	var line: Dictionary = v if v is Dictionary else {"es": String(v), "ja": "", "who": profile_override}
	var profile := profile_override if profile_override != "" else String(line.get("who", "levi"))
	if speaker == null and _actors.has(profile):
		speaker = _actors[profile]
	var voice_path := String(line.get("voice", ""))
	var voice: AudioStream = load(voice_path) as AudioStream if voice_path != "" and ResourceLoader.exists(voice_path) else null
	var time := float(quips.call("say_text", profile, String(line.get("es", "")), String(line.get("ja", "")), speaker, voice))
	if speaker != null and is_instance_valid(speaker) and speaker.has_method("talk"):
		speaker.call("talk", clampf(time, 2.6, 5.5))
	await _wait(clampf(time, 2.6, 5.5))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _play_music(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var s := load(path) as AudioStream
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	_music.stream = s
	_music.play()
	_silence_player_music()


func _silence_player_music() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var bg := _player.get_node_or_null(^"AudioStreamPlayer") as AudioStreamPlayer
	if bg != null:
		bg.stop()
		bg.autoplay = false


func _sfx(sfx_name: String, pos: Vector3, vol: float = 4.0, pitch: float = 1.0) -> void:
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", sfx_name, pos, vol, pitch, 0.05, 600.0)


func _thunder() -> void:
	ui.flash(1.0, 0.6)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "stomp", 6.0, 0.35, 0.0)
		snd.call("play", "impact_concrete", 2.0, 0.3, 0.0)


## Coloca al jugador mirando a `face_to` y fija ahí su punto de reaparición.
func _place_player(pos: Vector3, face_to: Vector3) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_player.global_position = _on_ground(pos) + Vector3.UP * 1.0
	_player.velocity = Vector3.ZERO
	var dir := face_to - pos
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		var yaw := atan2(-dir.x, -dir.z)
		_player.rotation.y = yaw
		# La cámara también mira hacia el objetivo (no hacia donde miraba antes).
		var pivot := _player.get("camera_pivot") as Node3D
		if pivot != null:
			var rot := pivot.global_rotation
			rot.y = yaw
			pivot.global_rotation = rot
	if "_spawn_transform" in _player:
		_player.set("_spawn_transform", _player.global_transform)


# ==========================================
# REPARTO (actores de las cinemáticas)
# ==========================================

## Coloca a un personaje del reparto (scenes/personajes/cast/actores/<id>).
func _actor(id: String, pos: Vector3, face_to: Vector3, pose: String = "") -> Node3D:
	var actor: Node3D = _actors.get(id) as Node3D
	if actor == null or not is_instance_valid(actor):
		var path := ACTOR_DIR + id + ".tscn"
		if not ResourceLoader.exists(path):
			return null
		actor = (load(path) as PackedScene).instantiate() as Node3D
		actor.set_meta("cast_id", id)
		_world.add_child(actor)
		_actors[id] = actor
	if actor.has_method("set_swords_visible"):
		actor.call("set_swords_visible", not _in_cinematic)
	actor.call("stop")
	actor.global_position = _on_ground(pos) + Vector3.UP * 0.05
	actor.call("face", face_to)
	actor.call("clear_pose")
	if pose != "":
		actor.call("set_pose", pose)
	elif String(actor.get("signature_pose")) != "":
		actor.call("set_pose", String(actor.get("signature_pose")))
	return actor


func _clear_actors() -> void:
	for a in _actors.values():
		if is_instance_valid(a):
			(a as Node).queue_free()
	_actors.clear()


func _clear_props() -> void:
	for p in _props:
		if is_instance_valid(p):
			(p as Node).queue_free()
	_props.clear()


# ==========================================
# TITANES Y MISIONES
# ==========================================

func _spawn_titan(pos: Vector3, kind: int = -1, target: Node3D = null) -> Node3D:
	# Variedad: cada titán de la historia es uno de los 8 diseños.
	var path: String = TITAN_SCENES[(kind + _titan_counter) % TITAN_SCENES.size() if kind >= 0 else randi() % TITAN_SCENES.size()]
	var titan := (load(path) as PackedScene).instantiate() as Node3D
	_titan_counter += 1
	titan.name = "Titan_%d" % _titan_counter
	var s := 10.0 if path.contains("TITAN2") else 9.0
	titan.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), _on_ground(pos))
	_world.add_child(titan)
	if target != null:
		titan.set("player", target)
	elif _player != null:
		titan.set("player", _player)
	_mission_titans.append(titan)
	TitanFX.steam(get_tree(), titan.global_position + Vector3.UP * 8.0, 10.0, 1.0)
	return titan


const DEATH_SCREEN := preload("res://scripts/ui/death_screen.gd")
const SCORE_SCRIPT := preload("res://scripts/sistema/score_system.gd")
var _score: CanvasLayer = null
## Titán anormal sorpresa en las misiones de combate (uno por misión).
var _aberrant_done := false
## Revivir disponible en la misión actual (se repone al empezar cada misión).
var _revives_left: int = 1
## El jugador eligió «REINTENTAR MISIÓN» en la pantalla de muerte.
var _retry_requested := false
var _death_screen_open := false


func _on_player_died() -> void:
	if _death_screen_open or _player == null or not is_instance_valid(_player):
		return
	_death_screen_open = true
	var ds := DEATH_SCREEN.new()
	ds.player = _player
	ds.mode = "story"
	ds.revives_left = _revives_left
	ds.subtitle = "La misión aún puede salvarse" if _revives_left > 0 else "Reintenta la misión"
	get_tree().current_scene.add_child(ds)
	var choice: String = await ds.choice_made
	_death_screen_open = false
	if not is_instance_valid(_player):
		return
	match choice:
		"revive":
			_revives_left -= 1
			_player.call("revive_here", 0.5)
		"retry":
			_retry_requested = true
			_player.call("revive_here", 1.0)


func _clear_mission_titans() -> void:
	for t in _mission_titans:
		if is_instance_valid(t):
			t.queue_free()
	_mission_titans.clear()


func _kills() -> int:
	var k := 0
	for t in _mission_titans:
		if not is_instance_valid(t) or bool(t.get("is_dead")):
			k += 1
	return k


func _set_titans_active(active: bool) -> void:
	for t in _mission_titans:
		if is_instance_valid(t):
			_freeze_titan(t, not active)


## Titán quieto durante una cinemática: sin IA, pero respirando en su
## animación de reposo (si se desactivaba entero se quedaba en pose T).
func _freeze_titan(t: Node, frozen: bool) -> void:
	t.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
	var ap := t.get("animation_player") as AnimationPlayer
	if ap == null:
		return
	if frozen:
		t.call("_play_idle")
		ap.process_mode = Node.PROCESS_MODE_PAUSABLE
	else:
		ap.process_mode = Node.PROCESS_MODE_INHERIT


## Bucle de una misión. `progress` devuelve [completada, texto]. Falla si se
## acaba el tiempo o muere el jugador (`fail_check` puede añadir más casos).
func _mission(title: String, time_limit: float, progress: Callable, fail_check: Callable = Callable()) -> Dictionary:
	ui.show_objective(title, "")
	_revives_left = 1
	_retry_requested = false
	_aberrant_done = false
	var score_start := int(_score.get("score")) if _score != null else 0
	var best_streak := 0
	var combat := _mission_titans.size() >= 2
	var t := 0.0
	var start_hp := float(_player.get("health")) if _player != null else 100.0
	var min_hp := start_hp
	var result := {"ok": false, "time": 0.0, "damage": 0.0}
	while true:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		if _player != null and is_instance_valid(_player):
			min_hp = minf(min_hp, float(_player.get("health")))
		if _score != null:
			best_streak = maxi(best_streak, int(_score.get("streak")))
		if combat and not _aberrant_done and t > 25.0 and _kills() >= 1 and t < time_limit - 30.0:
			_spawn_aberrant()
		var state: Array = progress.call()
		var left := maxf(time_limit - t, 0.0)
		ui.update_objective(String(state[1]), "Tiempo: %d:%02d" % [int(left) / 60, int(left) % 60])
		if bool(state[0]):
			result["ok"] = true
			break
		var gone := _player == null or not is_instance_valid(_player)
		if not gone and bool(_player.get("dead")):
			# Esperando la decisión en la pantalla de muerte.
			continue
		var failed_extra := fail_check.is_valid() and bool(fail_check.call())
		if t >= time_limit or gone or failed_extra or _retry_requested:
			break
	result["time"] = t
	result["damage"] = maxf(start_hp - min_hp, 0.0)
	result["points"] = (int(_score.get("score")) if _score != null else 0) - score_start
	result["streak"] = best_streak
	ui.hide_objective()
	return result


func _rank(res: Dictionary, par_time: float) -> String:
	var score := 100.0
	score -= maxf(float(res["time"]) - par_time, 0.0) * 0.4
	score -= float(res["damage"]) * 0.5
	if score >= 85.0:
		return "S"
	if score >= 70.0:
		return "A"
	if score >= 50.0:
		return "B"
	return "C"


func _results(title: String, res: Dictionary, par_time: float, kills: int) -> void:
	# Objetivos extra de cada misión (como en Wings of Freedom).
	var bonuses: Array = [
		["Sin recibir daño", float(res["damage"]) < 1.0, 1500],
		["Rápido (menos de %d:%02d)" % [int(par_time) / 60, int(par_time) % 60], float(res["time"]) <= par_time, 1000],
	]
	if kills > 0:
		bonuses.append(["Racha de x3 o más", int(res.get("streak", 0)) >= 3, 800])
	var bonus_pts := 0
	var got := 0
	var lines := ""
	for b: Array in bonuses:
		if bool(b[1]):
			got += 1
			bonus_pts += int(b[2])
			lines += "◆ %s   +%d\n" % [b[0], b[2]]
		else:
			lines += "◇ %s\n" % b[0]
	if _score != null and bonus_pts > 0:
		_score.set("score", int(_score.get("score")) + bonus_pts)
		_score.call("_message", "BONIFICACIÓN", "+%d" % bonus_pts, "nape")
	var r := _rank(res, par_time)
	if got == bonuses.size() and r != "S":
		r = {"A": "S", "B": "A", "C": "B"}.get(r, r)
	var pts := int(res.get("points", 0)) + bonus_pts
	_total["time"] = float(_total["time"]) + float(res["time"])
	_total["kills"] = int(_total["kills"]) + kills
	_total["damage"] = float(_total["damage"]) + float(res["damage"])
	_total["points"] = int(_total.get("points", 0)) + pts
	(_total["ranks"] as Array).append(r)
	var text := "MISIÓN COMPLETADA\n%s\n\nTiempo: %d:%02d   ·   Titanes: %d   ·   Daño recibido: %d\nPuntos: %d\n\n%s\nRANGO  %s" % [
		title, int(res["time"]) / 60, int(res["time"]) % 60, kills, int(res["damage"]), pts, lines, r]
	await ui.show_results(text, 4.0)


## Sorpresa: un titán anormal corre hacia el jugador a mitad del combate.
func _spawn_aberrant() -> void:
	_aberrant_done = true
	if _player == null or not is_instance_valid(_player):
		return
	var pos := _street_point(_player.global_position, 45.0, 70.0)
	var t := _spawn_titan(pos, TITAN_SCENES.size() - 1 - _titan_counter % TITAN_SCENES.size())
	for prop: String in ["run_speed", "walk_speed"]:
		if prop in t:
			t.set(prop, float(t.get(prop)) * 1.6)
	if "grab_chance" in t:
		t.set("grab_chance", 0.65)
	if "nape_min_speed" in t:
		t.set("nape_min_speed", 8.0)
	ui.flash(0.25, 0.4)
	_sfx("stomp", pos, 6.0, 0.6)
	if _score != null:
		_score.call("_message", "¡TITÁN ANORMAL!", "Se acerca corriendo: ¡cuidado!", "escape")

func _mission_failed() -> void:
	ui.red_pulse()
	await _narrate("fail")
	ui.hide_narration()
	_clear_mission_titans()
	_retry_requested = false
	# Si sigue caído (p. ej. murió justo al acabar el tiempo) se le levanta.
	var waited := 0.0
	while _death_screen_open and waited < 30.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if _player != null and is_instance_valid(_player):
		if bool(_player.get("dead")) and _player.has_method("revive_here"):
			_player.call("revive_here", 1.0)
		_player.set("health", float(_player.get("max_health")))


# ==========================================
# PRÓLOGO — CIEN AÑOS TRAS LAS MURALLAS
# ==========================================
# ESCENAS NUEVAS: INTRO (845), DEVORAR, TRAICIÓN
# ==========================================

const AOT_UI := preload("res://scripts/ui/aot_theme.gd")
const WALL_Z := -251.9


## Quita el equipo de maniobras a un personaje (civiles de la intro, Marco).
func _hide_gear(actor: Node3D) -> void:
	for n in actor.find_children("*", "Node3D", true, false):
		var sf := String((n as Node).scene_file_path).to_lower()
		if sf.contains("propulsor") or String(n.name).to_lower().contains("propulsor") or String(n.name).to_lower().contains("odm"):
			(n as Node3D).visible = false


## Cascotes que salen despedidos desde `origin` hacia `dir`.
func _debris_burst(origin: Vector3, dir: Vector3, count: int = 12) -> void:
	for i in count:
		var rock := RigidBody3D.new()
		rock.add_to_group("floats")
		rock.collision_layer = 32
		rock.collision_mask = 1 | 32
		rock.mass = 6.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var s := randf_range(1.5, 4.0)
		bs.size = Vector3(s, s * 0.7, s)
		cs.shape = bs
		rock.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.5, 0.44) if i % 2 == 0 else Color(0.38, 0.33, 0.28)
		bm.material = mat
		mi.mesh = bm
		rock.add_child(mi)
		_world.add_child(rock)
		rock.global_position = origin + Vector3(randf_range(-10, 10), randf_range(-4, 8), randf_range(-3, 3))
		rock.linear_velocity = dir.normalized() * randf_range(18, 34) + Vector3(randf_range(-8, 8), randf_range(6, 16), 0)
		rock.angular_velocity = Vector3(randf(), randf(), randf()) * 3.0
		_props.append(rock)


## Titán que camina en línea recta (sin IA) durante `time` segundos.
func _march(titan: Node3D, to: Vector3, time: float) -> void:
	_freeze_titan(titan, true)
	_hide_titan_bar(titan)
	var d := to - titan.global_position
	d.y = 0.0
	titan.rotation.y = atan2(d.x, d.z)
	var walk := StringName(titan.get("walk_animation"))
	if titan.has_method("_play_animation"):
		titan.call("_play_animation", walk, 1.0)
	var tw := create_tween()
	tw.tween_property(titan, "global_position", _on_ground(to), time)


## Oculta la barra de vida flotante de un titán (planos de cine).
func _hide_titan_bar(titan: Node) -> void:
	var hb := titan.find_child("HealthBar3D", true, false) as Node3D
	if hb != null:
		hb.visible = false
	for n in titan.find_children("*", "Label3D", true, false):
		(n as Node3D).visible = false


## Un titán agarra a `victim` con la mano, se lo lleva a la boca y lo devora.
## Se ve todo: el brazo se alarga, lo levanta pataleando y lo muerde.
func _titan_eats(titan: Node3D, victim: Node3D, scream_key: String = "") -> void:
	var hold: Vector3 = await _titan_grab(titan, victim, scream_key)
	await _titan_bite(titan, victim, hold)


## Fase 1: alarga la mano, agarra a la víctima y la sube hasta la boca.
## Devuelve el punto donde la sostiene.
func _titan_grab(titan: Node3D, victim: Node3D, scream_key: String = "") -> Vector3:
	if not is_instance_valid(titan) or not is_instance_valid(victim):
		return Vector3.ZERO
	_freeze_titan(titan, true)
	_hide_titan_bar(titan)
	var to_v := victim.global_position - titan.global_position
	to_v.y = 0.0
	titan.rotation.y = atan2(to_v.x, to_v.z)
	victim.call("stop")
	victim.call("set_pose", "cower")
	victim.set_physics_process(false)
	var head: Vector3 = titan.call("bone_point", "Head")
	var height := maxf(head.y - titan.global_position.y, 6.0)
	var side := titan.global_transform.basis.x.normalized()
	var fwd := titan.global_transform.basis.z.normalized()
	var mid := (titan.global_position + victim.global_position) * 0.5
	_shot(mid + side * height * 0.95 + Vector3.UP * height * 0.5, mid + Vector3.UP * height * 0.45)
	_sfx("stomp", titan.global_position, 2.0, 0.7)
	var t := 0.0
	while t < 1.2:
		await get_tree().process_frame
		t += get_process_delta_time()
		titan.call("cine_reach", victim.global_position + Vector3.UP * 1.0, smoothstep(0.0, 1.0, t / 1.2))
	_sfx("impact_flesh", victim.global_position, 3.0, 0.9)
	if scream_key != "":
		_dialogue(scream_key, victim)
	var start := victim.global_position
	var hold := start
	var close_set := false
	t = 0.0
	while t < 2.4:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / 2.4)
		var mouth: Vector3 = titan.call("mouth_point")
		hold = start.lerp(mouth + fwd * height * 0.1, k)
		titan.call("cine_reach", hold, 1.0)
		_hold_victim(titan, victim, fwd, head)
		# Cámara pegada a la mano: la víctima pataleando y la cara del titán detrás.
		if k > 0.15:
			var focus := victim.global_position + Vector3.UP * 0.9
			var want := focus + fwd * 4.6 + side * 2.0 - Vector3.UP * 0.9
			_cam.global_position = want if not close_set else _cam.global_position.lerp(want, 0.15)
			close_set = true
			_cam.look_at(focus.lerp(mouth, 0.35), Vector3.UP)
	return hold


## Mantiene a la víctima agarrada por la cintura, delante del puño.
func _hold_victim(titan: Node3D, victim: Node3D, fwd: Vector3, head: Vector3) -> void:
	var hand: Vector3 = titan.call("hand_point")
	victim.global_position = hand - Vector3.UP * 0.95 + fwd * 0.7
	victim.call("face", head)


## Fase 2: el mordisco (sangre, temblor) y baja el brazo.
func _titan_bite(titan: Node3D, victim: Node3D, hold: Vector3) -> void:
	if not is_instance_valid(titan) or not is_instance_valid(victim):
		return
	var fwd := titan.global_transform.basis.z.normalized()
	await _wait(0.35)
	TitanFX.blood(get_tree(), victim.global_position + Vector3.UP * 0.8, fwd, 7.0, true)
	_sfx("blood_eat", victim.global_position, 6.0)
	ui.red_pulse()
	_shake(0.4, 0.6)
	victim.visible = false
	await _wait(1.3)
	var t := 0.0
	while t < 0.8:
		await get_tree().process_frame
		t += get_process_delta_time()
		titan.call("cine_reach", hold, 1.0 - t / 0.8)
	titan.call("cine_release")


# ------------------------------------------
# BRAZOS GUIADOS PARA CUALQUIER ESQUELETO (Eren titán y la roca)
# ------------------------------------------

const ODM_GEAR := preload("res://scripts/personajes/odm_gear.gd")


func _aim_bone(sk: Skeleton3D, idx: int, cidx: int, world_dir: Vector3, weight: float, parent_g: Transform3D) -> Transform3D:
	var g := parent_g * sk.get_bone_pose(idx)
	var cur := (g.basis * sk.get_bone_pose(cidx).origin).normalized()
	var target := (sk.global_transform.basis.inverse() * world_dir).normalized()
	var axis := cur.cross(target)
	if axis.length_squared() > 0.000001:
		g.basis = Basis(axis.normalized(), cur.angle_to(target)) * g.basis
	sk.set_bone_global_pose_override(idx, g, weight, true)
	return g


## Lleva la mano `side` ("Left"/"Right") hacia `target`; `elbow_dir` es hacia
## dónde se dobla el codo.
func _arm_reach(sk: Skeleton3D, side: String, target: Vector3, weight: float, elbow_dir: Vector3) -> void:
	var ua := ODM_GEAR._find_bone(sk, side + "Arm")
	var fa := ODM_GEAR._find_bone(sk, side + "ForeArm")
	var hd := ODM_GEAR._find_bone(sk, side + "Hand")
	if ua < 0 or fa < 0 or hd < 0:
		return
	var parent := sk.get_bone_parent(ua)
	var parent_g := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var shoulder := sk.global_transform * (parent_g * sk.get_bone_pose(ua)).origin
	var to := target - shoulder
	var elbow := shoulder + to * 0.5 + elbow_dir.normalized() * to.length() * 0.25
	var g_ua := _aim_bone(sk, ua, fa, elbow - shoulder, weight, parent_g)
	var elbow_real := sk.global_transform * (g_ua * sk.get_bone_pose(fa)).origin
	_aim_bone(sk, fa, hd, target - elbow_real, weight, g_ua)


func _arm_release(sk: Skeleton3D) -> void:
	for n: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
		var idx := ODM_GEAR._find_bone(sk, n)
		if idx >= 0:
			sk.set_bone_global_pose_override(idx, Transform3D.IDENTITY, 0.0, false)


# ------------------------------------------
# CAPÍTULO 2: EREN SALVA A ARMIN
# ------------------------------------------

var _throw_actor: Node3D = null
var _throw_from := Vector3.ZERO
var _throw_to := Vector3.ZERO


## Arco del lanzamiento (Eren lanza a Armin al tejado).
func _throw_step(k: float) -> void:
	if _throw_actor != null and is_instance_valid(_throw_actor):
		_throw_actor.global_position = _throw_from.lerp(_throw_to, k) + Vector3.UP * sin(k * PI) * 5.0


func _eren_saves_armin() -> void:
	# En la avenida principal (ancha y despejada: la cámara no choca con casas).
	var base := _g(_point("EscenaArmin", VANGUARD + Vector3(0, 0, 45)))
	# La avenida es plana: la altura de la calle es la de base (un rayo podría
	# chocar con los estandartes que la cruzan).
	var roof := base + Vector3(-5, 0, 9)
	var titan := _spawn_titan(base + Vector3(0, 0, -9), 2)
	_freeze_titan(titan, true)
	_hide_titan_bar(titan)
	var armin := _actor("armin", base + Vector3(0, 0, -1), titan.global_position) as ACTOR
	armin.global_position = base + Vector3(0, 0.05, -1)
	var eren_spot := base + Vector3(4, 0, 22)
	var eren := _actor("eren_jaeger", eren_spot, titan.global_position) as ACTOR
	eren.global_position = eren_spot + Vector3.UP * 0.05
	_player.visible = false
	_shot(base + Vector3(2, 9, 36), base + Vector3(0, 7, -6))
	await ui.fade_to(0.0, 0.5)
	await _narrate("c2c")
	ui.hide_narration()
	# 1) El titán atrapa a Armin y se lo lleva a la boca.
	var hold: Vector3 = await _titan_grab(titan, armin, "armin_c2a")
	var fwd := titan.global_transform.basis.z.normalized()
	var side := titan.global_transform.basis.x.normalized()
	var head: Vector3 = titan.call("bone_point", "Head")
	# 2) Eren se lanza a por él (cámara lenta).
	Engine.time_scale = 0.45
	_shot(eren.global_position + Vector3(0, 2.0, 0) - fwd * 3.0 + side * 2.0, hold)
	eren.face(hold)
	eren.odm_fly(hold + fwd * 1.2 - Vector3.UP * 0.6, 1.1, 4.0, 1.5, true)
	var t := 0.0
	while t < 1.15:
		await get_tree().process_frame
		t += get_process_delta_time()
		titan.call("cine_reach", hold, 1.0)
		_hold_victim(titan, armin, fwd, head)
	# 3) Lo saca de un tirón y lo lanza al tejado.
	_sfx("impact_flesh", hold, 4.0, 1.2)
	_shot(hold + fwd * 5.0 + side * 3.0 - Vector3.UP * 1.0, hold)
	_dialogue("eren_armin", eren)
	armin.visible = true
	var throw_to := roof + Vector3.UP * 0.05
	_throw_actor = armin
	_throw_from = hold
	_throw_to = throw_to
	create_tween().tween_method(_throw_step, 0.0, 1.0, 0.9)
	t = 0.0
	while t < 1.3:
		await get_tree().process_frame
		t += get_process_delta_time()
		titan.call("cine_reach", hold, 1.0)
		_hold_victim(titan, eren, fwd, head)
	Engine.time_scale = 1.0
	armin.global_position = throw_to
	armin.set_physics_process(true)
	armin.set_pose("cower")
	TitanFX.dust(get_tree(), throw_to, 0.8, 8)
	# 4) Eren queda atrapado: la boca se cierra.
	_shot(hold + fwd * 4.5 + side * 2.0 - Vector3.UP * 0.8, hold)
	await _wait(1.6)
	_titan_bite(titan, eren, hold)
	await _wait(0.5)
	armin.face(hold)
	armin.set_pose("point")
	# Armin en primer término, el titán con la boca cerrada al fondo.
	var back := (throw_to - hold)
	back.y = 0.0
	back = back.normalized()
	_shot(throw_to + back * 3.6 + Vector3.UP * 1.3 + side * 1.0, throw_to + Vector3.UP * 0.9 + (hold - throw_to) * 0.12)
	await _dialogue("armin_c2", armin)
	await _wait(0.8)
	_mission_titans.erase(titan)
	if is_instance_valid(titan):
		titan.queue_free()
	_player.visible = true


# ------------------------------------------
# CAPÍTULO 4: EREN TITÁN LEVANTA LA ROCA
# ------------------------------------------

func _titan_lifts_rock() -> void:
	var p := _player
	var sk := p.find_child("Skeleton3D", true, false) as Skeleton3D
	var vis := p.get_node_or_null(^"Visual") as Node3D
	var rock_pos := _boulder.global_position
	# Que la roca no se enganche sola durante la cinemática.
	_boulder.set_physics_process(false)
	# Eren titán frente a la roca, a un paso.
	var dir := rock_pos - p.global_position
	dir.y = 0.0
	p.global_position = _on_ground(rock_pos - dir.normalized() * 7.0) + Vector3.UP * 0.5
	p.rotation.y = atan2(dir.x, dir.z) + PI
	var fwd := dir.normalized()
	var side := Vector3.UP.cross(fwd).normalized()
	var head_y := 15.0
	if sk != null:
		var hb := ODM_GEAR._find_bone(sk, "Head")
		if hb >= 0:
			head_y = (sk.global_transform * sk.get_bone_global_pose(hb).origin).y - p.global_position.y
	var low := rock_pos
	var top := p.global_position + fwd * 1.5 + Vector3.UP * (head_y + _boulder.size * 0.55)
	# 1) Se agacha y agarra la roca con las dos manos (plano bajo).
	# Planos a lo largo de la avenida (de lado chocarían con las casas).
	_shot(rock_pos + fwd * 26.0 + side * 4.0 + Vector3.UP * 3.0, rock_pos + Vector3.UP * head_y * 0.4)
	await ui.fade_to(0.0, 0.4)
	var vis_y := vis.position.y if vis != null else 0.0
	var t := 0.0
	while t < 1.6:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / 1.6)
		if vis != null:
			vis.position.y = vis_y - head_y * 0.22 * k
		if sk != null:
			for s: Array in [["Left", 1.0], ["Right", -1.0]]:
				_arm_reach(sk, String(s[0]), low + side * float(s[1]) * _boulder.size * 0.45 + Vector3.UP * 1.0, k, Vector3.DOWN + side * float(s[1]))
	_sfx("impact_concrete", rock_pos, 6.0, 0.5)
	TitanFX.dust(get_tree(), rock_pos, _boulder.size, 30)
	_shake(0.8, 0.6)
	await _wait(0.4)
	# 2) La levanta por encima de la cabeza: polvo, cascotes, vapor y temblor.
	_dialogue("eren_rock")
	_shot(p.global_position - fwd * 28.0 + side * 5.0 + Vector3.UP * 5.0, p.global_position + Vector3.UP * head_y * 0.85)
	_debris_burst(rock_pos, fwd + Vector3.UP, 8)
	t = 0.0
	var steam_cd := 0.0
	while t < 2.6:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		var k := smoothstep(0.0, 1.0, t / 2.6)
		var rp := low.lerp(top, k)
		_boulder.global_position = rp
		_boulder.rotation.x = sin(t * 2.0) * 0.08
		if vis != null:
			vis.position.y = vis_y - head_y * 0.22 * (1.0 - k)
		if sk != null:
			for s: Array in [["Left", 1.0], ["Right", -1.0]]:
				_arm_reach(sk, String(s[0]), rp + side * float(s[1]) * _boulder.size * 0.42 - Vector3.UP * _boulder.size * 0.2, 1.0, side * float(s[1]) + Vector3.DOWN * 0.3)
		steam_cd -= dt
		if steam_cd <= 0.0:
			steam_cd = 0.35
			TitanFX.steam(get_tree(), p.global_position + Vector3.UP * head_y * randf_range(0.4, 0.9) + side * randf_range(-3, 3), 14.0, 1.2)
		if randf() < dt * 3.0:
			_shake(0.25, 0.25)
	# 3) Rugido con la roca en alto (contrapicado).
	_shot(rock_pos + fwd * 34.0 - side * 5.0 + Vector3.UP * 1.5, top - Vector3.UP * 4.0)
	ui.flash(0.25, 0.4)
	_shake(1.4, 1.2)
	_sfx("stomp", p.global_position, 8.0, 0.35)
	TitanFX.dust(get_tree(), p.global_position, 12.0, 30)
	await _wait(1.8)
	if sk != null:
		_arm_release(sk)
	if vis != null:
		vis.position.y = vis_y
	# Desde aquí la carga el jugador (la misión).
	_boulder.call("_pick", p)
	_boulder.set_physics_process(true)


# ------------------------------------------
# INTRO: el resumen del año 845 (como el anime)
# ------------------------------------------

var _diorama: Node3D = null


func _ring(radius: float, height: float, thick: float, mat: Material, parent: Node3D) -> void:
	var outer := CSGCylinder3D.new()
	outer.radius = radius
	outer.height = height
	outer.sides = 64
	outer.material = mat
	var inner := CSGCylinder3D.new()
	inner.radius = radius - thick
	inner.height = height * 2.0
	inner.sides = 64
	inner.operation = CSGShape3D.OPERATION_SUBTRACTION
	outer.add_child(inner)
	outer.position.y = height * 0.5
	parent.add_child(outer)


func _flat_mat(c: Color, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if emissive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## Maqueta de las tres murallas con titanes rojos que invaden la de María.
func _build_diorama(at: Vector3) -> void:
	# Escena editable (tools/build_story_scenes.gd); si no está, se monta aquí.
	if ResourceLoader.exists("res://scenes/historia/mapa_murallas.tscn"):
		_diorama = (load("res://scenes/historia/mapa_murallas.tscn") as PackedScene).instantiate() as Node3D
		_world.add_child(_diorama)
		_diorama.global_position = at
		return
	_diorama = Node3D.new()
	_diorama.name = "MapaMurallas"
	_world.add_child(_diorama)
	_diorama.global_position = at
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 34.0
	bm.bottom_radius = 34.0
	bm.height = 0.6
	bm.radial_segments = 64
	bm.material = _flat_mat(Color(0.32, 0.33, 0.27))
	base.mesh = bm
	_diorama.add_child(base)
	var under := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	pm.material = _flat_mat(Color(0.08, 0.06, 0.05), true)
	under.mesh = pm
	under.position.y = -0.4
	_diorama.add_child(under)
	var stone := _flat_mat(Color(0.62, 0.58, 0.52))
	for r: float in [27.0, 18.0, 9.5]:
		_ring(r, 2.4, 0.9, stone, _diorama)
	# Zona perdida (entre María y Rose) en rojo.
	var lost := CSGCylinder3D.new()
	lost.radius = 26.0
	lost.height = 0.12
	lost.sides = 64
	lost.material = _flat_mat(Color(0.85, 0.08, 0.06, 0.45), true)
	var hole := CSGCylinder3D.new()
	hole.radius = 18.2
	hole.height = 1.0
	hole.sides = 64
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	lost.add_child(hole)
	lost.position.y = 0.45
	_diorama.add_child(lost)
	var pulse := create_tween().set_loops(6)
	pulse.tween_property(lost.material, "albedo_color:a", 0.75, 0.6)
	pulse.tween_property(lost.material, "albedo_color:a", 0.3, 0.6)
	# Titanes rojos que entran desde fuera hacia la Muralla Rose.
	var red := _flat_mat(Color(0.9, 0.12, 0.1), true)
	for i in 46:
		var cap := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.28
		cm.height = randf_range(1.0, 2.0)
		cm.material = red
		cap.mesh = cm
		var a := randf() * TAU
		var r0 := randf_range(29.0, 40.0)
		cap.position = Vector3(cos(a) * r0, cm.height * 0.5 + 0.3, sin(a) * r0)
		_diorama.add_child(cap)
		var r1 := randf_range(18.8, 25.5)
		var tw := create_tween()
		tw.tween_interval(randf_range(0.0, 2.0))
		tw.tween_property(cap, "position", Vector3(cos(a) * r1, cap.position.y, sin(a) * r1), randf_range(5.0, 8.0))
	# Emblemas sobre cada muralla.
	var em := AOT_UI.tex("emblem")
	if em != null:
		for pair: Array in [[27.0, 0.6], [18.0, 2.4], [9.5, 4.2]]:
			var sp := Sprite3D.new()
			sp.texture = em
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.pixel_size = 0.022
			sp.shaded = false
			var r2 := float(pair[0])
			var ang := float(pair[1])
			sp.position = Vector3(cos(ang) * r2, 6.5, sin(ang) * r2)
			_diorama.add_child(sp)


func _orbit_step(a: float) -> void:
	if _diorama == null:
		return
	var c := _diorama.global_position
	_cam.global_position = c + Vector3(sin(a) * 52.0, 34.0, cos(a) * 52.0)
	_cam.look_at(c + Vector3(0, 1, 0), Vector3.UP)


func _intro() -> void:
	_cinematic(true)
	_play_music(MUSIC_TENSE)
	var gate := _g(GATE)
	var inside := Vector3(0, 0, 1)
	# 1) «El año 845»: la gente de la ciudad mira hacia la muralla.
	var crowd := ["armin", "mikasa", "jean", "connie", "sasha", "marco", "thomas", "reiner",
		"bertholdt", "annie", "ian", "rico", "mitabi", "eren_jaeger"]
	# Altura real de lo alto de la muralla (rayo desde arriba).
	var wall_y := _ground(GATE.x + 28.0, WALL_Z)
	var crowd_c := _point("MultitudIntro", VANGUARD + inside * 8.0)
	for i in crowd.size():
		var p := crowd_c + inside * (floorf(i / 5.0) * 3.0) + Vector3(-7.0 + (i % 5) * 3.4 + randf_range(-0.8, 0.8), 0, 0)
		var a := _actor(crowd[i], p, GATE)
		if a == null:
			continue
		a.call("clear_pose")
		_hide_gear(a)
		a.call("move_to", _on_ground(p - inside * 9.0))
	var street := _g(crowd_c) + inside * 10.0
	_shot(street + Vector3(1, 2.4, 0), gate + Vector3(0, 9, 0))
	await ui.fade_to(0.0, 1.5)
	_shot(street + Vector3(1, 2.8, -2), gate + Vector3(0, 16, 0), 6.0)
	await _narrate("i1")
	# 2) Rayo: el Colosal asoma por encima de la muralla y salta la piedra.
	var col := COLOSSAL_SCRIPT.new()
	col.name = "ColosalIntro"
	_world.add_child(col)
	var col_xz := GATE_OUTSIDE.lerp(GATE, 0.4)
	col.global_position = Vector3(col_xz.x, _ground(GATE_OUTSIDE.x, GATE_OUTSIDE.z) + 30.0, col_xz.z)
	_thunder()
	col.appear()
	_shake(1.0, 1.6)
	var wall_top := Vector3(GATE.x, wall_y - 4.0, WALL_Z)
	_debris_burst(wall_top, inside, 14)
	ui.hide_narration()
	_shot(street + Vector3(-12, 5, -10), gate + Vector3(0, 70, -30))
	await _narrate("i2")
	# 3) Polvo y humo; los titanes avanzan hacia la muralla.
	for i in 6:
		TitanFX.dust(get_tree(), wall_top + Vector3(randf_range(-30, 30), randf_range(-30, 0), randf_range(-6, 12)), 10.0, 24)
	var marchers: Array = []
	for i in 4:
		var start := GATE_OUTSIDE + Vector3(-40.0 + i * 26.0, 0, -60.0 - i * 12.0)
		var t := _spawn_titan(start, i)
		marchers.append(t)
		_march(t, GATE_OUTSIDE.lerp(GATE, 0.2) + Vector3(-30.0 + i * 20.0, 0, 0), 14.0)
	# Desde fuera: los titanes avanzan hacia la muralla con el Colosal detrás.
	_shot(_g(GATE_OUTSIDE) + Vector3(70, 30, -70), GATE_OUTSIDE.lerp(GATE, 0.5) + Vector3(0, 14, 0), 0.0)
	await _narrate("i3")
	# 4) El mapa: la humanidad pierde la Muralla María.
	ui.hide_narration()
	await ui.fade_to(1.0, 0.5)
	_build_diorama(Vector3(0, 900, 0))
	var orbit := create_tween()
	orbit.tween_method(_orbit_step, -0.4, 0.9, 14.0)
	await ui.fade_to(0.0, 0.5)
	await _narrate("i4")
	# 5) …hasta replegarse tras la Muralla Rose (vista aérea de Trost).
	ui.hide_narration()
	await ui.fade_to(1.0, 0.5)
	orbit.kill()
	_diorama.queue_free()
	_diorama = null
	for t in marchers:
		_mission_titans.erase(t)
		if is_instance_valid(t):
			(t as Node).queue_free()
	_shot(_g(HQ) + Vector3(160, 150, 170), _g(HQ) + Vector3(-40, 0, -120))
	_shot(_g(HQ) + Vector3(110, 120, 120), _g(HQ) + Vector3(-40, 0, -140), 9.0)
	await ui.fade_to(0.0, 0.6)
	await _narrate("i5")
	ui.hide_narration()
	# 6) Negro… y el Colosal de nuevo, visto desde un cañón de la muralla.
	await ui.fade_to(1.0, 0.8)
	await _wait(0.8)
	await ui.chapter_card("ATAQUE A LOS TITANES", "El arco de Trost")
	var cannon_spot := Vector3(GATE.x + 34.0, wall_y, WALL_Z)
	_shot(cannon_spot + Vector3(3, 2.6, 4), col.global_position + Vector3.UP * 72.0)
	_thunder()
	await ui.fade_to(0.0, 0.4)
	await _narrate("i6")
	# 7) Un soldado mira la ciudad desde un tejado.
	ui.hide_narration()
	var roof := _g(VANGUARD + Vector3(-14, 0, 30))
	var eren: Node3D = _actors.get("eren_jaeger")
	if eren != null:
		eren.call("stop")
		eren.global_position = roof + Vector3.UP * 0.05
		eren.call("face", _g(HQ))
		eren.call("set_pose", "lookout")
		_shot(roof + Vector3(1.5, 3.2, -5.0), roof + Vector3(-6, 1.0, 30), 0.0)
		_shot(roof + Vector3(-2.5, 2.4, -4.0), roof + Vector3(-6, 1.0, 30), 6.0)
	await _narrate("i7")
	ui.hide_narration()
	await ui.fade_to(1.0, 1.0)
	col.queue_free()
	_clear_props()
	_clear_actors()


# ------------------------------------------
# CAPÍTULO 2: LA TRAICIÓN (muerte de Marco)
# ------------------------------------------

## Tejado más alto cerca de `p` (si no hay, la calle).
func _roof_near(p: Vector3, radius: float = 16.0) -> Vector3:
	var best := _on_ground(p)
	for i in 24:
		var a := randf() * TAU
		var q := _on_ground(p + Vector3(cos(a), 0, sin(a)) * randf_range(0.0, radius))
		if q.y > best.y and q.y < best.y + 30.0:
			best = q
	return best


func _marco_betrayal() -> void:
	_cinematic(true)
	await ui.fade_to(1.0, 0.6)
	_clear_mission_titans()
	# A ras de calle (los tejados son inclinados y estrechos): un callejón.
	var spot := _street_point(_point("EscenaMarco", HQ + Vector3(-60, 0, -40)), 0.0, 25.0)
	var roof := _on_ground(spot)
	var far_roof := _on_ground(_street_point(spot, 35.0, 50.0))
	var reiner := _actor("reiner", roof + Vector3(1.2, 0, 0), roof + Vector3(-1.2, 0, 0)) as ACTOR
	var bert := _actor("bertholdt", roof + Vector3(-1.2, 0, 0.4), roof + Vector3(1.2, 0, 0)) as ACTOR
	var annie := _actor("annie", roof + Vector3(0, 0, 3.0), roof) as ACTOR
	reiner.global_position = roof + Vector3(1.2, 0.05, 0)
	bert.global_position = roof + Vector3(-1.2, 0.05, 0.4)
	annie.global_position = roof + Vector3(0, 0.05, 3.0)
	annie.call("set_pose", "arms_crossed")
	_shot(roof + Vector3(-40, 28, 40), roof + Vector3(0, 2, 0))
	await ui.fade_to(0.0, 0.8)
	_shot(roof + Vector3(-18, 9, 16), roof + Vector3(0, 1.5, 0), 5.0)
	await _narrate("m1")
	# Marco llega con el equipo de maniobras y oye la conversación.
	var marco := _actor("marco", _roof_near(roof + Vector3(-12, 0, -8), 8.0), roof) as ACTOR
	_shot(roof + Vector3(5, 3.0, 7), roof + Vector3(-4, 1.6, -3))
	await marco.odm_fly(_on_ground(roof + Vector3(-3.2, 0, -2.2)) + Vector3.UP * 0.05, 1.5, 7.0, 0.8)
	marco.face(reiner.global_position)
	await _narrate("m2")
	ui.hide_narration()
	_close_up(marco, 2.4)
	await _dialogue("marco_m1", marco)
	# Reiner lo tumba contra el tejado.
	reiner.face(marco.global_position)
	_close_up(reiner, 2.6)
	await _dialogue("reiner_m1", reiner)
	var tw := create_tween()
	tw.tween_property(reiner, "global_position", marco.global_position + (reiner.global_position - marco.global_position).normalized() * 0.9, 0.35)
	await tw.finished
	_sfx("impact_flesh", marco.global_position, 2.0, 1.1)
	marco.set_pose("cower")
	if marco.visual != null:
		create_tween().tween_property(marco.visual, "rotation:x", deg_to_rad(-70.0), 0.4)
	# Annie le quita el equipo de maniobras.
	annie.clear_pose()
	await annie.odm_fly(marco.global_position + Vector3(0.8, 0, 0.9), 0.6, 1.5, 0.0)
	annie.face(marco.global_position)
	_shot(marco.global_position + Vector3(2.5, 1.6, 2.5), marco.global_position + Vector3(0, 0.3, 0))
	await _dialogue("annie_m1", annie)
	_sfx("sword_eject", marco.global_position, 2.0)
	_hide_gear(marco)
	# Bertholdt avisa: un titán sube por la calle.
	var titan := _spawn_titan(_street_point(roof, 9.0, 14.0), 3, marco)
	_freeze_titan(titan, true)
	bert.face(titan.global_position)
	_close_up(bert, 2.4)
	await _dialogue("bertholdt_m1", bert)
	# Marco se levanta y suplica; ellos se van.
	if marco.visual != null:
		marco.visual.rotation.x = 0.0
	marco.set_pose("cower")
	_close_up(marco, 2.2)
	await _dialogue("marco_m2", marco)
	_shot(roof + Vector3(12, 7, 14), roof + Vector3(0, 1.5, 0))
	for a: ACTOR in [reiner, bert, annie]:
		a.odm_fly(far_roof + Vector3(randf_range(-2, 2), 0.05, randf_range(-2, 2)), 1.6, 9.0, 0.8)
	await _wait(0.6)
	await _titan_eats(titan, marco)
	# Desde lejos, los tres miran sin decir nada.
	for a: ACTOR in [reiner, bert, annie]:
		a.face(roof)
		a.clear_pose()
	_shot(far_roof + Vector3(-3, 2.2, -5), far_roof + Vector3(0, 1.4, 0))
	await _narrate("m3")
	ui.hide_narration()
	await ui.fade_to(1.0, 1.0)
	_mission_titans.erase(titan)
	if is_instance_valid(titan):
		titan.queue_free()
	_clear_actors()
	_clear_props()
	_cinematic(false)
	await ui.fade_to(0.0, 0.6)


# ==========================================

func _prologue() -> void:
	# Resumen del año 845 al estilo del anime (referencia en voices/NARRADOR).
	await _intro()
	_cinematic(true)

	# Graduación de la promoción 104 en la plaza del cuartel: el saludo
	# «心臓を捧げよ» (puño al corazón).
	var front := ["mikasa", "reiner", "bertholdt", "annie", "eren_jaeger", "jean"]
	var back := ["marco", "connie", "sasha", "armin", "thomas"]
	var look_at := HQ + Vector3(0, 0, -30)
	for i in front.size():
		_actor(front[i], HQ + Vector3(-6.0 + i * 3.0, 0, -12), look_at, "salute")
	for i in back.size():
		_actor(back[i], HQ + Vector3(-6.0 + i * 3.0, 0, -9), look_at, "salute")
	ui.hide_narration()
	_shot(_g(HQ) + Vector3(0, 2.2, -24), _g(HQ) + Vector3(0, 1.4, -10))
	await ui.fade_to(0.0, 1.0)
	_shot(_g(HQ) + Vector3(9, 3.0, -19), _g(HQ) + Vector3(0, 1.4, -11), 6.0)
	await _narrate("p3")
	await _dialogue("salute", _actors.get("eren_jaeger"))
	# Después de la ceremonia: Jean, Eren y Armin.
	for id in front + back:
		var a: Node3D = _actors[id]
		a.call("clear_pose")
		a.call("set_pose", String(a.get("signature_pose")))
	var jean: Node3D = _actors["jean"]
	var eren: Node3D = _actors["eren_jaeger"]
	jean.call("face", eren.global_position)
	eren.call("face", jean.global_position)
	_close_up(jean)
	await _dialogue("jean_p")
	_close_up(eren)
	await _dialogue("eren_p")
	_close_up(_actors["armin"])
	await _dialogue("armin_p")
	_close_up(_actors["mikasa"])
	await _dialogue("mikasa_p")
	_shot(_g(HQ) + Vector3(-14, 6, -30), _g(HQ) + Vector3(0, 1.5, -10), 4.0)
	await _narrate("p4")
	ui.hide_narration()
	await ui.fade_to(1.0, 0.8)
	_clear_actors()


# ==========================================
# CAPÍTULO 1 — EL REGRESO DEL TITÁN COLOSAL
# ==========================================

func _chapter_1() -> void:
	_cinematic(true)
	await _use_player("eren_jaeger", EREN_START, GATE_OUTSIDE)
	_cinematic(true)
	if start_chapter == 1:
		_play_music(MUSIC_TENSE)
	# El escuadrón de Eren en el techo de la puerta, frente al Colosal.
	var thomas := _actor("thomas", EREN_START + Vector3(-3, 0, 0), GATE_OUTSIDE)
	var connie := _actor("connie", EREN_START + Vector3(3.5, 0, 0), GATE_OUTSIDE)
	var sasha := _actor("sasha", EREN_START + Vector3(6.5, 0, 0), GATE_OUTSIDE)
	_shot(_g(EREN_START) + Vector3(6, 3, 9), _g(EREN_START) + Vector3(0, 1.4, 0))
	await ui.fade_to(0.0, 0.8)
	await ui.chapter_card("CAPÍTULO 1", "El regreso del Titán Colosal", 2.0)
	await _narrate("c1a")
	_close_up(thomas)
	await _dialogue("thomas_c1")

	_colossal = COLOSSAL_SCRIPT.new()
	_colossal.name = "TitanColosal"
	_world.add_child(_colossal)
	_colossal.global_position = _on_ground(GATE_OUTSIDE)
	_thunder()
	_close_up(connie)
	await _dialogue("connie_c1")
	_colossal.appear()
	_shake(1.2, 1.5)
	# Desde fuera de la muralla: el Colosal asoma por encima (el rayo al suelo
	# chocaría con su propio cuerpo, por eso se usa su posición).
	var cbase := _colossal.global_position
	_shot(cbase + Vector3(95, 28, -85), cbase + Vector3(0, 66, 0), 2.5)
	await _narrate("c1b")
	await _narrate("c1c")
	_shot(cbase + Vector3(75, 22, -55), _g(GATE) + Vector3(0, 12, -20), 1.5)
	_colossal.kick_impact.connect(_on_colossal_kick, CONNECT_ONE_SHOT)
	await _colossal.kick()
	await _narrate("c1d")
	sasha.call("set_pose", "cower")
	_close_up(sasha)
	await _dialogue("sasha_c1")
	_shot(_player.global_position + Vector3(2.5, 1.0, 4.0), _player.global_position + Vector3(0, 1.6, 0))
	await _dialogue("eren_c1", _player)
	_clear_actors()
	_cinematic(false)

	while true:
		_place_player(EREN_START, GATE_OUTSIDE)
		var res := await _mission("ALCANZA LA NUCA DEL TITÁN COLOSAL", 75.0, _progress_c1)
		if res["ok"]:
			await _results("El regreso del Titán Colosal", res, 30.0, 0)
			break
		await _mission_failed()

	_cinematic(true)
	_shot(_player.global_position + Vector3(25, 10, 30), _colossal.nape_point())
	_colossal.vanish()
	_shake(0.6, 1.2)
	await _narrate("c1e")
	ui.hide_narration()


func _progress_c1() -> Array:
	var d := _player.global_position.distance_to(_colossal.nape_point())
	return [d < 18.0, "Salta de la muralla con los ganchos (Q/E) y llega a su nuca.\nDistancia: %d m" % int(d)]


func _on_colossal_kick() -> void:
	# La puerta salta en pedazos: polvo, cascotes y temblor.
	var map := _world.get_node_or_null(^"TrostMap")
	var door_pos := GATE + Vector3(0, 6, 0)
	if map != null and map.has_method("break_gate"):
		door_pos = map.call("break_gate")
	for i in 6:
		TitanFX.dust(get_tree(), door_pos + Vector3(randf_range(-10, 10), randf_range(-4, 14), randf_range(-6, 6)), 9.0, 24)
	_sfx("impact_concrete", door_pos, 10.0, 0.5)
	_sfx("stomp", door_pos, 10.0, 0.4)
	ui.flash(0.4, 0.3)
	_shake(2.0, 1.8)
	for i in 12:
		var rock := RigidBody3D.new()
		rock.add_to_group("floats")
		rock.collision_layer = 32
		rock.collision_mask = 1 | 32
		rock.mass = 6.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var s := randf_range(1.5, 3.5)
		bs.size = Vector3(s, s * 0.7, s)
		cs.shape = bs
		rock.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.25, 0.18) if i % 2 == 0 else Color(0.55, 0.5, 0.44)
		bm.material = mat
		mi.mesh = bm
		rock.add_child(mi)
		_world.add_child(rock)
		rock.global_position = door_pos + Vector3(randf_range(-7, 7), randf_range(-3, 6), 2)
		rock.linear_velocity = Vector3(randf_range(-8, 8), randf_range(4, 12), randf_range(14, 30))
		_props.append(rock)


# ==========================================
# CAPÍTULO 2 — LA CAÍDA DE TROST
# ==========================================

func _spawn_vanguard() -> void:
	for i in 3:
		_spawn_titan(VANGUARD + Vector3(-14 + i * 14, 0, -22 - i * 6), i % 2)


func _chapter_2() -> void:
	_cinematic(true)
	await ui.fade_to(1.0, 0.6)
	_clear_props()
	if _colossal != null and is_instance_valid(_colossal):
		_colossal.queue_free()
	var map := _world.get_node_or_null(^"TrostMap")
	if map != null and map.has_method("break_gate"):
		map.call("break_gate")
	await _use_player("eren_jaeger", VANGUARD + Vector3(0, 0, 10), GATE)
	_cinematic(true)
	await ui.fade_to(0.0, 0.8)
	await ui.chapter_card("CAPÍTULO 2", "La caída de Trost", 2.0)
	_shot(_g(GATE) + Vector3(30, 30, 60), _g(GATE) + Vector3(0, 5, 0))
	_spawn_vanguard()
	_set_titans_active(false)
	await _narrate("c2a")

	# Escuadrón 34: Thomas y Armin con Eren en la avenida.
	var thomas := _actor("thomas", VANGUARD + Vector3(-3, 0, 12), GATE)
	var armin := _actor("armin", VANGUARD + Vector3(3, 0, 13), GATE)
	_shot(_g(VANGUARD) + Vector3(5, 2.5, 20), _g(VANGUARD) + Vector3(0, 1.6, 10))
	await _dialogue("eren_c2", _player)
	# El escuadrón despega con el equipo de maniobras hacia los tejados.
	_shot(_g(VANGUARD) + Vector3(3, 7, 30), _g(VANGUARD) + Vector3(-12, 8, -2), 2.2)
	armin.call("odm_fly", _on_ground(VANGUARD + Vector3(-17, 0, 2)), 1.7, 9.0, 1.0)
	await (thomas as ACTOR).odm_fly(_on_ground(VANGUARD + Vector3(-16, 0, -6)), 1.8, 11.0, 1.5)
	await _narrate("c2b")
	ui.hide_narration()
	# El anormal se asoma tras los tejados, agarra a Thomas y se lo come.
	var away := thomas.global_position - _player.global_position
	away.y = 0.0
	var abnormal := _spawn_titan(thomas.global_position + away.normalized() * 6.0 + Vector3(2, 0, 0), 1)
	_freeze_titan(abnormal, true)
	abnormal.look_at(thomas.global_position, Vector3.UP)
	abnormal.rotate_y(PI)
	thomas.call("face", abnormal.global_position)
	_shot(thomas.global_position + Vector3(10, 5, 12), thomas.global_position + Vector3(0, 6, -4))
	_sfx("stomp", abnormal.global_position, 4.0, 0.6)
	thomas.call("set_pose", "cower")
	await _dialogue("thomas_c2")
	await _titan_eats(abnormal, thomas, "thomas_c2b")
	_shot(_player.global_position + Vector3(2, 1.2, 3.5), _player.global_position + Vector3(0, 1.6, 0))
	await _dialogue("eren_c2b", _player)
	_mission_titans.erase(abnormal)
	abnormal.queue_free()
	_clear_actors()
	_set_titans_active(true)
	_cinematic(false)

	while true:
		if _mission_titans.is_empty():
			_place_player(VANGUARD + Vector3(0, 0, 10), GATE)
			_spawn_vanguard()
		var res := await _mission("DETÉN EL AVANCE EN LA VANGUARDIA", 300.0, _progress_c2)
		if res["ok"]:
			await _results("La caída de Trost", res, 120.0, 3)
			break
		await _mission_failed()

	_clear_mission_titans()
	await _rescue_mission("RESCATA A CONNIE", "connie", Vector3(-62.0, 0.0, -136.0), 2, 120.0, "connie_help", "connie_thanks")
	var player_pos := _player.global_position
	await _marco_betrayal()
	_place_player(player_pos, VANGUARD)
	await _gas_mission()

	_cinematic(true)
	_clear_mission_titans()
	# Eren salva a Armin… y es devorado.
	await _eren_saves_armin()
	await ui.fade_to(1.0, 1.2)
	await _narrate("c2d")
	ui.hide_narration()
	_clear_actors()
	await _wait(1.5)


func _progress_c2() -> Array:
	var k := _kills()
	return [k >= 3, "Elimina a los titanes que entran por la brecha: %d / 3\nCorta la nuca desde detrás (asistencia: F) · Habilidad: G." % k]


# ==========================================
# CAPÍTULO 3 — EL TITÁN QUE CAZA TITANES
# ==========================================

func _spawn_hq_titans() -> void:
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_spawn_titan(HQ + Vector3(cos(a) * 30, 0, sin(a) * 18 - 26), i % 2)


func _chapter_3() -> void:
	_cinematic(true)
	await ui.fade_to(1.0, 0.4)
	# El titán de Eren aparece entre el vapor (no se ve ningún Eren humano).
	await _use_player("eren_titan", HQ + Vector3(-40, 0, -30), HQ)
	_cinematic(true)
	_silence_player_music()
	_play_music(MUSIC_TENSE)
	await ui.chapter_card("CAPÍTULO 3", "El titán que caza titanes", 2.0)
	_spawn_hq_titans()
	_set_titans_active(false)
	# Los cadetes, sin gas, frente al cuartel.
	var cadets := ["jean", "armin", "connie", "sasha", "reiner", "bertholdt", "annie"]
	for i in cadets.size():
		var p := HQ + Vector3(-10.0 + i * 2.8, 0, -4.0 + (i % 2) * 1.5)
		_actor(cadets[i], p, HQ + Vector3(0, 0, -60), "cower" if cadets[i] in ["connie", "sasha"] else "")
	_shot(_g(HQ) + Vector3(50, 35, -60), _g(HQ) + Vector3(0, 6, 0))
	await ui.fade_to(0.0, 1.2)
	await _narrate("c3a")
	_shot(_g(HQ) + Vector3(-4, 3, -14), _g(HQ) + Vector3(0, 1.5, -3))
	await _narrate("c3b")
	ui.hide_narration()
	_thunder()
	TitanFX.steam(get_tree(), _player.global_position + Vector3.UP * 8.0, 15.0, 2.5)
	_shot(_player.global_position + Vector3(14, 10, 22), _player.global_position + Vector3(0, 11, 0))
	var quips := _player.get_node_or_null(^"CharacterQuips")
	if quips != null:
		quips.call("say", "tatakae", true)
	await _wait(3.0)
	_close_up(_actors["jean"], 2.6)
	await _dialogue("jean_c3")
	_close_up(_actors["armin"], 2.6)
	await _dialogue("armin_c3")
	var mikasa := _actor("mikasa", HQ + Vector3(-12, 0, -10), _player.global_position) as ACTOR
	_close_up(mikasa, 2.4)
	await _dialogue("mikasa_c3", mikasa)
	mikasa.fighter = true
	mikasa.guard_target = _player
	mikasa.max_health = 600.0
	mikasa.health = 600.0
	_set_titans_active(true)
	_cinematic(false)

	while true:
		if _mission_titans.is_empty():
			_place_player(HQ + Vector3(-40, 0, -30), HQ)
			_spawn_hq_titans()
		var res := await _mission("LIBERA EL CUARTEL DE SUMINISTROS", 300.0, _progress_c3)
		if res["ok"]:
			await _results("El titán que caza titanes", res, 120.0, 4)
			break
		await _mission_failed()

	_clear_mission_titans()
	await _rescue_mission("SALVA A JEAN", "jean", HQ + Vector3(-42.0, 0.0, 18.0), 2, 150.0, "jean_help", "jean_thanks")

	_cinematic(true)
	_clear_mission_titans()
	_close_up(_actors["connie"], 2.6)
	await _dialogue("marco_c3", _actors["connie"])
	# ¡Al cuartel! Los cadetes vuelan hasta el tejado del cuartel de suministros.
	_shot(_g(HQ) + Vector3(-30, 14, -40), _g(HQ) + Vector3(0, 10, 8), 3.0)
	var hq_roof := _on_ground(HQ + Vector3(0, 0, 14))
	var flyers := ["jean", "connie", "sasha", "armin"]
	for i in flyers.size():
		var a: Node3D = _actors[flyers[i]]
		a.call("odm_fly", hq_roof + Vector3(-8.0 + i * 4.0, 0.3, 0), 1.6 + i * 0.12, 8.0, 1.0 + (i % 2))
		await _wait(0.25)
	await _wait(1.8)
	_close_up(_actors["reiner"], 2.6)
	await _dialogue("reiner_c3")
	_close_up(_actors["annie"], 2.2)
	await _dialogue("annie_c3")
	_shot(_player.global_position + Vector3(16, 14, 20), _player.global_position + Vector3(0, 12, 0))
	TitanFX.steam(get_tree(), _player.global_position + Vector3.UP * 10.0, 15.0, 3.0, 4.0)
	await _narrate("c3c")
	ui.hide_narration()
	_clear_actors()


func _progress_c3() -> Array:
	var k := _kills()
	return [k >= 4, "Eren titán: acaba con los titanes que rodean el cuartel: %d / 4\nClic izq.: puñetazo · Clic der.: patada · F: guardia" % k]


# ==========================================
# CAPÍTULO 4 — OPERACIÓN: SELLAR LA BRECHA
# ==========================================

func _chapter_4() -> void:
	_cinematic(true)
	await ui.fade_to(1.0, 0.4)
	await _use_player("eren_titan", BOULDER_START + Vector3(0, 0, 30), BOULDER_START)
	_cinematic(true)
	if start_chapter == 4:
		_play_music(MUSIC_TENSE)
	await ui.chapter_card("CAPÍTULO 4", "Operación: sellar la brecha", 2.0)
	# Pixis y los jefes de escuadrón sobre la muralla, junto a la puerta.
	var stage := Vector3(-75.0, 0, WALL_Z)
	var inside := stage + Vector3(0, 0, 40)
	var pixis := _actor("pixis", stage, inside, "hands_behind")
	_actor("rico", stage + Vector3(-3, 0, 0), inside, "arms_crossed")
	_actor("ian", stage + Vector3(3, 0, 0), inside, "hands_behind")
	_actor("mitabi", stage + Vector3(6, 0, 0), inside, "")
	_shot(_g(stage) + Vector3(0, 6, 40), _g(stage) + Vector3(0, 1.5, 0))
	await ui.fade_to(0.0, 1.0)
	await _narrate("c4a")
	pixis.call("set_pose", "point")
	_close_up(pixis, 2.8)
	await _dialogue("pixis_c4")
	pixis.call("set_pose", "hands_behind")

	_boulder = BOULDER_SCRIPT.new()
	_boulder.name = "RocaDeTrost"
	_world.add_child(_boulder)
	_boulder.global_position = _on_ground(BOULDER_START) + Vector3.UP * 4.5
	_boulder.target = GATE
	_shot(_g(BOULDER_START) + Vector3(30, 25, 35), _g(BOULDER_START) + Vector3(0, 4, 0))
	await _narrate("c4b")
	await _narrate("c4c")
	ui.hide_narration()
	_close_up(_actors["rico"], 2.4)
	await _dialogue("rico_c4")
	_close_up(_actors["ian"], 2.4)
	await _dialogue("ian_c4")
	_close_up(_actors["mitabi"], 2.4)
	await _dialogue("mitabi_c4")
	# Los escuadrones de élite saltan de la muralla hacia el distrito.
	_shot(_g(stage) + Vector3(-25, 10, 30), _g(stage) + Vector3(0, -10, 40), 2.5)
	_actors["ian"].call("odm_fly", _on_ground(BOULDER_START + Vector3(-18, 0, -10)), 2.4, 14.0, 2.0)
	await _wait(0.3)
	_actors["mitabi"].call("odm_fly", _on_ground(GATE + Vector3(-30, 0, 45)), 2.2, 12.0, 1.0, true)
	await _wait(0.3)
	await (_actors["rico"] as ACTOR).odm_fly(_on_ground(GATE + Vector3(-20, 0, 30)), 2.0, 12.0, 1.0)
	var mk := _actor("mikasa", BOULDER_START + Vector3(10, 0, 26), BOULDER_START) as ACTOR
	_close_up(mk, 2.4)
	await _dialogue("mikasa_c4", mk)
	for gid: String in ["ian", "rico", "mitabi", "mikasa"]:
		var g := _actors[gid] as ACTOR
		g.fighter = true
		g.chatty = true
		g.guard_target = _player
		g.max_health = 400.0
		g.health = 400.0
	_place_player(BOULDER_START + Vector3(0, 0, 30), BOULDER_START)
	_shot(_player.global_position + Vector3(18, 14, 24), _player.global_position + Vector3(0, 10, 0))
	await _dialogue("eren_c4", _player)
	# Eren titán se agacha, agarra la roca y la levanta por encima de la cabeza.
	await _titan_lifts_rock()
	_cinematic(false)

	while true:
		var res := await _mission("LLEVA LA ROCA HASTA LA BRECHA", 360.0, _progress_c4)
		if res["ok"]:
			_total["time"] = float(_total["time"]) + float(res["time"])
			(_total["ranks"] as Array).append(_rank(res, 150.0))
			break
		await _mission_failed()
		_boulder._drop()
		_boulder.global_position = _on_ground(BOULDER_START) + Vector3.UP * 4.5
		_place_player(BOULDER_START + Vector3(0, 0, 30), BOULDER_START)

	for gid: String in ["ian", "rico", "mitabi", "mikasa"]:
		if _actors.has(gid) and is_instance_valid(_actors[gid]):
			(_actors[gid] as ACTOR).fighter = false
	_cinematic(true)
	_clear_mission_titans()
	_shot(_g(GATE) + Vector3(40, 20, 60), _g(GATE) + Vector3(0, 6, 0))
	await _boulder.slam_into(GATE + Vector3(0, 0, -4))
	_shake(2.5, 1.6)
	await _narrate("c4d")
	# Rico dispara la bengala amarilla: ¡éxito!
	var rico: Node3D = _actors["rico"]
	_close_up(rico, 2.6)
	rico.call("set_pose", "point")
	await _dialogue("rico_c4b")
	_yellow_flare(rico.global_position + Vector3.UP * 2.0)
	_shot(_g(stage) + Vector3(20, 10, 30), _g(stage) + Vector3(0, 40, 0), 3.0)
	await _narrate("c4e")
	ui.hide_narration()
	_clear_actors()


# ==========================================
# MISIONES EXTRA: RESCATES Y SUMINISTROS
# ==========================================

## Rescate: los titanes van a por el soldado (no a por el jugador). Hay que
## abatirlos antes de que lo devoren. Si cae, se repite.
func _rescue_mission(title: String, id: String, pos: Vector3, count: int, time_limit: float, help_key: String, thanks_key: String) -> void:
	while true:
		if _actors.has(id) and is_instance_valid(_actors[id]) and bool((_actors[id] as Node).get("is_dead")):
			(_actors[id] as Node).queue_free()
			_actors.erase(id)
		var npc := _actor(id, pos, pos + Vector3(0, 0, -10), "cower") as ACTOR
		npc.health = npc.max_health
		npc.chatty = false
		_cinematic(true)
		_shot(_g(pos) + Vector3(7, 3.5, 9), _g(pos) + Vector3(0, 1.4, 0))
		await _dialogue(help_key, npc)
		var titans := []
		for i in count:
			var t := _spawn_titan(_street_point(pos, 35.0, 55.0), i % 2, npc)
			titans.append(t)
		_shot(_g(pos) + Vector3(-25, 18, 30), _g(pos) + Vector3(0, 4, 0), 1.6)
		await _wait(1.6)
		_place_player(pos + Vector3(0, 0, 45), pos)
		_cinematic(false)
		var progress := func() -> Array:
			var k := 0
			for t in titans:
				if not is_instance_valid(t) or bool(t.get("is_dead")):
					k += 1
			var hp := int(maxf(npc.health, 0.0)) if is_instance_valid(npc) else 0
			return [k >= count, "Abate a los titanes antes de que lo devoren: %d / %d\nVida de %s: %d %%" % [k, count, String(npc.display_name).capitalize(), hp]]
		var fail := func() -> bool:
			return not is_instance_valid(npc) or npc.is_dead
		var res := await _mission(title, time_limit, progress, fail)
		if res["ok"]:
			await _results(title.capitalize(), res, time_limit * 0.4, count)
			_cinematic(true)
			npc.clear_pose()
			npc.face(_player.global_position)
			_close_up(npc, 2.6)
			await _dialogue(thanks_key, npc)
			npc.odm_fly(_on_ground(HQ + Vector3(randf_range(-8, 8), 0, 10)), 2.4, 16.0, 1.5)
			await _wait(1.0)
			_cinematic(false)
			_clear_mission_titans()
			return
		await _mission_failed()


## Suministros: tres bombonas de gas sobre los tejados (haz de luz encima).
func _gas_mission() -> void:
	var spots := [Vector3(-22.0, 0.0, -160.0), Vector3(32.0, 0.0, -128.0), Vector3(-26.0, 0.0, -100.0)]
	while true:
		var tanks := []
		for s: Vector3 in spots:
			var tank := _gas_tank(_on_ground(s))
			tank.name = "BombonaGas_%d" % tanks.size()
			tanks.append(tank)
		_cinematic(true)
		_shot(_g(VANGUARD) + Vector3(20, 30, 40), _g(VANGUARD) + Vector3(0, 6, 40), 0.0)
		await _dialogue("armin_gas")
		_place_player(VANGUARD + Vector3(0, 0, 20), spots[0])
		_cinematic(false)
		var progress := func() -> Array:
			var got := 0
			for t in tanks:
				if not is_instance_valid(t):
					got += 1
				elif _player.global_position.distance_to((t as Node3D).global_position) < 5.0:
					_collect_tank(t)
					got += 1
			return [got >= tanks.size(), "Recoge las bombonas de gas de los tejados: %d / %d\nUsa los ganchos (Q/E) para subir." % [got, tanks.size()]]
		var res := await _mission("RECUPERA EL GAS", 150.0, progress)
		if res["ok"]:
			await _results("Recupera el gas", res, 60.0, 0)
			return
		for t in tanks:
			if is_instance_valid(t):
				(t as Node).queue_free()
		await _mission_failed()


## Punto a ras de calle (no dentro de una manzana) a cierta distancia de `center`.
func _street_point(center: Vector3, min_d: float, max_d: float) -> Vector3:
	for i in 40:
		var a := randf() * TAU
		var d := randf_range(min_d, max_d)
		var p := Vector3(center.x + cos(a) * d, 0.0, center.z + sin(a) * d)
		if _ground(p.x, p.z) < 1.0:
			return p
	return center + Vector3(0, 0, min_d)


func _gas_tank(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "BombonaGas"
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.45
	cyl.bottom_radius = 0.45
	cyl.height = 1.5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.32, 0.22)
	m.metallic = 0.6
	m.roughness = 0.35
	cyl.material = m
	body.mesh = cyl
	body.position.y = 0.75
	n.add_child(body)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.35
	bm.bottom_radius = 0.6
	bm.height = 26.0
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.4, 0.85, 1.0, 0.35)
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.material = bmat
	beam.mesh = bm
	beam.position.y = 13.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(beam)
	_world.add_child(n)
	n.global_position = pos
	var tw := n.create_tween().set_loops()
	tw.tween_property(body, "rotation:y", TAU, 2.0).from(0.0)
	_props.append(n)
	return n


func _collect_tank(t: Node) -> void:
	TitanFX.steam(get_tree(), (t as Node3D).global_position + Vector3.UP, 1.2, 1.0)
	_sfx("gas_burst", (t as Node3D).global_position, 2.0, 1.3)
	if "gas" in _player and "gas_max" in _player:
		_player.set("gas", float(_player.get("gas_max")))
	t.queue_free()


func _yellow_flare(from: Vector3) -> void:
	var col := TitanFX.steam_column(get_tree(), from, 6.0, 0.8)
	if col == null:
		return
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.15, 0.95))
	ramp.set_color(1, Color(1.0, 0.9, 0.4, 0.0))
	col.color_ramp = ramp
	_props.append(col)
	var tw := col.create_tween()
	tw.tween_property(col, "global_position", from + Vector3.UP * 70.0, 3.0).set_ease(Tween.EASE_OUT)
	tw.tween_property(col, "emitting", false, 0.0)
	_sfx("gas_burst", from, 4.0, 0.8)


func _progress_c4() -> Array:
	var carried := _boulder.carrier != null
	var d := Vector2(_player.global_position.x - GATE.x, _player.global_position.z - GATE.z).length()
	# Los titanes acuden al ver a Eren con la roca (hasta 3 a la vez).
	var alive := 0
	for t in _mission_titans:
		if is_instance_valid(t) and not bool(t.get("is_dead")):
			alive += 1
	if carried and alive < 3 and randf() < 0.01:
		_spawn_titan(GATE + Vector3(randf_range(-20, 20), 0, randf_range(15, 40)), randi() % 2)
	var text := "Acércate a la roca para levantarla." if not carried else "Llévala por la avenida hasta la puerta: %d m" % int(d)
	return [_boulder.done, text + "\nCon la roca a cuestas no puedes golpear: esquiva a los titanes."]


# ==========================================
# CAPÍTULO 5 — LAS ALAS DE LA LIBERTAD
# ==========================================

func _spawn_c5_titans(target: Node3D) -> void:
	_spawn_titan(_eren_prop_pos + Vector3(-40, 0, 45), 0, target)
	_spawn_titan(_eren_prop_pos + Vector3(38, 0, 50), 1, target)


func _chapter_5() -> void:
	ui.letterbox(true)
	await ui.fade_to(1.0, 0.4)
	await ui.chapter_card("CAPÍTULO 5", "Las alas de la libertad", 2.0)
	# Eren titán, agotado y humeando junto a la roca.
	_eren_prop_pos = _on_ground(GATE + Vector3(-6, 0, 24))
	var eren_prop := _puppet(EREN_TITAN_GLB, _eren_prop_pos, 9.0, &"Hit To Body")
	TitanFX.steam(get_tree(), _eren_prop_pos + Vector3.UP * 9.0, 15.0, 3.0, 4.0)
	# Cambio de personaje: Levi llega desde lo alto de la muralla interior.
	await _use_player("levi", GATE + Vector3(-30, 0, 100), _eren_prop_pos)
	if _player != null:
		_player.global_position += Vector3.UP * 20.0
	_cinematic(true)
	_shot(_eren_prop_pos + Vector3(30, 14, 30), _eren_prop_pos + Vector3(0, 8, 0))
	await ui.fade_to(0.0, 0.8)
	await _narrate("c5a")
	_spawn_c5_titans(eren_prop)
	_set_titans_active(false)
	_shot(_player.global_position + Vector3(-12, 4, 12), _player.global_position, 2.0)
	await _narrate("c5b")
	await _dialogue("levi_c5", _player)
	_set_titans_active(true)
	_cinematic(false)
	if "_spawn_transform" in _player:
		_player.set("_spawn_transform", _player.global_transform)

	while true:
		if _mission_titans.is_empty():
			_spawn_c5_titans(eren_prop)
		var res := await _mission("PROTEGE A EREN", 150.0, _progress_c5, _fail_c5)
		if res["ok"]:
			await _results("Las alas de la libertad", res, 60.0, 2)
			break
		await _mission_failed()

	_cinematic(true)
	_shot(_player.global_position + Vector3(8, 3, 10), _player.global_position + Vector3(0, 1.4, 0))
	await _dialogue("levi_end", _player)
	_shot(_g(GATE) + Vector3(-60, 80, 120), _g(GATE) + Vector3(0, 20, 0), 6.0)
	await _narrate("c5c")
	ui.hide_narration()


func _progress_c5() -> Array:
	var k := _kills()
	return [k >= 2, "Elimina a los titanes antes de que lleguen hasta Eren: %d / 2\nAtaca pegado a la nuca por detrás para una EJECUCIÓN." % k]


func _fail_c5() -> bool:
	for t in _mission_titans:
		if is_instance_valid(t) and not bool(t.get("is_dead")) and (t as Node3D).global_position.distance_to(_eren_prop_pos) < 9.0:
			return true
	return false


## Personaje de cinemática (modelo con su animación, sin IA).
func _puppet(glb: String, pos: Vector3, size: float, clip: StringName) -> Node3D:
	var node := (load(glb) as PackedScene).instantiate() as Node3D
	_world.add_child(node)
	node.global_position = pos
	node.scale = Vector3.ONE * size
	var ap := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation(clip):
		ap.play(clip)
		ap.seek(ap.get_animation(clip).length * 0.85, true)
		ap.pause()
	_props.append(node)
	return node


# ==========================================
# FINAL
# ==========================================

func _ending() -> void:
	_cinematic(true)
	var ranks: Array = _total["ranks"]
	await ui.chapter_card("FIN", "El arco de Trost", 2.5)
	var pts := int(_score.get("score")) if _score != null else int(_total.get("points", 0))
	var best := [pts, false]
	if _score != null:
		best = _score.call("save_best", "historia_trost")
	var text := "ARCO DE TROST COMPLETADO\n\nTiempo total: %d:%02d\nTitanes abatidos: %d\nRangos: %s\n\nPUNTUACIÓN: %d   %s" % [
		int(_total["time"]) / 60, int(_total["time"]) % 60, int(_total["kills"]), "  ".join(ranks), pts,
		"¡NUEVO RÉCORD!" if bool(best[1]) else "(récord: %d)" % int(best[0])]
	await ui.show_results(text, 6.0)
	await ui.fade_to(1.0, 1.5)
	get_tree().root.set_meta("game_mode", "arcade")
	get_tree().change_scene_to_file(MENU_SCENE)

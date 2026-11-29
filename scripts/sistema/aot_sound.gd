extends Node
## Sonidos extraídos de "Attack on Titan: The Game" (RAoTFG v0.2.0).
## Registrado como autoload `AotSound` para que cualquier escena pueda usarlo.
##
## API rápida:
##   AotSound.play("hookfire")
##   AotSound.play_step()
##   AotSound.play_3d("stomp", titan.global_position)
##   AotSound.start_loop("hookreel_loop", "hookreel")
##   AotSound.stop_loop("hookreel_loop")
##
## El volumen maestro se controla en GameSettings (bus "Master").

const BASE_PATH := "res://assets/audio/aot/"

## Catálogo lógico -> archivos WAV. Varios archivos = variación aleatoria.
const CLIPS: Dictionary = {
	"hookfire": ["hookfire.wav"],
	"hookreel": ["hookreel.wav"],
	"cablelock": ["cablelock.wav"],
	"cableloop": ["cableloop.wav"],
	"gasburst": ["gasburst.wav"],
	"gasloop": ["gasloop.wav"],
	"steam_loop": ["steam_loop.wav"],
	"windloop": ["windloop.wav"],
	"sword_swing": ["sword_swing00.wav", "sword_swing01.wav", "sword_swing02.wav"],
	"sword_hit": ["sword_hit.wav"],
	"sword_draw": ["sword_draw.wav"],
	"sword_eject": ["sword_eject.wav"],
	"sword_escape": ["sword_escape.wav"],
	"scabbard_scrape": ["scabbard_scrape.wav"],
	"step": [
		"step00.wav", "step01.wav", "step02.wav", "step06.wav", "step07.wav",
		"step12.wav", "step15.wav", "step22.wav", "step24.wav", "step25.wav",
		"step26.wav", "step29.wav",
	],
	"stomp": ["stomp00.wav", "stomp02.wav"],
	"impact_flesh": ["impact_flesh.wav"],
	"impact_concrete": ["impact_concrete.wav"],
	"impact_wood": ["impact_wood.wav"],
	"blood_hit": ["blood_hit.wav"],
	"blood_stomp": ["blood_stomp.wav"],
	"blood_eat": ["blood_eat.wav"],
	"fall": ["fall00.wav", "fall01.wav", "fall02.wav"],
	"dirt_slide": ["dirt_slide.wav"],
	"ui_click": ["UI_button_click.wav"],
	"ui_click_back": ["UI_button_click_back.wav"],
	"waypoint_hit": ["waypoint_hit.wav"],
	"spawn_electric": ["spawn_electric.wav"],
}

const LOOPS := {
	"hookreel": "hookreel",
	"gas": "gasloop",
	"wind": "windloop",
	"slide": "dirt_slide",
	"steam": "steam_loop",
}

## Nombres alternativos que usan otros scripts (antes no sonaban).
const ALIASES := {
	"gas_burst": "gasburst",
	"hook_fire": "hookfire",
	"sword_slash": "sword_hit",
}

const DEFAULT_VOLUME_DB: float = -4.0
const DEFAULT_PITCH_VARIATION: float = 0.06

## Volúmenes lineales del PlayerSound original convertidos a dB (20*log10(v)).
## footStep=0.2, hookFire=0.2, cableReel=0.2, gasLarge=0.15, gasSmall=0.075,
## gasBurst=0.2, sword=0.4, speedWind=0.5, slide=0.7.
const ORIGINAL_VOLUME_DB: Dictionary = {
	"footStep": -14.0,
	"hookFire": -14.0,
	"cableReel": -14.0,
	"gasLarge": -16.5,
	"gasSmall": -22.5,
	"gasBurst": -14.0,
	"sword": -8.0,
	"speedWind": -6.0,
	"slide": -3.1,
}

var _streams: Dictionary = {}
var _loops: Dictionary = {}
var _last_step_file: String = ""

## Los sonidos de un disparo reutilizan reproductores en vez de crear y
## destruir un nodo por paso/golpe/click. Clips cortos = menos churn de audio.
const MAX_PLAYERS_PER_SOUND: int = 8
var _pool_2d: Dictionary = {}
var _pool_3d: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Precarga para que el primer disparo no tenga latencia de lectura de disco.
	for key in CLIPS.keys():
		for file in CLIPS[key]:
			_get_stream_file(file)


# ============================================================
# CARGA
# ============================================================

func _get_stream_file(file: String) -> AudioStream:
	if _streams.has(file):
		return _streams[file] as AudioStream
	var path := BASE_PATH + file
	if not ResourceLoader.exists(path):
		push_warning("AotSound: falta el archivo " + path)
		return null
	var stream := ResourceLoader.load(path) as AudioStream
	_streams[file] = stream
	return stream


func get_stream(name: String) -> AudioStream:
	name = String(ALIASES.get(name, name))
	if not CLIPS.has(name):
		push_warning("AotSound: sonido desconocido '" + name + "'")
		return null
	var files: Array = CLIPS[name]
	if files.is_empty():
		return null
	return _get_stream_file(String(files[0]))


func _pick_stream(name: String) -> AudioStream:
	name = String(ALIASES.get(name, name))
	if not CLIPS.has(name):
		push_warning("AotSound: sonido desconocido '" + name + "'")
		return null
	var files: Array = CLIPS[name]
	if files.is_empty():
		return null
	var index := 0
	if files.size() > 1:
		index = randi() % files.size()
		var chosen := String(files[index])
		# Evita repetir el mismo paso dos veces seguidas.
		if name == "step" and files.size() > 1 and chosen == _last_step_file:
			index = (index + 1 + randi() % (files.size() - 1)) % files.size()
			chosen = String(files[index])
		_last_step_file = chosen
	return _get_stream_file(String(files[index]))


func _apply_variation(pitch: float, variation: float) -> float:
	if variation <= 0.0:
		return pitch
	return maxf(0.05, pitch * randf_range(1.0 - variation, 1.0 + variation))


# ============================================================
# REPRODUCCIÓN (2D / sin posición)
# ============================================================

## Devuelve un reproductor libre del pool. Si todos están sonando, recicla el
## más antiguo para que el número de nodos nunca crezca sin límite.
func _acquire_pooled(key: String, is_3d: bool) -> Node:
	var dict: Dictionary = _pool_3d if is_3d else _pool_2d
	if not dict.has(key):
		dict[key] = []
	var pool: Array = dict[key]

	for candidate in pool:
		if is_instance_valid(candidate) and not bool(candidate.get_meta("aot_busy", false)):
			return candidate

	if pool.size() >= MAX_PLAYERS_PER_SOUND:
		var oldest: Node = pool[0]
		if is_instance_valid(oldest):
			oldest.call("stop")
		return oldest

	var player: Node
	if is_3d:
		player = AudioStreamPlayer3D.new()
		(player as AudioStreamPlayer3D).attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	else:
		player = AudioStreamPlayer.new()
	player.name = ("AotSound3D_" if is_3d else "AotSound_") + key
	player.set_meta("aot_pooled", true)
	player.set_meta("aot_busy", false)
	player.connect("finished", _on_pooled_finished.bind(player))
	add_child(player)
	pool.append(player)
	return player


func _on_pooled_finished(player: Node) -> void:
	if not is_instance_valid(player):
		return
	player.set_meta("aot_busy", false)


## Reproduce un sonido de un solo disparo. Devuelve el reproductor (o null).
func play(name: String, volume_db: float = DEFAULT_VOLUME_DB, pitch: float = 1.0,
		variation: float = DEFAULT_PITCH_VARIATION) -> AudioStreamPlayer:
	if not is_inside_tree():
		call_deferred("play", name, volume_db, pitch, variation)
		return null
	var stream := _pick_stream(name)
	if stream == null:
		return null
	var player := _acquire_pooled(name, false) as AudioStreamPlayer
	if player == null:
		return null
	player.set_meta("aot_busy", true)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = _apply_variation(pitch, variation)
	player.play()
	return player


## Igual que play(), pero con atenuación por distancia.
func play_3d(name: String, position: Vector3, volume_db: float = DEFAULT_VOLUME_DB,
		pitch: float = 1.0, variation: float = DEFAULT_PITCH_VARIATION,
		max_distance: float = 60.0) -> AudioStreamPlayer3D:
	if not is_inside_tree():
		call_deferred("play_3d", name, position, volume_db, pitch, variation, max_distance)
		return null
	var stream := _pick_stream(name)
	if stream == null:
		return null
	var player := _acquire_pooled(name, true) as AudioStreamPlayer3D
	if player == null:
		return null
	player.set_meta("aot_busy", true)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = _apply_variation(pitch, variation)
	player.max_distance = max_distance
	player.global_position = position
	player.play()
	return player


# ============================================================
# LOOPS
# ============================================================

## Inicia (o reinicia) un bucle identificado por `id` usando el sonido `name`.
## Ej.: start_loop("hook", "hookreel").
func start_loop(id: String, name: String, volume_db: float = DEFAULT_VOLUME_DB,
		pitch: float = 1.0) -> AudioStreamPlayer:
	if not is_inside_tree():
		call_deferred("start_loop", id, name, volume_db, pitch)
		return null
	stop_loop(id)
	var stream := _pick_stream(name)
	if stream == null:
		return null
	# Duplicamos para no activar el bucle en el clip compartido de un solo disparo.
	if stream is AudioStreamWAV:
		var loop_stream := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		loop_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop_stream.loop_begin = 0
		var channels := 2 if loop_stream.stereo else 1
		loop_stream.loop_end = loop_stream.data.size() / (2 * channels)
		stream = loop_stream
	elif stream is AudioStreamMP3:
		var loop_stream := (stream as AudioStreamMP3).duplicate() as AudioStreamMP3
		loop_stream.loop = true
		stream = loop_stream
	var player := AudioStreamPlayer.new()
	player.name = "AotLoop_" + id
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	add_child(player)
	_loops[id] = player
	player.play()
	return player


func stop_loop(id: String) -> void:
	var player := _loops.get(id) as AudioStreamPlayer
	if player == null:
		return
	_loops.erase(id)
	player.stop()
	player.queue_free()


func is_loop_playing(id: String) -> bool:
	var player := _loops.get(id) as AudioStreamPlayer
	return player != null and player.playing


func set_loop_pitch(id: String, pitch: float) -> void:
	var player := _loops.get(id) as AudioStreamPlayer
	if player:
		player.pitch_scale = pitch


func set_loop_volume(id: String, volume_db: float) -> void:
	var player := _loops.get(id) as AudioStreamPlayer
	if player:
		player.volume_db = volume_db


func stop_all() -> void:
	for id in _loops.keys():
		stop_loop(String(id))
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			# Los reproductores del pool se conservan: solo se marcan libres.
			if bool(child.get_meta("aot_pooled", false)):
				(child as Node).call("stop")
				(child as Node).set_meta("aot_busy", false)
			else:
				(child as Node).queue_free()


# ============================================================
# ATAJOS DE JUGABILIDAD
# ============================================================

func hook_fire() -> void:
	play("hookfire", ORIGINAL_VOLUME_DB["hookFire"], 1.0, 0.04)


func hook_reel_start() -> void:
	start_loop("hook", "hookreel", ORIGINAL_VOLUME_DB["cableReel"], 1.0)


func hook_reel_stop() -> void:
	stop_loop("hook")


func gas_burst() -> void:
	play("gasburst", ORIGINAL_VOLUME_DB["gasBurst"], 1.0, 0.05)


func gas_loop_start() -> void:
	start_loop("gas", "gasloop", ORIGINAL_VOLUME_DB["gasLarge"], 1.0)


func gas_loop_stop() -> void:
	stop_loop("gas")


func swing() -> void:
	play("sword_swing", ORIGINAL_VOLUME_DB["sword"], 1.0, 0.05)


func sword_hit() -> void:
	play("sword_hit", ORIGINAL_VOLUME_DB["sword"], 1.0, 0.04)


func play_step(volume_db: float = ORIGINAL_VOLUME_DB["footStep"]) -> void:
	play("step", volume_db, 1.0, 0.08)


func land(volume_db: float = ORIGINAL_VOLUME_DB["footStep"]) -> void:
	play("fall", volume_db, 1.0, 0.05)
	play("impact_concrete", volume_db - 4.0, 1.0, 0.04)


func slide_start() -> void:
	start_loop("slide", "dirt_slide", ORIGINAL_VOLUME_DB["slide"], 1.0)


func slide_stop() -> void:
	stop_loop("slide")


func wind_start() -> void:
	start_loop("wind", "windloop", ORIGINAL_VOLUME_DB["speedWind"], 1.0)


func wind_stop() -> void:
	stop_loop("wind")


func ui_click() -> void:
	play("ui_click", -6.0, 1.0, 0.0)


func ui_back() -> void:
	play("ui_click_back", -6.0, 1.0, 0.0)


func titan_step(position: Vector3, volume_db: float = -4.0) -> void:
	play_3d("stomp", position, volume_db, 1.0, 0.10, 70.0)


func titan_bite(position: Vector3, volume_db: float = -2.0) -> void:
	play_3d("impact_flesh", position, volume_db, 1.0, 0.05, 70.0)


func titan_death(position: Vector3) -> void:
	play_3d("blood_hit", position, -1.0, 1.0, 0.05, 70.0)
	play_3d("blood_stomp", position, -4.0, 1.0, 0.05, 70.0)

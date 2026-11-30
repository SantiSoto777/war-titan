extends CanvasLayer
## Burbujas de diálogo con la cara del personaje y su voz en japonés.
##
## - El reparto del arcade reproduce el audio de la línea exacta en japonés,
##   con su subtítulo en español, antes de recurrir a clips antiguos.
## - Eren: SOLO transformado en titán grita «¡Tatakae, tatakae!» al
##   transformarse, cada cierto tiempo y al tumbar titanes.
##
## Los textos salen de voice_lines.json. La voz busca primero en
## assets/audio/arcade_voice/<personaje>/<id>.mp3 y después en
## assets/audio/voices/<personaje>/<id>.wav; solo usa clips aleatorios como
## último recurso cuando no existe el audio de la línea.
##
## world_character_selector.gd lo añade al jugador al empezar la partida.

const LINES_PATH := "res://assets/audio/voices/voice_lines.json"
const VOICE_DIR := "res://assets/audio/voices/"
const ARCADE_VOICE_DIR := "res://assets/audio/arcade_voice/"
## Fuentes del sistema con glifos japoneses (si no, saldrían cuadraditos).
const CJK_FONTS: PackedStringArray = [
	"Yu Gothic UI", "Yu Gothic", "Meiryo", "MS Gothic", "Noto Sans CJK JP", "Noto Sans JP",
]

@export_group("Levi")
## Segundos entre consejos espontáneos (mínimo/máximo).
@export var tip_interval_min: float = 45.0
@export var tip_interval_max: float = 75.0
## Separación mínima entre dos burbujas cualesquiera.
@export var min_gap: float = 14.0

@export_group("Eren titán")
@export var tatakae_interval_min: float = 25.0
@export var tatakae_interval_max: float = 40.0
## Espera tras pulsar G (el vídeo de transformación dura ~4 s).
@export var tatakae_after_transform_delay: float = 4.5

@export_group("Audio")
@export var voice_volume_db: float = 2.0
## Cuánto baja la música mientras habla el personaje.
@export var music_duck_db: float = -9.0

var _player: Node = null
var _profile: String = ""
var _data: Dictionary = {}
var _voice: AudioStreamPlayer = null
var _streams: Dictionary = {}
var _arcade_streams: Dictionary = {}

var _root: Control = null
var _bubble: PanelContainer = null
var _portrait: TextureRect = null
var _name_label: Label = null
var _ja_label: Label = null
var _es_label: Label = null
var _tween: Tween = null
var _hide_left: float = 0.0
var _showing: bool = false

var _gap_left: float = 6.0
var _tip_left: float = 0.0
var _intro_left: float = 5.0
var _cooldowns: Dictionary = {}
var _last_line: Dictionary = {}
var _poll_left: float = 0.0
var _was_dead: bool = false
var _last_health: float = -1.0
var _dead_titans: Dictionary = {}
var _hooks_seen: int = 0
var _last_form: String = ""
var _transform_left: float = -1.0
var _ducked: Array = []
var _last_clip_by_profile: Dictionary = {}


func _ready() -> void:
	layer = 90
	_player = get_parent()
	_data = _load_lines()
	_profile = _detect_profile()
	_voice = AudioStreamPlayer.new()
	_voice.name = "QuipVoice"
	_voice.volume_db = voice_volume_db
	_voice.finished.connect(_restore_music)
	add_child(_voice)
	_build_ui()
	_tip_left = randf_range(tip_interval_min, tip_interval_max)
	if _player != null and _player.has_method("get_form"):
		_last_form = String(_player.call("get_form"))


func _load_lines() -> Dictionary:
	var res: Variant = load(LINES_PATH) if ResourceLoader.exists(LINES_PATH) else null
	if res is JSON and (res as JSON).data is Dictionary:
		return (res as JSON).data
	var text := FileAccess.get_file_as_string(LINES_PATH)
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	if parsed is Dictionary:
		return parsed
	push_warning("CharacterQuips: no se pudo leer " + LINES_PATH)
	return {}


## Levi = player.tscn; Eren = cualquier jugador con get_form() (solo habla
## transformado).
func _detect_profile() -> String:
	if _player == null:
		return ""
	# Cadetes y Guarnición (aot_cadet_player.gd): su propio perfil.
	if "character_id" in _player:
		return String(_player.get("character_id"))
	if _player.has_method("get_form"):
		return "eren_titan"
	return "levi"


# ==========================================
# INTERFAZ
# ==========================================

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "QuipRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Arriba a la derecha (el HUD de vida está a la izquierda).
	_root.anchor_left = 1.0
	_root.anchor_right = 1.0
	_root.offset_left = -560.0
	_root.offset_right = -20.0
	_root.offset_top = 96.0
	_root.offset_bottom = 246.0
	add_child(_root)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(row)

	# ---- Estilo AoT: cuero oscuro, bronce y el verde de la capa del
	# Cuerpo de Exploración. Tipografía con serifa como los rótulos del anime.
	var leather := Color(0.12, 0.095, 0.075, 0.95)
	var bronze := Color(0.74, 0.58, 0.32)
	var cloak := Color(0.17, 0.28, 0.21, 0.97)
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Book Antiqua", "Times New Roman"])
	serif.font_weight = 700
	var serif_italic := SystemFont.new()
	serif_italic.font_names = serif.font_names
	serif_italic.font_italic = true

	# Retrato: placa de acero con borde de bronce y remaches.
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(116, 116)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.2, 0.2, 0.22, 0.98)
	frame_style.border_color = bronze
	frame_style.set_border_width_all(3)
	frame_style.set_corner_radius_all(2)
	frame_style.set_content_margin_all(6)
	frame_style.shadow_color = Color(0, 0, 0, 0.5)
	frame_style.shadow_size = 6
	frame.add_theme_stylebox_override("panel", frame_style)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.custom_minimum_size = Vector2(104, 104)
	frame.add_child(_portrait)
	var rivets := Control.new()
	rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rivets.draw.connect(func() -> void:
		var s := rivets.size
		for c in [Vector2(4, 4), Vector2(s.x - 4, 4), Vector2(4, s.y - 4), Vector2(s.x - 4, s.y - 4)]:
			rivets.draw_circle(c, 3.2, bronze.darkened(0.35))
			rivets.draw_circle(c - Vector2(0.8, 0.8), 1.4, bronze.lightened(0.3)))
	frame.add_child(rivets)
	row.add_child(frame)

	# Bocadillo.
	_bubble = PanelContainer.new()
	_bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bubble.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = leather
	style.border_color = bronze
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 14
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 8
	_bubble.add_theme_stylebox_override("panel", style)
	row.add_child(_bubble)

	# Adornos: hilo interior, esquineras de bronce y pico hacia la cara.
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(func() -> void:
		var s := deco.size
		var inner := Rect2(Vector2(-11, -5), s + Vector2(22, 14))
		deco.draw_rect(inner, Color(bronze, 0.35), false, 1.0)
		var l := 16.0
		for corner in [Vector2(-14, -8), Vector2(s.x + 14, -8), Vector2(-14, s.y + 12), Vector2(s.x + 14, s.y + 12)]:
			var sx := 1.0 if corner.x < 0 else -1.0
			var sy := 1.0 if corner.y < 0 else -1.0
			deco.draw_line(corner, corner + Vector2(l * sx, 0), bronze, 3.0)
			deco.draw_line(corner, corner + Vector2(0, l * sy), bronze, 3.0)
		var pts := PackedVector2Array([Vector2(-17, 20), Vector2(-32, 32), Vector2(-17, 42)])
		deco.draw_primitive(pts, PackedColorArray([leather]), PackedVector2Array())
		deco.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2]]), bronze, 2.0, true))
	_bubble.add_child(deco)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_bubble.add_child(box)

	# Nombre sobre una cinta verde (capa del Cuerpo de Exploración).
	var ribbon := PanelContainer.new()
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ribbon_style := StyleBoxFlat.new()
	ribbon_style.bg_color = cloak
	ribbon_style.border_color = Color(bronze, 0.8)
	ribbon_style.border_width_bottom = 2
	ribbon_style.content_margin_left = 10
	ribbon_style.content_margin_right = 14
	ribbon_style.content_margin_top = 2
	ribbon_style.content_margin_bottom = 2
	ribbon_style.skew = Vector2(-0.18, 0.0)
	ribbon.add_theme_stylebox_override("panel", ribbon_style)
	_name_label = Label.new()
	_name_label.add_theme_font_override("font", serif)
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", Color(0.96, 0.82, 0.5))
	_name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_name_label.add_theme_constant_override("shadow_offset_y", 1)
	ribbon.add_child(_name_label)
	box.add_child(ribbon)

	# Separador de bronce con un rombo.
	var divider := Control.new()
	divider.custom_minimum_size = Vector2(0, 8)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.draw.connect(func() -> void:
		var w := divider.size.x
		var y := divider.size.y * 0.5
		divider.draw_line(Vector2(0, y), Vector2(w * 0.5 - 8, y), Color(bronze, 0.7), 1.0)
		divider.draw_line(Vector2(w * 0.5 + 8, y), Vector2(w, y), Color(bronze, 0.7), 1.0)
		var c := Vector2(w * 0.5, y)
		divider.draw_primitive(PackedVector2Array([c + Vector2(0, -4), c + Vector2(5, 0), c + Vector2(0, 4), c + Vector2(-5, 0)]), PackedColorArray([bronze]), PackedVector2Array()))
	box.add_child(divider)

	_ja_label = Label.new()
	_ja_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_ja_label.add_theme_font_size_override("font_size", 22)
	_ja_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_ja_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_ja_label.add_theme_constant_override("shadow_offset_y", 2)
	var cjk := SystemFont.new()
	# Mincho (serifa japonesa), como los títulos del anime; si no, gótica.
	var jp_fonts := PackedStringArray(["Yu Mincho", "MS Mincho", "Noto Serif JP"])
	jp_fonts.append_array(CJK_FONTS)
	cjk.font_names = jp_fonts
	_ja_label.add_theme_font_override("font", cjk)
	box.add_child(_ja_label)

	_es_label = Label.new()
	_es_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_es_label.add_theme_font_override("font", serif_italic)
	_es_label.add_theme_font_size_override("font_size", 17)
	_es_label.add_theme_color_override("font_color", Color(0.88, 0.8, 0.62))
	_es_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_es_label.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(_es_label)

	_root.visible = false
	_root.modulate.a = 0.0


func _set_portrait(info: Dictionary) -> void:
	_live_speaker = null
	# Si hay imagen (p. ej. assets/UI'S/BEAST TITAN.png), se usa; si no, el
	# retrato en directo de la cámara.
	var image_tex := _load_portrait_image(info)
	if image_tex != null:
		_portrait.texture = image_tex
		_portrait.modulate = Color(1.0, 0.72, 0.62) if _speaking_profile == "eren_titan" else Color.WHITE
		return
	if bool(info.get("portrait_live", false)) and _speaker != null and is_instance_valid(_speaker):
		_portrait.texture = _ensure_live_portrait()
		_portrait.modulate = Color.WHITE
		_live_speaker = _speaker
		_live_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_update_live_camera()
		return
	_portrait.texture = null


var _portrait_cache: Dictionary = {}


## Carga el retrato del perfil (con recorte opcional). Acepta imágenes que
## Godot aún no ha importado (recién guardadas): las lee directamente.
func _load_portrait_image(info: Dictionary) -> Texture2D:
	var paths: Array = [String(info.get("portrait", ""))]
	paths.append_array(info.get("portrait_alternatives", []))
	for p in paths:
		var path := String(p)
		if path == "":
			continue
		if _portrait_cache.has(path):
			return _portrait_cache[path]
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		elif FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
		if tex == null:
			continue
		var region: Array = info.get("portrait_region", [])
		if region.size() == 4:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(region[0], region[1], region[2], region[3])
			tex = atlas
		_portrait_cache[path] = tex
		return tex
	return null


# ==========================================
# RETRATO EN DIRECTO (Titán Bestia)
# ==========================================

var _live_vp: SubViewport = null
var _live_cam: Camera3D = null
var _live_speaker: Node3D = null
## Quién habla ahora (otro personaje, p. ej. el boss) y con qué perfil.
var _speaker: Node3D = null
var _speaking_profile: String = ""


## Cámara pequeña que comparte el mundo 3D y enfoca la cara del que habla:
## no hace falta ninguna imagen del Titán Bestia.
func _ensure_live_portrait() -> Texture2D:
	if _live_vp == null:
		_live_vp = SubViewport.new()
		_live_vp.name = "LivePortrait"
		_live_vp.size = Vector2i(160, 160)
		_live_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_live_vp.msaa_3d = Viewport.MSAA_DISABLED
		_live_cam = Camera3D.new()
		_live_cam.fov = 32.0
		_live_cam.far = 400.0
		# Sin la barra/etiqueta de vida de los titanes (capa 20).
		_live_cam.cull_mask = 0xFFFFF & ~(1 << 19)
		_live_vp.add_child(_live_cam)
		add_child(_live_vp)
	return _live_vp.get_texture()


func _update_live_camera() -> void:
	if _live_speaker == null or not is_instance_valid(_live_speaker) or _live_cam == null:
		return
	var head := _live_speaker.get_node_or_null(^"Hitboxes/Head") as Node3D
	var head_pos: Vector3 = head.global_position if head != null else _live_speaker.global_position + Vector3.UP * 15.0
	var size := 3.0
	var shape: CollisionShape3D = (head.get_node_or_null(^"Shape") as CollisionShape3D) if head != null else null
	if shape != null and shape.shape is BoxShape3D:
		var s: Vector3 = (shape.shape as BoxShape3D).size * shape.global_transform.basis.get_scale()
		size = maxf(absf(s.x), maxf(absf(s.y), absf(s.z)))
	var forward := _live_speaker.global_transform.basis.z.normalized()
	var pos := head_pos + forward * size * 3.2 + Vector3.UP * size * 0.25
	_live_cam.global_position = pos
	if pos.distance_squared_to(head_pos) > 0.01:
		_live_cam.look_at(head_pos, Vector3.UP)


## Modo historia: sin consejos ni frases automáticas.
var story_mode: bool = false


## Frase concreta (modo historia): usa retrato, nombre y voz del perfil.
## Devuelve cuánto durará en pantalla.
func say_text(profile: String, es: String, ja: String = "", speaker: Node3D = null, voice: AudioStream = null) -> float:
	var info: Dictionary = _data.get(profile, _cast_info(profile))
	_speaking_profile = profile
	_speaker = speaker
	_show_line(info, "", {"ja": ja, "es": es}, voice)
	_speaker = null
	_gap_left = min_gap
	return _hide_left


## Perfil de un personaje del reparto (Armin, Pixis...): nombre y retrato
## generado; si falta el retrato, cámara en directo sobre su cara.
func _cast_info(profile: String) -> Dictionary:
	var roster: GDScript = load("res://scripts/personajes/aot_roster.gd")
	var cast_info: Dictionary = roster.call("info", profile)
	if cast_info.is_empty():
		return {"name": profile.to_upper(), "portrait_live": true}
	return {
		"name": String(cast_info.get("name", profile.to_upper())),
		"portrait": String(roster.call("portrait_path", profile)),
		"portrait_live": true,
	}


## Otro personaje habla por esta burbuja (el boss llama a esto al atacar).
## Respeta una pausa propia por perfil para no repetir sin parar.
func say_external(profile: String, event: String, speaker: Node3D, cooldown: float = 0.0) -> bool:
	if not _data.has(profile):
		return false
	if cooldown > 0.0 and not _cooldown_ok(profile + ":" + event, cooldown):
		return false
	# Si el jugador está hablando, espera a que termine (no le corta la frase).
	if _showing and _speaking_profile != profile and _hide_left > 0.2:
		var speaker_ref: WeakRef = weakref(speaker)
		get_tree().create_timer(_hide_left + 0.4, false).timeout.connect(func() -> void:
			var sp := speaker_ref.get_ref() as Node3D
			if is_instance_valid(self) and sp != null and not bool(sp.get("is_dead")):
				_speaker = sp
				_say_profile(profile, event)
				_speaker = null)
		return true
	_speaker = speaker
	var ok := _say_profile(profile, event)
	_speaker = null
	return ok


# ==========================================
# LÓGICA
# ==========================================

func _process(delta: float) -> void:
	_gap_left = maxf(_gap_left - delta, 0.0)
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(float(_cooldowns[key]) - delta, 0.0)

	if _showing:
		_hide_left -= delta
		_update_live_camera()
		if _hide_left <= 0.0:
			_hide_bubble()

	if _player == null or not is_instance_valid(_player) or _data.is_empty():
		return
	# En el modo historia el director decide quién habla y cuándo.
	if story_mode:
		return

	match _profile:
		"eren_titan":
			_update_eren(delta)
		_:
			# Levi y todo el reparto (Armin, Jean, Pixis...): mismos eventos
			# (intro, gancho, bajas, herido, gas, consejos) con sus frases.
			if _data.has(_profile):
				_update_levi(delta)


func _update_levi(delta: float) -> void:
	if _intro_left > 0.0:
		_intro_left -= delta
		if _intro_left <= 0.0:
			say("intro", true)

	# Gancho: el primer disparo siempre, después de vez en cuando.
	if Input.is_action_just_pressed("hook_left") or Input.is_action_just_pressed("hook_right"):
		_hooks_seen += 1
		if _hooks_seen == 1 or (randf() < 0.15 and _cooldown_ok("hook", 120.0)):
			say("hook")

	_poll_left -= delta
	if _poll_left > 0.0:
		return
	_poll_left = 0.25

	var dead := bool(_player.get("dead"))
	if dead and not _was_dead:
		say("death", true)
	_was_dead = dead
	if dead:
		return

	var health := float(_player.get("health"))
	var max_health := maxf(float(_player.get("max_health")), 1.0)
	if _last_health >= 0.0 and health < _last_health and health <= max_health * 0.35:
		if _cooldown_ok("hurt", 40.0):
			say("hurt")
	_last_health = health

	var gas_max := maxf(float(_player.get("gas_max")), 1.0)
	if float(_player.get("gas")) <= gas_max * 0.25 and _cooldown_ok("gas_low", 50.0):
		say("gas_low")

	# Frente al Titán Bestia: Levi le recuerda a Erwin y a su escuadrón.
	var beast_ev := _boss_event("beast_seen", "beast_hit", "beast_kill", 110.0)
	if beast_ev != "":
		if say(beast_ev, true) and beast_ev != "beast_kill":
			_queue_boss_reply("levi")
		return

	if _titan_just_died() and _cooldown_ok("kill", 10.0):
		say("kill", true)

	_tip_left -= 0.25
	if _tip_left <= 0.0:
		_tip_left = randf_range(tip_interval_min, tip_interval_max)
		say("tip")


func _update_eren(delta: float) -> void:
	var form := String(_player.call("get_form"))
	if form != _last_form:
		_last_form = form
		if form == "titan":
			_transform_left = tatakae_after_transform_delay
			_tip_left = randf_range(tatakae_interval_min, tatakae_interval_max)
		else:
			_transform_left = -1.0
			_hide_bubble()
			_voice.stop()
			_restore_music()

	# En forma humana Eren no dice nada.
	if form != "titan" or bool(_player.get("dead")):
		_titan_just_died()  # mantiene el registro al día
		return

	if _transform_left > 0.0:
		_transform_left -= delta
		if _transform_left <= 0.0:
			say("tatakae", true)
		return

	_poll_left -= delta
	if _poll_left > 0.0:
		return
	_poll_left = 0.25
	# Contra su hermano Zeke (el Titán Bestia): frases propias y respuesta.
	var zeke_ev := _boss_event("zeke", "zeke_hit", "tatakae", 140.0)
	if zeke_ev != "":
		if say(zeke_ev, true) and zeke_ev != "tatakae":
			_queue_boss_reply("eren")
		_tip_left = randf_range(tatakae_interval_min, tatakae_interval_max)
		return
	if _titan_just_died() and _cooldown_ok("kill", 12.0):
		say("tatakae", true)
		_tip_left = randf_range(tatakae_interval_min, tatakae_interval_max)
		return
	_tip_left -= 0.25
	if _tip_left <= 0.0:
		_tip_left = randf_range(tatakae_interval_min, tatakae_interval_max)
		say("tatakae")


# ==========================================
# DIÁLOGOS CON EL TITÁN BESTIA
# ==========================================

var _boss_node: Node3D = null
var _boss_last_hp: float = -1.0
var _boss_seen: bool = false
var _boss_was_dead: bool = false
var _boss_reply_event: String = ""


func _boss() -> Node3D:
	if _boss_node == null or not is_instance_valid(_boss_node):
		_boss_node = get_tree().get_first_node_in_group("titan_boss") as Node3D
	return _boss_node


## Devuelve el evento que toca decir frente al boss ("" si ninguno):
## al verlo despierto, al golpearlo de cerca y al matarlo.
func _boss_event(seen_ev: String, hit_ev: String, kill_ev: String, seen_range: float) -> String:
	var b := _boss()
	if b == null:
		if not _boss_was_dead and _boss_seen:
			_boss_was_dead = true
			return kill_ev
		return ""
	var dead := bool(b.get("is_dead"))
	var d := b.global_position.distance_to(_player.global_position)
	if dead:
		if not _boss_was_dead:
			_boss_was_dead = true
			if d < 150.0:
				return kill_ev
		return ""
	var hp := float(b.get("current_health"))
	var ev := ""
	if _boss_last_hp >= 0.0 and hp < _boss_last_hp and d < 60.0 and _cooldown_ok(hit_ev, 16.0):
		ev = hit_ev
	elif bool(b.get("_boss_awake")) and d < seen_range:
		if not _boss_seen:
			_boss_seen = true
			_cooldowns[seen_ev] = 35.0
			ev = seen_ev
		elif _cooldown_ok(seen_ev, 35.0):
			ev = seen_ev
	_boss_last_hp = hp
	return ev


## El Titán Bestia contesta unos segundos después.
func _queue_boss_reply(event: String) -> void:
	_boss_reply_event = event
	var self_ref: WeakRef = weakref(self)
	get_tree().create_timer(5.5, false).timeout.connect(func() -> void:
		var owner := self_ref.get_ref() as CanvasLayer
		if not is_instance_valid(owner):
			return
		var b: Node3D = owner._boss()
		if b != null and not bool(b.get("is_dead")) and owner._boss_reply_event == event:
			owner._boss_reply_event = ""
			owner._gap_left = 0.0
			b.call("_beast_say", event, 20.0))


func _cooldown_ok(key: String, seconds: float) -> bool:
	if float(_cooldowns.get(key, 0.0)) > 0.0:
		return false
	_cooldowns[key] = seconds
	return true


## True si algún titán acaba de morir desde la última consulta.
func _titan_just_died() -> bool:
	var died := false
	for titan in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(titan):
			continue
		var id := titan.get_instance_id()
		if bool(titan.get("is_dead")) and not _dead_titans.has(id):
			_dead_titans[id] = true
			died = true
	return died


## Muestra una frase del evento indicado (elige una al azar sin repetir).
func say(event: String, urgent: bool = false) -> bool:
	if not urgent and _gap_left > 0.0:
		return false
	return _say_profile(_profile, event)


func _say_profile(profile: String, event: String) -> bool:
	var info: Dictionary = _data.get(profile, {})
	var events: Dictionary = info.get("events", {})
	var ids: Array = events.get(event, [])
	if ids.is_empty():
		return false
	var last_key := profile + ":" + event
	var pick := randi() % ids.size()
	if ids.size() > 1 and _last_line.get(last_key, -1) == pick:
		pick = (pick + 1) % ids.size()
	_last_line[last_key] = pick
	var line_id := String(ids[pick])
	var line: Dictionary = info.get("lines", {}).get(line_id, {})
	if line.is_empty():
		return false
	_speaking_profile = profile
	_show_line(info, line_id, line)
	_gap_left = min_gap
	return true


func _voice_stream(line_id: String) -> AudioStream:
	var key := _speaking_profile + "/" + line_id
	if _streams.has(key):
		return _streams[key]
	var stream: AudioStream = null
	for ext: String in ["wav", "ogg", "mp3"]:
		var path: String = VOICE_DIR + key + "." + ext
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			if stream != null:
				break
	_streams[key] = stream
	return stream


## Clips ElevenLabs del arcade, con el mismo id que cada entrada de
## voice_lines.json. Esta carpeta no pisa los audios originales del proyecto.
func _arcade_voice_stream(profile: String, line_id: String) -> AudioStream:
	var key := profile + "/" + line_id
	if _arcade_streams.has(key):
		return _arcade_streams[key]
	var stream: AudioStream = null
	for ext: String in ["mp3", "ogg", "wav"]:
		var path: String = ARCADE_VOICE_DIR + key + "." + ext
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
			if stream != null:
				break
	_arcade_streams[key] = stream
	return stream


func _show_line(info: Dictionary, line_id: String, line: Dictionary, voice_override: AudioStream = null) -> void:
	_set_portrait(info)
	_name_label.text = String(info.get("name", ""))
	_ja_label.text = String(line.get("ja", ""))
	_es_label.text = String(line.get("es", ""))

	var duration := 2.5 + _es_label.text.length() * 0.045
	# Prioriza la frase exacta en ElevenLabs. Si todavía no hay ese archivo,
	# usa la línea japonesa existente del perfil antes de recurrir a clips al azar.
	var stream: AudioStream = voice_override
	var exact_line_audio := voice_override != null
	if stream == null and line_id != "":
		stream = _arcade_voice_stream(_speaking_profile, line_id)
		exact_line_audio = stream != null
	if stream == null and line_id != "":
		stream = _voice_stream(line_id)
		exact_line_audio = stream != null
	var clips: Array = info.get("voice_clips", [])
	# Los clips históricos solo se usan cuando no existe audio de la línea exacta.
	if stream == null and bool(info.get("prefer_clips", false)) and not clips.is_empty():
		var last := int(_last_clip_by_profile.get(_speaking_profile, -1))
		var pick := randi() % clips.size()
		if clips.size() > 1 and pick == last:
			pick = (pick + 1 + randi() % (clips.size() - 1)) % clips.size()
		_last_clip_by_profile[_speaking_profile] = pick
		stream = _voice_stream(String(clips[pick]))
	# El japonés se mantiene visible siempre que el clip corresponda a esa línea.
	_ja_label.visible = (exact_line_audio or stream == null) and _ja_label.text != ""
	if stream != null:
		var voice_cfg: Dictionary = info.get("voice", {})
		_voice.stream = stream
		_voice.pitch_scale = float(voice_cfg.get("pitch", 1.0))
		_voice.play()
		_duck_music()
		duration = maxf(duration, stream.get_length() / maxf(_voice.pitch_scale, 0.1) + 1.0)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_root.visible = true
	_root.pivot_offset = Vector2(_root.size.x, 0.0)
	_root.scale = Vector2(0.85, 0.85)
	_es_label.visible_ratio = 0.0
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_root, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_root, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_es_label, "visible_ratio", 1.0, clampf(_es_label.text.length() * 0.03, 0.4, 2.0))
	_showing = true
	_hide_left = duration


func _hide_bubble() -> void:
	if not _showing:
		return
	_showing = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 0.0, 0.3)
	_tween.tween_callback(func() -> void:
		_root.visible = false
		# La cámara del retrato en directo solo dibuja mientras se ve.
		if _live_vp != null:
			_live_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_live_speaker = null)


func is_showing() -> bool:
	return _showing


# ==========================================
# MÚSICA
# ==========================================

func _duck_music() -> void:
	_restore_music()
	for path in [^"AudioStreamPlayer", ^"TransformationThemePlayer"]:
		var music := _player.get_node_or_null(path) as AudioStreamPlayer
		if music == null or not music.playing:
			continue
		_ducked.append([music, music.volume_db])
		create_tween().tween_property(music, "volume_db", music.volume_db + music_duck_db, 0.25)


func _restore_music() -> void:
	for entry in _ducked:
		var music := entry[0] as AudioStreamPlayer
		if music != null and is_instance_valid(music):
			create_tween().tween_property(music, "volume_db", float(entry[1]), 0.6)
	_ducked.clear()

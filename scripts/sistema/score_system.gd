extends CanvasLayer
## Puntuación al estilo de RAoTFG (TitanContact + HitMessageManager):
## cada golpe vale una base según la zona, más un extra por la velocidad del
## jugador y por atacar desde atrás, multiplicado por la RACHA (golpes seguidos
## sin que caduque su temporizador). Aparecen mensajes que suben y se apilan.
## Al terminar se calcula un RANGO (S/A/B/C/D) y se guarda la mejor marca.
##
## Lo crea arcade_waves.gd. Los titanes lo avisan con:
##   ScoreSystem.report(tree, kind, titan, attacker)

const BASE := {"nape": 1000, "knee": 350, "arm": 250, "escape": 500, "hit": 60, "weak": 40}
const LABEL := {"nape": "¡NUCA!", "knee": "¡RODILLA!", "arm": "¡BRAZO CORTADO!", "escape": "¡ESCAPE!", "hit": "Corte", "weak": "CORTE DÉBIL"}
const STREAK_WINDOW := 7.0
const SAVE_PATH := "user://puntuaciones.cfg"

var score: int = 0
var streak: int = 0
var best_streak: int = 0
var hits: int = 0
var _streak_left: float = 0.0
var _messages: Array = []
var _score_label: Label
var _streak_label: Label
var _streak_bar: ProgressBar
var _stack: VBoxContainer


static func report(tree: SceneTree, kind: String, titan: Node3D, attacker: Node) -> void:
	if tree == null:
		return
	var ss := tree.get_first_node_in_group("score_system")
	if ss != null:
		ss.call("add_hit", kind, titan, attacker)


func _ready() -> void:
	layer = 21
	add_to_group("score_system")
	add_to_group("hide_on_pause")
	_build_ui()


func _font(size: int, color: Color, label: Label) -> Label:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	f.font_weight = 700
	label.add_theme_font_override("font", f)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_ui() -> void:
	# Placa de acero (HUD estilo AoT) detrás de los puntos y la racha.
	var plate_tex := load("res://assets/ui/aot/hud_plate.png") as Texture2D if ResourceLoader.exists("res://assets/ui/aot/hud_plate.png") else null
	if plate_tex != null:
		var plate := NinePatchRect.new()
		plate.texture = plate_tex
		plate.patch_margin_left = 26
		plate.patch_margin_right = 26
		plate.patch_margin_top = 26
		plate.patch_margin_bottom = 26
		plate.anchor_left = 1.0
		plate.anchor_right = 1.0
		plate.offset_left = -236
		plate.offset_right = -12
		plate.offset_top = 46
		plate.offset_bottom = 138
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(plate)
	_score_label = _font(30, Color(0.98, 0.88, 0.6), Label.new())
	_score_label.anchor_left = 1.0
	_score_label.anchor_right = 1.0
	_score_label.offset_left = -360
	_score_label.offset_right = -34
	_score_label.offset_top = 56
	_score_label.offset_bottom = 96
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.text = "0"
	add_child(_score_label)
	_streak_label = _font(18, Color(1.0, 0.62, 0.3), Label.new())
	_streak_label.anchor_left = 1.0
	_streak_label.anchor_right = 1.0
	_streak_label.offset_left = -360
	_streak_label.offset_right = -34
	_streak_label.offset_top = 96
	_streak_label.offset_bottom = 120
	_streak_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_streak_label)
	_streak_bar = ProgressBar.new()
	_streak_bar.anchor_left = 1.0
	_streak_bar.anchor_right = 1.0
	_streak_bar.offset_left = -210
	_streak_bar.offset_right = -34
	_streak_bar.offset_top = 122
	_streak_bar.offset_bottom = 128
	_streak_bar.show_percentage = false
	_streak_bar.max_value = STREAK_WINDOW
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.55, 0.2)
	_streak_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	_streak_bar.add_theme_stylebox_override("background", bg)
	_streak_bar.visible = false
	add_child(_streak_bar)
	# Pila de mensajes de golpe (abajo en el centro, suben y se desvanecen).
	_stack = VBoxContainer.new()
	_stack.anchor_left = 0.5
	_stack.anchor_right = 0.5
	_stack.anchor_top = 1.0
	_stack.anchor_bottom = 1.0
	_stack.offset_left = -300
	_stack.offset_right = 300
	_stack.offset_top = -330
	_stack.offset_bottom = -150
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stack)


func add_hit(kind: String, titan: Node3D, attacker: Node) -> void:
	var base := int(BASE.get(kind, 50))
	var speed := 0.0
	if attacker is CharacterBody3D:
		speed = (attacker as CharacterBody3D).velocity.length()
	var speed_bonus := int(speed * 12.0)
	var angle_bonus := 0
	if titan != null and attacker is Node3D:
		var to_att := (attacker as Node3D).global_position - titan.global_position
		to_att.y = 0.0
		var fwd := titan.global_transform.basis.z
		fwd.y = 0.0
		if to_att.length_squared() > 0.01 and fwd.length_squared() > 0.01 and to_att.normalized().dot(fwd.normalized()) < -0.3:
			angle_bonus = base / 4  # por la espalda
	if kind != "weak" and kind != "hit":
		streak += 1
		best_streak = maxi(best_streak, streak)
		_streak_left = STREAK_WINDOW
	var mult := 1.0 + 0.5 * maxi(streak - 1, 0)
	var total := int((base + speed_bonus + angle_bonus) * (mult if kind != "weak" else 1.0))
	score += total
	hits += 1
	_score_label.text = _fmt(score)
	var bump := create_tween()
	_score_label.pivot_offset = Vector2(336, 20)
	bump.tween_property(_score_label, "scale", Vector2(1.18, 1.18), 0.08)
	bump.tween_property(_score_label, "scale", Vector2.ONE, 0.15)
	var detail := "+%s" % _fmt(total)
	if speed_bonus > 0:
		detail += "   ·   %d m/s" % int(speed)
	if angle_bonus > 0:
		detail += "   ·   por la espalda"
	if streak > 1 and kind != "weak" and kind != "hit":
		detail += "   ·   racha x%.1f" % mult
	if kind == "weak":
		detail = "¡Necesitas más velocidad para cortar la nuca!"
	_message(String(LABEL.get(kind, kind)), detail, kind)


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _message(title: String, detail: String, kind: String) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := Color(0.98, 0.85, 0.5)
	match kind:
		"nape":
			color = Color(1.0, 0.82, 0.35)
		"knee", "arm":
			color = Color(0.95, 0.6, 0.45)
		"escape":
			color = Color(0.6, 0.9, 1.0)
		"weak":
			color = Color(0.75, 0.75, 0.75)
	var t := _font(34 if kind == "nape" else 26, color, Label.new())
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d := _font(16, Color(0.92, 0.9, 0.84), Label.new())
	d.text = detail
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(d)
	_stack.add_child(box)
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.8)
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(box.queue_free)
	while _stack.get_child_count() > 3:
		_stack.get_child(0).free()


func _process(delta: float) -> void:
	if _streak_left > 0.0:
		_streak_left -= delta
		_streak_bar.visible = true
		_streak_bar.value = _streak_left
		_streak_label.text = "RACHA x%d" % streak if streak > 1 else ""
		if _streak_left <= 0.0:
			streak = 0
			_streak_label.text = ""
			_streak_bar.visible = false


## Rango final (como el de las pruebas de RAoTFG) según puntos por oleada.
func rank(waves_done: int) -> String:
	var per := float(score) / maxf(float(waves_done), 1.0)
	if per >= 3500.0:
		return "S"
	if per >= 2500.0:
		return "A"
	if per >= 1600.0:
		return "B"
	if per >= 900.0:
		return "C"
	return "D"


## Guarda la mejor puntuación del mapa; devuelve [mejor, es_nuevo_record].
func save_best(key: String) -> Array:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var best := int(cfg.get_value("arcade", key, 0))
	var is_new := score > best
	if is_new:
		cfg.set_value("arcade", key, score)
		cfg.save(SAVE_PATH)
		best = score
	return [best, is_new]

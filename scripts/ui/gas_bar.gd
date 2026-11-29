extends ProgressBar
## Barra de gas del ODM. Con estilo plano cambia de color por tramos; con la
## textura de acero del HUD AoT se tiñe de ámbar/rojo y parpadea al quedar poco.

const COLOR_HIGH: Color = Color(0.20, 0.75, 0.95, 1.0)
const COLOR_MID: Color = Color(0.95, 0.72, 0.25, 1.0)
const COLOR_LOW: Color = Color(0.95, 0.35, 0.22, 1.0)
const TINT_HIGH: Color = Color(1.0, 1.0, 1.0, 1.0)
const TINT_MID: Color = Color(1.0, 0.85, 0.5, 1.0)
const TINT_LOW: Color = Color(1.0, 0.5, 0.4, 1.0)

var _fill_style: StyleBox = null


func _ready() -> void:
	refresh_style()
	if not value_changed.is_connected(_on_value_changed):
		value_changed.connect(_on_value_changed)


func refresh_style() -> void:
	var base := get_theme_stylebox("fill")
	if base == null:
		return
	_fill_style = base.duplicate() as StyleBox
	set("theme_override_styles/fill", _fill_style)
	_on_value_changed(value)


func _tint(c: Color) -> void:
	if _fill_style is StyleBoxFlat:
		(_fill_style as StyleBoxFlat).bg_color = c
	elif _fill_style is StyleBoxTexture:
		(_fill_style as StyleBoxTexture).modulate_color = c


func _process(_delta: float) -> void:
	if _fill_style == null or max_value <= 0.0:
		return
	var ratio := clampf(value / max_value, 0.0, 1.0)
	if ratio > 0.25:
		return
	var pulse := 0.7 + 0.3 * absf(sin(Time.get_ticks_msec() * 0.006))
	var base := TINT_LOW if _fill_style is StyleBoxTexture else COLOR_LOW
	_tint(Color(base.r, base.g, base.b, pulse))


func _on_value_changed(new_value: float) -> void:
	if _fill_style == null or max_value <= 0.0:
		return
	var ratio := clampf(new_value / max_value, 0.0, 1.0)
	if _fill_style is StyleBoxTexture:
		_tint(TINT_HIGH if ratio > 0.5 else (TINT_MID if ratio > 0.25 else TINT_LOW))
	else:
		_tint(COLOR_HIGH if ratio > 0.5 else (COLOR_MID if ratio > 0.25 else COLOR_LOW))

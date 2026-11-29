extends ProgressBar
## Barra de vida del HUD. Funciona con estilo plano (color por tramos) o con
## la textura de hoja del HUD AoT (tinte + latido cuando la vida es crítica).
## Conserva el nombre del nodo (`HealthBar`) para no romper al jugador.

const COLOR_HIGH: Color = Color(0.30, 0.85, 0.42, 1.0)
const COLOR_MID: Color = Color(0.98, 0.68, 0.16, 1.0)
const COLOR_LOW: Color = Color(1.0, 0.20, 0.14, 1.0)
## Tintes para la textura (que ya es roja sangre).
const TINT_HIGH: Color = Color(1.0, 1.0, 1.0, 1.0)
const TINT_MID: Color = Color(1.0, 0.82, 0.62, 1.0)
const TINT_LOW: Color = Color(1.0, 0.55, 0.45, 1.0)

var _fill_style: StyleBox = null


func _ready() -> void:
	var bg := get_theme_stylebox("background")
	if not (bg is StyleBoxFlat or bg is StyleBoxTexture):
		set("theme_override_styles/background", _make_background_style())
	refresh_style()
	if not value_changed.is_connected(_on_value_changed):
		value_changed.connect(_on_value_changed)


## Vuelve a leer el estilo de relleno actual (lo llama el HUD AoT al cambiarlo).
func refresh_style() -> void:
	var base := get_theme_stylebox("fill")
	_fill_style = base.duplicate() as StyleBox if base != null else _make_fill_style()
	set("theme_override_styles/fill", _fill_style)
	_on_value_changed(value)


func _is_texture() -> bool:
	return _fill_style is StyleBoxTexture


func _tint(c: Color) -> void:
	if _fill_style is StyleBoxFlat:
		(_fill_style as StyleBoxFlat).bg_color = c
	elif _fill_style is StyleBoxTexture:
		(_fill_style as StyleBoxTexture).modulate_color = c


func _make_fill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(9)
	style.corner_detail = 6
	style.set_border_width_all(1)
	style.border_color = Color(1.0, 1.0, 1.0, 0.35)
	return style


func _make_background_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.05, 0.92)
	style.set_corner_radius_all(10)
	style.corner_detail = 6
	style.set_border_width_all(2)
	style.border_color = Color(0.16, 0.28, 0.38, 0.95)
	return style


func _process(_delta: float) -> void:
	if _fill_style == null or max_value <= 0.0:
		return
	var ratio := clampf(value / max_value, 0.0, 1.0)
	if ratio > 0.3:
		return
	# Latido cuando queda menos del 30 % de vida.
	var pulse := 0.66 + 0.34 * absf(sin(Time.get_ticks_msec() * 0.004))
	var base := TINT_LOW if _is_texture() else COLOR_LOW
	_tint(Color(base.r, base.g, base.b, pulse))


func _on_value_changed(new_value: float) -> void:
	if _fill_style == null or max_value <= 0.0:
		return
	var ratio := clampf(new_value / max_value, 0.0, 1.0)
	if _is_texture():
		_tint(TINT_HIGH if ratio > 0.6 else (TINT_MID if ratio > 0.3 else TINT_LOW))
		return
	_tint(COLOR_HIGH if ratio > 0.6 else (COLOR_MID if ratio > 0.3 else COLOR_LOW))

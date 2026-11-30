extends RefCounted
## Escala menús diseñados para 1152x648 cuando la ventana crece (por ejemplo,
## al pasar a pantalla completa). El proyecto mantiene `stretch/mode="disabled"`,
## así que el viewport cambia de tamaño y los botones se verían más pequeños.
## Al escalar el Control raíz, todos sus hijos crecen con la ventana.

const DESIGN_SIZE := Vector2(1152.0, 648.0)


## Ajusta `control` al tamaño visible actual. Se puede llamar en `_ready()` y en
## `get_viewport().size_changed` sin reconstruir nada.
static func fit(control: Control, design_size: Vector2 = DESIGN_SIZE) -> void:
	if control == null or not is_instance_valid(control):
		return
	var vp := control.get_viewport()
	if vp == null:
		return
	var view_size := vp.get_visible_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return

	var s := minf(view_size.x / design_size.x, view_size.y / design_size.y)
	# Evita tamaños ridículos en ventanas muy pequeñas o monitores gigantes.
	s = clampf(s, 0.5, 4.0)

	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = design_size.x
	control.offset_bottom = design_size.y
	control.scale = Vector2(s, s)
	control.position = (view_size - design_size * s) * 0.5

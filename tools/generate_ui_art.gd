extends SceneTree
## Genera las imágenes de la interfaz estilo Attack on Titan (botones, paneles,
## estandarte, emblema de las Alas de la Libertad, barras y placas del HUD).
## Se dibuja todo con vectores en un SubViewport y se guarda como PNG en
## res://assets/ui/aot/. Ejecutar con ventana:
##   godot --path . -s res://tools/generate_ui_art.gd

const OUT := "res://assets/ui/aot/"

const GOLD := Color(0.80, 0.64, 0.34)
const GOLD_HI := Color(0.97, 0.83, 0.50)
const GOLD_DK := Color(0.45, 0.33, 0.16)
const STEEL_TOP := Color(0.19, 0.20, 0.19)
const STEEL_BOT := Color(0.075, 0.08, 0.075)
const CORPS_TOP := Color(0.13, 0.26, 0.19)
const CORPS_BOT := Color(0.05, 0.11, 0.08)
const WING_BLUE := Color(0.16, 0.33, 0.62)
const WING_WHITE := Color(0.93, 0.93, 0.90)


class Art extends Control:
	var kind := ""
	var rng := RandomNumberGenerator.new()

	func _draw() -> void:
		rng.seed = hash(kind)
		var w := size.x
		var h := size.y
		match kind:
			"btn_normal": _button(w, h, STEEL_TOP, STEEL_BOT, GOLD, 0.0)
			"btn_hover": _button(w, h, CORPS_TOP, CORPS_BOT, GOLD_HI, 1.0)
			"btn_pressed": _button(w, h, CORPS_BOT, Color(0.02, 0.05, 0.035), GOLD_DK.lerp(GOLD, 0.5), -1.0)
			"btn_disabled": _button(w, h, Color(0.14, 0.14, 0.14), Color(0.07, 0.07, 0.07), Color(0.38, 0.36, 0.32), 0.0)
			"panel": _panel(w, h, false)
			"panel_light": _panel(w, h, true)
			"banner": _banner(w, h)
			"emblem": _emblem(Vector2(w, h) * 0.5, minf(w, h) * 0.48)
			"divider": _divider(w, h)
			"bar_frame": _bar_frame(w, h)
			"bar_health": _bar_fill(w, h, Color(0.78, 0.10, 0.08), Color(0.36, 0.02, 0.03))
			"bar_gas": _bar_fill(w, h, Color(0.62, 0.80, 0.88), Color(0.20, 0.36, 0.46))
			"bar_gold": _bar_fill(w, h, Color(0.95, 0.78, 0.40), Color(0.48, 0.33, 0.12))
			"hud_plate": _hud_plate(w, h)
			"portrait_frame": _portrait_frame(w, h)
			"slider_track": _slider_track(w, h)
			"grabber": _grabber(w, h, GOLD)
			"grabber_hi": _grabber(w, h, GOLD_HI)
			"card": _card(w, h, false)
			"card_selected": _card(w, h, true)
			"crosshair": _crosshair(w, h)
			"blade_icon": _blade_icon(w, h)

	# ---------- utilidades ----------
	func _chamfer(r: Rect2, c: float) -> PackedVector2Array:
		var p := r.position
		var e := r.end
		return PackedVector2Array([
			Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c),
			Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(p.x + c, e.y),
			Vector2(p.x, e.y - c), Vector2(p.x, p.y + c)])

	func _vgrad(pts: PackedVector2Array, top: Color, bot: Color, y0: float, y1: float) -> void:
		var cols := PackedColorArray()
		for v in pts:
			cols.append(top.lerp(bot, clampf((v.y - y0) / maxf(1.0, y1 - y0), 0.0, 1.0)))
		draw_polygon(pts, cols)

	func _outline(pts: PackedVector2Array, col: Color, width: float) -> void:
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, col, width, true)

	## Rayado de metal cepillado dentro de un rectángulo con esquinas cortadas.
	func _brushed(r: Rect2, c: float, strength: float) -> void:
		var y := r.position.y + 1.0
		while y < r.end.y - 1.0:
			var cut := 0.0
			if y < r.position.y + c:
				cut = r.position.y + c - y
			elif y > r.end.y - c:
				cut = y - (r.end.y - c)
			var x0 := r.position.x + cut + 1.0
			var x1 := r.end.x - cut - 1.0
			var a := rng.randf_range(0.0, strength)
			var light := rng.randf() < 0.5
			draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, a) if light else Color(0, 0, 0, a * 1.4), 1.0)
			y += rng.randf_range(1.0, 2.5)
		# Arañazos y desgaste.
		for i in 14:
			var a2 := Vector2(rng.randf_range(r.position.x + c, r.end.x - c), rng.randf_range(r.position.y + 3, r.end.y - 3))
			var b2 := a2 + Vector2(rng.randf_range(8, 40), rng.randf_range(-3, 3))
			draw_line(a2, b2, Color(1, 1, 1, strength * 0.9), 1.0, true)

	func _diamond(c: Vector2, r: float, col: Color) -> void:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)

	func _rivet(c: Vector2, r: float) -> void:
		draw_circle(c, r + 1.0, Color(0, 0, 0, 0.6))
		draw_circle(c, r, GOLD_DK)
		draw_circle(c - Vector2(r, r) * 0.3, r * 0.55, GOLD_HI)

	# ---------- piezas ----------
	func _button(w: float, h: float, top: Color, bot: Color, trim: Color, mode: float) -> void:
		var c := 16.0
		if mode > 0.0:
			for i in 4:
				_outline(_chamfer(Rect2(4 - i, 4 - i, w - 8 + i * 2, h - 8 + i * 2), c + i), Color(trim.r, trim.g, trim.b, 0.16 - i * 0.035), 2.0)
		_vgrad(_chamfer(Rect2(4, 6, w - 8, h - 8), c), Color(0, 0, 0, 0.7), Color(0, 0, 0, 0.7), 0, h)
		var body := Rect2(4, 4, w - 8, h - 9)
		_vgrad(_chamfer(body, c), top, bot, body.position.y, body.end.y)
		_brushed(body, c, 0.05)
		if mode < 0.0:
			draw_rect(Rect2(body.position.x + c, body.position.y + 2, body.size.x - c * 2, 6), Color(0, 0, 0, 0.35))
		else:
			draw_line(Vector2(body.position.x + c, body.position.y + 3), Vector2(body.end.x - c, body.position.y + 3), Color(1, 1, 1, 0.14), 2.0)
		_outline(_chamfer(body, c), trim, 3.0)
		_outline(_chamfer(body.grow(-7), c - 5), Color(trim.r, trim.g, trim.b, 0.45), 1.0)
		# Marcas de cuchilla en los extremos y remaches.
		for side: float in [-1.0, 1.0]:
			var x := w * 0.5 + side * (w * 0.5 - 30.0)
			_diamond(Vector2(x, h * 0.5 - 2), 7.0, trim)
			_diamond(Vector2(x, h * 0.5 - 2), 3.0, bot)
			for k in 3:
				var xx := x - side * (14.0 + k * 6.0)
				draw_line(Vector2(xx, h * 0.5 - 10), Vector2(xx - side * 4.0, h * 0.5 + 6), Color(trim.r, trim.g, trim.b, 0.5 - k * 0.14), 2.0, true)

	func _panel(w: float, h: float, light: bool) -> void:
		var c := 26.0
		var body := Rect2(6, 6, w - 12, h - 12)
		draw_colored_polygon(_chamfer(body.grow(4), c + 4), Color(0, 0, 0, 0.55))
		var top := Color(0.11, 0.10, 0.085, 0.95) if not light else Color(0.25, 0.21, 0.15, 0.96)
		var bot := Color(0.045, 0.045, 0.04, 0.97) if not light else Color(0.14, 0.11, 0.08, 0.97)
		_vgrad(_chamfer(body, c), top, bot, body.position.y, body.end.y)
		_brushed(body, c, 0.035)
		_outline(_chamfer(body, c), GOLD, 3.0)
		_outline(_chamfer(body.grow(-9), c - 8), Color(GOLD.r, GOLD.g, GOLD.b, 0.4), 1.0)
		# Ornamentos de esquina.
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var sx := 1.0 if corner.x == 0 else -1.0
			var sy := 1.0 if corner.y == 0 else -1.0
			var o := Vector2(body.position.x if corner.x == 0 else body.end.x, body.position.y if corner.y == 0 else body.end.y)
			var a := o + Vector2(sx * 16, sy * 34)
			var b := o + Vector2(sx * 16, sy * 16)
			var d := o + Vector2(sx * 34, sy * 16)
			draw_polyline(PackedVector2Array([a, b, d]), GOLD_HI, 2.0, true)
			_rivet(o + Vector2(sx * 24, sy * 24), 3.0)

	func _banner(w: float, h: float) -> void:
		var m := h * 0.5
		var tip := h * 0.9
		var pts := PackedVector2Array([
			Vector2(0, m), Vector2(tip, 6), Vector2(w - tip, 6), Vector2(w, m),
			Vector2(w - tip, h - 6), Vector2(tip, h - 6)])
		var shadow := PackedVector2Array()
		for p in pts:
			shadow.append(p + Vector2(0, 4))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.6))
		_vgrad(pts, Color(0.30, 0.05, 0.05, 0.96), Color(0.10, 0.01, 0.02, 0.97), 6, h - 6)
		_brushed(Rect2(tip, 8, w - tip * 2, h - 16), 0.0, 0.04)
		_outline(pts, GOLD, 3.0)
		var inner := PackedVector2Array([
			Vector2(18, m), Vector2(tip + 8, 16), Vector2(w - tip - 8, 16), Vector2(w - 18, m),
			Vector2(w - tip - 8, h - 16), Vector2(tip + 8, h - 16)])
		_outline(inner, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 1.0)
		_diamond(Vector2(tip * 0.75, m), 6.0, GOLD_HI)
		_diamond(Vector2(w - tip * 0.75, m), 6.0, GOLD_HI)

	func _feather(root: Vector2, ang: float, length: float, width: float, col: Color) -> void:
		var dir := Vector2.from_angle(ang)
		var n := dir.orthogonal()
		var tip := root + dir * length
		var pts := PackedVector2Array([
			root + n * width * 0.35, root + dir * length * 0.55 + n * width * 0.5,
			tip, root + dir * length * 0.55 - n * width * 0.5, root - n * width * 0.35])
		draw_colored_polygon(pts, col)
		_outline(pts, Color(0, 0, 0, 0.55), 1.5)

	## Alas de la Libertad estilizadas sobre un escudo.
	func _emblem(c: Vector2, r: float) -> void:
		var shield := PackedVector2Array()
		var top := c.y - r * 0.92
		shield.append(Vector2(c.x - r * 0.78, top))
		shield.append(Vector2(c.x + r * 0.78, top))
		for i in 13:
			var t := float(i) / 12.0
			var y := lerpf(top, c.y + r * 0.95, t)
			var x := c.x + r * 0.78 * (1.0 - pow(t, 2.2))
			shield.append(Vector2(x, y))
		for i in range(12, -1, -1):
			var t2 := float(i) / 12.0
			shield.append(Vector2(c.x - r * 0.78 * (1.0 - pow(t2, 2.2)), lerpf(top, c.y + r * 0.95, t2)))
		# Quitar los dos primeros puntos duplicados del arco.
		var clean := PackedVector2Array()
		for p in shield:
			if clean.is_empty() or clean[clean.size() - 1].distance_to(p) > 0.5:
				clean.append(p)
		draw_colored_polygon(clean, Color(0.30, 0.22, 0.12))
		var inner := PackedVector2Array()
		for p in clean:
			inner.append(c + (p - c) * 0.9)
		_vgrad(inner, Color(0.20, 0.17, 0.12), Color(0.07, 0.06, 0.05), top, c.y + r)
		_outline(clean, GOLD, 3.0)
		_outline(inner, Color(GOLD.r, GOLD.g, GOLD.b, 0.5), 1.5)
		# Ala blanca (atrás, izquierda) y azul (delante, derecha).
		var base := c + Vector2(0, r * 0.32)
		for i in 7:
			var ang := deg_to_rad(-100.0 - i * 11.0)
			_feather(base + Vector2(-r * 0.05, 0), ang, r * (0.95 - i * 0.07), r * 0.17, WING_WHITE.darkened(i * 0.03))
		for i in 7:
			var ang2 := deg_to_rad(-80.0 + i * 11.0)
			_feather(base + Vector2(r * 0.05, r * 0.03), ang2, r * (0.95 - i * 0.07), r * 0.17, WING_BLUE.lightened(0.05 - i * 0.02))

	func _divider(w: float, h: float) -> void:
		var m := h * 0.5
		for i in 40:
			var t := float(i) / 39.0
			var a := 1.0 - absf(t - 0.5) * 2.0
			draw_line(Vector2(w * t, m), Vector2(w * (t + 1.0 / 39.0), m), Color(GOLD.r, GOLD.g, GOLD.b, a), 2.0)
		_diamond(Vector2(w * 0.5, m), h * 0.38, GOLD_HI)
		_diamond(Vector2(w * 0.5, m), h * 0.18, Color(0.1, 0.05, 0.03))
		_diamond(Vector2(w * 0.5 - h * 0.7, m), h * 0.16, GOLD)
		_diamond(Vector2(w * 0.5 + h * 0.7, m), h * 0.16, GOLD)

	## Marco de barra con forma de hoja: punta en la derecha.
	func _bar_shape(w: float, h: float, inset: float) -> PackedVector2Array:
		return PackedVector2Array([
			Vector2(inset + h * 0.35, inset), Vector2(w - h * 0.9, inset), Vector2(w - inset, h * 0.5),
			Vector2(w - h * 0.9, h - inset), Vector2(inset, h - inset), Vector2(inset, inset + h * 0.35)])

	func _bar_frame(w: float, h: float) -> void:
		var pts := _bar_shape(w, h, 2.0)
		draw_colored_polygon(pts, Color(0.03, 0.03, 0.03, 0.88))
		_outline(pts, GOLD, 2.0)
		# Marcas de división cada 10 %.
		for i in range(1, 10):
			var x := lerpf(h * 0.4, w - h * 0.9, float(i) / 10.0)
			draw_line(Vector2(x, h - 6), Vector2(x, h - 3), Color(GOLD.r, GOLD.g, GOLD.b, 0.5), 1.0)

	func _bar_fill(w: float, h: float, top: Color, bot: Color) -> void:
		var pts := _bar_shape(w, h, 0.0)
		var cols := PackedColorArray()
		for v in pts:
			var t := v.y / h
			cols.append(top.lightened(0.25).lerp(top, clampf(t * 3.0, 0, 1)).lerp(bot, clampf((t - 0.4) / 0.6, 0, 1)))
		draw_polygon(pts, cols)
		draw_line(Vector2(h * 0.35, 2), Vector2(w - h * 0.9, 2), Color(1, 1, 1, 0.35), 1.5)
		# Filo de la hoja.
		draw_line(Vector2(h * 0.35, h * 0.32), Vector2(w - h * 0.5, h * 0.32), Color(1, 1, 1, 0.12), 1.0)

	func _hud_plate(w: float, h: float) -> void:
		var c := 22.0
		var body := Rect2(4, 4, w - 8, h - 8)
		draw_colored_polygon(_chamfer(body.grow(3), c + 3), Color(0, 0, 0, 0.45))
		_vgrad(_chamfer(body, c), Color(0.10, 0.10, 0.09, 0.86), Color(0.03, 0.035, 0.03, 0.9), 4, h - 4)
		_brushed(body, c, 0.03)
		_outline(_chamfer(body, c), GOLD, 2.5)
		_outline(_chamfer(body.grow(-6), c - 5), Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 1.0)
		for p: Vector2 in [Vector2(14, h * 0.5), Vector2(w - 14, h * 0.5)]:
			_rivet(p, 3.0)

	func _portrait_frame(w: float, h: float) -> void:
		var c := 14.0
		var outer := Rect2(2, 2, w - 4, h - 4)
		var hole := outer.grow(-9)
		# Marco: polígono exterior menos interior, dibujado como bandas.
		var o := _chamfer(outer, c)
		var i := _chamfer(hole, c - 6)
		for k in o.size():
			var k2 := (k + 1) % o.size()
			draw_colored_polygon(PackedVector2Array([o[k], o[k2], i[k2], i[k]]), Color(0.16, 0.13, 0.09))
		_outline(o, GOLD, 3.0)
		_outline(i, GOLD_HI, 1.5)
		for p: Vector2 in [outer.position + Vector2(c, 4.5), Vector2(outer.end.x - c, outer.position.y + 4.5),
				Vector2(outer.position.x + c, outer.end.y - 4.5), outer.end - Vector2(c, 4.5)]:
			_rivet(p, 2.5)

	func _slider_track(w: float, h: float) -> void:
		var r := Rect2(2, h * 0.5 - 5, w - 4, 10)
		draw_colored_polygon(_chamfer(r, 4), Color(0.03, 0.03, 0.03, 0.9))
		_outline(_chamfer(r, 4), GOLD_DK.lerp(GOLD, 0.6), 1.5)

	func _grabber(w: float, h: float, col: Color) -> void:
		var c := Vector2(w, h) * 0.5
		_diamond(c + Vector2(0, 2), w * 0.45, Color(0, 0, 0, 0.6))
		_diamond(c, w * 0.45, col)
		_diamond(c, w * 0.28, Color(0.12, 0.09, 0.05))
		_diamond(c, w * 0.12, col)

	func _card(w: float, h: float, selected: bool) -> void:
		var c := 12.0
		var body := Rect2(3, 3, w - 6, h - 6)
		if selected:
			for i in 3:
				_outline(_chamfer(body.grow(2 - i), c), Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.25), 2.0)
		_vgrad(_chamfer(body, c), Color(0.13, 0.12, 0.10, 0.9) if not selected else Color(0.14, 0.27, 0.19, 0.95),
			Color(0.04, 0.04, 0.035, 0.95), 3, h - 3)
		_outline(_chamfer(body, c), GOLD_HI if selected else GOLD, 3.0 if selected else 2.0)
		draw_rect(Rect2(body.position.x + 8, body.end.y - 30, body.size.x - 16, 1), Color(GOLD.r, GOLD.g, GOLD.b, 0.4))

	func _crosshair(w: float, h: float) -> void:
		var c := Vector2(w, h) * 0.5
		for a: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			var d := Vector2.from_angle(a)
			var n := d.orthogonal()
			var p0 := c + d * w * 0.16
			var p1 := c + d * w * 0.42
			draw_colored_polygon(PackedVector2Array([p0, p1 + n * 3.5, p1 - n * 3.5]), Color(0.95, 0.9, 0.8, 0.9))
		draw_arc(c, w * 0.3, 0, TAU, 48, Color(0.95, 0.9, 0.8, 0.35), 1.5, true)
		_diamond(c, 2.5, GOLD_HI)

	func _blade_icon(w: float, h: float) -> void:
		var pts := PackedVector2Array([Vector2(w * 0.1, h * 0.62), Vector2(w * 0.86, h * 0.22),
			Vector2(w * 0.95, h * 0.3), Vector2(w * 0.2, h * 0.75)])
		draw_colored_polygon(pts, Color(0.82, 0.86, 0.9))
		_outline(pts, Color(0, 0, 0, 0.7), 1.5)
		draw_line(Vector2(w * 0.12, h * 0.64), Vector2(w * 0.88, h * 0.24), Color(1, 1, 1, 0.8), 1.0, true)
		draw_rect(Rect2(w * 0.02, h * 0.6, w * 0.16, h * 0.24), GOLD_DK)


const ASSETS := {
	"btn_normal": Vector2i(512, 96), "btn_hover": Vector2i(512, 96), "btn_pressed": Vector2i(512, 96),
	"btn_disabled": Vector2i(512, 96), "panel": Vector2i(256, 256), "panel_light": Vector2i(256, 256),
	"banner": Vector2i(1024, 128), "emblem": Vector2i(256, 256), "divider": Vector2i(512, 32),
	"bar_frame": Vector2i(512, 40), "bar_health": Vector2i(512, 40), "bar_gas": Vector2i(512, 40), "bar_gold": Vector2i(512, 40),
	"hud_plate": Vector2i(256, 128), "portrait_frame": Vector2i(160, 160), "slider_track": Vector2i(128, 32),
	"grabber": Vector2i(32, 32), "grabber_hi": Vector2i(32, 32), "card": Vector2i(128, 160),
	"card_selected": Vector2i(128, 160), "crosshair": Vector2i(64, 64), "blade_icon": Vector2i(64, 64),
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	for key: String in ASSETS:
		var sz: Vector2i = ASSETS[key]
		var vp := SubViewport.new()
		vp.size = sz * 2
		vp.transparent_bg = true
		vp.msaa_2d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		root.add_child(vp)
		var art := Art.new()
		art.kind = key
		art.size = Vector2(sz)
		art.scale = Vector2(2, 2)
		vp.add_child(art)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.resize(sz.x, sz.y, Image.INTERPOLATE_LANCZOS)
		img.save_png(OUT + key + ".png")
		print("generado ", key, " ", sz)
		vp.queue_free()
	quit()

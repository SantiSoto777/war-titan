extends SceneTree
## Renderiza los fondos de los menús a partir del propio juego: Trost al
## atardecer, el Titán Colosal asomando por la muralla y titanes en las calles.
## Encima se compone el título, el emblema y una viñeta. Salida en
## res://assets/ui/aot/bg_*.png (1920x1080). Ejecutar con ventana:
##   godot --path . --resolution 1920x1080 -s res://tools/render_menu_backgrounds.gd

const OUT := "res://assets/ui/aot/"
const AOT := preload("res://scripts/ui/aot_theme.gd")
const COLOSSAL := preload("res://scripts/historia/colossal_titan.gd")
const TITANS := [
	"res://scenes/titanes/nuevos/TITAN_3.tscn", "res://scenes/titanes/nuevos/TITAN_4.tscn",
	"res://scenes/titanes/nuevos/TITAN_5.tscn", "res://scenes/titanes/nuevos/TITAN_6.tscn",
	"res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/nuevos/TITAN_7.tscn",
]

var _world: Node3D
var _cam: Camera3D
var _overlay: CanvasLayer


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _marker(n: String, fallback: Vector3) -> Vector3:
	var m := _world.get_node_or_null(NodePath("StoryPoints/" + n)) as Node3D
	return m.global_position if m != null else fallback


func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 300, p.z), Vector3(p.x, -50, p.z))
	q.collision_mask = 1
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(p.x, float(hit["position"].y) if not hit.is_empty() else 0.0, p.z)


func _run() -> void:
	root.set_meta("game_mode", "arcade")
	root.set_meta("arcade_waves_off", true)
	root.set_meta("selected_character", "levi")
	change_scene_to_file("res://scenes/historia/trost.tscn")
	await _frames(20)
	_world = current_scene as Node3D
	await _frames(120)
	# Fuera jugador e interfaces del juego.
	var p := _world.get_node_or_null("Player")
	if p != null:
		p.queue_free()
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	for t in get_nodes_in_group("titan"):
		(t as Node).queue_free()
	await _frames(5)

	var gate := _marker("Gate", Vector3(6, 0, -252))
	var outside := _marker("GateOutside", gate + Vector3(0, 0, -60))
	var hq := _marker("HQ", Vector3(54, 0, -45))

	# Titán Colosal asomando por encima de la muralla, con vapor.
	var col := COLOSSAL.new()
	col.name = "Colosal"
	_world.add_child(col)
	# Algo más cerca y más alto que en la historia: cabeza y hombros por
	# encima de la muralla, como en la escena del anime.
	var col_xz := outside.lerp(gate, 0.4)
	col.global_position = Vector3(col_xz.x, _ground(outside).y + 30.0, col_xz.z)
	col.visible = true
	if col.has_method("_start_steam"):
		col.call("_start_steam")

	# Titanes por la avenida y las calles (animados, sin objetivo).
	var spots := [gate + Vector3(-8, 0, 60), gate + Vector3(14, 0, 95), gate + Vector3(-18, 0, 135),
		gate + Vector3(10, 0, 170), hq + Vector3(-30, 0, -40), gate + Vector3(2, 0, 210)]
	for i in spots.size():
		var t := (load(TITANS[i % TITANS.size()]) as PackedScene).instantiate() as Node3D
		t.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 9.0), _ground(spots[i]))
		_world.add_child(t)
		t.rotation.y = randf_range(-0.8, 0.8) + PI
		t.set("player", null)

	# Sin barras de vida flotantes y con menos bruma (imagen más nítida).
	for bar in _world.find_children("HealthBar3D", "", true, false):
		(bar as Node).queue_free()
	var we := _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment.fog_density *= 0.45
	var head := col.global_position + Vector3.UP * 78.0

	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.fov = 58.0
	_world.add_child(_cam)
	_cam.current = true
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	root.add_child(_overlay)
	await _frames(90)
	for t in get_nodes_in_group("titan"):
		for n in (t as Node).find_children("*", "Label3D", true, false):
			(n as Node3D).visible = false
		for n in (t as Node).find_children("*", "Sprite3D", true, false):
			(n as Node3D).visible = false
		var hb := (t as Node).find_child("HealthBar3D", true, false) as Node3D
		if hb != null:
			hb.visible = false

	# 1) Menú principal: desde las calles hacia la puerta, el Colosal encima.
	_cam.fov = 50.0
	await _shot("bg_principal", gate + Vector3(75, 26, 150), head + Vector3(-95, -24, 0), "main")
	_cam.fov = 58.0
	# 2) Selección (modo/personaje/ajustes): tejados con titanes en la avenida.
	await _shot("bg_seleccion", gate + Vector3(-40, 34, 150), gate + Vector3(10, 14, 60), "select")
	# 3) Pausa: vista aérea del distrito al atardecer.
	await _shot("bg_pausa", hq + Vector3(120, 120, 140), hq + Vector3(-60, 0, -120), "pause")
	# 4) Pantalla de carga: la puerta y la muralla de cerca.
	await _shot("bg_carga", gate + Vector3(-35, 30, 85), head + Vector3(0, -10, 0), "loading")
	quit()


func _shot(name: String, pos: Vector3, look: Vector3, style: String) -> void:
	_cam.global_position = pos
	_cam.look_at(look, Vector3.UP)
	for c in _overlay.get_children():
		c.queue_free()
	_compose(style)
	await _frames(40)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1920, 1080):
		img.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	img.save_png(OUT + name + ".png")
	print("fondo ", name, " ", img.get_size())


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _gradient_rect(from: Color, to: Color, horizontal: bool, start: float, end: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	gt.fill_from = Vector2(start, 0.5) if horizontal else Vector2(0.5, start)
	gt.fill_to = Vector2(end, 0.5) if horizontal else Vector2(0.5, end)
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	return _full(r) as TextureRect


func _title(text: String, size: int, pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override("font", AOT.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.01))
	l.add_theme_constant_override("outline_size", maxi(6, size / 8))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 4)
	l.add_theme_constant_override("shadow_offset_y", 6)
	return l


func _compose(style: String) -> void:
	# Tono de película: un poco de grano cálido arriba y oscuro abajo.
	_overlay.add_child(_gradient_rect(Color(0.35, 0.12, 0.04, 0.18), Color(0.02, 0.01, 0.01, 0.55), false, 0.0, 1.0))
	_overlay.add_child(_full(AOT.vignette()))
	match style:
		"main":
			# Columna oscura a la izquierda para los botones.
			_overlay.add_child(_gradient_rect(Color(0, 0, 0, 0.82), Color(0, 0, 0, 0.0), true, 0.0, 0.55))
			# Coordenadas en la base 1280x720 (la ventana escala 1,5x).
			var em := AOT.emblem(96)
			em.position = Vector2(44, 34)
			em.size = Vector2(96, 96)
			_overlay.add_child(em)
			_overlay.add_child(_title("WAR TITAN", 72, Vector2(150, 30), AOT.GOLD))
			_overlay.add_child(_title("ATAQUE A LOS TITANES", 24, Vector2(156, 114), Color(0.92, 0.86, 0.74)))
			var div := AOT.divider(400)
			div.position = Vector2(150, 150)
			div.size = Vector2(400, 18)
			_overlay.add_child(div)
		"select":
			_overlay.add_child(_full(_dim(0.38)))
			var em2 := AOT.emblem(150)
			em2.position = Vector2(1100, 540)
			em2.size = Vector2(150, 150)
			em2.modulate.a = 0.35
			_overlay.add_child(em2)
		"pause":
			_overlay.add_child(_full(_dim(0.3)))
			_overlay.add_child(_title("WAR TITAN", 40, Vector2(40, 650), Color(AOT.GOLD, 0.55)))
		"loading":
			_overlay.add_child(_gradient_rect(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.85), false, 0.55, 1.0))
			var em3 := AOT.emblem(90)
			em3.position = Vector2(1170, 610)
			em3.size = Vector2(90, 90)
			em3.modulate.a = 0.6
			_overlay.add_child(em3)


func _dim(a: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, a)
	return r

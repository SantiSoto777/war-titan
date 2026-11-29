extends Node3D
## Ambientación de Trost para que el mapa no se vea plano ni con bordes:
##
## - Horizonte: suelo que llega hasta el fondo, bosques fuera de la muralla y
##   un anillo de montañas con cumbres nevadas (se funden con la niebla).
## - Cielo con nubes (assets/shaders/sky_clouds.gdshader).
## - Vida en las calles: árboles en plazas y patios, barriles, cajas, puestos
##   de mercado con toldos, farolas, estandartes de la Guarnición y humo de
##   chimeneas.
##
## Todo va en MultiMesh (pocas llamadas de dibujo) y con rangos de visibilidad
## para la gráfica integrada.

const SKY_SHADER := preload("res://assets/shaders/sky_clouds.gdshader")
const BUILDING_SCRIPT := preload("res://scripts/mundo/aot_building.gd")

@export var center: Vector2 = Vector2(0, -60)
@export var district_rect: Rect2 = Rect2(-226, -249, 452, 372)
@export var forest_inner: float = 335.0
@export var forest_outer: float = 470.0
@export var mountain_radius: float = 480.0
@export var scenery_seed: int = 1850

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = scenery_seed
	_sky()
	_far_ground()
	_mountains()
	_city_life()


func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


# ==========================================
# CIELO
# ==========================================

func _sky() -> void:
	var we := get_node_or_null(^"../../WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var sm := ShaderMaterial.new()
	sm.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sm
	we.environment.sky = sky
	we.environment.background_mode = Environment.BG_SKY
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.environment.ambient_light_sky_contribution = 0.6
	we.environment.ambient_light_color = Color(0.7, 0.74, 0.8)
	we.environment.ambient_light_energy = 0.9
	# Un toque de color "de película" y algo más de profundidad.
	we.environment.adjustment_enabled = true
	we.environment.adjustment_saturation = 1.08
	we.environment.adjustment_contrast = 1.05
	we.environment.fog_aerial_perspective = 0.2
	we.environment.fog_density = 0.0006
	we.environment.set_meta("fog_cap", 0.0009)
	we.environment.fog_light_color = Color(0.66, 0.74, 0.86)
	we.environment.fog_sky_affect = 0.25
	# Cielo estático: con nubes animadas Godot recalcula la luz del cielo en
	# cada frame y en una gráfica integrada cuesta muchos FPS.
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_64


# ==========================================
# HORIZONTE: SUELO, MONTAÑAS Y BOSQUE
# ==========================================

func _far_ground() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SueloLejano"
	var pm := PlaneMesh.new()
	pm.size = Vector2(5000, 5000)
	var m := _mat(Color(0.33, 0.43, 0.24), 1.0)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.78, 0.6))
	g.set_color(1, Color(1.0, 1.0, 0.9))
	tex.color_ramp = g
	m.albedo_texture = tex
	m.uv1_scale = Vector3(60, 60, 60)
	pm.material = m
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Un poco por debajo del terreno: solo se ve donde el heightmap se acaba.
	# Por debajo del fondo del canal (-3.3) para no taparlo; fuera del terreno
	# el desnivel lo esconden el bosque y la niebla.
	mi.position = Vector3(center.x, -3.8, center.y)
	add_child(mi)


## Anillo de montañas (malla única con colores por altura: hierba, roca, nieve).
func _mountains() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = scenery_seed
	noise.frequency = 1.6
	noise.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 160
	var rings := [0.0, 0.35, 0.7, 1.0]
	var depth := 210.0
	var pts := []
	for i in segs + 1:
		var a := TAU * float(i) / segs
		var dir := Vector2(cos(a), sin(a))
		var ridge := 0.5 + 0.5 * noise.get_noise_2d(dir.x, dir.y)
		var peak := 70.0 + ridge * 190.0
		var row := []
		for r: float in rings:
			var rad := mountain_radius + depth * r
			var h := peak * sin(r * PI) * (0.85 + 0.3 * noise.get_noise_2d(dir.x * 3.0 + r, dir.y * 3.0))
			if r == 0.0 or r == 1.0:
				h = -2.0
			row.append(Vector3(center.x + dir.x * rad, h, center.y + dir.y * rad))
		pts.append(row)
	for i in segs:
		for j in rings.size() - 1:
			var q := [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = q[idx]
				st.set_color(_mountain_color(p.y))
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Montañas"
	mi.mesh = st.commit()
	var m := _mat(Color.WHITE, 1.0)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _mountain_color(h: float) -> Color:
	if h > 175.0:
		return Color(0.93, 0.94, 0.97)
	if h > 110.0:
		return Color(0.47, 0.47, 0.5).lerp(Color(0.9, 0.9, 0.93), (h - 110.0) / 65.0)
	if h > 40.0:
		return Color(0.27, 0.37, 0.22).lerp(Color(0.47, 0.47, 0.5), (h - 40.0) / 70.0)
	return Color(0.26, 0.37, 0.2)


## Árbol sencillo: tronco + copa (cono o esfera). Devuelve [tronco, copa].
func _tree_meshes(conifer: bool) -> Array:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.25
	trunk.bottom_radius = 0.4
	trunk.height = 4.0
	trunk.radial_segments = 6
	trunk.rings = 1
	trunk.material = _mat(Color(0.3, 0.21, 0.14))
	var crown: PrimitiveMesh
	if conifer:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 3.0
		c.height = 9.0
		c.radial_segments = 8
		c.rings = 2
		crown = c
	else:
		var s := SphereMesh.new()
		s.radius = 3.2
		s.height = 5.6
		s.radial_segments = 6
		s.rings = 4
		crown = s
	var leaf := _mat(Color(0.2, 0.34, 0.16) if conifer else Color(0.28, 0.42, 0.18), 1.0)
	leaf.albedo_texture = BUILDING_SCRIPT._noise_texture()
	crown.material = leaf
	return [trunk, crown]


func _multimesh(mesh: Mesh, xforms: Array, mm_name: String, vis_end: float = 0.0, shadow: bool = false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = vis_end * 0.1
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)


func _ground_y(x: float, z: float) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -60, z))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else 0.0


func _forest() -> void:
	var conifer := _tree_meshes(true)
	var broad := _tree_meshes(false)
	var con_t := []
	var con_c := []
	var br_t := []
	var br_c := []
	var count := 900
	for i in count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf_range(forest_inner * forest_inner, forest_outer * forest_outer))
		var p := Vector2(center.x + cos(a) * r, center.y + sin(a) * r)
		# Claros: el campo delante de la puerta sur se deja abierto (ahí está el Colosal).
		if p.y < -280.0 and absf(p.x - 6.0) < 120.0 and p.y > -430.0:
			continue
		var s := _rng.randf_range(0.8, 1.5)
		var y := minf(_ground_y(p.x, p.y), 30.0) - 0.3
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.3), s))
		var xf := Transform3D(basis, Vector3(p.x, y, p.y))
		var is_con := _rng.randf() < 0.6
		var top := Transform3D(basis, Vector3(p.x, y, p.y) + basis * Vector3(0, 8.0 if is_con else 6.5, 0))
		var trunk_xf := Transform3D(basis, Vector3(p.x, y, p.y) + basis * Vector3(0, 2.0, 0))
		if is_con:
			con_t.append(trunk_xf)
			con_c.append(top)
		else:
			br_t.append(trunk_xf)
			br_c.append(top)
	_multimesh(conifer[0], con_t, "BosqueTroncosC", 0.0)
	_multimesh(conifer[1], con_c, "BosqueConiferas", 0.0)
	_multimesh(broad[0], br_t, "BosqueTroncosF", 0.0)
	_multimesh(broad[1], br_c, "BosqueFrondosos", 0.0)


# ==========================================
# VIDA EN LAS CALLES
# ==========================================

func _city_life() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	_forest()
	_street_trees()
	_props()
	_market()
	_lamps_and_banners()
	_chimney_smoke()


## Puntos libres a ras de suelo (calles y plazas) dentro del distrito.
func _free_spots(n: int, max_ground: float = 0.4) -> Array:
	var out := []
	var tries := 0
	while out.size() < n and tries < n * 12:
		tries += 1
		var x := _rng.randf_range(district_rect.position.x + 4.0, district_rect.end.x - 4.0)
		var z := _rng.randf_range(-188.0, district_rect.end.y - 4.0)
		var y := _ground_y(x, z)
		if y > max_ground or y < -0.5:
			continue
		# Lejos de la avenida central (misiones) y de la plaza del cuartel.
		if absf(x - 6.0) < 13.0:
			continue
		out.append(Vector3(x, y, z))
	return out


func _street_trees() -> void:
	var broad := _tree_meshes(false)
	var trunks := []
	var crowns := []
	for p: Vector3 in _free_spots(90):
		var s := _rng.randf_range(0.6, 0.9)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
		trunks.append(Transform3D(b, p + b * Vector3(0, 2.0, 0)))
		crowns.append(Transform3D(b, p + b * Vector3(0, 6.2, 0)))
	_multimesh(broad[0], trunks, "ArbolesCalleT", 260.0, true)
	_multimesh(broad[1], crowns, "ArbolesCalle", 260.0, true)


func _props() -> void:
	var wood := _mat(Color(0.4, 0.27, 0.15))
	wood.albedo_texture = BUILDING_SCRIPT._noise_texture()
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.42
	barrel.bottom_radius = 0.42
	barrel.height = 1.0
	barrel.radial_segments = 10
	barrel.rings = 1
	barrel.material = wood
	var crate := BoxMesh.new()
	crate.size = Vector3(0.9, 0.9, 0.9)
	var crate_m := _mat(Color(0.52, 0.38, 0.22))
	crate_m.albedo_texture = BUILDING_SCRIPT._noise_texture()
	crate.material = crate_m
	var barrels := []
	var crates := []
	for p: Vector3 in _free_spots(160):
		var n := _rng.randi_range(1, 4)
		for k in n:
			var off := Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
			var rot := Basis(Vector3.UP, _rng.randf() * TAU)
			if _rng.randf() < 0.5:
				barrels.append(Transform3D(rot, p + off + Vector3.UP * 0.5))
			else:
				var stack := 1 if _rng.randf() < 0.7 else 2
				for sidx in stack:
					crates.append(Transform3D(rot, p + off + Vector3.UP * (0.45 + 0.9 * sidx)))
	_multimesh(barrel, barrels, "Barriles", 120.0)
	_multimesh(crate, crates, "Cajas", 120.0)


## Puestos de mercado con toldos de colores (en las calles transversales).
func _market() -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.15, 2.4, 0.15)
	post.material = _mat(Color(0.3, 0.2, 0.12))
	var table := BoxMesh.new()
	table.size = Vector3(2.6, 0.9, 1.3)
	table.material = _mat(Color(0.45, 0.32, 0.18))
	var awnings := [Color(0.55, 0.22, 0.18), Color(0.74, 0.68, 0.5), Color(0.24, 0.33, 0.45), Color(0.36, 0.44, 0.27)]
	var awning_meshes := []
	for c: Color in awnings:
		var a := BoxMesh.new()
		a.size = Vector3(3.0, 0.08, 1.9)
		var m := _mat(c, 1.0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = BUILDING_SCRIPT._noise_texture()
		a.material = m
		awning_meshes.append(a)
	var posts := []
	var tables := []
	var aw := [[], [], [], []]
	# Dos mercados: en la calle del canal y en una calle transversal.
	for row: Array in [[-186.0, -170.0, 150.0], [-36.0, -190.0, 200.0]]:
		var z: float = row[0]
		var x: float = row[1]
		while x < float(row[2]):
			if absf(x - 6.0) < 16.0:
				x += 16.0
				continue
			if _rng.randf() < 0.55:
				var side := 1.0 if _rng.randf() < 0.5 else -1.0
				var c := Vector3(x, 0.0, z + side * 3.0)
				var rot := Basis(Vector3.UP, 0.0 if side > 0 else PI)
				for px: float in [-1.3, 1.3]:
					posts.append(Transform3D(rot, c + rot * Vector3(px, 1.2, 0.8)))
				tables.append(Transform3D(rot, c + Vector3.UP * 0.45))
				var tilt := rot * Basis(Vector3.RIGHT, 0.25)
				(aw[_rng.randi() % 4] as Array).append(Transform3D(tilt, c + Vector3.UP * 2.35))
			x += _rng.randf_range(4.0, 7.0)
	_multimesh(post, posts, "PuestosPostes", 140.0)
	_multimesh(table, tables, "PuestosMesas", 140.0)
	for i in 4:
		_multimesh(awning_meshes[i], aw[i], "Toldos_%d" % i, 160.0, true)


## Farolas en la avenida y estandartes de la Guarnición en la muralla.
func _lamps_and_banners() -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.08
	pole.bottom_radius = 0.12
	pole.height = 4.2
	pole.radial_segments = 6
	pole.material = _mat(Color(0.12, 0.12, 0.13), 0.5)
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.45, 0.6, 0.45)
	var lamp_m := _mat(Color(1.0, 0.85, 0.55))
	lamp_m.emission_enabled = true
	lamp_m.emission = Color(1.0, 0.75, 0.4)
	lamp_m.emission_energy_multiplier = 0.6
	lamp.material = lamp_m
	var poles := []
	var lamps := []
	var z := -186.0
	while z < 115.0:
		for x: float in [-3.0, 15.0]:
			poles.append(Transform3D(Basis.IDENTITY, Vector3(x, 2.1, z)))
			lamps.append(Transform3D(Basis.IDENTITY, Vector3(x, 4.4, z)))
		z += 18.0
	_multimesh(pole, poles, "Farolas", 200.0, true)
	_multimesh(lamp, lamps, "Faroles", 200.0)

	# Estandartes rojos con la rosa (Guarnición) colgando de la cara interior
	# de la muralla sur.
	var banner := QuadMesh.new()
	banner.size = Vector2(5.0, 14.0)
	var bm := _mat(Color(0.62, 0.1, 0.1), 1.0)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.albedo_texture = _rose_banner_texture()
	banner.material = bm
	var banners := []
	for x: float in [-180.0, -130.0, -80.0, 90.0, 140.0, 190.0]:
		var top := _ground_y(x, -251.5)
		if top < 20.0:
			continue
		banners.append(Transform3D(Basis.IDENTITY, Vector3(x, top - 9.0, -249.2)))
	_multimesh(banner, banners, "Estandartes", 0.0)


## Estandarte rojo con una rosa estilizada (emblema de la Guarnición).
func _rose_banner_texture() -> Texture2D:
	var w := 64
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.08, 0.08))
	for y in h:
		for x in w:
			if x < 3 or x > w - 4 or y < 3:
				img.set_pixel(x, y, Color(0.85, 0.7, 0.3))
	var c := Vector2(w * 0.5, h * 0.38)
	for y in h:
		for x in w:
			var d := Vector2(x, y) - c
			var ang := atan2(d.y, d.x)
			var r := 15.0 + 4.0 * sin(ang * 5.0)
			if d.length() < r:
				var k := 0.5 + 0.5 * sin(d.length() * 0.9 + ang * 2.0)
				img.set_pixel(x, y, Color(0.95, 0.88, 0.75).lerp(Color(0.8, 0.2, 0.2), k * 0.6))
	# Punta en V abajo.
	for y in range(h - 24, h):
		for x in w:
			if absf(x - w * 0.5) < (y - (h - 24)) * (w * 0.5 / 24.0):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


## Humo saliendo de algunas chimeneas (pocas, para no gastar).
func _chimney_smoke() -> void:
	var made := 0
	var tries := 0
	while made < 14 and tries < 200:
		tries += 1
		var x := _rng.randf_range(-210.0, 210.0)
		var z := _rng.randf_range(-180.0, 110.0)
		if absf(x - 6.0) < 30.0:
			continue
		var y := _ground_y(x, z)
		if y < 6.0:
			continue
		var p := CPUParticles3D.new()
		p.amount = 10
		p.lifetime = 6.0
		p.preprocess = 6.0
		var q := QuadMesh.new()
		q.size = Vector2(2.2, 2.2)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _soft_dot()
		q.material = m
		p.mesh = q
		p.direction = Vector3(0.3, 1, 0)
		p.spread = 12.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 1.4
		p.gravity = Vector3(0.25, 0.15, 0)
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.5))
		curve.add_point(Vector2(1, 2.4))
		p.scale_amount_curve = curve
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.55, 0.55, 0.45))
		ramp.set_color(1, Color(0.7, 0.7, 0.72, 0.0))
		p.color_ramp = ramp
		p.position = Vector3(x, y + 0.8, z)
		add_child(p)
		made += 1


static var _dot: Texture2D = null


static func _soft_dot() -> Texture2D:
	if _dot != null:
		return _dot
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_dot = t
	return t

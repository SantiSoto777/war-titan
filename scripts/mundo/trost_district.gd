extends Node3D
## Distrito de Trost dentro de la muralla (inspirado en la vista aérea del
## anime y de Wings of Freedom): cuadrícula de calles, manzanas de casas
## adosadas con tejados rojos, una avenida central desde la puerta sur, y el
## canal este-oeste junto a la muralla con muelles de piedra y puentes.
##
## Rendimiento (GPU integrada): las manzanas lejanas son una sola malla por
## manzana (con colisión para los ganchos); las casas junto a la avenida, donde
## ocurre la acción, son destructibles (aot_building.gd).

const BUILDING_SCRIPT := preload("res://scripts/mundo/aot_building.gd")

@export var x_min: float = -226.0
@export var x_max: float = 226.0
@export var z_north: float = 122.0
@export var avenue_x: float = 6.0
@export var avenue_half: float = 11.0
@export var canal_z: float = -200.0
@export var canal_half: float = 8.0
@export var wall_inner_z: float = -249.0
@export var water_y: float = -0.9
## Zonas sin casas (plazas): Rect2(x, z, ancho, fondo).
@export var keep_clear: Array[Rect2] = [Rect2(20, -84, 82, 74)]
## Zona de casas destructibles (junto a la avenida, donde hay misiones).
@export var destructible_zone: Rect2 = Rect2(-40, -186, 92, 104)
@export var district_seed: int = 850

const WEST_STREETS := [-201.0, -161.0, -121.0, -81.0, -41.0]
const EAST_STREETS := [53.0, 93.0, 133.0, 173.0, 213.0]
const NS_STREET_W := 8.0
const EW_STREETS := [-186.0, -136.0, -86.0, -36.0, 14.0, 64.0, 114.0]
const EW_STREET_W := 10.0

const PLASTER := [Color(0.78, 0.7, 0.57), Color(0.72, 0.63, 0.5), Color(0.82, 0.76, 0.64), Color(0.66, 0.57, 0.45), Color(0.75, 0.67, 0.55)]
const ROOFS := [Color(0.55, 0.2, 0.13), Color(0.47, 0.17, 0.11), Color(0.6, 0.25, 0.15), Color(0.4, 0.19, 0.14), Color(0.52, 0.23, 0.16)]
const TIMBER := Color(0.27, 0.17, 0.1)
const STONE := Color(0.55, 0.53, 0.5)
const WINDOW := Color(0.1, 0.1, 0.12)

var _rng := RandomNumberGenerator.new()
var _material: StandardMaterial3D
var filler_houses: int = 0
var destructible_houses: int = 0


func _ready() -> void:
	_rng.seed = district_seed
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	# Colores escritos en sRGB (si no, el yeso sale casi blanco y azulado).
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.92
	_material.albedo_texture = BUILDING_SCRIPT._noise_texture()
	_material.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_build_ground()
	_build_canal()
	_build_blocks()
	print("[Trost] distrito: %d casas (%d destructibles), canal con %d puentes" % [filler_houses + destructible_houses, destructible_houses, BRIDGES.size()])


# ==========================================
# SUELO, CANAL Y PUENTES
# ==========================================

func _cobble_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.56, 0.53, 0.49)
	m.roughness = 0.95
	# Adoquines: celdas con juntas oscuras + relieve (mapa de normales).
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.035
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var g := Gradient.new()
	g.set_color(0, Color(0.32, 0.3, 0.28))
	g.add_point(0.18, Color(0.78, 0.75, 0.7))
	g.set_color(g.get_point_count() - 1, Color(0.95, 0.92, 0.86))
	tex.color_ramp = g
	m.albedo_texture = tex
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 6.0
	nt.noise = noise
	m.normal_enabled = true
	m.normal_texture = nt
	m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _box_mesh(size: Vector3, mat: Material, pos: Vector3, parent: Node = self, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _static_box(size: Vector3, pos: Vector3, parent: Node = self) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	parent.add_child(sb)


func _build_ground() -> void:
	var cobble := _cobble_material()
	var north_len := z_north + 8.0 - (canal_z + canal_half + 1.0)
	_box_mesh(Vector3(x_max - x_min, 0.1, north_len), cobble,
		Vector3((x_min + x_max) * 0.5, 0.04, canal_z + canal_half + 1.0 + north_len * 0.5))
	var south_len := (canal_z - canal_half - 1.0) - wall_inner_z
	_box_mesh(Vector3(x_max - x_min, 0.1, south_len), cobble,
		Vector3((x_min + x_max) * 0.5, 0.04, wall_inner_z + south_len * 0.5))


const BRIDGES := [-150.0, -84.0, 6.0, 90.0, 156.0]


func _build_canal() -> void:
	var canal := Node3D.new()
	canal.name = "Canal"
	add_child(canal)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.48, 0.45)
	stone.albedo_texture = BUILDING_SCRIPT._noise_texture()
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3(0.3, 0.3, 0.3)
	stone.roughness = 0.95
	var length := x_max - x_min
	var cx := (x_min + x_max) * 0.5
	# Muelles: muros de piedra a ambos lados, del fondo hasta el borde.
	for s: float in [-1.0, 1.0]:
		var z := canal_z + s * (canal_half + 0.5)
		_box_mesh(Vector3(length, 3.8, 1.0), stone, Vector3(cx, -1.6, z), canal)
		_static_box(Vector3(length, 3.8, 1.0), Vector3(cx, -1.6, z), canal)
		# Bordillo.
		_box_mesh(Vector3(length, 0.35, 1.3), stone, Vector3(cx, 0.32, z), canal)
	# Fondo.
	_box_mesh(Vector3(length, 0.4, canal_half * 2.0), stone, Vector3(cx, -3.3, canal_z), canal)

	# Agua con oleaje (mapa de normales que se desplaza).
	var water := MeshInstance3D.new()
	water.name = "Agua"
	var plane := PlaneMesh.new()
	plane.size = Vector2(length, canal_half * 2.0)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.16, 0.3, 0.32, 0.86)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.metallic = 0.25
	wm.roughness = 0.08
	var normal_tex := load("res://addons/waterways_net/Textures/water_normal_bump.png") as Texture2D
	if normal_tex != null:
		wm.normal_enabled = true
		wm.normal_texture = normal_tex
		wm.normal_scale = 0.6
		wm.uv1_scale = Vector3(length / 12.0, canal_half * 2.0 / 12.0, 1.0)
		var tw := create_tween().set_loops()
		tw.tween_property(wm, "uv1_offset", Vector3(1.0, 0.25, 0.0), 40.0).from(Vector3.ZERO)
	plane.material = wm
	water.mesh = plane
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(cx, water_y, canal_z)
	canal.add_child(water)

	for bx: float in BRIDGES:
		_build_bridge(canal, bx, 20.0 if is_equal_approx(bx, avenue_x) else 8.0, stone)


## Puente de piedra de un arco sobre el canal (norte-sur).
func _build_bridge(parent: Node, x: float, width: float, stone: StandardMaterial3D) -> void:
	var span := canal_half * 2.0 + 4.0
	var bridge := Node3D.new()
	bridge.name = "Puente_%d" % int(x)
	bridge.position = Vector3(x, 0.0, canal_z)
	parent.add_child(bridge)
	_box_mesh(Vector3(width, 0.6, span), stone, Vector3(0, 0.12, 0), bridge, true)
	_static_box(Vector3(width, 0.6, span), Vector3(0, 0.12, 0), bridge)
	# Arco visto desde el canal: dovelas escalonadas.
	for k in 5:
		var t := float(k) / 4.0
		var h := 0.6 + sin(t * PI) * 0.0 + (1.0 - sin(t * PI)) * 1.6
		var z := lerpf(-canal_half + 0.6, canal_half - 0.6, t)
		_box_mesh(Vector3(width - 0.2, h, 1.4), stone, Vector3(0, -0.2 - h * 0.5, z), bridge)
	# Pretiles.
	for s: float in [-1.0, 1.0]:
		var px := s * (width * 0.5 - 0.25)
		_box_mesh(Vector3(0.5, 1.0, span), stone, Vector3(px, 0.9, 0), bridge, true)
		_static_box(Vector3(0.5, 1.0, span), Vector3(px, 0.9, 0), bridge)
		for e: float in [-1.0, 1.0]:
			_box_mesh(Vector3(0.8, 1.6, 0.8), stone, Vector3(px, 1.0, e * span * 0.5), bridge, true)


# ==========================================
# MANZANAS
# ==========================================

func _ranges(streets: Array, lo: float, hi: float, street_w: float) -> Array:
	var out := []
	var start := lo
	for s: float in streets:
		var a := s - street_w * 0.5
		if a - start > 12.0:
			out.append(Vector2(start, a))
		start = s + street_w * 0.5
	if hi - start > 12.0:
		out.append(Vector2(start, hi))
	return out


func _build_blocks() -> void:
	var xr := _ranges(WEST_STREETS, x_min, avenue_x - avenue_half, NS_STREET_W)
	xr.append_array(_ranges(EAST_STREETS, avenue_x + avenue_half, x_max, NS_STREET_W))
	var zr := _ranges(EW_STREETS, canal_z + canal_half + 1.0, z_north, EW_STREET_W)
	for xs: Vector2 in xr:
		for zs: Vector2 in zr:
			var rect := Rect2(xs.x + 0.6, zs.x + 0.6, xs.y - xs.x - 1.2, zs.y - zs.x - 1.2)
			# La muralla norte se estrecha en las esquinas.
			if rect.end.y > 95.0 and (rect.position.x < -186.0 or rect.end.x > 186.0):
				continue
			var skip := false
			for c: Rect2 in keep_clear:
				if c.intersects(rect):
					skip = true
			if skip:
				continue
			if destructible_zone.intersects(rect):
				_destructible_block(rect)
			else:
				_filler_block(rect)


## Dos filas de casas adosadas espalda con espalda (fachadas a las calles
## norte y sur de la manzana) con un patio estrecho en medio.
func _rows(rect: Rect2) -> Array:
	var rows := []
	var d := clampf(rect.size.y * 0.5 - 1.0, 6.0, 12.0)
	if rect.size.y < 14.0:
		rows.append({"z": rect.get_center().y, "depth": rect.size.y, "face": 1.0})
		return rows
	rows.append({"z": rect.position.y + d * 0.5, "depth": d, "face": -1.0})
	rows.append({"z": rect.end.y - d * 0.5, "depth": d, "face": 1.0})
	# Manzanas profundas: una tercera fila en el patio (como en el anime).
	var gap := rect.size.y - d * 2.0
	if gap > 12.0:
		rows.append({"z": rect.get_center().y, "depth": minf(gap - 4.0, 10.0), "face": 1.0 if _rng.randf() < 0.5 else -1.0})
	return rows


func _filler_block(rect: Rect2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_roof_st = SurfaceTool.new()
	_roof_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var count := 0
	for row: Dictionary in _rows(rect):
		var x := rect.position.x
		while x < rect.end.x - 4.0:
			var w := minf(_rng.randf_range(6.5, 10.0), rect.end.x - x)
			var floors := _rng.randi_range(2, 4)
			if _rng.randf() < 0.04:
				floors = 6
			var center := Vector3(x + w * 0.5, 0.0, float(row["z"]))
			var hgt := _house_into(st, center, w, float(row["depth"]), floors, float(row["face"]))
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(w, hgt, float(row["depth"]))
			cs.shape = sh
			cs.position = center + Vector3.UP * hgt * 0.5
			body.add_child(cs)
			x += w
			count += 1
	st.generate_normals()
	_roof_st.generate_normals()
	var mesh := st.commit()
	mesh = _roof_st.commit(mesh)
	mesh.surface_set_material(0, _material)
	mesh.surface_set_material(1, _roof_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	add_child(body)
	filler_houses += count


## Casa con muros de yeso, zócalo de piedra, entramado, ventanas y tejado a
## dos aguas. Devuelve la altura hasta la cumbrera (para la colisión).
func _house_into(st: SurfaceTool, c: Vector3, w: float, d: float, floors: int, face: float) -> float:
	var fh := 3.1
	var top := floors * fh
	var plaster: Color = PLASTER[_rng.randi() % PLASTER.size()]
	var roof: Color = ROOFS[_rng.randi() % ROOFS.size()]
	# Muros (planta baja de piedra).
	_cbox(st, c + Vector3(0, fh * 0.5, 0), Vector3(w - 0.1, fh, d), STONE)
	_cbox(st, c + Vector3(0, fh + (top - fh) * 0.5, 0), Vector3(w - 0.1, top - fh, d), plaster)
	# Entramado: vigas horizontales por planta y postes en las esquinas.
	var fz := c.z + face * (d * 0.5 + 0.04)
	for f in range(1, floors + 1):
		_cbox(st, Vector3(c.x, f * fh, fz), Vector3(w - 0.1, 0.22, 0.1), TIMBER)
	for sx: float in [-1.0, 1.0]:
		_cbox(st, Vector3(c.x + sx * (w * 0.5 - 0.2), fh + (top - fh) * 0.5, fz), Vector3(0.22, top - fh, 0.1), TIMBER)
	# Ventanas en la fachada y en la trasera.
	var n := maxi(1, int(w / 3.2))
	for f in floors:
		for i in n:
			var wx := c.x - w * 0.5 + w * (i + 0.5) / n
			var wy := f * fh + fh * 0.55
			if f == 0 and i == n / 2:
				_cbox(st, Vector3(wx, 1.1, fz), Vector3(1.1, 2.2, 0.08), TIMBER)  # puerta
				continue
			_cbox(st, Vector3(wx, wy, fz), Vector3(0.9, 1.2, 0.08), WINDOW)
			_cbox(st, Vector3(wx, wy, c.z - face * (d * 0.5 + 0.04)), Vector3(0.9, 1.2, 0.08), WINDOW)
	# Tejado a dos aguas (cumbrera paralela a la calle).
	var rh := d * 0.42
	var run := d * 0.5 + 0.5
	var slope := sqrt(run * run + rh * rh)
	var ang := atan2(rh, run)
	for s: float in [1.0, -1.0]:
		var xf := Transform3D(Basis(Vector3.RIGHT, ang * s), c + Vector3(0, top + rh * 0.5 + 0.1, s * run * 0.5))
		_cbox_x(_roof_st, xf, Vector3(w + 0.3, 0.3, slope + 0.1), roof)
	# Hastiales (triángulo escalonado) en los extremos.
	for k in 3:
		var hk := rh / 3.0
		var span := d * (1.0 - (k + 0.5) / 3.0)
		for sx: float in [-1.0, 1.0]:
			_cbox(st, c + Vector3(sx * (w * 0.5 - 0.12), top + hk * (k + 0.5), 0), Vector3(0.2, hk, span), plaster)
	# Chimenea.
	if _rng.randf() < 0.6:
		_cbox(st, c + Vector3(_rng.randf_range(-w * 0.3, w * 0.3), top + rh * 0.75, -face * run * 0.3), Vector3(0.8, rh + 0.8, 0.8), STONE)
	return top + rh


var _roof_st: SurfaceTool = null
var _roof_mat: StandardMaterial3D = null


## Tejas: filas horizontales con juntas oscuras y variación por pieza.
func _roof_material() -> StandardMaterial3D:
	if _roof_mat != null:
		return _roof_mat
	var size := 128
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var rows := 8
	var cols := 6
	for y in size:
		var row := y * rows / size
		var in_row := float(y % (size / rows)) / float(size / rows)
		for x in size:
			var shift := (size / cols / 2) * (row % 2)
			var col := ((x + shift) % size) * cols / size
			var v := 0.82 + 0.18 * fmod(sin(float(row * 31 + col * 17)) * 43758.5453, 1.0)
			var shade := lerpf(1.0, 0.72, smoothstep(0.55, 1.0, in_row))  # sombra bajo cada fila
			if in_row > 0.9 or ((x + shift) % (size / cols)) < 2:
				shade *= 0.55
			img.set_pixel(x, y, Color(v * shade, v * shade, v * shade))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_roof_mat = StandardMaterial3D.new()
	_roof_mat.vertex_color_use_as_albedo = true
	_roof_mat.vertex_color_is_srgb = true
	_roof_mat.albedo_texture = tex
	_roof_mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
	_roof_mat.roughness = 0.85
	_roof_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var nt := NoiseTexture2D.new()
	nt.width = 128
	nt.height = 128
	nt.seamless = true
	nt.as_normal_map = true
	nt.bump_strength = 4.0
	var nn := FastNoiseLite.new()
	nn.frequency = 0.06
	nt.noise = nn
	_roof_mat.normal_enabled = true
	_roof_mat.normal_texture = nt
	return _roof_mat


func _cbox(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	_cbox_x(st, Transform3D(Basis.IDENTITY, center), size, color)


func _cbox_x(st: SurfaceTool, xf: Transform3D, size: Vector3, color: Color) -> void:
	st.set_color(color)
	BUILDING_SCRIPT.append_box_to(st, xf, size)


## Casas destructibles (los titanes y Eren titán las derriban).
func _destructible_block(rect: Rect2) -> void:
	for row: Dictionary in _rows(rect):
		var x := rect.position.x
		while x < rect.end.x - 5.0:
			var w := minf(_rng.randf_range(8.0, 11.0), rect.end.x - x)
			if w < 6.0:
				break
			var b := StaticBody3D.new()
			b.set_script(BUILDING_SCRIPT)
			b.name = "Casa_%d" % destructible_houses
			# aot_building: fachada (+Z local) hacia la calle.
			var facing_north := float(row["face"]) > 0.0
			b.set("width", w - 0.3)
			b.set("depth", float(row["depth"]))
			b.set("floors", _rng.randi_range(2, 4))
			b.set("stone_floors", 1)
			b.set("seed_value", _rng.randi())
			b.set("roof_height_ratio", 0.45)
			b.set("plaster_color", PLASTER[_rng.randi() % PLASTER.size()])
			b.set("roof_color", ROOFS[_rng.randi() % ROOFS.size()])
			b.position = Vector3(x + w * 0.5, 0.0, float(row["z"]))
			b.rotation.y = 0.0 if facing_north else PI
			add_child(b)
			destructible_houses += 1
			x += w

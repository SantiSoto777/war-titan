@tool
extends StaticBody3D
## Casa destructible al estilo de los distritos de Attack on Titan: planta baja
## de piedra, pisos de yeso con entramado de madera, tejado a dos aguas de
## teja rojiza y chimenea.
##
## La casa se compone de "piezas" (muros por planta, hastiales, tramos de
## tejado, chimenea). Todas se dibujan en UNA malla combinada (un draw call
## por material) y cada una tiene su propia caja de colisión.
##
## - `damage_at(punto, radio, empuje)` arranca las piezas tocadas: se
##   convierten en escombros con física (RigidBody3D) que salen despedidos.
## - Lo que se queda sin apoyo (muros sobre un hueco, tejado sin paredes)
##   se cae también.
## - Si queda menos de `collapse_ratio` de la casa en pie (o la planta baja
##   está destrozada), se derrumba entera y deja un montón de cascotes.

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

signal collapsed(building: Node)

enum Mat { STONE, PLASTER, TIMBER, ROOF, WINDOW }

@export var width: float = 10.0          # eje X (fachada a lo largo del tejado)
@export var depth: float = 9.0           # eje Z
@export var floors: int = 3
@export var floor_height: float = 3.2
@export var stone_floors: int = 1
@export var roof_height_ratio: float = 0.55
@export var is_tower: bool = false
@export var seed_value: int = 1
@export_range(0.1, 0.9) var collapse_ratio: float = 0.55
@export var plaster_color: Color = Color(0.86, 0.80, 0.68)
@export var roof_color: Color = Color(0.52, 0.22, 0.15)

const WALL_T := 0.5
const DEBRIS_LIFETIME := 9.0
const MAX_DEBRIS := 90
## Escombros vivos de TODAS las casas (para limitar el coste de física).
static var _debris_alive: Array = []
static var _shared_materials: Dictionary = {}

var pieces: Array[Dictionary] = []
var collapsed_down: bool = false
var _mesh_instance: MeshInstance3D = null
var _rebuild_queued: bool = false
var _rng := RandomNumberGenerator.new()
var _total_volume: float = 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("aot_building")
	collision_layer = 1
	collision_mask = 0
	_rng.seed = seed_value
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "Mesh"
	add_child(_mesh_instance)
	_generate()
	_rebuild_mesh()
	_build_titan_hull()


# ==========================================
# CASCO PARA TITANES (rendimiento)
# ==========================================
## Capa 12: una sola caja por casa solo para los titanes. Antes cada titán
## (cápsula de ~16 m) chocaba con todas las cajas de cada pieza de las casas
## cercanas y move_and_slide costaba ~1,5 ms: con 12 titanes el juego se
## colgaba (WAR_TITAN_AUDIT.md). El jugador sigue usando las piezas.
const TITAN_HULL_LAYER := 2048
var titan_hull: StaticBody3D = null


## Casa dañada: fuera el casco y los titanes vuelven a chocar con sus piezas,
## así la van rompiendo trozo a trozo (las casas dañadas son pocas).
func _drop_titan_hull() -> void:
	if titan_hull == null or not is_instance_valid(titan_hull):
		return
	titan_hull.queue_free()
	titan_hull = null
	for t in get_tree().get_nodes_in_group("titan"):
		if t is PhysicsBody3D and is_instance_valid(t):
			(t as PhysicsBody3D).remove_collision_exception_with(self)


func _build_titan_hull() -> void:
	if Engine.is_editor_hint():
		return
	var box := AABB()
	var first := true
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D) or cs.disabled:
			continue
		var half := (cs.shape as BoxShape3D).size * 0.5
		for i in 8:
			var corner := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
			var pt := cs.transform * corner
			if first:
				box = AABB(pt, Vector3.ZERO)
				first = false
			else:
				box = box.expand(pt)
	if first:
		return
	titan_hull = StaticBody3D.new()
	titan_hull.name = "CascoTitan"
	titan_hull.collision_layer = TITAN_HULL_LAYER
	titan_hull.collision_mask = 0
	titan_hull.set_meta("building", self)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# Un poco más bajo que el tejado: el titán choca con la casa, no se sube.
	bs.size = Vector3(box.size.x, box.size.y * 0.8, box.size.z)
	shape.shape = bs
	shape.position = box.position + Vector3(box.size.x * 0.5, box.size.y * 0.4, box.size.z * 0.5)
	titan_hull.add_child(shape)
	add_child(titan_hull)


# ==========================================
# GENERACIÓN
# ==========================================

func _add_piece(size: Vector3, xform: Transform3D, mat: int, key: String, floor_i: int,
		side: int = -1, slot: float = 0.0, decor: Array = []) -> Dictionary:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = xform
	add_child(shape)
	var piece := {
		"size": size, "xform": xform, "mat": mat, "key": key, "floor": floor_i,
		"side": side, "slot": slot, "decor": decor, "alive": true, "shape": shape,
	}
	pieces.append(piece)
	_total_volume += size.x * size.y * size.z
	return piece


func _box(center: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, center)


func _generate() -> void:
	var top := floors * floor_height
	var hw := width * 0.5
	var hd := depth * 0.5

	# Muros por planta. side: 0 delante(+Z) 1 detrás(-Z) 2 izquierda(-X) 3 derecha(+X)
	for f in floors:
		var y := f * floor_height + floor_height * 0.5
		var mat := Mat.STONE if (f < stone_floors or is_tower) else Mat.PLASTER
		for side in 4:
			var along_x := side < 2
			var length := width if along_x else depth - WALL_T * 2.0
			var n := maxi(2, int(round(length / 2.6)))
			var seg := length / n
			for i in n:
				var t := -length * 0.5 + seg * (i + 0.5)
				var center: Vector3
				var size: Vector3
				var outward: Vector3
				match side:
					0:
						center = Vector3(t, y, hd - WALL_T * 0.5); size = Vector3(seg, floor_height, WALL_T); outward = Vector3.BACK
					1:
						center = Vector3(t, y, -hd + WALL_T * 0.5); size = Vector3(seg, floor_height, WALL_T); outward = Vector3.FORWARD
					2:
						center = Vector3(-hw + WALL_T * 0.5, y, t); size = Vector3(WALL_T, floor_height, seg); outward = Vector3.LEFT
					_:
						center = Vector3(hw - WALL_T * 0.5, y, t); size = Vector3(WALL_T, floor_height, seg); outward = Vector3.RIGHT
				var decor := _wall_decor(center, size, outward, f, side, i, n, mat)
				_add_piece(size, _box(center, size), mat, "w%d_%d_%d" % [f, side, i], f, side, t, decor)

	if is_tower:
		_generate_tower_roof(top)
	else:
		_generate_gable_roof(top)


## Ventanas, puertas, vigas del entramado y alféizares (sin colisión).
func _wall_decor(center: Vector3, size: Vector3, outward: Vector3, f: int, side: int,
		i: int, n: int, mat: int) -> Array:
	var decor: Array = []
	var along_x := side < 2
	var seg := size.x if along_x else size.z
	var face := center + outward * (WALL_T * 0.5 + 0.03)
	var tangent := Vector3.RIGHT if along_x else Vector3.BACK

	if mat == Mat.PLASTER:
		# Entramado: postes en los bordes y viga a media altura / arriba.
		for e in [-0.5, 0.5]:
			decor.append(_decor_box(face + tangent * seg * e, _orient(Vector3(0.22, floor_height, 0.08), along_x), Mat.TIMBER))
		decor.append(_decor_box(face + Vector3.UP * (floor_height * 0.5 - 0.11), _orient(Vector3(seg, 0.22, 0.08), along_x), Mat.TIMBER))
		if _rng.randf() < 0.45:
			# Cruz de San Andrés típica del entramado alemán.
			var diag := sqrt(seg * seg + floor_height * floor_height) * 0.8
			var ang := atan2(floor_height, seg)
			for s in [-1.0, 1.0]:
				var b := Basis(outward, ang * s)
				decor.append({"xform": Transform3D(b, face), "size": _orient(Vector3(diag, 0.16, 0.07), along_x), "mat": Mat.TIMBER})

	var is_facade := side == 0 or side == 1
	var door := f == 0 and side == 0 and i == n / 2 and not is_tower
	if door:
		decor.append(_decor_box(face + Vector3.DOWN * (floor_height * 0.5 - 1.15), _orient(Vector3(1.3, 2.3, 0.1), along_x), Mat.TIMBER))
	elif (is_facade or _rng.randf() < 0.35) and _rng.randf() < (0.75 if f > 0 else 0.45):
		var wh := 1.35 if f > 0 else 1.1
		var wc := face + Vector3.UP * 0.25
		decor.append(_decor_box(wc, _orient(Vector3(0.95, wh, 0.1), along_x), Mat.WINDOW))
		decor.append(_decor_box(wc + Vector3.DOWN * (wh * 0.5 + 0.06), _orient(Vector3(1.2, 0.12, 0.2), along_x), Mat.TIMBER))
		if _rng.randf() < 0.5:
			# Contraventanas.
			for s in [-1.0, 1.0]:
				decor.append(_decor_box(wc + tangent * s * 0.7, _orient(Vector3(0.42, wh, 0.06), along_x), Mat.TIMBER))
	return decor


func _orient(size_x_facing: Vector3, along_x: bool) -> Vector3:
	return size_x_facing if along_x else Vector3(size_x_facing.z, size_x_facing.y, size_x_facing.x)


func _decor_box(center: Vector3, size: Vector3, mat: int) -> Dictionary:
	return {"xform": Transform3D(Basis.IDENTITY, center), "size": size, "mat": mat}


func _generate_gable_roof(top: float) -> void:
	var hw := width * 0.5
	var hd := depth * 0.5
	var overhang := 0.7
	var rh := depth * roof_height_ratio
	var run := hd + overhang

	# Hastiales triangulares (izquierda/derecha) como 3 bloques escalonados.
	for side in [2, 3]:
		var x := (-hw if side == 2 else hw) + (WALL_T * 0.5 if side == 2 else -WALL_T * 0.5)
		for k in 3:
			var h := rh / 3.0
			var span := depth * (1.0 - (k + 0.5) / 3.0)
			var c := Vector3(x, top + h * (k + 0.5), 0.0)
			var size := Vector3(WALL_T, h, maxf(span, 0.6))
			var decor := [_decor_box(c + Vector3(0.03 * (-1 if side == 2 else 1), 0, 0) + Vector3((-1 if side == 2 else 1) * WALL_T * 0.5, 0, 0),
				Vector3(0.08, 0.2, size.z), Mat.TIMBER)]
			_add_piece(size, _box(c, size), Mat.PLASTER, "g%d_%d" % [side, k], floors + k, side, 0.0, decor)

	# Faldones del tejado partidos en tramos a lo largo de X.
	var slope_len := sqrt(run * run + rh * rh) + 0.2
	var ang := atan2(rh, run)
	var n := maxi(2, int(ceil(width / 3.2)))
	var seg := (width + overhang * 2.0) / n
	for s in [1.0, -1.0]:
		for j in n:
			var x := -hw - overhang + seg * (j + 0.5)
			var center := Vector3(x, top + rh * 0.5 + 0.15, s * run * 0.5)
			var b := Basis(Vector3.RIGHT, ang * s)
			var size := Vector3(seg + 0.04, 0.32, slope_len)
			_add_piece(size, Transform3D(b, center), Mat.ROOF, "r%d_%d" % [int(s), j], floors + 3, 0 if s > 0 else 1, x)

	# Cumbrera y chimenea.
	var ridge_size := Vector3(width + overhang * 2.0, 0.3, 0.35)
	_add_piece(ridge_size, _box(Vector3(0, top + rh + 0.15, 0), ridge_size), Mat.TIMBER, "ridge", floors + 4, -1, 0.0)
	var cx := _rng.randf_range(-hw * 0.6, hw * 0.6)
	var ch_size := Vector3(0.9, rh * 0.6 + 1.4, 0.9)
	_add_piece(ch_size, _box(Vector3(cx, top + rh * 0.55 + ch_size.y * 0.35, -run * 0.3), ch_size),
		Mat.STONE, "chimney", floors + 5, 1, cx)


func _generate_tower_roof(top: float) -> void:
	# Campanario: aguja de 4 bloques que se estrechan.
	var base := maxf(width, depth) + 0.8
	for k in 4:
		var s := base * (1.0 - k * 0.24)
		var size := Vector3(s, 1.6, s)
		_add_piece(size, _box(Vector3(0, top + 0.8 + k * 1.6, 0), size), Mat.ROOF, "spire%d" % k, floors + k, -1, 0.0)


# ==========================================
# MALLA
# ==========================================

func _material(mat: int) -> StandardMaterial3D:
	var key := "%d_%s_%s" % [mat, plaster_color.to_html(), roof_color.to_html()]
	if _shared_materials.has(key):
		return _shared_materials[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.9
	match mat:
		Mat.STONE:
			m.albedo_color = Color(0.56, 0.54, 0.5)
		Mat.PLASTER:
			m.albedo_color = plaster_color
		Mat.TIMBER:
			m.albedo_color = Color(0.25, 0.16, 0.1)
		Mat.ROOF:
			m.albedo_color = roof_color
		Mat.WINDOW:
			m.albedo_color = Color(0.08, 0.09, 0.11)
			m.roughness = 0.35
	m.albedo_texture = _noise_texture()
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_shared_materials[key] = m
	return m


static var _noise_tex: Texture2D = null

static func _noise_texture() -> Texture2D:
	if _noise_tex != null:
		return _noise_tex
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	var g := Gradient.new()
	g.set_color(0, Color(0.78, 0.78, 0.78))
	g.set_color(1, Color(1.0, 1.0, 1.0))
	tex.color_ramp = g
	_noise_tex = tex
	return tex


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild_mesh.call_deferred()


func _rebuild_mesh() -> void:
	_rebuild_queued = false
	var tools: Dictionary = {}
	for piece in pieces:
		if not bool(piece["alive"]):
			continue
		_append_box(tools, int(piece["mat"]), piece["xform"], piece["size"])
		# Los adornos ya están en coordenadas de la casa.
		for d in piece["decor"]:
			_append_box(tools, int(d["mat"]), d["xform"], d["size"])
	var mesh := ArrayMesh.new()
	for mat in tools.keys():
		var st: SurfaceTool = tools[mat]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _material(int(mat)))
	_mesh_instance.mesh = mesh


const _FACES := [
	[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
	[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
	[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
	[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
	[Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)],
	[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
]


static func append_box_to(st: SurfaceTool, xform: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	for face in _FACES:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var c := n * h
		var du := u * h
		var dv := v * h
		var corners := [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		var wn := (xform.basis * n).normalized()
		var su := absf(u.dot(size))
		var sv := absf(v.dot(size))
		var uvs := [Vector2(0, sv), Vector2(0, 0), Vector2(su, 0), Vector2(su, sv)]
		# Godot toma como cara frontal el orden horario: (0,2,1) visto desde fuera.
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(wn)
			st.set_uv(uvs[idx])
			st.add_vertex(xform * corners[idx])


func _append_box(tools: Dictionary, mat: int, xform: Transform3D, size: Vector3) -> void:
	if not tools.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[mat] = st
	append_box_to(tools[mat], xform, size)


# ==========================================
# DAÑO
# ==========================================

## Arranca las piezas a menos de `radius` metros del punto (en coordenadas
## globales). `push` empuja los escombros (p. ej. la dirección del golpe).
## Devuelve cuántas piezas se rompieron.
func damage_at(global_point: Vector3, radius: float, push: Vector3 = Vector3.ZERO, strength: float = 1.0) -> int:
	if collapsed_down:
		return 0
	var local := to_local(global_point)
	var broken := 0
	for piece in pieces:
		if not bool(piece["alive"]):
			continue
		var xform: Transform3D = piece["xform"]
		var size: Vector3 = piece["size"]
		# Distancia del punto a la caja (en el espacio de la pieza).
		var p := xform.affine_inverse() * local
		var h := size * 0.5
		var q := Vector3(maxf(absf(p.x) - h.x, 0.0), maxf(absf(p.y) - h.y, 0.0), maxf(absf(p.z) - h.z, 0.0))
		if q.length() <= radius:
			_break_piece(piece, global_point, push, strength)
			broken += 1
	if broken == 0:
		return 0
	_drop_titan_hull()
	_play_hit_fx(global_point, radius)
	_settle_unsupported(global_point, push)
	if _should_collapse():
		collapse(global_point, push)
	else:
		_queue_rebuild()
	return broken


func _alive_ratio() -> float:
	var alive := 0.0
	for piece in pieces:
		if bool(piece["alive"]):
			var s: Vector3 = piece["size"]
			alive += s.x * s.y * s.z
	return alive / maxf(_total_volume, 0.001)


func _should_collapse() -> bool:
	if _alive_ratio() < collapse_ratio:
		return true
	# Planta baja destrozada: la casa ya no se tiene en pie.
	var ground := 0
	var ground_alive := 0
	for piece in pieces:
		if int(piece["floor"]) == 0:
			ground += 1
			if bool(piece["alive"]):
				ground_alive += 1
	return ground > 0 and float(ground_alive) / ground < 0.5


## Las piezas sin apoyo caen: muro sobre hueco, hastial sin muro debajo,
## tejado sin paredes en su lado, chimenea sin tejado.
func _settle_unsupported(from: Vector3, push: Vector3) -> void:
	var changed := true
	var guard := 0
	while changed and guard < 12:
		changed = false
		guard += 1
		for piece in pieces:
			if not bool(piece["alive"]) or _is_supported(piece):
				continue
			_break_piece(piece, from, push * 0.3, 0.4)
			changed = true


func _is_supported(piece: Dictionary) -> bool:
	var f := int(piece["floor"])
	var key := String(piece["key"])
	if f == 0:
		return true
	if key.begins_with("w"):
		# Muro: necesita la pieza de abajo (misma cara, misma posición).
		var below := "w%d_%d_" % [f - 1, int(piece["side"])]
		for other in pieces:
			if bool(other["alive"]) and String(other["key"]).begins_with(below) \
					and absf(float(other["slot"]) - float(piece["slot"])) < 0.6:
				return true
		return false
	if key.begins_with("g"):
		# Hastial: algún muro de la última planta en ese lado.
		return _count_alive_prefix("w%d_%d_" % [floors - 1, int(piece["side"])]) > 0
	if key.begins_with("r") or key == "ridge" or key.begins_with("spire"):
		# Tejado: al menos un muro de la última planta (delante o detrás).
		var front := _count_alive_prefix("w%d_0_" % (floors - 1))
		var back := _count_alive_prefix("w%d_1_" % (floors - 1))
		return front + back >= 2
	if key == "chimney":
		return _count_alive_prefix("r-1_") > 0
	return true


func _count_alive_prefix(prefix: String) -> int:
	var c := 0
	for piece in pieces:
		if bool(piece["alive"]) and String(piece["key"]).begins_with(prefix):
			c += 1
	return c


func _break_piece(piece: Dictionary, from: Vector3, push: Vector3, strength: float, spawn_debris: bool = true) -> void:
	piece["alive"] = false
	var shape: CollisionShape3D = piece["shape"]
	if is_instance_valid(shape):
		shape.queue_free()
	if spawn_debris:
		_spawn_debris(piece, from, push, strength)


## Derrumbe completo: todo lo que queda cae y deja un montón de cascotes.
func collapse(from: Vector3 = Vector3.INF, push: Vector3 = Vector3.ZERO) -> void:
	if collapsed_down:
		return
	collapsed_down = true
	_drop_titan_hull()
	if from == Vector3.INF:
		from = global_position + Vector3.UP * floors * floor_height * 0.5
	var spawned := 0
	# Las piezas grandes salen como escombros; el resto "se hace polvo".
	var alive: Array = []
	for piece in pieces:
		if bool(piece["alive"]):
			alive.append(piece)
	alive.shuffle()
	for piece in alive:
		_break_piece(piece, from, push * 0.4, 0.35, spawned < 26)
		spawned += 1
	_build_rubble_pile()
	_rebuild_mesh()
	var center := global_position + Vector3.UP * 2.0
	TitanFX.dust(get_tree(), center, maxf(width, depth) * 0.6, 30)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "impact_concrete", center, 4.0, 0.6, 0.05, 160.0)
		snd.call("play_3d", "stomp", center, 2.0, 0.55, 0.05, 160.0)
	collapsed.emit(self)


func _build_rubble_pile() -> void:
	# Montón bajo de cascotes, con colisión para que se pueda pisar.
	for k in 6:
		var s := Vector3(_rng.randf_range(2.0, width * 0.6), _rng.randf_range(0.6, 1.8), _rng.randf_range(2.0, depth * 0.6))
		var c := Vector3(_rng.randf_range(-width * 0.3, width * 0.3), s.y * 0.4, _rng.randf_range(-depth * 0.3, depth * 0.3))
		var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
		var mat := Mat.STONE if k % 2 == 0 else Mat.ROOF
		_add_piece(s, Transform3D(b, c), mat, "rubble%d" % k, 0)


func _spawn_debris(piece: Dictionary, from: Vector3, push: Vector3, strength: float) -> void:
	if not is_inside_tree():
		return
	var size: Vector3 = piece["size"]
	var gxf := global_transform * (piece["xform"] as Transform3D)
	# Los tramos largos se parten en dos para que caigan con más naturalidad.
	var parts: Array = [[gxf, size]]
	var longest := maxf(size.x, maxf(size.y, size.z))
	if longest > 3.0:
		var axis := Vector3.RIGHT if size.x == longest else (Vector3.UP if size.y == longest else Vector3.BACK)
		var half := size - axis * longest * 0.5
		var off := gxf.basis * (axis * longest * 0.25)
		parts = [[Transform3D(gxf.basis, gxf.origin - off), half], [Transform3D(gxf.basis, gxf.origin + off), half]]

	for part in parts:
		_trim_debris()
		var body := RigidBody3D.new()
		# Si cae al río, flota y la corriente se lo lleva (river_physics.gd).
		body.add_to_group("floats")
		body.collision_layer = 32
		body.collision_mask = 1 | 32
		body.mass = clampf(part[1].x * part[1].y * part[1].z * 0.6, 0.5, 30.0)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = part[1]
		cs.shape = bs
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		append_box_to(st, Transform3D.IDENTITY, part[1])
		var m := st.commit()
		m.surface_set_material(0, _material(int(piece["mat"])))
		mi.mesh = m
		body.add_child(mi)
		var root: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		root.add_child(body)
		body.global_transform = part[0]
		var away: Vector3 = part[0].origin - from
		away.y = maxf(away.y, 0.0)
		var dir := (away.normalized() if away.length_squared() > 0.01 else Vector3.UP) + push.normalized() * 0.8
		body.linear_velocity = dir.normalized() * _rng.randf_range(4.0, 11.0) * strength + Vector3.UP * _rng.randf_range(1.0, 4.0) * strength
		body.angular_velocity = Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
		_debris_alive.append(body)
		_schedule_debris_cleanup(body, DEBRIS_LIFETIME + _rng.randf_range(0.0, 3.0))


func _schedule_debris_cleanup(body: RigidBody3D, delay: float) -> void:
	# Temporizador hijo del escombro: si se borra antes, se va con él (sin
	# lambdas que apunten a nodos ya liberados).
	var t := Timer.new()
	t.one_shot = true
	t.wait_time = delay
	t.autostart = true
	body.add_child(t)
	t.timeout.connect(_shrink_debris.bind(body))


func _shrink_debris(b: RigidBody3D) -> void:
	if not is_instance_valid(b):
		return
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3.ONE * 0.05, 1.0)
	tw.tween_callback(_free_debris.bind(b))


func _free_debris(b: RigidBody3D) -> void:
	_debris_alive.erase(b)
	if is_instance_valid(b):
		b.queue_free()


## Limita los escombros con física: si hay demasiados, se borra el más viejo.
func _trim_debris() -> void:
	_debris_alive = _debris_alive.filter(func(b): return is_instance_valid(b))
	while _debris_alive.size() >= MAX_DEBRIS:
		var old = _debris_alive.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _play_hit_fx(point: Vector3, radius: float) -> void:
	TitanFX.dust(get_tree(), point, clampf(radius, 1.5, 4.0), 14)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "impact_concrete", point, 2.0, 0.8, 0.08, 120.0)
		snd.call("play_3d", "impact_wood", point, -2.0, 0.8, 0.08, 120.0)

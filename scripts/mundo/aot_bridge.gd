@tool
extends StaticBody3D
## Puente de piedra sobre el río, al estilo de los de Shiganshina/Trost:
## tres arcos, dos pilas con tajamar dentro del agua, pretiles, rampas de
## acceso y faroles. Una sola malla combinada (piedra + remates) y cajas de
## colisión para pisar, caminar, enganchar el ODM y que el agua pase debajo.
##
## Lo crea aot_town.gd alineado con la calle principal del pueblo.

const BOX := preload("res://scripts/mundo/aot_building.gd")

## Extremos del puente (X oeste/este) y Z del eje, en coordenadas globales.
@export var west_x: float = 30.0
@export var east_x: float = 84.0
@export var center_z: float = 45.0
## Eje del río y anchura del agua (para colocar pilas y arcos).
@export var river_x: float = 57.0
@export var water_half: float = 13.0
@export var water_y: float = -0.3
@export var bed_y: float = -2.8
## Altura del suelo en cada orilla.
@export var west_ground: float = 0.0
@export var east_ground: float = 0.0
@export var width: float = 9.0
@export var deck_clearance: float = 3.4

var _tools: Dictionary = {}
var _materials: Dictionary = {}


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if not Engine.is_editor_hint():
		add_to_group("aot_bridge")
	_build()


func _mat(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.92
	m.albedo_texture = BOX._noise_texture()
	m.uv1_scale = Vector3(0.3, 0.3, 0.3)
	match key:
		"stone":
			m.albedo_color = Color(0.6, 0.57, 0.52)
		"trim":
			m.albedo_color = Color(0.45, 0.42, 0.38)
		"iron":
			m.albedo_color = Color(0.12, 0.12, 0.13)
			m.roughness = 0.5
		"lamp":
			m.albedo_color = Color(1.0, 0.8, 0.45)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.7, 0.35)
			m.emission_energy_multiplier = 1.6
	_materials[key] = m
	return m


func _box(key: String, center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY, collide: bool = true) -> void:
	if not _tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = st
	var xf := Transform3D(basis, center)
	BOX.append_box_to(_tools[key], xf, size)
	if collide:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.transform = xf
		add_child(cs)


## Cuña inclinada (rampa) entre dos puntos del eje X a distinta altura.
func _slab(x0: float, y0: float, x1: float, y1: float, thickness: float, z: float, w: float, key: String) -> void:
	var dx := x1 - x0
	var dy := y1 - y0
	var length := sqrt(dx * dx + dy * dy)
	var angle := atan2(dy, dx)
	var b := Basis(Vector3.BACK, angle)
	var center := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z) + b * Vector3(0, -thickness * 0.5, 0)
	_box(key, center, Vector3(length + 0.05, thickness, w), b)


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_tools.clear()
	global_position = Vector3.ZERO

	var deck_y := maxf(maxf(west_ground, east_ground), water_y) + deck_clearance
	var span_w := river_x - water_half - 3.0
	var span_e := river_x + water_half + 3.0
	var hw := width * 0.5
	var z := center_z

	# Tablero plano sobre el agua y rampas hasta cada orilla.
	_slab(span_w, deck_y, span_e, deck_y, 0.9, z, width, "stone")
	_slab(west_x, west_ground + 0.05, span_w, deck_y, 0.9, z, width, "stone")
	_slab(span_e, deck_y, east_x, east_ground + 0.05, 0.9, z, width, "stone")

	# Pretiles a ambos lados (siguen las rampas) con remate más oscuro.
	for side: float in [-1.0, 1.0]:
		var pz := z + side * (hw - 0.3)
		for seg: Array in [[west_x, west_ground, span_w, deck_y], [span_w, deck_y, span_e, deck_y], [span_e, deck_y, east_x, east_ground]]:
			_slab(seg[0], seg[1] + 1.1, seg[2], seg[3] + 1.1, 1.1, pz, 0.5, "stone")
			_slab(seg[0], seg[1] + 1.3, seg[2], seg[3] + 1.3, 0.2, pz, 0.7, "trim")

	# Cornisa bajo el tablero (remate de piedra oscura).
	for side: float in [-1.0, 1.0]:
		_box("trim", Vector3((span_w + span_e) * 0.5, deck_y - 0.95, z + side * (hw + 0.1)),
			Vector3(span_e - span_w, 0.25, 0.35), Basis.IDENTITY, false)

	# Pilas con tajamar (proa en punta contra la corriente, que va hacia -Z).
	var piers := [river_x - water_half * 0.36, river_x + water_half * 0.36]
	var pier_bottom := bed_y - 0.5
	for px: float in piers:
		var h := deck_y - 0.9 - pier_bottom
		_box("stone", Vector3(px, pier_bottom + h * 0.5, z), Vector3(2.6, h, width + 0.6))
		for zz: float in [-1.0, 1.0]:
			var nose := Basis(Vector3.UP, PI * 0.25)
			_box("stone", Vector3(px, pier_bottom + (h - 1.2) * 0.5, z + zz * (hw + 0.6)),
				Vector3(1.85, h - 1.2, 1.85), nose)

	# Arcos: dovelas en semicírculo rebajado entre estribos y pilas.
	var supports: Array = [span_w] + piers + [span_e]
	for i in supports.size() - 1:
		var a: float = supports[i] + (1.3 if i > 0 else 0.0)
		var b: float = supports[i + 1] - (1.3 if i < supports.size() - 2 else 0.0)
		_arch(a, b, deck_y - 0.9, water_y + 0.4, z)

	# Estribos macizos en cada orilla.
	for ex: float in [span_w, span_e]:
		var ground := west_ground if ex == span_w else east_ground
		var h2 := deck_y - 0.9 - (ground - 1.5)
		_box("stone", Vector3(ex + (-1.6 if ex == span_w else 1.6), ground - 1.5 + h2 * 0.5, z), Vector3(3.2, h2, width + 0.8))

	# Faroles sobre las pilas.
	for px: float in piers:
		for side: float in [-1.0, 1.0]:
			var base := Vector3(px, deck_y + 1.4, z + side * (hw - 0.3))
			_box("iron", base + Vector3(0, 1.4, 0), Vector3(0.18, 2.8, 0.18), Basis.IDENTITY, false)
			_box("iron", base + Vector3(0, 2.9, 0), Vector3(0.6, 0.12, 0.6), Basis.IDENTITY, false)
			_box("lamp", base + Vector3(0, 3.25, 0), Vector3(0.42, 0.55, 0.42), Basis.IDENTITY, false)
			_box("iron", base + Vector3(0, 3.6, 0), Vector3(0.6, 0.12, 0.6), Basis.IDENTITY, false)

	var mesh := ArrayMesh.new()
	for key in _tools.keys():
		(_tools[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mat(String(key)))
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	add_child(mi)


## Arco de dovelas (sin colisión: el agua y los escombros pasan por debajo).
func _arch(x0: float, x1: float, top_y: float, spring_y: float, z: float) -> void:
	var cx := (x0 + x1) * 0.5
	var rx := (x1 - x0) * 0.5
	var ry := maxf(top_y - spring_y - 0.4, 1.0)
	var n := 11
	for k in n:
		var t0 := PI * float(k) / n
		var t1 := PI * float(k + 1) / n
		var p0 := Vector2(cx - cos(t0) * rx, spring_y + sin(t0) * ry)
		var p1 := Vector2(cx - cos(t1) * rx, spring_y + sin(t1) * ry)
		var mid := (p0 + p1) * 0.5
		var seg := p0.distance_to(p1)
		var ang := atan2(p1.y - p0.y, p1.x - p0.x)
		var b := Basis(Vector3.BACK, ang)
		# Dovela + relleno (enjuta) hasta el tablero.
		_box("trim", Vector3(mid.x, mid.y, z), Vector3(seg + 0.08, 0.7, width + 0.1), b, false)
		var fill_h := top_y - mid.y
		if fill_h > 0.4:
			_box("stone", Vector3(mid.x, mid.y + fill_h * 0.5 + 0.3, z), Vector3(seg + 0.1, fill_h - 0.2, width - 0.2), Basis.IDENTITY, false)

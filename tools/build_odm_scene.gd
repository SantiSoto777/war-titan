extends SceneTree
## Crea scenes/personajes/equipo_odm.tscn: el equipo de maniobras hecho con
## piezas 3D editables (cinturón, unidad central con carretes, cajas de espadas
## con sus bombonas de gas y correas de los muslos). Después se puede retocar
## a mano en el editor. Ejecutar una vez:
##   godot --headless --path . -s res://tools/build_odm_scene.gd

const OUT := "res://scenes/personajes/equipo_odm.tscn"
const SCRIPT := preload("res://scripts/personajes/odm_gear.gd")

var _root: Node3D


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "EquipoODM"
	_root.set_script(SCRIPT)
	var steel := _mat(Color(0.62, 0.64, 0.68), 0.85, 0.3)
	var dark := _mat(Color(0.16, 0.16, 0.18), 0.6, 0.45)
	var leather := _mat(Color(0.3, 0.19, 0.11), 0.0, 0.8)
	var brass := _mat(Color(0.72, 0.56, 0.3), 0.8, 0.35)

	# --- CADERA (ejes del hueso Hips: Y arriba, Z hacia delante, -Z espalda) ---
	var hips := _group("Cadera")
	var belt := _mesh(hips, "Cinturon", _torus(0.165, 0.185), leather)
	belt.position = Vector3(0, 0.02, 0)
	belt.scale = Vector3(1.0, 1.6, 0.78)
	var unit := _mesh(hips, "Unidad", _box(Vector3(0.17, 0.11, 0.07)), dark)
	unit.position = Vector3(0, 0.0, -0.165)
	var plate := _mesh(unit, "Placa", _box(Vector3(0.13, 0.08, 0.015)), steel)
	plate.position = Vector3(0, 0, -0.04)
	for side: float in [-1.0, 1.0]:
		var reel := _mesh(unit, "Carrete_" + ("L" if side > 0 else "R"), _cyl(0.048, 0.05), steel)
		reel.position = Vector3(side * 0.105, 0.0, 0.0)
		reel.rotation = Vector3(PI * 0.5, 0, 0)
		var hub := _mesh(reel, "Eje", _cyl(0.018, 0.062), brass)
		hub.position = Vector3.ZERO
		# Caja de espadas a cada lado, inclinada hacia atrás y abajo.
		var box_holder := Node3D.new()
		box_holder.name = "Lado_" + ("L" if side > 0 else "R")
		hips.add_child(box_holder)
		box_holder.position = Vector3(side * 0.205, -0.1, -0.05)
		box_holder.rotation = Vector3(-0.38, side * 0.08, 0)
		var scab := _mesh(box_holder, "CajaEspadas", _box(Vector3(0.075, 0.13, 0.44)), steel)
		scab.position = Vector3(0, 0, -0.12)
		var rim := _mesh(scab, "Borde", _box(Vector3(0.08, 0.135, 0.03)), dark)
		rim.position = Vector3(0, 0, 0.21)
		for k in 3:
			var slot := _mesh(scab, "Ranura%d" % k, _box(Vector3(0.078, 0.008, 0.36)), dark)
			slot.position = Vector3(0, -0.04 + k * 0.04, -0.01)
		# Bombona de gas encima de la caja.
		var tank := _mesh(box_holder, "Bombona", _cyl(0.034, 0.36), steel)
		tank.position = Vector3(0, 0.1, -0.13)
		tank.rotation = Vector3(PI * 0.5, 0, 0)
		var cap := _mesh(tank, "Tapa", _sphere(0.034), brass)
		cap.position = Vector3(0, 0.18, 0)
		var valve := _mesh(tank, "Valvula", _cyl(0.012, 0.05), dark)
		valve.position = Vector3(0, -0.2, 0)
		# Tubo de la bombona a la unidad central.
		var hose := _mesh(box_holder, "Tubo", _cyl(0.009, 0.2), dark)
		hose.position = Vector3(-side * 0.08, 0.08, 0.02)
		hose.rotation = Vector3(0, 0, side * 1.2)
		# Correa del cinturón a la caja.
		var strap := _mesh(box_holder, "Correa", _box(Vector3(0.02, 0.16, 0.035)), leather)
		strap.position = Vector3(0, 0.12, 0.04)

	# --- MUSLOS (ejes del hueso UpLeg: Y baja por la pierna) ---
	for pair: Array in [["Muslo_L", 1.0], ["Muslo_R", -1.0]]:
		var g := _group(String(pair[0]))
		for k in 2:
			var band := _mesh(g, "Correa%d" % k, _torus(0.078, 0.092), leather)
			band.position = Vector3(0, 0.12 + k * 0.16, 0)
			band.scale = Vector3(1.0, 0.6, 1.0)
		var buckle := _mesh(g, "Hebilla", _box(Vector3(0.03, 0.03, 0.012)), brass)
		buckle.position = Vector3(0, 0.12, 0.09)

	_set_owner(_root, _root)
	var ps := PackedScene.new()
	var err := ps.pack(_root)
	if err == OK:
		err = ResourceSaver.save(ps, OUT)
	print("equipo ODM guardado en ", OUT, " (", error_string(err), ")")
	quit()


func _group(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_root.add_child(g)
	return g


func _set_owner(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_set_owner(c, owner)


func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _mesh(parent: Node, n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 20
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 32
	t.ring_segments = 8
	return t

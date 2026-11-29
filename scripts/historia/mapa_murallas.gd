extends Node3D
## Maqueta de las tres murallas (María, Rose y Sina) de la intro del año 845:
## escena scenes/historia/mapa_murallas.tscn, editable en el editor.
##
## - "Murallas/*": los tres anillos de piedra.
## - "ZonaPerdida": el anillo rojo de la Muralla María (parpadea).
## - "Titanes/*": las figuras rojas; al empezar avanzan hacia la Muralla Rose
##   (hasta `stop_radius`). Puedes mover, añadir o quitar figuras.
## - "Emblemas/*": los escudos sobre cada muralla.
## Si la escena está vacía (solo el script), se monta sola con build().

const AOT_UI := preload("res://scripts/ui/aot_theme.gd")

## Radio al que llegan las figuras rojas (justo fuera de la Muralla Rose).
@export var stop_radius := Vector2(18.8, 25.5)
## Segundos que tardan en avanzar.
@export var march_time := Vector2(5.0, 8.0)


func _ready() -> void:
	if get_child_count() == 0:
		build()
	if not Engine.is_editor_hint():
		animate()


func _flat_mat(c: Color, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if emissive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _ring(radius: float, height: float, thick: float, mat: Material, parent: Node3D, n: String) -> void:
	var outer := CSGCylinder3D.new()
	outer.name = n
	outer.radius = radius
	outer.height = height
	outer.sides = 64
	outer.material = mat
	var inner := CSGCylinder3D.new()
	inner.name = "Hueco"
	inner.radius = radius - thick
	inner.height = height * 2.0
	inner.sides = 64
	inner.operation = CSGShape3D.OPERATION_SUBTRACTION
	outer.add_child(inner)
	outer.position.y = height * 0.5
	parent.add_child(outer)


func _sub(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	add_child(g)
	return g


func build() -> void:
	var base := MeshInstance3D.new()
	base.name = "Terreno"
	var bm := CylinderMesh.new()
	bm.top_radius = 34.0
	bm.bottom_radius = 34.0
	bm.height = 0.6
	bm.radial_segments = 64
	bm.material = _flat_mat(Color(0.32, 0.33, 0.27))
	base.mesh = bm
	add_child(base)
	var under := MeshInstance3D.new()
	under.name = "Fondo"
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	pm.material = _flat_mat(Color(0.08, 0.06, 0.05), true)
	under.mesh = pm
	under.position.y = -0.4
	add_child(under)
	var walls := _sub("Murallas")
	var stone := _flat_mat(Color(0.62, 0.58, 0.52))
	_ring(27.0, 2.4, 0.9, stone, walls, "Maria")
	_ring(18.0, 2.4, 0.9, stone, walls, "Rose")
	_ring(9.5, 2.4, 0.9, stone, walls, "Sina")
	var lost := CSGCylinder3D.new()
	lost.name = "ZonaPerdida"
	lost.radius = 26.0
	lost.height = 0.12
	lost.sides = 64
	lost.material = _flat_mat(Color(0.85, 0.08, 0.06, 0.45), true)
	var hole := CSGCylinder3D.new()
	hole.name = "Hueco"
	hole.radius = 18.2
	hole.height = 1.0
	hole.sides = 64
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	lost.add_child(hole)
	lost.position.y = 0.45
	add_child(lost)
	var titans := _sub("Titanes")
	var red := _flat_mat(Color(0.9, 0.12, 0.1), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 845
	for i in 46:
		var cap := MeshInstance3D.new()
		cap.name = "Titan%02d" % i
		var cm := CapsuleMesh.new()
		cm.radius = 0.28
		cm.height = rng.randf_range(1.0, 2.0)
		cm.material = red
		cap.mesh = cm
		var a := rng.randf() * TAU
		var r0 := rng.randf_range(29.0, 40.0)
		cap.position = Vector3(cos(a) * r0, cm.height * 0.5 + 0.3, sin(a) * r0)
		titans.add_child(cap)
	var emblems := _sub("Emblemas")
	var em := AOT_UI.tex("emblem")
	if em != null:
		for pair: Array in [["Maria", 27.0, 0.6], ["Rose", 18.0, 2.4], ["Sina", 9.5, 4.2]]:
			var sp := Sprite3D.new()
			sp.name = String(pair[0])
			sp.texture = em
			sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sp.pixel_size = 0.022
			sp.shaded = false
			var r2 := float(pair[1])
			var ang := float(pair[2])
			sp.position = Vector3(cos(ang) * r2, 6.5, sin(ang) * r2)
			emblems.add_child(sp)


## Parpadeo de la zona perdida y avance de los titanes hacia la Muralla Rose.
func animate() -> void:
	var lost := get_node_or_null("ZonaPerdida") as CSGCylinder3D
	if lost != null and lost.material is StandardMaterial3D:
		var mat := (lost.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		lost.material = mat
		var pulse := create_tween().set_loops(6)
		pulse.tween_property(mat, "albedo_color:a", 0.75, 0.6)
		pulse.tween_property(mat, "albedo_color:a", 0.3, 0.6)
	var titans := get_node_or_null("Titanes")
	if titans == null:
		return
	for c in titans.get_children():
		var cap := c as Node3D
		if cap == null:
			continue
		var flat := Vector2(cap.position.x, cap.position.z)
		if flat.length() < 0.01:
			continue
		var r1 := randf_range(stop_radius.x, stop_radius.y)
		var dest := flat.normalized() * r1
		var tw := create_tween()
		tw.tween_interval(randf_range(0.0, 2.0))
		tw.tween_property(cap, "position", Vector3(dest.x, cap.position.y, dest.y), randf_range(march_time.x, march_time.y))

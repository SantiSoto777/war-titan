@tool
extends Node3D
## Espada antititán construida con mallas nativas; no depende de un modelo importado.

const BLADE_STATIONS := [
	[0.205, 0.066, 0.014],
	[0.285, 0.066, 0.014],
	[0.955, 0.066, 0.012],
	[1.135, 0.066, 0.012],
	[1.205, 0.052, 0.010],
	[1.235, 0.052, 0.009],
]

var _built := false


func _ready() -> void:
	_build_sword()


func _build_sword() -> void:
	if _built or get_node_or_null("Blade") != null:
		return
	_built = true

	var blade_material := _material(Color(0.66, 0.76, 0.83), 0.88, 0.23)
	var edge_material := _material(Color(0.88, 0.93, 0.97), 0.92, 0.18)
	var dark_steel := _material(Color(0.15, 0.20, 0.24), 0.78, 0.34)
	var grip_material := _material(Color(0.075, 0.065, 0.055), 0.08, 0.76)
	var panel_material := _grip_panel_material()
	var brass_material := _material(Color(0.43, 0.34, 0.22), 0.66, 0.36)

	_add_blade(blade_material, edge_material)
	# Empuñadura ancha y plana, con placas texturizadas como en la referencia.
	_add_box("GripCore", Vector3(0.086, 0.22, 0.066), Vector3(0.0, 0.063, 0.0), grip_material)
	_add_box("GripPanelFront", Vector3(0.063, 0.15, 0.004), Vector3(0.0, 0.06, 0.035), panel_material)
	_add_box("GripPanelBack", Vector3(0.063, 0.15, 0.004), Vector3(0.0, 0.06, -0.035), panel_material)
	_add_box("GripRailLeft", Vector3(0.01, 0.19, 0.072), Vector3(-0.047, 0.063, 0.0), dark_steel)
	_add_box("GripRailRight", Vector3(0.01, 0.19, 0.072), Vector3(0.047, 0.063, 0.0), dark_steel)
	_add_cylinder("PommelNeck", 0.035, 0.035, 0.028, Vector3(0.0, -0.062, 0.0), dark_steel)
	_add_box("Pommel", Vector3(0.105, 0.035, 0.075), Vector3(0.0, -0.091, 0.0), dark_steel)

	# Bloque de cierre y guarda compacta entre el mango y la hoja.
	_add_box("BladeReceiver", Vector3(0.142, 0.112, 0.082), Vector3(0.0, 0.185, 0.0), dark_steel)
	_add_box("ReceiverPlateFront", Vector3(0.106, 0.069, 0.004), Vector3(0.0, 0.188, 0.042), blade_material)
	_add_box("ReceiverPlateBack", Vector3(0.106, 0.069, 0.004), Vector3(0.0, 0.188, -0.042), blade_material)
	_add_box("Crossguard", Vector3(0.18, 0.024, 0.047), Vector3(0.0, 0.207, 0.0), brass_material)
	_add_box("GuardWingLeft", Vector3(0.045, 0.025, 0.052), Vector3(-0.105, 0.198, 0.0), dark_steel, Vector3(0.0, 0.0, -16.0))
	_add_box("GuardWingRight", Vector3(0.045, 0.025, 0.052), Vector3(0.105, 0.198, 0.0), dark_steel, Vector3(0.0, 0.0, 16.0))
	_add_box("BladeLatchLeft", Vector3(0.009, 0.047, 0.005), Vector3(-0.026, 0.269, 0.045), brass_material)
	_add_box("BladeLatchRight", Vector3(0.009, 0.047, 0.005), Vector3(0.026, 0.269, 0.045), brass_material)
	_add_box("ReceiverPinLeft", Vector3(0.012, 0.012, 0.005), Vector3(-0.042, 0.188, 0.047), brass_material)
	_add_box("ReceiverPinRight", Vector3(0.012, 0.012, 0.005), Vector3(0.042, 0.188, 0.047), brass_material)

	# Relieve el panel de cuero con un tramado cruzado fino.
	for i in 8:
		var y := -0.005 + float(i) * 0.018
		_add_box("GripStitchA_%02d" % i, Vector3(0.067, 0.003, 0.001), Vector3(0.0, y, 0.038), grip_material, Vector3(0.0, 0.0, 28.0))
		_add_box("GripStitchB_%02d" % i, Vector3(0.067, 0.003, 0.001), Vector3(0.0, y, 0.038), grip_material, Vector3(0.0, 0.0, -28.0))
	_combine_geometry()


func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = metal
	result.roughness = rough
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result


func _grip_panel_material() -> StandardMaterial3D:
	var panel := _material(Color(0.33, 0.255, 0.17), 0.12, 0.84)
	var pattern := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var crosshatch := posmod(x + y, 8) < 2 or posmod(x - y + 16, 8) < 2
			pattern.set_pixel(x, y, Color(0.22, 0.17, 0.11) if crosshatch else Color(0.76, 0.62, 0.43))
	panel.albedo_texture = ImageTexture.create_from_image(pattern)
	panel.uv1_scale = Vector3(2.0, 5.0, 1.0)
	return panel


func _add_blade(material: Material, edge_material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	for station: Array in BLADE_STATIONS:
		var y: float = station[0]
		var width: float = station[1]
		var thickness: float = station[2]
		var half_width := width * 0.5
		var half_thickness := thickness * 0.5
		var bevel := minf(thickness * 0.72, width * 0.16)
		rings.append([
			Vector3(-half_width, y, 0.0),
			Vector3(-half_width + bevel, y, -half_thickness),
			Vector3(half_width - bevel, y, -half_thickness),
			Vector3(half_width, y, 0.0),
			Vector3(half_width - bevel, y, half_thickness),
			Vector3(-half_width + bevel, y, half_thickness),
		])

	for ring_index in rings.size() - 1:
		for point_index in 6:
			var next_point := (point_index + 1) % 6
			_add_quad(st, rings[ring_index][point_index], rings[ring_index + 1][point_index], rings[ring_index + 1][next_point], rings[ring_index][next_point])
	for point_index in range(1, 5):
		_add_triangle(st, rings[0][0], rings[0][point_index], rings[0][point_index + 1])
		var tip_ring: Array = rings[rings.size() - 1]
		_add_triangle(st, tip_ring[0], tip_ring[point_index], tip_ring[point_index + 1])

	var blade := MeshInstance3D.new()
	blade.name = "Blade"
	blade.mesh = st.commit()
	blade.material_override = material
	add_child(blade)

	# Filo luminoso estrecho en ambos cantos para marcar el bisel.
	for side in [-1.0, 1.0]:
		_add_edge_strip(side, edge_material)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_add_triangle(st, a, b, c)
	_add_triangle(st, a, c, d)


func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	for point in [a, b, c]:
		st.set_normal(normal)
		st.add_vertex(point)


func _add_edge_strip(side: float, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLADE_STATIONS.size() - 1:
		var a: Array = BLADE_STATIONS[i]
		var b: Array = BLADE_STATIONS[i + 1]
		var x_a: float = side * float(a[1]) * 0.5
		var x_b: float = side * float(b[1]) * 0.5
		var inset := 0.0008
		var p0 := Vector3(x_a - side * inset, float(a[0]), 0.0002)
		var p1 := Vector3(x_b - side * inset, float(b[0]), 0.0002)
		var p2 := Vector3(x_b, float(b[0]), 0.0)
		var p3 := Vector3(x_a, float(a[0]), 0.0)
		_add_quad(st, p0, p1, p2, p3)
	var edge := MeshInstance3D.new()
	edge.name = "EdgeLeft" if side < 0.0 else "EdgeRight"
	edge.mesh = st.commit()
	edge.material_override = material
	add_child(edge)


func _add_box(node_name: String, size: Vector3, at: Vector3, material: Material, rotation_degrees: Vector3 = Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation_degrees = rotation_degrees
	add_child(instance)


func _add_cylinder(node_name: String, top: float, bottom: float, height: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)


func _add_sphere(node_name: String, radius: float, at: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)


func _combine_geometry() -> void:
	var blade_parts: Array[MeshInstance3D] = []
	var hilt_parts: Array[MeshInstance3D] = []
	for child in get_children():
		if not child is MeshInstance3D:
			continue
		var instance := child as MeshInstance3D
		if instance.name == "Blade" or instance.name.begins_with("Edge"):
			blade_parts.append(instance)
		else:
			hilt_parts.append(instance)
	_merge_part_group(blade_parts, "Blade")
	_merge_part_group(hilt_parts, "Hilt")


func _merge_part_group(parts: Array[MeshInstance3D], merged_name: String) -> void:
	if parts.is_empty():
		return
	var grouped_tools: Dictionary = {}
	for part in parts:
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var material := part.material_override
			if material == null:
				material = part.mesh.surface_get_material(surface)
			var material_id := material.get_instance_id() if material != null else 0
			if not grouped_tools.has(material_id):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				if material != null:
					tool.set_material(material)
				grouped_tools[material_id] = tool
			var tool: SurfaceTool = grouped_tools[material_id]
			tool.append_from(part.mesh, surface, part.transform)

	var merged := ArrayMesh.new()
	for tool_value in grouped_tools.values():
		var tool := tool_value as SurfaceTool
		tool.commit(merged)
	for part in parts:
		remove_child(part)
		part.free()
	var instance := MeshInstance3D.new()
	instance.name = merged_name
	instance.mesh = merged
	add_child(instance)


## La hoja parte del pomo y apunta por el eje +Y; se alinea con los dedos.
static func hand_alignment() -> Basis:
	var to_minus_x := Basis(Quaternion(Vector3.UP, Vector3.LEFT))
	return Basis(Vector3(0.0, -1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)) * to_minus_x


static func grip_point() -> Vector3:
	return Vector3(0.0, 0.063, 0.0)

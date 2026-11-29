@tool
extends MeshInstance3D
## Río generado con el shading de Waterways.
##
## El plugin Waterways original es C#/.NET y este proyecto usa Godot 4.2.2 sin
## soporte .NET, así que no se puede activar su EditorPlugin. Se reutilizan sus
## texturas y su shader de río (copiados a assets/shaders/waterways) y se genera
## la cinta con GDScript, siguiendo exactamente la traza del cauce del terreno.

const WATER_SHADER: Shader = preload("res://assets/shaders/waterways/waterways_river.gdshader")
## Las texturas se leen de la carpeta extraída original de Waterways, que ya
## tiene sus .import y sus .ctex generados. Así no dependemos de una reimportación.
const FLOW_NOISE: Texture2D = preload("res://addons/waterways_net/Textures/flow_offset_noise.png")
const FOAM_NOISE: Texture2D = preload("res://addons/waterways_net/Textures/foam_noise.png")
const NORMAL_BUMP: Texture2D = preload("res://addons/waterways_net/Textures/water_normal_bump.png")

@export_group("Trazado (se sincroniza con el terreno)")
@export var terrain_path: NodePath = ^"../Terrain"
@export var river_north: Vector2 = Vector2(70.0, 200.0)
@export var river_south: Vector2 = Vector2(6.0, -290.0)
@export var river_meander: float = 9.0
@export var river_width: float = 26.0

@export_group("Lámina")
@export var width_extra: float = 8.0
@export var surface_y: float = -0.30
@export var north_z: float = 270.0
@export var south_z: float = -315.0
@export_range(8, 1024, 1) var segments: int = 256
@export var build_in_editor: bool = true

@export_group("Waterways")
@export var flow_speed: float = 0.65
@export var roughness: float = 0.18
@export var foam_amount: float = 1.6
@export var edge_fade: float = 0.22

var _built: bool = false


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	_build_mesh()


func _sync_with_terrain() -> void:
	var terrain := get_node_or_null(terrain_path)
	if terrain == null:
		return
	var north = terrain.get("river_north")
	var south = terrain.get("river_south")
	var meander = terrain.get("river_meander")
	var river_width_value = terrain.get("river_width")
	if north is Vector2:
		river_north = north
	if south is Vector2:
		river_south = south
	if meander is float:
		river_meander = meander
	if river_width_value is float:
		river_width = river_width_value


func _axis_x(wz: float) -> float:
	var terrain := get_node_or_null(terrain_path)
	if terrain != null and terrain.has_method("river_axis_x"):
		return terrain.river_axis_x(wz)
	var t := clampf((river_north.y - wz) / (river_north.y - river_south.y), 0.0, 1.0)
	return lerpf(river_north.x, river_south.x, t) + sin(t * PI) * river_meander


func _build_mesh() -> void:
	if _built:
		return
	_built = true
	_sync_with_terrain()

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var tangents := PackedFloat32Array()
	var indices := PackedInt32Array()

	var half_width := (river_width + width_extra) * 0.5
	var length := absf(north_z - south_z)
	var v := 0.0
	var prev_center := Vector3(_axis_x(north_z), surface_y, north_z)

	for i in segments + 1:
		var t := float(i) / float(segments)
		var z := lerpf(north_z, south_z, t)
		var cx := _axis_x(z)
		var center := Vector3(cx, surface_y, z)
		if i > 0:
			v += center.distance_to(prev_center) / 12.0
		prev_center = center

		# UV principal: la textura de flujo se repite por metros recorridos.
		# UV2: coordenadas 0..1 que espera el shader de Waterways para el flowmap.
		verts.append(Vector3(cx - half_width, surface_y, z))
		verts.append(Vector3(cx + half_width, surface_y, z))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, v))
		uvs.append(Vector2(1.0, v))
		uv2s.append(Vector2(0.0, t))
		uv2s.append(Vector2(1.0, t))
		tangents.append_array([1.0, 0.0, 0.0, 1.0])
		tangents.append_array([1.0, 0.0, 0.0, 1.0])

	for i in segments:
		var a := i * 2
		var b := a + 1
		var c := a + 2
		var d := a + 3
		indices.append_array([a, c, b, b, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("normal_bump_texture", NORMAL_BUMP)
	material.set_shader_parameter("i_texture_foam_noise", FOAM_NOISE)
	material.set_shader_parameter("i_flowmap", FLOW_NOISE)
	material.set_shader_parameter("i_distmap", FLOW_NOISE)
	material.set_shader_parameter("i_valid_flowmap", false)
	material.set_shader_parameter("i_uv2_sides", 2)
	material.set_shader_parameter("normal_scale", 1.1)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("edge_fade", edge_fade)
	material.set_shader_parameter("flow_speed", flow_speed)
	material.set_shader_parameter("foam_amount", foam_amount)
	mesh.surface_set_material(0, material)

	self.mesh = mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("[River] cinta Waterways de %.0f m, anchura %.1f m, segmentos %d" % [
		length, river_width + width_extra, segments])

@tool
extends MeshInstance3D
## Lámina de agua del río, generada como una cinta que baja de norte a sur.
##
## Toma la traza y la anchura del [HTerrain] hermano (`river_axis_x`), así el
## agua siempre coincide con el cauce que excava `world_terrain.gd`. La cinta es
## algo más ancha que la lámina visible para que se meta bajo la ribera.

const WATER_SHADER: Shader = preload("res://assets/shaders/lake_water.gdshader")

@export_group("Trazado (se sincroniza con el terreno)")
@export var terrain_path: NodePath = ^"../Terrain"
## Punto de entrada del río, al norte de la muralla (X, Z).
@export var river_north: Vector2 = Vector2(70.0, 200.0)
## Punto de salida, bajo la puerta sur (X, Z).
@export var river_south: Vector2 = Vector2(6.0, -290.0)
## Curvatura lateral máxima del eje, en metros.
@export var river_meander: float = 9.0
## Anchura del cauce en la lámina de agua.
@export var river_width: float = 26.0

@export_group("Lámina")
## Anchura total de la cinta (algo mayor que el cauce para tapar las juntas).
@export var width_extra: float = 8.0
## Altura de la superficie del agua.
@export var surface_y: float = -0.30
## Extremo norte de la cinta (fuera del mapa, más allá de la muralla).
@export var north_z: float = 270.0
## Extremo sur de la cinta (más allá de la puerta sur, fuera del mapa).
@export var south_z: float = -315.0
## Segmentos de la cinta. Más segmentos = curva más suave.
@export_range(8, 1024, 1) var segments: int = 256
## Si es true, la malla se genera también en el editor.
@export var build_in_editor: bool = true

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

		verts.append(Vector3(cx - half_width, surface_y, z))
		verts.append(Vector3(cx + half_width, surface_y, z))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		uvs.append(Vector2(0.0, v))
		uvs.append(Vector2(1.0, v))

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
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	mesh.surface_set_material(0, material)

	self.mesh = mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	print("[River] cinta de %.0f m, anchura %.1f m, segmentos %d" % [length, river_width + width_extra, segments])

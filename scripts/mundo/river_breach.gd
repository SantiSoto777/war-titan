@tool
extends Node3D
## Abre un arco en la muralla por donde pasa el río.
##
## La muralla es una malla cerrada con cimentación, así que el agua chocaría
## contra ella. Este nodo recorta los triángulos que caen dentro del cauce y por
## debajo de un perfil de arco, dejando la muralla en pie por encima del río.
##
## Debe ser hijo del nodo de la muralla: su [_ready] corre antes que el del
## padre, y [CollisionGenerator] genera la colisión después (con `call_deferred`),
## de modo que la colisión también queda abierta.

@export_group("Trazado (se sincroniza con el terreno)")
@export var terrain_path: NodePath = ^"../../Terrain"
@export var river_north: Vector2 = Vector2(70.0, 200.0)
@export var river_south: Vector2 = Vector2(6.0, -290.0)
@export var river_meander: float = 9.0

@export_group("Arco")
## Semianchura del hueco, en metros (el cauce mide 26 m).
@export var corridor_half_width: float = 17.0
## Altura del arco en el centro del cauce.
@export var arch_height: float = 11.0
## Margen en Z más allá de los extremos del río: la muralla y la puerta son
## más profundas que la traza, así que hay que recortarlas de lado a lado.
@export var z_margin: float = 16.0
## Si es true, el arco se abre también en el editor.
@export var build_in_editor: bool = true

var _cut_total: int = 0
var _seen_total: int = 0


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	_sync_with_terrain()
	_cut_wall()


func _sync_with_terrain() -> void:
	var terrain := get_node_or_null(terrain_path)
	if terrain == null:
		return
	var north = terrain.get("river_north")
	var south = terrain.get("river_south")
	var meander = terrain.get("river_meander")
	if north is Vector2:
		river_north = north
	if south is Vector2:
		river_south = south
	if meander is float:
		river_meander = meander


func _axis_x(wz: float) -> float:
	var t := clampf((river_north.y - wz) / (river_north.y - river_south.y), 0.0, 1.0)
	return lerpf(river_north.x, river_south.x, t) + sin(t * PI) * river_meander


func _arch_y(distance_from_axis: float) -> float:
	var k := clampf(distance_from_axis / corridor_half_width, 0.0, 1.0)
	return arch_height * sqrt(maxf(0.0, 1.0 - k * k))


func _cut_wall() -> void:
	var wall := get_parent()
	if wall == null:
		return

	_cut_total = 0
	_seen_total = 0
	for mesh_node in wall.find_children("*", "MeshInstance3D", true, false):
		_cut_mesh(mesh_node as MeshInstance3D)

	if _cut_total > 0:
		print("[RiverBreach] %s: %d de %d triángulos recortados para el arco del río" % [wall.name, _cut_total, _seen_total])


func _cut_mesh(mi: MeshInstance3D) -> void:
	if mi == null or mi.mesh == null:
		return
	if mi.has_meta(&"river_breach_done"):
		return

	# Descarta rápido las mallas que no tocan el cauce.
	var box := mi.global_transform * mi.get_aabb()
	if box.position.z > river_north.y + z_margin or box.end.z < river_south.y - z_margin:
		return
	if box.position.y > arch_height:
		return

	var transform := mi.global_transform
	var source := mi.mesh
	var result := ArrayMesh.new()
	var removed := 0
	var mesh_total := 0

	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(s))
			continue

		mesh_total += indices.size() / 3
		_seen_total += indices.size() / 3
		var kept := PackedInt32Array()
		kept.resize(indices.size())
		var written := 0
		var i := 0
		while i + 2 < indices.size():
			var a := verts[indices[i]]
			var b := verts[indices[i + 1]]
			var c := verts[indices[i + 2]]
			var world := transform * ((a + b + c) / 3.0)
			if _inside_breach(world):
				removed += 1
			else:
				kept[written] = indices[i]
				kept[written + 1] = indices[i + 1]
				kept[written + 2] = indices[i + 2]
				written += 3
			i += 3

		kept.resize(written)
		arrays[Mesh.ARRAY_INDEX] = kept
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(result.get_surface_count() - 1, source.surface_get_material(s))

	if removed <= 0:
		return

	if removed == mesh_total or removed > 1000:
		print("[RiverBreach] %s/%s: %d de %d triángulos" % [mi.get_parent().name, mi.name, removed, mesh_total])

	mi.mesh = result
	mi.set_meta(&"river_breach_done", true)
	_cut_total += removed


func _inside_breach(world: Vector3) -> bool:
	if world.z > river_north.y + z_margin or world.z < river_south.y - z_margin:
		return false
	var distance := absf(world.x - _axis_x(world.z))
	if distance >= corridor_half_width:
		return false
	return world.y < _arch_y(distance)

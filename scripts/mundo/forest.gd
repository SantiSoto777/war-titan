@tool
extends Node3D
## Bosque de árboles gigantes creado con el plugin Cosmo Tree Gen.
##
## Mezcla dos estilos del plugin: el fresno realista (`ash`) y una hoja ancha con
## ramas caídas (`broadleaf`, tipo sauce/roble). Los dos se escalan para superar
## la muralla (42 m) y quedar muy por encima de los titanes (unos 16 m), de modo
## que se pueda enganchar el ODM a sus troncos. Deja despejado el centro de juego,
## el cauce del río y el pie de la muralla.
##
## Los troncos se separan al menos `min_tree_distance` metros para que los titanes
## puedan caminar entre ellos sin quedarse trabados.
##
## Los nodos [CosmoTreeGen] se crean en tiempo de ejecución y no se guardan en
## la escena (no tienen owner), así que el .tscn sigue siendo ligero.

const TREE_PRESET: CosmoTreePreset = preload("res://addons/cosmo_tree_gen/presets/ash.tres")
## Segundo estilo: hoja ancha y ramas caídas (tipo sauce/roble), más ancho que el fresno.
const BROADLEAF_PRESET: CosmoTreePreset = preload("res://addons/cosmo_tree_gen/presets/broadleaf.tres")
## Altura del preset ash a escala 1, medida con get_meshes(0).
const ASH_BASE_HEIGHT: float = 11.19
## Altura del preset de hoja ancha a escala 1.
const BROADLEAF_BASE_HEIGHT: float = 13.5

@export_group("Bosque")
@export var forest_seed: int = 20261118
## Si es true, el bosque también se genera en el editor para poder verlo.
@export var build_in_editor: bool = true
## Número de grupos de árboles.
@export var clump_count: int = 34
## Árboles por grupo (se añade una variación aleatoria).
@export var trees_per_clump: int = 7
## Árboles sueltos entre los grupos.
@export var scattered_trees: int = 90
## Árboles en la fila que recorre la base de la muralla.
@export var wall_row_trees: int = 18
## Distancia mínima entre troncos, en metros. Con 18 m los titanes (unos 7 m de
## ancho con su cápsula) tienen pasillos de sobra y no se quedan trabados.
@export var min_tree_distance: float = 18.0
## Proporción de árboles de hoja ancha; el resto son fresnos.
@export_range(0.0, 1.0) var broadleaf_ratio: float = 0.4

@export_group("Tamaño")
## Escala mínima del fresno: ~47 m, por encima de la muralla (42.1 m).
@export var min_scale: float = 4.2
## Escala máxima del fresno: ~53.7 m.
@export var max_scale: float = 4.8
## Escala mínima de la hoja ancha: ~45.9 m.
@export var broadleaf_min_scale: float = 3.4
## Escala máxima de la hoja ancha: ~52.7 m.
@export var broadleaf_max_scale: float = 3.9

@export_group("Árboles gigantes (estilo AoT)")
## Bosque de Árboles Gigantes: troncos rectos enormes, sin ramas abajo y la
## copa solo en lo alto. Si se desactiva, vuelven los fresnos/hojas anchas.
@export var giant_trees: bool = true
## Escala de los gigantes (altura del tronco 6,8 x escala ≈ 75-90 m).
@export var giant_min_scale: float = 11.0
@export var giant_max_scale: float = 13.0
## Radio del tronco en la base, en unidades del árbol (x escala = metros).
@export var giant_trunk_radius: float = 0.36
## Parte del tronco sin ramas (0,55 = las ramas empiezan al 55 % de altura).
@export_range(0.2, 0.9) var giant_branch_start: float = 0.58
## Separación mínima entre gigantes (sus raíces son muy anchas).
@export var giant_min_distance: float = 26.0
## Tinte rojizo de la corteza.
@export var giant_bark_tint: Color = Color(0.82, 0.58, 0.46)

@export_group("Tronco")
## Multiplicador del radio del tronco del fresno respecto al preset ash.
@export var trunk_radius_scale: float = 1.55
## Multiplicador del radio del tronco de la hoja ancha (su base ya es más gruesa).
@export var broadleaf_trunk_radius_scale: float = 1.35
## Variación aleatoria del grosor del tronco (±).
@export var trunk_radius_variance: float = 0.15

@export_group("Zonas de plantación")
## Rectángulos (x, z, ancho, alto) donde se colocan los grupos.
@export var clump_areas: Array[Rect2] = [
	Rect2(-228.0, -92.0, 162.0, 258.0),
	Rect2(66.0, -92.0, 162.0, 258.0),
	Rect2(-66.0, -92.0, 132.0, 62.0),
	Rect2(-66.0, 120.0, 132.0, 44.0),
]

@export_group("Zonas a evitar")
## Centro del arco de la muralla (el mismo que el terreno).
@export var wall_center: Vector2 = Vector2(0.0, -312.0)
## Radio interior de la muralla.
@export var wall_radius: float = 478.0
## Traza del río (se sincroniza con el terreno).
@export var river_north: Vector2 = Vector2(70.0, 200.0)
@export var river_south: Vector2 = Vector2(6.0, -290.0)
@export var river_meander: float = 9.0
## Distancia mínima de los árboles al eje del río.
@export var river_clearance: float = 18.0
## Margen libre junto a la muralla.
@export var wall_clearance: float = 14.0
## Centro del área de juego que se deja sin árboles.
@export var play_center: Vector2 = Vector2(0.0, 62.0)
@export var play_radius: float = 58.0
## Zona de la mini ciudad: aquí tampoco se plantan árboles.
@export var city_center: Vector2 = Vector2(-120.0, 120.0)
@export var city_radius: float = 58.0
@export var city_clearance: float = 8.0
## Pueblo AoT al otro lado del río (scenes/aot_town.tscn): sin árboles.
@export var town_center: Vector2 = Vector2(145.0, 45.0)
@export var town_radius: float = 68.0

var _built: bool = false
var _rng := RandomNumberGenerator.new()
var _placed: Array[Vector2] = []
var _tree_index: int = 0
var _ash_count: int = 0
var _broadleaf_count: int = 0
var _tallest: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	_build_forest()


func _build_forest() -> void:
	if _built:
		return
	_built = true
	var started := Time.get_ticks_msec()

	_rng.seed = forest_seed
	_placed.clear()
	if giant_trees:
		min_tree_distance = maxf(min_tree_distance, giant_min_distance)
	_tree_index = 0
	_ash_count = 0
	_broadleaf_count = 0
	_tallest = 0.0
	_sync_with_terrain()

	for child in get_children():
		remove_child(child)
		child.queue_free()

	# Grupos de árboles. Cada grupo es de una sola especie, como en un bosque real.
	var clumps := 0
	var attempts := 0
	while clumps < clump_count and attempts < 2500:
		attempts += 1
		var area: Rect2 = clump_areas[_rng.randi_range(0, clump_areas.size() - 1)]
		var center := Vector2(
			area.position.x + _rng.randf() * area.size.x,
			area.position.y + _rng.randf() * area.size.y
		)
		if not _is_free(center, min_tree_distance):
			continue
		clumps += 1
		var species := 1 if _rng.randf() < broadleaf_ratio else 0
		var count := maxi(1, trees_per_clump + _rng.randi_range(-2, 2))
		for i in count:
			var ang := _rng.randf() * TAU
			var rad := sqrt(_rng.randf()) * 26.0
			var p := center + Vector2(cos(ang), sin(ang)) * rad
			if _is_free(p, min_tree_distance) and not _too_close(p, min_tree_distance):
				_place_tree(p, _rng.randf() * TAU, species)

	# Árboles sueltos.
	var scattered := 0
	attempts = 0
	while scattered < scattered_trees and attempts < 3500:
		attempts += 1
		var area: Rect2 = clump_areas[_rng.randi_range(0, clump_areas.size() - 1)]
		var p := Vector2(
			area.position.x + _rng.randf() * area.size.x,
			area.position.y + _rng.randf() * area.size.y
		)
		if _is_free(p, min_tree_distance) and not _too_close(p, min_tree_distance):
			_place_tree(p, _rng.randf() * TAU, 1 if _rng.randf() < broadleaf_ratio else 0)
			scattered += 1

	# Fila de árboles al pie de la muralla, entre el río y el muro.
	var half := deg_to_rad(27.0)
	for i in wall_row_trees:
		var t := (float(i) + 0.5) / float(wall_row_trees)
		var ang := lerpf(-half, half, t)
		# Pegada al muro: la franja entre la ribera y la muralla solo tiene ~16 m.
		# Los gigantes tienen raíces de ~10 m: se separan más del muro.
		var rad := wall_radius - (15.0 if giant_trees else 9.0) + _rng.randf_range(-1.0, 1.0)
		var dir := Vector2(sin(ang), cos(ang))
		var p := wall_center + dir * rad
		if _distance_to_river(p) > river_clearance and not _too_close(p, min_tree_distance):
			_place_tree(p, _rng.randf() * TAU, 1 if _rng.randf() < broadleaf_ratio else 0)

	print("[Forest] grupos=%d fresnos=%d hoja_ancha=%d total=%d altura_max=%.1f m en %d ms" % [
		clumps, _ash_count, _broadleaf_count, _placed.size(), _tallest,
		Time.get_ticks_msec() - started])


func _place_tree(p: Vector2, rotation: float, species: int = 0) -> void:
	if giant_trees:
		_place_giant_tree(p, rotation)
		return
	var is_broadleaf := species == 1
	var preset := BROADLEAF_PRESET if is_broadleaf else TREE_PRESET
	var base_height := BROADLEAF_BASE_HEIGHT if is_broadleaf else ASH_BASE_HEIGHT
	var thick_scale := broadleaf_trunk_radius_scale if is_broadleaf else trunk_radius_scale
	var tree_scale := _rng.randf_range(broadleaf_min_scale, broadleaf_max_scale) if is_broadleaf \
		else _rng.randf_range(min_scale, max_scale)

	var tree := CosmoTreeGen.new()
	tree.name = ("Broadleaf_%03d" if is_broadleaf else "Ash_%03d") % _tree_index
	_tree_index += 1
	if is_broadleaf:
		_broadleaf_count += 1
	else:
		_ash_count += 1

	# Parámetros del preset compartidos (materiales y texturas se reutilizan).
	# El tronco se copia por árbol para poder engordarlo sin tocar el preset.
	var trunk: CosmoTrunkParams = preset.trunk_params.duplicate()
	var thick := thick_scale * _rng.randf_range(
		1.0 - trunk_radius_variance, 1.0 + trunk_radius_variance)
	trunk.radius_bottom = preset.trunk_params.radius_bottom * thick
	trunk.radius_top = preset.trunk_params.radius_top * lerpf(1.0, thick, 0.7)
	trunk.flare = preset.trunk_params.flare * 1.15
	tree.trunk_params = trunk
	tree.branch_levels = preset.branch_levels
	tree.foliage_params = preset.foliage_params
	tree.trunk_material = preset.trunk_material
	tree.foliage_material = preset.foliage_material
	tree.texel_density = preset.texel_density
	tree.combine_trunk_and_foliage = preset.combine_trunk_and_foliage
	tree.flat_shading = preset.flat_shading
	tree.create_trunk = preset.create_trunk
	tree.create_foliage = preset.create_foliage
	tree.lod_trunk_share = preset.lod_trunk_share
	tree.noise_seed = _rng.randi()
	# Optimización para GPUs integradas: con calidad baja/media cada árbol trae
	# LODs (30-50 % y 10-20 % de los triángulos) que se activan por distancia.
	# Los 131 árboles sumaban 1,09 millones de triángulos a máximo detalle.
	var settings := get_node_or_null(^"/root/GameSettings")
	if settings != null and not Engine.is_editor_hint() and settings.has_method("forest_uses_lod"):
		tree.generate_lod = bool(settings.call("forest_uses_lod"))

	# Tronco sólido: el ODM se engancha a la capa 1 (máscara de gancho = 9).
	tree.collision_type = CosmoTreeGen.CollisionType.SIMPLE_CONVEX
	tree.collision_level = 0
	tree.collision_layer = 1
	tree.collision_mask = 0

	_tallest = maxf(_tallest, base_height * tree_scale)

	var basis := Basis(Vector3.UP, rotation).scaled(Vector3.ONE * tree_scale)
	tree.transform = Transform3D(basis, Vector3(p.x, _terrain_height(p.x, p.y) - 0.05, p.y))

	add_child(tree)
	_placed.append(p)


## Parámetros compartidos de los gigantes (se crean una vez).
var _giant_branches: Array[CosmoBranchLevel] = []
var _giant_foliage: CosmoFoliageParams = null
var _giant_bark: Material = null
const GIANT_TRUNK_HEIGHT: float = 6.8


func _giant_shared() -> void:
	if _giant_foliage != null:
		return
	# Ramas: el primer nivel arranca muy arriba y sale casi horizontal, como
	# en el Bosque de Árboles Gigantes (troncos limpios donde engancharse).
	for i in TREE_PRESET.branch_levels.size():
		var level := TREE_PRESET.branch_levels[i].duplicate() as CosmoBranchLevel
		if i == 0:
			level.count = 9
			level.start = giant_branch_start
			level.end = 0.97
			level.angle = 72.0
			level.length = 0.36
			level.up_force = 0.05
			level.gnarl = 0.2
		_giant_branches.append(level)
	_giant_foliage = TREE_PRESET.foliage_params.duplicate() as CosmoFoliageParams
	_giant_foliage.leaf_size = TREE_PRESET.foliage_params.leaf_size * 1.25
	var bark := TREE_PRESET.trunk_material.duplicate() as StandardMaterial3D
	if bark != null:
		bark.albedo_color = giant_bark_tint
		# El material original usa filtro "nearest": a escala x12 la corteza
		# se veía pixelada (cuadros tipo Minecraft).
		bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_giant_bark = bark
	else:
		_giant_bark = TREE_PRESET.trunk_material


func _place_giant_tree(p: Vector2, rotation: float) -> void:
	_giant_shared()
	var tree := CosmoTreeGen.new()
	tree.name = "Giant_%03d" % _tree_index
	_tree_index += 1
	_ash_count += 1

	var trunk: CosmoTrunkParams = TREE_PRESET.trunk_params.duplicate()
	trunk.height = GIANT_TRUNK_HEIGHT
	var thick := _rng.randf_range(1.0 - trunk_radius_variance, 1.0 + trunk_radius_variance)
	trunk.radius_bottom = giant_trunk_radius * thick
	trunk.radius_top = giant_trunk_radius * 0.3 * thick
	trunk.lean = 0.04
	trunk.wobble = 0.05
	# Contrafuertes: raíces anchas que se abren en la base.
	trunk.flare = 1.4
	trunk.flare_height = 0.12
	trunk.flare_lobes = 1.0
	tree.trunk_params = trunk
	tree.branch_levels = _giant_branches
	tree.foliage_params = _giant_foliage
	tree.trunk_material = _giant_bark
	tree.foliage_material = TREE_PRESET.foliage_material
	# La corteza se repite más (el árbol está escalado x12): más detalle por metro.
	tree.texel_density = TREE_PRESET.texel_density * 8.0
	tree.combine_trunk_and_foliage = TREE_PRESET.combine_trunk_and_foliage
	tree.flat_shading = TREE_PRESET.flat_shading
	tree.create_trunk = true
	tree.create_foliage = true
	tree.lod_trunk_share = 0.45
	tree.noise_seed = _rng.randi()
	var settings := get_node_or_null(^"/root/GameSettings")
	if settings != null and not Engine.is_editor_hint() and settings.has_method("forest_uses_lod"):
		tree.generate_lod = bool(settings.call("forest_uses_lod"))

	tree.collision_type = CosmoTreeGen.CollisionType.SIMPLE_CONVEX
	tree.collision_level = 0
	tree.collision_layer = 1
	tree.collision_mask = 0

	var tree_scale := _rng.randf_range(giant_min_scale, giant_max_scale)
	_tallest = maxf(_tallest, GIANT_TRUNK_HEIGHT * tree_scale)
	var basis := Basis(Vector3.UP, rotation).scaled(Vector3.ONE * tree_scale)
	tree.transform = Transform3D(basis, Vector3(p.x, _terrain_height(p.x, p.y) - 0.3, p.y))
	add_child(tree)
	_placed.append(p)


func _too_close(p: Vector2, distance: float) -> bool:
	for other in _placed:
		if p.distance_squared_to(other) < distance * distance:
			return true
	return false


func _is_free(p: Vector2, margin: float) -> bool:
	# Centro de juego (spawn y titanes).
	if p.distance_to(play_center) < play_radius + margin:
		return false
	# Mini ciudad (no se plantan árboles encima de los edificios).
	if p.distance_to(city_center) < city_radius + city_clearance + margin:
		return false
	# Pueblo AoT.
	if p.distance_to(town_center) < town_radius + margin * 0.5:
		return false
	# Cauce del río.
	if _distance_to_river(p) < river_clearance + margin:
		return false
	# Pie de la muralla.
	if p.distance_to(wall_center) > wall_radius - wall_clearance - margin:
		return false
	return true


func _sync_with_terrain() -> void:
	var terrain := get_node_or_null(^"../Terrain")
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


func _river_axis_x(wz: float) -> float:
	var t := clampf((river_north.y - wz) / (river_north.y - river_south.y), 0.0, 1.0)
	return lerpf(river_north.x, river_south.x, t) + sin(t * PI) * river_meander


func _distance_to_river(p: Vector2) -> float:
	return absf(p.x - _river_axis_x(p.y))


func _terrain_height(x: float, z: float) -> float:
	var terrain := get_node_or_null(^"../Terrain")
	if terrain == null or not terrain.has_method("world_to_map"):
		return 0.0
	var map_pos: Vector3 = terrain.world_to_map(Vector3(x, 0.0, z))
	return terrain.get_data().get_height_at(int(map_pos.x), int(map_pos.z))

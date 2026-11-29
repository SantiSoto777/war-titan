@tool
extends "res://addons/zylann.hterrain/hterrain.gd"
## Terreno del mundo generado con el plugin Heightmap Terrain (HTerrain).
##
## Genera una zona plana para la ciudad/los titanes, colinas alrededor y un río
## recto (con una leve curva) que entra por la muralla del fondo, cruza la
## ciudad de norte a sur y sale por la puerta sur. Las colinas se abren en un
## valle alrededor del cauce para que el río no quede en una trinchera.

const HTerrainDataScript = preload("res://addons/zylann.hterrain/hterrain_data.gd")
const HTerrainTextureSetScript = preload("res://addons/zylann.hterrain/hterrain_texture_set.gd")

const GRASS_ALBEDO: Texture2D = preload("res://assets/textures/Grass001_1K-JPG (1)/Grass001_1K-JPG_Color.jpg")

@export_group("Terreno")
## Resolución del heightmap (potencia de dos + 1).
@export var resolution: int = 513
## Metros por celda del heightmap. 1.25 cubre ±320 m, suficiente para que el
## río salga por la puerta sur (z ≈ −297) sin salirse del terreno.
@export var world_scale: float = 1.25
## Altura máxima de las colinas que rodean la zona de juego.
@export var hill_height: float = 26.0
@export var terrain_seed: int = 20261118
## Si es true, el terreno también se genera en el editor para poder verlo.
@export var build_in_editor: bool = true

@export_group("Zona de juego (plana)")
## Esquina mínima (X, Z) de la zona plana donde están la ciudad y los titanes.
@export var flat_min: Vector2 = Vector2(-232.0, -100.0)
## Esquina máxima (X, Z) de la zona plana.
@export var flat_max: Vector2 = Vector2(232.0, 178.0)
## Distancia sobre la que las colinas suben desde el borde de la zona plana.
@export var flat_falloff: float = 110.0

@export_group("Río")
## Desactivado en Trost (el distrito no tiene río; solo las colinas).
@export var river_enabled: bool = true
## Punto por el que el río entra en el mapa, al norte de la muralla (X, Z).
@export var river_north: Vector2 = Vector2(70.0, 200.0)
## Punto por el que sale, bajo la puerta sur (X, Z).
@export var river_south: Vector2 = Vector2(6.0, -290.0)
## Anchura del cauce en la lámina de agua.
@export var river_width: float = 26.0
## Anchura de la ribera que sube desde el agua hasta el terreno.
@export var river_bank: float = 6.0
## Profundidad máxima del cauce.
@export var river_depth: float = 2.8
## Curvatura lateral máxima del eje del río, en metros.
@export var river_meander: float = 9.0
## Radio del valle que se abre en las colinas a ambos lados del río.
@export var river_valley: float = 120.0

@export_group("Canal (Trost)")
## Canal recto este-oeste junto a la muralla (como el de Trost en el anime).
@export var canal_enabled: bool = false
@export var canal_z: float = -200.0
@export var canal_half_width: float = 8.0
@export var canal_x_min: float = -205.0
@export var canal_x_max: float = 205.0
@export var canal_depth: float = 3.2

var _built: bool = false


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	# En Trost (hay un TrostMap al lado) el canal y el valle sin río van siempre,
	# aunque la escena se guardara con una versión vieja de este script.
	if get_node_or_null(^"../TrostMap") != null:
		canal_enabled = true
		river_enabled = false
	_build_terrain()


func _build_terrain() -> void:
	if _built:
		return
	_built = true

	# Transformación del terreno: centrado en el origen y 1 metro por celda.
	centered = true
	map_scale = Vector3(world_scale, 1.0, world_scale)
	set("chunk_size", 32)
	set("collision_enabled", true)
	set("collision_layer", 1)
	set("collision_mask", 1)

	var n := resolution
	var data := HTerrainDataScript.new()
	data.resize(n)

	var hills_noise := FastNoiseLite.new()
	hills_noise.seed = terrain_seed
	hills_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hills_noise.frequency = 0.0045
	hills_noise.fractal_octaves = 4
	hills_noise.fractal_gain = 0.5

	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = terrain_seed + 7
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.frequency = 0.011
	ridge_noise.fractal_octaves = 3
	ridge_noise.fractal_gain = 0.55

	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var half := (n - 1) * 0.5

	for y in n:
		var wz := (float(y) - half) * world_scale
		for x in n:
			var wx := (float(x) - half) * world_scale
			var h := _sample_height(wx, wz, hills_noise, ridge_noise)
			bytes.encode_float((y * n + x) * 4, h)

	var height_image := Image.create_from_data(n, n, false, Image.FORMAT_RF, bytes)
	data.get_image(0).copy_from(height_image)
	data.notify_full_change()

	var texture_set := HTerrainTextureSetScript.new()
	var slot := texture_set.insert_slot(-1)
	texture_set.set_texture(slot, HTerrainTextureSetScript.TYPE_ALBEDO_BUMP, GRASS_ALBEDO)
	set_texture_set(texture_set)

	set_data(data)


## Altura (en metros) de un punto del mapa.
func _sample_height(wx: float, wz: float, hills_noise: FastNoiseLite, ridge_noise: FastNoiseLite) -> float:
	var h := 0.0
	var river_d := _distance_to_river(wx, wz) if river_enabled else 1.0e6

	# Colinas solo fuera de la zona plana de juego, y abiertas en un valle
	# alrededor del río para que el cauce no quede encajonado.
	var dx := maxf(maxf(flat_min.x - wx, wx - flat_max.x), 0.0)
	var dz := maxf(maxf(flat_min.y - wz, wz - flat_max.y), 0.0)
	var outside := sqrt(dx * dx + dz * dz)
	if outside > 0.0:
		var mask := smoothstep(0.0, flat_falloff, outside)
		var base := hills_noise.get_noise_2d(wx, wz) * 0.5 + 0.5
		var ridge := 1.0 - absf(ridge_noise.get_noise_2d(wx * 0.7, wz * 0.7))
		h = maxf(0.0, mask * hill_height * (base * 0.8 + ridge * 0.45 - 0.1))
		h *= smoothstep(0.0, river_valley, river_d)

	# Canal de Trost: zanja de paredes rectas (los muelles de piedra la tapan).
	if canal_enabled and wx > canal_x_min and wx < canal_x_max and absf(wz - canal_z) < canal_half_width + 0.6:
		return -canal_depth

	# Río: cauce excavado de norte a sur.
	var water_half := river_width * 0.5
	var bottom_half := water_half * 0.36
	if river_d < water_half + river_bank:
		var bed := 0.0
		if river_d <= bottom_half:
			bed = -river_depth
		elif river_d <= water_half:
			var t := (river_d - bottom_half) / maxf(water_half - bottom_half, 0.001)
			bed = lerpf(-river_depth, -0.45, smoothstep(0.0, 1.0, t))
		else:
			var t := (river_d - water_half) / maxf(river_bank, 0.001)
			bed = lerpf(-0.45, 0.0, smoothstep(0.0, 1.0, t))
		h += bed

	return h


## Coordenada X del eje del río para una Z dada. La usan el terreno, el agua,
## el bosque y el arco abierto en la muralla, así que debe ser la misma.
func river_axis_x(wz: float) -> float:
	var t := clampf((river_north.y - wz) / (river_north.y - river_south.y), 0.0, 1.0)
	return lerpf(river_north.x, river_south.x, t) + sin(t * PI) * river_meander


## Distancia de un punto (X, Z) al eje del río.
func _distance_to_river(wx: float, wz: float) -> float:
	return absf(wx - river_axis_x(wz))

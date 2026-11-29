@tool
extends Node3D
## Pueblo inspirado en los distritos de Attack on Titan (al otro lado del río):
## plaza empedrada con pozo y campanario, dos calles en cruz y filas de casas
## de piedra y entramado con tejados rojizos. Todas las casas son
## destructibles (scripts/aot_building.gd).
##
## Se genera por código al cargar (también en el editor para verlo), así que
## la escena guardada sigue siendo ligera.

const BUILDING_SCRIPT := preload("res://scripts/mundo/aot_building.gd")
const BRIDGE_SCRIPT := preload("res://scripts/mundo/aot_bridge.gd")

@export var town_center: Vector2 = Vector2(145.0, 45.0)
@export var town_radius: float = 62.0
@export var plaza_radius: float = 14.0
@export var street_width: float = 10.0
@export var town_seed: int = 845
@export var build_in_editor: bool = true
## Filas de casas a cada lado de las calles (separadas por callejones).
@export_range(1, 4) var rows: int = 3
## Plantas de las casas que dan a la calle principal (las de atrás, una menos).
@export var min_floors: int = 3
@export var max_floors: int = 6
## Plantas del campanario.
@export var tower_floors: int = 8
## Puente sobre el río (solo en el mapa arcade; Trost no tiene río).
@export var build_bridge: bool = true

const PLASTER_COLORS := [
	Color(0.88, 0.82, 0.70), Color(0.84, 0.76, 0.62), Color(0.90, 0.86, 0.78),
	Color(0.80, 0.70, 0.56), Color(0.86, 0.79, 0.66),
]
const ROOF_COLORS := [
	Color(0.52, 0.22, 0.15), Color(0.46, 0.2, 0.14), Color(0.58, 0.28, 0.18),
	Color(0.36, 0.3, 0.28), Color(0.5, 0.26, 0.2),
]

var _rng := RandomNumberGenerator.new()
var _rects: Array[Rect2] = []
var _built := false


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	_rng.seed = town_seed
	_rects.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var y0 := _terrain_height(town_center.x, town_center.y)
	_build_ground(y0)
	_build_well(y0)

	# Campanario en una esquina de la plaza.
	var tower_pos := town_center + Vector2(plaza_radius - 2.5, -(plaza_radius - 2.5))
	_place_building(tower_pos, 0.0, 6.0, 6.0, tower_floors, true)

	var count := 0
	var half := street_width * 0.5
	for arm in [Vector2.RIGHT, Vector2.LEFT, Vector2(0, 1), Vector2(0, -1)]:
		var side_dir := Vector2(-arm.y, arm.x)
		for side in [1.0, -1.0]:
			var s: Vector2 = side_dir * side
			# La fachada (+Z local) mira a la calle: hacia -s.
			var yaw := atan2(-s.x, -s.y)
			var dist := plaza_radius + 1.0
			while dist < town_radius - 5.0:
				var w := _rng.randf_range(7.5, 12.0)
				var along := dist + w * 0.5
				# Filas: la primera da a la calle; las siguientes, a callejones de
				# 3,6 m. Cuanto más lejos de la calle, algo más bajas y escasas.
				var offset := half + 0.6
				for r in rows:
					var d := _rng.randf_range(7.5, 10.5) if r == 0 else _rng.randf_range(7.0, 9.5)
					if r > 0 and _rng.randf() > 0.85 - r * 0.1:
						offset += d + 3.6
						continue
					var p: Vector2 = town_center + arm * along + s * (offset + d * 0.5)
					var top := maxi(min_floors, max_floors - r)
					var floors := _rng.randi_range(maxi(2, min_floors - r), top)
					if p.distance_to(town_center) < town_radius \
							and _place_building(p, yaw, w * (1.0 - r * 0.05), d, floors):
						count += 1
					offset += d + 3.6
				dist += w + _rng.randf_range(0.8, 2.0)

	if build_bridge:
		_build_bridge()

	if not Engine.is_editor_hint():
		print("[Town] pueblo AoT: %d casas + campanario%s en %s" % [count, " + puente" if build_bridge else "", town_center])


## Puente de piedra sobre el río, en la prolongación de la calle principal
## (eje este-oeste del pueblo), para cruzar desde la zona de juego.
func _build_bridge() -> void:
	var terrain := get_node_or_null(^"../Terrain")
	var z := town_center.y
	var river_x := 57.0
	var water_half := 13.0
	var bank := 6.0
	var depth := 2.8
	if terrain != null and terrain.has_method("river_axis_x"):
		river_x = float(terrain.call("river_axis_x", z))
		water_half = float(terrain.get("river_width")) * 0.5
		bank = float(terrain.get("river_bank"))
		depth = float(terrain.get("river_depth"))
	var river_node := get_node_or_null(^"../River")
	var water_y := -0.3
	if river_node != null and river_node.get("surface_y") is float:
		water_y = river_node.get("surface_y")
	var west_x := river_x - water_half - bank - 9.0
	var east_x := maxf(river_x + water_half + bank + 9.0, town_center.x - town_radius - 1.0)
	var bridge := StaticBody3D.new()
	bridge.set_script(BRIDGE_SCRIPT)
	bridge.name = "Puente"
	bridge.set("west_x", west_x)
	bridge.set("east_x", east_x)
	bridge.set("center_z", z)
	bridge.set("river_x", river_x)
	bridge.set("water_half", water_half)
	bridge.set("water_y", water_y)
	bridge.set("bed_y", -depth)
	bridge.set("west_ground", _terrain_height(west_x, z))
	bridge.set("east_ground", _terrain_height(east_x, z))
	bridge.set("width", street_width - 1.0)
	add_child(bridge)


func _place_building(p: Vector2, yaw: float, w: float, d: float, floors: int, tower: bool = false) -> bool:
	# Huella en planta (los giros son múltiplos de 90°).
	var rotated := absf(sin(yaw)) > 0.5
	var fw := d if rotated else w
	var fd := w if rotated else d
	var rect := Rect2(p.x - fw * 0.5 - 0.4, p.y - fd * 0.5 - 0.4, fw + 0.8, fd + 0.8)
	for other in _rects:
		if other.intersects(rect):
			return false
	if p.distance_to(town_center) < plaza_radius + maxf(fw, fd) * 0.35 and not tower:
		return false
	_rects.append(rect)

	var b := StaticBody3D.new()
	b.set_script(BUILDING_SCRIPT)
	b.name = ("Campanario" if tower else "Casa_%02d" % _rects.size())
	b.set("width", w)
	b.set("depth", d)
	b.set("floors", floors)
	b.set("is_tower", tower)
	b.set("stone_floors", floors if tower else (1 if _rng.randf() < 0.8 else 2))
	b.set("seed_value", _rng.randi())
	b.set("roof_height_ratio", _rng.randf_range(0.5, 0.75))
	b.set("plaster_color", PLASTER_COLORS[_rng.randi() % PLASTER_COLORS.size()])
	b.set("roof_color", ROOF_COLORS[_rng.randi() % ROOF_COLORS.size()])
	b.set("collapse_ratio", 0.45 if tower else 0.55)
	b.position = Vector3(p.x, _terrain_height(p.x, p.y) - 0.05, p.y) - global_position
	b.rotation.y = yaw
	add_child(b)
	return true


func _ground_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	var noise := FastNoiseLite.new()
	noise.frequency = 0.25
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	m.albedo_texture = tex
	m.uv1_scale = Vector3(6, 6, 6)
	return m


## Empedrado de la plaza y las calles (sin colisión: el terreno ya la tiene).
func _build_ground(y: float) -> void:
	var cobble := _ground_material(Color(0.55, 0.52, 0.48))
	var plaza := MeshInstance3D.new()
	plaza.name = "Plaza"
	var disc := CylinderMesh.new()
	disc.top_radius = plaza_radius + 1.5
	disc.bottom_radius = plaza_radius + 1.5
	disc.height = 0.12
	disc.radial_segments = 32
	disc.material = cobble
	plaza.mesh = disc
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plaza)
	plaza.position = Vector3(town_center.x, y + 0.04, town_center.y) - global_position

	for horizontal in [true, false]:
		var street := MeshInstance3D.new()
		street.name = "CalleEO" if horizontal else "CalleNS"
		var plane := BoxMesh.new()
		var length := town_radius * 2.0
		plane.size = Vector3(length if horizontal else street_width, 0.1, street_width if horizontal else length)
		plane.material = cobble
		street.mesh = plane
		street.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(street)
		street.position = Vector3(town_center.x, y + 0.03, town_center.y) - global_position


## Pozo de piedra en el centro de la plaza, con su tejadillo.
func _build_well(y: float) -> void:
	var well := StaticBody3D.new()
	well.name = "Pozo"
	well.collision_layer = 1
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.48, 0.45)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.12)

	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5
	cyl.bottom_radius = 1.6
	cyl.height = 1.0
	cyl.material = stone
	ring.mesh = cyl
	ring.position.y = 0.5
	well.add_child(ring)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 1.6
	cs.height = 1.0
	col.shape = cs
	col.position.y = 0.5
	well.add_child(col)

	for x in [-1.3, 1.3]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.2, 2.4, 0.2)
		pm.material = wood
		post.mesh = pm
		post.position = Vector3(x, 1.2, 0)
		well.add_child(post)
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(3.4, 0.9, 2.2)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = ROOF_COLORS[0]
	prism.material = roof_mat
	roof.mesh = prism
	roof.position.y = 2.85
	well.add_child(roof)

	add_child(well)
	well.position = Vector3(town_center.x, y, town_center.y) - global_position


func _terrain_height(x: float, z: float) -> float:
	var terrain := get_node_or_null(^"../Terrain")
	if terrain == null or not terrain.has_method("world_to_map") or terrain.get_data() == null:
		return 0.0
	var map_pos: Vector3 = terrain.world_to_map(Vector3(x, 0.0, z))
	return terrain.get_data().get_height_at(int(map_pos.x), int(map_pos.z))


## Las casas que siguen en pie (para estadísticas o misiones).
func get_buildings() -> Array:
	return get_tree().get_nodes_in_group("aot_building").filter(func(b): return is_ancestor_of(b))

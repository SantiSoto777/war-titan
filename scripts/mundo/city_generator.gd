@tool
extends Node3D
## Mini ciudad en la zona despejada de árboles, generada por código y con los
## edificios marcados como destructibles mediante el addon `destruction`.
##
## Nota: el plugin "Scene Builder" descargado pide Godot 4.4.1+ y este proyecto
## es 4.2.2, así que no se puede activar. La ciudad se genera con el mismo
## criterio modular (bloques + calles) sin depender de esa versión.

const DESTRUCTION_SCRIPT: Script = preload("res://addons/destruction/destruction.gd")
const BUILDING_SCRIPT: Script = preload("res://scripts/mundo/destructible_building.gd")

@export_group("Ciudad")
@export var city_center: Vector2 = Vector2(-120.0, 120.0)
@export var city_radius: float = 58.0
@export var block_size: float = 15.0
@export var street_width: float = 6.0
@export var build_in_editor: bool = true
@export var city_seed: int = 77123

@export_group("Edificios")
@export var min_height: float = 7.0
@export var max_height: float = 19.0
@export var min_width: float = 5.0
@export var max_width: float = 9.0
@export var destruction_enabled: bool = true

var _built: bool = false
var _rng := RandomNumberGenerator.new()
var _rubble_scene: PackedScene = null


func _ready() -> void:
	if Engine.is_editor_hint() and not build_in_editor:
		return
	_build_city()


func _build_city() -> void:
	if _built:
		return
	_built = true
	_rng.seed = city_seed

	for child in get_children():
		remove_child(child)
		child.queue_free()

	if destruction_enabled:
		_rubble_scene = _make_rubble_scene()

	var half_blocks := int(city_radius / block_size)
	var placed := 0
	for bx in range(-half_blocks, half_blocks + 1):
		for bz in range(-half_blocks, half_blocks + 1):
			var p := city_center + Vector2(
				float(bx) * block_size,
				float(bz) * block_size
			)
			if p.distance_to(city_center) > city_radius - block_size * 0.4:
				continue
			# Calling: se deja una cruz libre entre manzanas para que los titanes
			# puedan entrar y los escombros no bloqueen toda la zona.
			if abs(bx) % 4 == 0 or abs(bz) % 4 == 0:
				continue
			_place_building(p + Vector2(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-1.2, 1.2)))
			placed += 1

	print("[City] mini ciudad: %d edificios en %s" % [placed, city_center])


func _place_building(p: Vector2) -> void:
	var width := _rng.randf_range(min_width, max_width)
	var depth := _rng.randf_range(min_width, max_width)
	var height := _rng.randf_range(min_height, max_height)

	var body := StaticBody3D.new()
	body.name = "Building_%03d" % get_child_count()
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_script(BUILDING_SCRIPT)

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width, height, depth)
	shape.shape = box_shape
	body.add_child(shape)

	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(width, height, depth)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _random_building_color()
	mat.roughness = 0.85
	box.surface_set_material(0, mat)
	mesh.mesh = box
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mesh)

	# Detalle de tejado para que no parezcan simples cubos.
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var roof_box := BoxMesh.new()
	roof_box.size = Vector3(width * 0.65, 0.9, depth * 0.65)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = mat.albedo_color.darkened(0.35)
	roof_box.surface_set_material(0, roof_mat)
	roof.mesh = roof_box
	roof.position = Vector3(0.0, height * 0.5 + 0.45, 0.0)
	body.add_child(roof)

	if destruction_enabled and _rubble_scene != null:
		var destruction: Node = DESTRUCTION_SCRIPT.new()
		destruction.name = "Destruction"
		destruction.set("fragmented", _rubble_scene)
		destruction.set("collision_layer", 1)
		destruction.set("collision_mask", 1)
		destruction.set("fade_delay", 2.2)
		destruction.set("shrink_delay", 2.4)
		destruction.set("animation_length", 4.0)
		body.add_child(destruction)

	var y := _terrain_height(p.x, p.y)
	add_child(body)
	body.global_position = Vector3(p.x, y + height * 0.5, p.y)


func _random_building_color() -> Color:
	var palette := [
		Color(0.52, 0.50, 0.46),
		Color(0.60, 0.55, 0.48),
		Color(0.45, 0.47, 0.50),
		Color(0.55, 0.44, 0.38),
		Color(0.48, 0.52, 0.47),
	]
	return palette[_rng.randi_range(0, palette.size() - 1)]


## Escombros usados por el plugin destruction al destruir cada edificio.
func _make_rubble_scene() -> PackedScene:
	var root := Node3D.new()
	root.name = "Rubble"
	for i in 9:
		var shard := MeshInstance3D.new()
		shard.name = "Shard_%02d" % i
		var s := _rng.randf_range(0.8, 1.9)
		var box := BoxMesh.new()
		box.size = Vector3(s, s * _rng.randf_range(0.4, 0.9), s * _rng.randf_range(0.6, 1.2))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.39, 0.36)
		mat.roughness = 0.95
		box.surface_set_material(0, mat)
		shard.mesh = box
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.5, 3.0)
		shard.position = Vector3(cos(a) * r, s * 0.5, sin(a) * r)
		shard.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 0.5
		root.add_child(shard)

	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	return packed


func _terrain_height(x: float, z: float) -> float:
	var terrain := get_node_or_null(^"../Terrain")
	if terrain == null or not terrain.has_method("world_to_map"):
		return 0.0
	var map_pos: Vector3 = terrain.world_to_map(Vector3(x, 0.0, z))
	return terrain.get_data().get_height_at(int(map_pos.x), int(map_pos.z))

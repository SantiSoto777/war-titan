extends Node3D
## Distrito de Trost (modo historia): el saliente sur de la Muralla Rose.
##
## - Distrito medieval (assets/environment/trost_distrito) al oeste de la
##   avenida principal, con colisión generada al cargar.
## - Barrio de casas destructibles (aot_town.gd, sin puente) al este.
## - Avenida empedrada desde la puerta sur hasta el cuartel de suministros.
## - Puerta sur cerrada (GateDoor): el Titán Colosal la revienta de una patada.
## - Cañones sobre la muralla (el escuadrón de Eren los revisaba ese día).
## - StoryPoints: marcadores que usa el director del modo historia.

const BUILDING_SCRIPT := preload("res://scripts/mundo/aot_building.gd")
const COLLISION_SCRIPT := preload("res://scripts/mundo/collision_generator.gd")
const SCENERY_SCRIPT := preload("res://scripts/mundo/trost_scenery.gd")
const DISTRICT_SCRIPT := preload("res://scripts/mundo/trost_district.gd")
const CITY_GLB := "res://assets/environment/trost_distrito/trost_distrito.glb"

## Donde se coloca el origen del modelo del distrito (x -150..-14, z -200..7).
@export var city_offset: Vector3 = Vector3(-9.66, 0.0, -196.8)
@export var gate_x: float = 6.0
@export var wall_z: float = -251.9
@export var gate_half_width: float = 7.0
@export var gate_height: float = 12.0
@export var avenue_width: float = 22.0

var gate_door: StaticBody3D = null


func _ready() -> void:
	_build_district()
	# Después de la escenografía: ella crea el cielo con nubes y aquí se tiñe.
	_daylight()
	_build_avenue()
	_build_gate_door()
	_build_hq()
	_build_barricades()
	_place_cannons.call_deferred()


## Ambiente de atardecer como el del arcade: cielo naranja-violeta, niebla
## cálida, sol bajo anaranjado y nubes teñidas.
func _daylight() -> void:
	var we := get_node_or_null(^"../WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env := we.environment.duplicate(true) as Environment
	we.environment = env
	if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		var sky := env.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = Color(0.145, 0.169, 0.271)
		sky.sky_horizon_color = Color(0.66, 0.31, 0.22)
		sky.ground_horizon_color = Color(0.5, 0.3, 0.24)
		sky.ground_bottom_color = Color(0.145, 0.13, 0.17)
	elif env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		sm.set_shader_parameter("top_color", Color(0.16, 0.18, 0.30))
		sm.set_shader_parameter("horizon_color", Color(0.80, 0.42, 0.27))
		sm.set_shader_parameter("ground_color", Color(0.30, 0.20, 0.19))
		sm.set_shader_parameter("cloud_color", Color(1.0, 0.70, 0.48))
		sm.set_shader_parameter("cloud_shadow", Color(0.42, 0.26, 0.30))
		sm.set_shader_parameter("cloud_cover", 0.52)
		sm.set_shader_parameter("sun_size", 0.05)
	env.fog_light_color = Color(0.79, 0.47, 0.33)
	env.fog_density = 0.001
	env.fog_sky_affect = 0.45
	env.fog_aerial_perspective = 0.3
	env.set_meta("fog_cap", 0.0014)
	env.ambient_light_color = Color(0.85, 0.62, 0.52)
	env.ambient_light_energy = 0.8
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.08
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.06
	var sun := we.get_node_or_null(^"DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(1.0, 0.64, 0.42)
		sun.light_energy = 1.35
		# Sol bajo de tarde: sombras largas, pero lo bastante alto para que las
		# calles no queden a oscuras.
		sun.rotation_degrees = Vector3(-24, 150, 0)

func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _build_city() -> void:
	if not ResourceLoader.exists(CITY_GLB):
		push_warning("[Trost] falta %s" % CITY_GLB)
		return
	var holder := Node3D.new()
	holder.name = "DistritoTrost"
	holder.set_script(COLLISION_SCRIPT)
	add_child(holder)
	var city := (load(CITY_GLB) as PackedScene).instantiate() as Node3D
	city.name = "Ciudad"
	city.position = city_offset
	holder.add_child(city)
	for mi in city.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).add_to_group("trost_city_mesh")


## Distrito como en la vista aérea del anime: cuadrícula de casas y canal.
func _build_district() -> void:
	var d := Node3D.new()
	d.name = "Distrito"
	d.set_script(DISTRICT_SCRIPT)
	add_child(d)
	# Horizonte, cielo con nubes y vida en las calles.
	var s := Node3D.new()
	s.name = "Escenografia"
	s.set_script(SCENERY_SCRIPT)
	add_child(s)


## Avenida empedrada de la puerta sur hacia el norte (calle principal).
func _build_avenue() -> void:
	var cobble := _mat(Color(0.5, 0.47, 0.43), 0.95)
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.25
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	cobble.albedo_texture = tex
	cobble.uv1_scale = Vector3(30, 30, 30)
	var road := MeshInstance3D.new()
	road.name = "Avenida"
	var box := BoxMesh.new()
	box.size = Vector3(avenue_width, 0.1, 300.0)
	box.material = cobble
	road.mesh = box
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road.position = Vector3(gate_x, 0.1, -191.0 + 150.0)
	add_child(road)
	# Plaza del cuartel.
	var plaza := MeshInstance3D.new()
	plaza.name = "PlazaCuartel"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 30.0
	cyl.bottom_radius = 30.0
	cyl.height = 0.12
	cyl.material = cobble
	plaza.mesh = cyl
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaza.position = Vector3(gate_x + 48.0, 0.11, -45.0)
	add_child(plaza)


## Portón de hierro y madera que cierra el arco de la muralla.
func _build_gate_door() -> void:
	gate_door = StaticBody3D.new()
	gate_door.name = "GateDoor"
	gate_door.collision_layer = 1
	var size := Vector3(gate_half_width * 2.0 + 1.0, gate_height + 1.0, 4.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(Color(0.28, 0.22, 0.17))
	mi.mesh = bm
	gate_door.add_child(mi)
	# Refuerzos de hierro.
	for i in 5:
		var band := MeshInstance3D.new()
		var b2 := BoxMesh.new()
		b2.size = Vector3(size.x + 0.1, 0.5, size.z + 0.2)
		b2.material = _mat(Color(0.18, 0.18, 0.2), 0.5)
		band.mesh = b2
		band.position.y = -size.y * 0.5 + 1.5 + i * (size.y - 2.0) / 4.0
		gate_door.add_child(band)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	gate_door.add_child(cs)
	gate_door.position = Vector3(gate_x, size.y * 0.5 - 0.5, wall_z + 6.0)
	add_child(gate_door)


## La puerta revienta (patada del Colosal): se quita y se devuelve su centro.
func break_gate() -> Vector3:
	if gate_door == null or not is_instance_valid(gate_door):
		return Vector3(gate_x, 6.0, wall_z)
	var p := gate_door.global_position
	gate_door.queue_free()
	gate_door = null
	return p


func _add_building(pos: Vector3, yaw: float, w: float, d: float, floors: int, tower: bool, plaster: Color, roof: Color, building_name: String) -> void:
	var b := StaticBody3D.new()
	b.set_script(BUILDING_SCRIPT)
	b.name = building_name
	b.set("width", w)
	b.set("depth", d)
	b.set("floors", floors)
	b.set("is_tower", tower)
	b.set("stone_floors", floors if tower else 2)
	b.set("seed_value", int(pos.x * 31.0 + pos.z * 17.0))
	b.set("roof_height_ratio", 0.55)
	b.set("plaster_color", plaster)
	b.set("roof_color", roof)
	b.set("collapse_ratio", 0.5)
	b.position = pos
	b.rotation.y = yaw
	add_child(b)


## Cuartel de suministros: la sede de la Guarnición donde se refugiaron los
## encargados del gas (los titanes la rodearon en el capítulo 3).
func _build_hq() -> void:
	var c := Vector3(gate_x + 48.0, 0.0, -45.0)
	var plaster := Color(0.78, 0.72, 0.62)
	var roof := Color(0.32, 0.27, 0.25)
	_add_building(c + Vector3(0, 0, 14), PI, 26.0, 14.0, 4, false, plaster, roof, "CuartelSuministros")
	_add_building(c + Vector3(16, 0, 14), PI, 7.0, 7.0, 9, true, plaster, roof, "TorreCuartel")
	_add_building(c + Vector3(-17, 0, 6), PI * 0.5, 14.0, 9.0, 3, false, plaster, roof, "AlmacenGas")
	# Bandera de la Guarnición (rosa roja) sobre la torre.
	var flag := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 2.0)
	var fm := _mat(Color(0.75, 0.12, 0.12))
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = fm
	flag.mesh = q
	flag.position = c + Vector3(17.5, 9 * 3.2 + 7.0, 14)
	add_child(flag)


## Carros y sacos: la evacuación a medias (el carro del comerciante que
## bloqueó la puerta interior).
func _build_barricades() -> void:
	var wood := _mat(Color(0.36, 0.25, 0.15))
	var sack := _mat(Color(0.62, 0.55, 0.42))
	var spots := [Vector3(gate_x - 8, 0, -176), Vector3(gate_x + 9, 0, -150), Vector3(gate_x - 7, 0, -104), Vector3(gate_x + 8, 0, -20)]
	var i := 0
	for p: Vector3 in spots:
		var cart := StaticBody3D.new()
		cart.name = "Carro_%d" % i
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 1.0, 4.0)
		bm.material = wood
		body.mesh = bm
		body.position.y = 1.1
		cart.add_child(body)
		for side: float in [-1.2, 1.2]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.6
			cyl.bottom_radius = 0.6
			cyl.height = 0.15
			cyl.material = wood
			wheel.mesh = cyl
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(side, 0.6, 1.0)
			cart.add_child(wheel)
		for k in 3:
			var s := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.45
			sm.height = 0.7
			sm.material = sack
			s.mesh = sm
			s.position = Vector3(-0.5 + k * 0.5, 1.85, -0.8 + k * 0.6)
			cart.add_child(s)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.4, 2.2, 4.0)
		cs.shape = sh
		cs.position.y = 1.1
		cart.add_child(cs)
		cart.position = p
		cart.rotation.y = 0.3 * (i - 1.5)
		add_child(cart)
		i += 1


## Cañones sobre la muralla, a ambos lados de la puerta.
func _place_cannons() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var iron := _mat(Color(0.16, 0.16, 0.17), 0.45)
	var wood := _mat(Color(0.33, 0.22, 0.13))
	var placed := 0
	for x: float in [-60.0, -40.0, -22.0, 34.0, 52.0, 70.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300, wall_z), Vector3(x, -20, wall_z))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty() or float(hit["position"].y) < 20.0:
			continue
		var cannon := Node3D.new()
		cannon.name = "Canon_%d" % placed
		var carriage := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(1.4, 0.7, 2.0)
		cb.material = wood
		carriage.mesh = cb
		carriage.position.y = 0.35
		cannon.add_child(carriage)
		var barrel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.4
		cyl.height = 3.0
		cyl.material = iron
		barrel.mesh = cyl
		barrel.rotation.x = PI * 0.5 - 0.15
		barrel.position = Vector3(0, 0.95, -0.6)
		cannon.add_child(barrel)
		add_child(cannon)
		cannon.global_position = hit["position"]
		placed += 1
	print("[Trost] cañones en la muralla: %d" % placed)

extends RefCounted
## (Se usa con `const TitanFX := preload("res://scripts/efectos/titan_fx.gd")`; sin
## class_name para no depender de la caché de clases del editor.)
## Efectos de un solo disparo (sangre, vapor, polvo) con CPUParticles3D:
## baratos en GPUs integradas y sin compilar shaders de partículas en GPU.
##
## Uso:
##   TitanFX.blood(get_tree(), punto, direccion, escala)
##   TitanFX.steam(get_tree(), punto, escala)
##   TitanFX.dust(get_tree(), punto, tamaño)

static var _soft_tex: Texture2D = null
static var _materials: Dictionary = {}


## Mancha circular suave compartida por todas las partículas.
static func _soft_texture() -> Texture2D:
	if _soft_tex != null:
		return _soft_tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	_soft_tex = tex
	return tex


static func _material(key: String, additive: bool = false) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_texture()
	mat.disable_receive_shadows = true
	_materials[key] = mat
	return mat


static func _ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray(colors)
	return g


static func _spawn(tree: SceneTree, p: CPUParticles3D, pos: Vector3, lifetime_extra: float = 0.5,
		auto_free: bool = true) -> CPUParticles3D:
	if tree == null:
		p.free()
		return null
	p.one_shot = true
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root: Node = tree.current_scene if tree.current_scene != null else tree.root
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	if not auto_free:
		return p
	# Se libera solo cuando terminan todas las partículas.
	# Conectado al propio nodo: si se borra antes (cambio de escena), la
	# conexión desaparece con él y no queda una lambda apuntando a la nada.
	tree.create_timer(p.lifetime + lifetime_extra, false).timeout.connect(p.queue_free)
	return p


static func _quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q


## Chorro de sangre de titán: gotas rojas con gravedad + neblina roja.
## `size` es la escala del titán (9-19): las gotas crecen con él.
## Sangre a escala de persona: gotas pequeñas, sin neblina ni vapor (la de
## titán es enorme y tapaba al personaje con una esfera oscura).
static func human_blood(tree: SceneTree, pos: Vector3, dir: Vector3, amount: float = 1.0) -> void:
	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var drops := CPUParticles3D.new()
	drops.name = "HumanBlood"
	drops.amount = int(clampf(26.0 * amount, 8.0, 120.0))
	drops.lifetime = 0.8
	drops.explosiveness = 0.95
	drops.randomness = 0.4
	drops.mesh = _quad(0.07 * clampf(amount, 0.6, 3.0))
	drops.material_override = _material("blood")
	drops.direction = d
	drops.spread = 40.0
	drops.initial_velocity_min = 2.0
	drops.initial_velocity_max = 4.5 * clampf(amount, 0.6, 2.5)
	drops.gravity = Vector3(0, -12.0, 0)
	drops.scale_amount_min = 0.6
	drops.scale_amount_max = 1.4
	drops.color_ramp = _ramp([Color(0.75, 0.02, 0.02, 1.0), Color(0.45, 0.0, 0.0, 0.9), Color(0.3, 0.0, 0.0, 0.0)])
	_spawn(tree, drops, pos)

static func blood(tree: SceneTree, pos: Vector3, dir: Vector3, size: float = 10.0, big: bool = false) -> void:
	var k := clampf(size / 10.0, 0.6, 2.2)
	var d := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP

	var drops := CPUParticles3D.new()
	drops.name = "BloodSpray"
	drops.amount = 90 if big else 45
	drops.lifetime = 1.2
	drops.explosiveness = 0.92
	drops.randomness = 0.4
	drops.mesh = _quad(0.35 * k)
	drops.material_override = _material("blood")
	drops.direction = d
	drops.spread = 38.0 if big else 30.0
	drops.initial_velocity_min = 7.0 * k
	drops.initial_velocity_max = (18.0 if big else 13.0) * k
	drops.gravity = Vector3(0, -16.0 * k, 0)
	drops.damping_min = 1.0
	drops.damping_max = 3.0
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.4
	drops.color_ramp = _ramp([Color(0.75, 0.02, 0.02, 1.0), Color(0.45, 0.0, 0.0, 0.9), Color(0.3, 0.0, 0.0, 0.0)])
	_spawn(tree, drops, pos)

	var mist := CPUParticles3D.new()
	mist.name = "BloodMist"
	mist.amount = 14 if big else 8
	mist.lifetime = 0.7
	mist.explosiveness = 1.0
	mist.mesh = _quad(1.4 * k)
	mist.material_override = _material("blood_mist")
	mist.direction = d
	mist.spread = 50.0
	mist.initial_velocity_min = 2.0 * k
	mist.initial_velocity_max = 5.0 * k
	mist.gravity = Vector3(0, -2.0, 0)
	mist.scale_amount_min = 0.8
	mist.scale_amount_max = 1.6
	mist.color_ramp = _ramp([Color(0.6, 0.02, 0.02, 0.55), Color(0.4, 0.0, 0.0, 0.3), Color(0.3, 0.0, 0.0, 0.0)])
	_spawn(tree, mist, pos)

	# La sangre de titán se evapora: un poco de vapor tras el corte.
	steam(tree, pos, size, 0.6 if not big else 1.3)


## Vapor blanco que sube (heridas y cadáveres de titán).
static func steam(tree: SceneTree, pos: Vector3, size: float = 10.0, strength: float = 1.0,
		lifetime: float = 2.4, auto_free: bool = true) -> CPUParticles3D:
	var k := clampf(size / 10.0, 0.6, 2.2)
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.amount = int(clampf(14.0 * strength, 4.0, 60.0))
	p.lifetime = lifetime
	p.explosiveness = 0.55
	p.mesh = _quad(2.2 * k)
	p.material_override = _material("steam")
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.5 * k
	p.initial_velocity_max = 4.0 * k
	p.gravity = Vector3(0, 0.8 * k, 0)
	p.damping_min = 0.5
	p.damping_max = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6 * k * maxf(strength, 0.5)
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.4))
	curve.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([Color(1, 1, 1, 0.55), Color(0.95, 0.95, 0.95, 0.3), Color(0.9, 0.9, 0.9, 0.0)])
	return _spawn(tree, p, pos, 0.5, auto_free)


## Vapor continuo (cadáver evaporándose). Devuelve el emisor: quien lo crea
## debe apagarlo (emitting = false) y liberarlo.
static func steam_column(tree: SceneTree, pos: Vector3, size: float, radius: float) -> CPUParticles3D:
	var p := steam(tree, pos, size, 2.5, 3.0, false)
	if p == null:
		return null
	p.one_shot = false
	p.explosiveness = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	return p


## Salpicadura de agua: gotas blancas que saltan y caen + espuma.
## `size` ~1 para una persona, ~6-10 para un titán.
static func splash(tree: SceneTree, pos: Vector3, size: float = 1.0) -> void:
	var k := clampf(size, 0.5, 12.0)
	var drops := CPUParticles3D.new()
	drops.name = "Splash"
	drops.amount = int(clampf(30.0 * sqrt(k), 20.0, 120.0))
	drops.lifetime = 1.0
	drops.explosiveness = 0.9
	drops.mesh = _quad(0.25 * sqrt(k))
	drops.material_override = _material("water")
	drops.direction = Vector3.UP
	drops.spread = 35.0
	drops.initial_velocity_min = 3.0 * sqrt(k)
	drops.initial_velocity_max = 7.0 * sqrt(k)
	drops.gravity = Vector3(0, -12.0, 0)
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	drops.emission_ring_axis = Vector3.UP
	drops.emission_ring_radius = 0.6 * k
	drops.emission_ring_inner_radius = 0.2 * k
	drops.emission_ring_height = 0.1
	drops.scale_amount_min = 0.6
	drops.scale_amount_max = 1.5
	drops.color_ramp = _ramp([Color(0.92, 0.96, 1.0, 0.9), Color(0.8, 0.88, 0.95, 0.6), Color(0.8, 0.9, 1.0, 0.0)])
	_spawn(tree, drops, pos)
	ripple(tree, pos, k)


## Onda de espuma que se abre sobre la superficie.
static func ripple(tree: SceneTree, pos: Vector3, size: float = 1.0) -> void:
	var p := CPUParticles3D.new()
	p.name = "Ripple"
	p.amount = 2
	p.lifetime = 1.4
	p.explosiveness = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.orientation = PlaneMesh.FACE_Y
	p.mesh = q
	var mat := _material("ripple").duplicate() as StandardMaterial3D
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.albedo_texture = _ring_texture()
	p.material_override = mat
	p.direction = Vector3.UP
	p.spread = 0.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	p.gravity = Vector3.ZERO
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = curve
	p.scale_amount_min = 2.5 * size
	p.scale_amount_max = 3.5 * size
	p.color_ramp = _ramp([Color(1, 1, 1, 0.7), Color(0.9, 0.95, 1.0, 0.35), Color(0.9, 0.95, 1.0, 0.0)])
	_spawn(tree, p, pos + Vector3.UP * 0.05)


static var _ring_tex: Texture2D = null

static func _ring_texture() -> Texture2D:
	if _ring_tex != null:
		return _ring_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.7, 0.85, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_ring_tex = tex
	return tex


## Nube de polvo y cascotes pequeños (edificios golpeados o derrumbados).
static func dust(tree: SceneTree, pos: Vector3, size: float = 3.0, amount: int = 18) -> void:
	var p := CPUParticles3D.new()
	p.name = "Dust"
	p.amount = amount
	p.lifetime = 2.0
	p.explosiveness = 0.85
	p.mesh = _quad(size)
	p.material_override = _material("dust")
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5 + size * 0.3
	p.gravity = Vector3(0, -0.6, 0)
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.4
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.5))
	curve.add_point(Vector2(1.0, 1.5))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([Color(0.62, 0.56, 0.48, 0.7), Color(0.55, 0.5, 0.44, 0.4), Color(0.5, 0.46, 0.4, 0.0)])
	_spawn(tree, p, pos)

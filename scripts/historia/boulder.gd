extends StaticBody3D
## La roca gigante de la Operación de Trost.
##
## Eren transformado se acerca y la levanta solo (sin tecla: los botones ya
## están ocupados por ganchos, guardia, etc.). La lleva sobre la cabeza: va
## más lento y no puede golpear. Al llegar a la brecha, `delivered` se emite
## y el director la encaja en la puerta.

signal picked_up
signal delivered

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

@export var size: float = 11.0
@export var pickup_distance: float = 16.0
@export var target: Vector3 = Vector3.ZERO
@export var deliver_distance: float = 20.0
## Velocidad del titán cargando la roca (fracción de la normal).
@export var carry_speed_factor: float = 0.45

var carrier: CharacterBody3D = null
var done: bool = false
var _saved_speeds: Dictionary = {}
var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _t: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = size * 0.5
	sphere.height = size * 0.85
	sphere.radial_segments = 10
	sphere.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.47, 0.43)
	mat.roughness = 1.0
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	mat.albedo_texture = tex
	sphere.material = mat
	_mesh.mesh = sphere
	_mesh.scale = Vector3(1.15, 1.0, 0.95)
	add_child(_mesh)
	_shape = CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = size * 0.45
	_shape.shape = s
	add_child(_shape)
	if "process_physics_priority" in self:
		set("process_physics_priority", 60)


func _is_titan_form(p: Node) -> bool:
	return p != null and p.has_method("get_form") and String(p.call("get_form")) == "titan"


func _physics_process(delta: float) -> void:
	_t += delta
	if done:
		return
	if carrier == null:
		for p in get_tree().get_nodes_in_group("Player"):
			var body := p as CharacterBody3D
			if body == null or not _is_titan_form(body):
				continue
			var flat := Vector2(body.global_position.x - global_position.x, body.global_position.z - global_position.z)
			if flat.length() < pickup_distance:
				_pick(body)
		return
	if not is_instance_valid(carrier) or not _is_titan_form(carrier):
		_drop()
		return
	# Sobre la cabeza del titán, con un leve balanceo al andar.
	var bob := sin(_t * 3.0) * 0.4
	global_position = carrier.global_position + Vector3.UP * (16.5 + bob)
	rotation.y += delta * 0.1
	carrier.set("attack_timer", 0.25)  # manos ocupadas: no golpea
	var flat2 := Vector2(carrier.global_position.x - target.x, carrier.global_position.z - target.z)
	if flat2.length() < deliver_distance:
		_finish()


func _pick(body: CharacterBody3D) -> void:
	carrier = body
	_shape.disabled = true
	for key in ["walk_speed", "run_speed"]:
		if key in body:
			_saved_speeds[key] = body.get(key)
			body.set(key, float(body.get(key)) * carry_speed_factor)
	TitanFX.dust(get_tree(), global_position, size * 0.6, 20)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "impact_concrete", global_position, 4.0, 0.5, 0.05, 150.0)
	picked_up.emit()


func _restore_speeds() -> void:
	if carrier != null and is_instance_valid(carrier):
		for key in _saved_speeds.keys():
			carrier.set(key, _saved_speeds[key])
	_saved_speeds.clear()


func _drop() -> void:
	_restore_speeds()
	carrier = null
	_shape.disabled = false


## La roca se encaja en la brecha (cae delante de la puerta).
func _finish() -> void:
	done = true
	_restore_speeds()
	carrier = null
	delivered.emit()


func slam_into(gate_point: Vector3) -> void:
	_shape.disabled = false
	var tw := create_tween()
	tw.tween_property(self, "global_position", gate_point + Vector3.UP * size * 0.4, 0.9) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	TitanFX.dust(get_tree(), gate_point + Vector3.UP * 3.0, size, 40)
	TitanFX.splash(get_tree(), gate_point, size * 0.5)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "stomp", gate_point, 8.0, 0.4, 0.0, 300.0)
		snd.call("play_3d", "impact_concrete", gate_point, 8.0, 0.5, 0.0, 300.0)

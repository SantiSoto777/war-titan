extends StaticBody3D
## Un edificio de la mini ciudad. Se rompe con el addon `destruction` cuando un
## titán lo toca (o cuando otro sistema llama a destroy()).

@export var destruction_path: NodePath = ^"Destruction"
@export var trigger_group: StringName = &"titan"
@export var trigger_collision_layer: int = 8
@export var explosion_power: float = 6.0

var _destroyed: bool = false


func _ready() -> void:
	var detector := Area3D.new()
	detector.name = "TitanDetector"
	detector.collision_layer = 0
	detector.collision_mask = trigger_collision_layer
	detector.monitoring = true
	detector.monitorable = false

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Un poco más grande que el edificio para que eltitán lo rompa al acercarse.
	var mesh_instance := find_child("Mesh", true, false) as MeshInstance3D
	var extents := Vector3(4.0, 7.0, 4.0)
	if mesh_instance != null and mesh_instance.mesh is BoxMesh:
		extents = (mesh_instance.mesh as BoxMesh).size * 0.5
	box.size = extents * 2.2
	shape.shape = box
	detector.add_child(shape)
	add_child(detector)

	if not detector.body_entered.is_connected(_on_body_entered):
		detector.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _destroyed or body == null:
		return
	if body.is_in_group(trigger_group):
		destroy()


func destroy() -> void:
	if _destroyed:
		return
	_destroyed = true

	var destruction := get_node_or_null(destruction_path)
	if destruction != null and destruction.has_method("destroy"):
		destruction.call("destroy", explosion_power)
	else:
		queue_free()

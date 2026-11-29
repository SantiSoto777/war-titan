class_name HookController
extends Node
## Node that is responsible for managing the hook, and the hook interface.


@export_category("Hook Controller")
@export_group("Required Settings")
@export var hook_raycast: RayCast3D
## Usually the parent of the player's scene
@export var player_body: CharacterBody3D
## Input Map action name that triggers hook's launch
@export var launch_action_name: String
## Input Map action name that triggers hook's retraction
@export var retract_action_name: String
@export_group("Optional Settings")
@export var pull_speed: float = 1.0
## A 3D node that serves as the beginning on the rope model
@export var hook_source: Node3D
## Si es false, no crea el modelo visual del gancho (útil si ya se dibuja por fuera).
@export var create_visual_model: bool = true
## Si es true, el HookController NO aplica física de tracción (la maneja el jugador).
@export var player_handles_pull_physics: bool = true
## Si es false, el HookController no lee input (el jugador controla lanzar/retraer).
@export var handle_input: bool = true
@export_group("Advanced Settings")
@export var hook_scene: PackedScene = preload("res://addons/grappling_hook_3d/src/hook.tscn")

var is_hook_launched: bool = false
var _hook_model: Node3D = null
var hook_target_normal: Vector3 = Vector3.ZERO
var hook_target_node: Marker3D = null

signal hook_launched()
signal hook_attached(body)
signal hook_detached()


func _physics_process(delta: float) -> void:
	if handle_input and Input.is_action_just_pressed(launch_action_name):
		hook_launched.emit()
		
		match is_hook_launched:
			false: _launch_hook()
			true: _retract_hook()
	
	if is_hook_launched:
		# El cuerpo enganchado (p. ej. un titán o un brazo cortado) puede
		# desaparecer con el gancho puesto: se suelta en vez de fallar.
		if not is_instance_valid(hook_target_node) or not hook_target_node.is_inside_tree():
			_retract_hook()
			return
		_handle_hook(delta)


## Attaches a Marker3D to the body that is in the way of the raycast.
## Enables the hook, emits proper signals.
func _launch_hook() -> void:
	if hook_raycast == null:
		return
	hook_raycast.force_raycast_update()
	if not hook_raycast.is_colliding():
		return
	
	var body: Node3D = hook_raycast.get_collider()
	if body == null:
		return
	
	hook_target_node = Marker3D.new()
	body.add_child(hook_target_node)
	
	hook_target_node.global_position = hook_raycast.get_collision_point()
	hook_target_normal = hook_raycast.get_collision_normal()
	
	if create_visual_model:
		_hook_model = hook_scene.instantiate()
		add_child(_hook_model)
	
	is_hook_launched = true
	hook_attached.emit(body)


## Disables the hook, frees the target node and the hook model, emits required signals.
func _retract_hook() -> void:
	is_hook_launched = false
	
	if is_instance_valid(hook_target_node):
		hook_target_node.queue_free()
	if is_instance_valid(_hook_model):
		_hook_model.queue_free()
	hook_target_node = null
	_hook_model = null
	
	hook_detached.emit()


## Handles the physics of the hook, and its visible model.
## NOTE: It adds the directional velocity to the player.
func _handle_hook(delta: float) -> void:
	# Tracción: el jugador puede manejarla con su propio sistema.
	if not player_handles_pull_physics and player_body != null and is_instance_valid(hook_target_node):
		var pull_vector = (hook_target_node.global_position - player_body.global_position).normalized()
		player_body.velocity += pull_vector * pull_speed * delta * 60
	
	# Modelo visual del gancho.
	if is_instance_valid(_hook_model) and is_instance_valid(hook_target_node):
		var source_position: Vector3
		match true if hook_source else false:
			true: source_position = hook_source.global_position
			false: source_position = player_body.global_position
		
		_hook_model.extend_from_to(source_position, hook_target_node.global_position, hook_target_normal)

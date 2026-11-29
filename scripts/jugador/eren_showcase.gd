extends Node3D
## Cámara fija de la escena de presentación de Eren.
## El controlador del jugador activa su propia cámara al entrar, así que aquí se
## recupera el control después de que todos los _ready hayan terminado. También
## aleja la cámara cuando Eren se transforma para que el titán gigante quepa.

const BASE_CAMERA_POS := Vector3(0.0, 3.5, 9.0)
const TITAN_CAMERA_POS := Vector3(0.0, 9.0, 24.0)
const BASE_LOOK_AT := Vector3(0.0, 1.1, 0.0)
const TITAN_LOOK_AT := Vector3(0.0, 8.0, 0.0)

@onready var preview_camera: Camera3D = $PreviewCamera
@onready var eren: Node = $Eren

var _ready_frames: int = 0
var _last_form: String = "base"


func _ready() -> void:
	call_deferred("_activate_preview_camera")
	_apply_camera(true)


func _activate_preview_camera() -> void:
	if is_instance_valid(preview_camera):
		preview_camera.current = true


func _process(delta: float) -> void:
	if not is_instance_valid(preview_camera):
		return
	# Durante los primeros frames el jugador todavía puede activar su cámara.
	if _ready_frames < 4:
		_ready_frames += 1
		preview_camera.current = true
	_apply_camera(false, delta)


func _apply_camera(immediate: bool, delta: float = 0.0) -> void:
	var form := "base"
	if is_instance_valid(eren) and eren.has_method("get_form"):
		form = String(eren.call("get_form"))
	var is_titan := form == "titan"

	# Al transformarse, coloca la cámara encuadrada de golpe para que el titán
	# gigante no quede fuera de pantalla durante la transición.
	if form != _last_form:
		_last_form = form
		_apply_camera(true)
		return

	var target_pos := TITAN_CAMERA_POS if is_titan else BASE_CAMERA_POS
	var target_look := TITAN_LOOK_AT if is_titan else BASE_LOOK_AT

	if immediate:
		preview_camera.global_position = target_pos
	else:
		var t := clampf(delta * 4.0, 0.0, 1.0)
		preview_camera.global_position = preview_camera.global_position.lerp(target_pos, t)
	preview_camera.look_at(target_look)

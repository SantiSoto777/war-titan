extends SceneTree
## Captura los pies del TITAN1 en idle y caminar, y los marcadores de la
## asistencia de nuca desde delante y desde detrás del titán.

const MEDIA := "res://tests/capturas"

var _player: Node3D
var _world: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	get_root().size = Vector2i(1280, 720)

	_world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(_world)
	for i in 40:
		await process_frame

	_player = _world.get_node_or_null("Player") as Node3D
	var titan1 := _world.get_node_or_null("TITAN1") as Node3D
	var titan2 := _world.get_node_or_null("CharacterBody3D2") as Node3D
	print("POS player=", _player.global_position, " t1=", titan1.global_position,
		" t2=", titan2.global_position)

	for node in get_nodes_in_group("titan"):
		node.set_physics_process(false)
	_player.set_physics_process(false)

	# ---------- Pies del TITAN1 ----------
	var ap := titan1.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skel := titan1.find_child("Skeleton3D", true, false) as Skeleton3D
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 2000.0
	get_root().add_child(cam)
	cam.current = true

	await _pose_and_shot(ap, skel, titan1, cam, "human_000093", 1.2,
		"idle", Vector3(17, 4.5, 19))
	await _pose_and_shot(ap, skel, titan1, cam, "human_000093", 4.2,
		"idle2", Vector3(-18, 5.0, 14))
	await _pose_and_shot(ap, skel, titan1, cam, "human_000064", 0.7,
		"walk", Vector3(17, 4.5, 19))
	await _pose_and_shot(ap, skel, titan1, cam, "human_000064", 1.7,
		"walk2", Vector3(-18, 5.0, 14))

	# ---------- Marcadores de la asistencia ----------
	var assist: Node = _player.get_node_or_null(^"NapeAssist")
	var player_cam := _player.get("camera") as Camera3D
	var pivot := _player.get("camera_pivot") as Node3D
	player_cam.current = true

	# Desde delante del titán más cercano.
	var target := titan2
	var front := target.global_position + Vector3(11, 9, 34)
	_player.global_position = front
	pivot.look_at(target.global_position + Vector3(0, 10, 0), Vector3.UP)
	await _wait_frames(20)
	await _capture(MEDIA + "/_assist_01_front.png")
	print("assist front target=", assist.call("get_target_titan"),
		" nape=", assist.call("get_nape_point"))

	# Desde arriba y detrás: la nuca debe quedar como ancla activa.
	var behind := target.global_position - target.global_transform.basis.z.normalized() * 30.0
	behind.y = target.global_position.y + 20.0
	_player.global_position = behind
	var nape: Vector3 = assist.call("get_nape_point")
	pivot.look_at(nape, Vector3.UP)
	await _wait_frames(20)
	await _capture(MEDIA + "/_assist_02_behind.png")
	print("assist behind aim=", assist.call("get_hook_aim_point", player_cam.global_position),
		" nape=", nape, " at_nape=", assist.call("is_at_nape", nape + Vector3(0, 0, -2), 3.0))

	print("ASSIST_SHOTS_DONE")
	quit()


func _pose_and_shot(
	ap: AnimationPlayer,
	skel: Skeleton3D,
	titan: Node3D,
	cam: Camera3D,
	clip: String,
	time: float,
	label: String,
	offset: Vector3
) -> void:
	# Sin mezcla y a velocidad normal, para que la pose sea exactamente la del clip.
	ap.playback_default_blend_time = 0.0
	ap.speed_scale = 1.0
	ap.play(clip, 0.0)
	ap.seek(time, true)
	await _wait_frames(6)

	var left := skel.find_bone("LeftToeBase")
	var right := skel.find_bone("RightToeBase")
	var left_pos := skel.global_transform * skel.get_bone_global_pose(left).origin
	var right_pos := skel.global_transform * skel.get_bone_global_pose(right).origin
	print("POSE %s pie_izq_y=%.2f pie_der_y=%.2f base_y=%.2f" % [
		label, left_pos.y, right_pos.y, titan.global_position.y])

	cam.current = true
	await _shot(cam, titan.global_position + offset,
		titan.global_position + Vector3(0, 3.0, 0), MEDIA + "/_titan1_%s_feet.png" % label)


func _shot(camera: Camera3D, from: Vector3, to: Vector3, path: String) -> void:
	camera.global_position = from
	camera.look_at(to, Vector3.UP)
	camera.current = true
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(path)
	print("SHOT ", path)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	image.save_png(path)
	print("SHOT ", path)


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame

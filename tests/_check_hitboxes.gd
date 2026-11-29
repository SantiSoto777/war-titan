extends SceneTree
## Compara la posición real de cada hitbox con el hueso al que debería seguir.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await process_frame

	var player := world.get_node_or_null("Player")
	for titan_name in ["TITAN1", "CharacterBody3D2", "TITAN3"]:
		var titan := world.get_node_or_null(titan_name)
		if titan == null:
			continue
		var skel: Skeleton3D = titan.call("_find_visible_skeleton")
		var hitboxes: Node3D = titan.get_node_or_null("Hitboxes")
		print("=== ", titan_name, " skeleton=", skel.get_path() if skel else "null")
		for area_node in hitboxes.get_children():
			var area := area_node as Area3D
			if area == null:
				continue
			var wanted: String = str(titan.get("HITBOX_BONE_MAP").get(area.name, ""))
			var idx := skel.find_bone(wanted)
			if idx < 0:
				idx = titan.call("_find_titan_bone_by_suffix", wanted)
			var bone_pos := skel.global_transform * skel.get_bone_global_pose(idx).origin if idx >= 0 else Vector3.ZERO
			var sep := area.global_position.distance_to(bone_pos)
			print("  ", area.name, " area=", area.global_position.snapped(Vector3.ONE * 0.01),
				" bone=", wanted, " pos=", bone_pos.snapped(Vector3.ONE * 0.01),
				" sep=", snappedf(sep, 0.01))

	var assist: Node = player.get_node_or_null("NapeAssist")
	if assist != null:
		print("ASIST nape=", assist.call("get_nape_point").snapped(Vector3.ONE * 0.01),
			" target=", (assist.call("get_target_titan").name if assist.call("get_target_titan") != null else "null"),
			" at_player=", assist.call("is_at_nape", player.global_position, 3.0),
			" aim=", assist.call("get_hook_aim_point", player.global_position).snapped(Vector3.ONE * 0.01))
	quit()

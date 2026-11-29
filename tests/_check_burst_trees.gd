extends SceneTree
## Comprueba:
##  - la altura real de los árboles tras subir la escala,
##  - que el doble espacio con un gancho en la nuca lleva al jugador a la
##    posición de insta-kill y que el golpe mata al titán,
##  - que el marcador de gancho devuelve un punto válido.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 40:
		await process_frame

	_report_trees(world)

	var player := world.get_node_or_null("Player") as Node3D
	var assist: Node = player.get_node_or_null(^"NapeAssist") if player != null else null
	if player == null or assist == null:
		print("FALTAN PLAYER/ASISTENCIA")
		quit()
		return

	for titan in get_nodes_in_group("titan"):
		titan.set_physics_process(false)

	var target := assist.call("get_target_titan") as Node3D
	if target == null:
		print("SIN TITÁN OBJETIVO")
		quit()
		return

	var nape: Vector3 = assist.call("get_nape_point")
	var forward := target.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var start := nape - forward * 6.0 + Vector3.DOWN * 1.0

	player.global_position = start
	player.set("velocity", Vector3.ZERO)
	for i in 3:
		await physics_frame

	# Simula el gancho clavado en la nuca (incluye el nodo ancla real).
	var nape_area: Node3D = assist.call("_anchor_area", "Nape")
	player.set("left_hook_active", true)
	player.set("left_hook_position", nape)
	player.set("_left_hook_target", nape_area)
	player.set("right_hook_active", false)
	player.set("_last_jump_press_time", Time.get_ticks_msec() / 1000.0 - 0.1)
	print("hooked_to_nape=", player.call("is_hooked_to_nape"),
		" hooked_titan=", player.call("_get_hooked_nape_titan"))
	await process_frame
	await process_frame
	await process_frame
	var hud: Label = assist.get("_hud_label") as Label
	print("hud_text=", hud.text if hud != null else "<null>")
	player.call("_handle_jump_press")
	print("burst_left=%.2f target=%s" % [
		float(player.get("_nape_burst_left")), str(player.get("_nape_burst_target"))])

	var best_distance := 999.0
	var best_at_nape := false
	for i in 90:
		await physics_frame
		var live_nape: Vector3 = assist.call("get_nape_point")
		var d: float = player.global_position.distance_to(nape)
		best_distance = minf(best_distance, d)
		var at_nape := bool(assist.call("is_at_nape", player.global_position, 2.8))
		best_at_nape = best_at_nape or at_nape
		if i < 26 or at_nape:
			print("f%02d d=%.2f dLive=%.2f burst=%.2f hold=%.2f atk=%.2f hp=%.0f pos=%s nape=%s tgt=%s" % [
				i, d, player.global_position.distance_to(live_nape),
				float(player.get("_nape_burst_left")),
				float(player.get("_nape_burst_hold_left")),
				float(player.get("attack_timer")),
				float(target.get("current_health")),
				str(player.global_position.round()),
				str(live_nape.round()),
				str(Vector3(player.get("_nape_burst_target")).round())])
		if bool(target.get("is_dead")):
			break

	print("dist_min_a_nuca=%.2f  is_at_nape=%s (alguna vez=%s)  titan_muerto=%s  hp=%.0f" % [
		best_distance,
		str(assist.call("is_at_nape", player.global_position, 2.8)),
		str(best_at_nape),
		str(target.get("is_dead")),
		float(target.get("current_health"))])

	# Marcador de gancho: apuntando al titán debe devolver un impacto.
	var preview: Dictionary = player.call("get_hook_aim_preview", false)
	print("preview keys=", preview.keys(), " hit=", preview.get("hit"),
		" titan=", preview.get("is_titan"), " dist=%.1f" % float(preview.get("distance", 0.0)))

	print("BURST_TREES_DONE")
	quit()


func _report_trees(world: Node) -> void:
	var forest := world.get_node_or_null("Forest")
	if forest == null:
		print("SIN BOSQUE")
		return

	var tallest := 0.0
	var shortest := 999.0
	var count := 0
	for child in forest.get_children():
		if not (child is CosmoTreeGen):
			continue
		count += 1
		var box := AABB()
		var first := true
		for mi in (child as CosmoTreeGen).get_meshes(0):
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		tallest = maxf(tallest, box.size.y)
		shortest = minf(shortest, box.size.y)

	print("ARBOLES=%d altura=%.1f..%.1f m" % [count, shortest, tallest])

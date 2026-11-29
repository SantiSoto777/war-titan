extends SceneTree
## Mide en el mundo real (poses actualizadas) la altura de los pies y la cadera
## de cada clip de cada titán, y la separación máxima entre pies.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 40:
		await process_frame

	var titans := {
		"TITAN1": world.get_node_or_null("TITAN1"),
		"TITAN2": world.get_node_or_null("CharacterBody3D2"),
		"TITAN3": world.get_node_or_null("TITAN3"),
	}
	var player := world.get_node_or_null("Player") as Node3D
	if player != null:
		player.set_physics_process(false)

	for key in titans:
		var titan := titans[key] as Node3D
		if titan == null:
			continue
		titan.set_physics_process(false)

	for key in titans:
		var titan := titans[key] as Node3D
		if titan == null:
			continue
		await _measure(titan, key)

	print("MEASURE_DONE")
	quit()


func _measure(titan: Node3D, label: String) -> void:
	var ap := titan.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skel: Skeleton3D = titan.call("_find_visible_skeleton")
	if ap == null or skel == null:
		print("%s SIN AnimationPlayer/Skeleton" % label)
		return

	var left := skel.find_bone("mixamorig_LeftToeBase")
	var right := skel.find_bone("mixamorig_RightToeBase")
	var hips := skel.find_bone("mixamorig_Hips")
	var base_y := titan.global_position.y
	var s := titan.scale.y

	print("=== %s base_y=%.2f escala=%.2f idle=%s walk=%s ===" % [
		label, base_y, s, titan.get("idle_animation"), titan.get("walk_animation")])

	for clip_name in ap.get_animation_list():
		var clip := ap.get_animation(clip_name)
		if clip == null:
			continue
		var steps := 24
		var lo := INF
		var hi := -INF
		var hips_lo := INF
		var hips_hi := -INF
		var sep_max := 0.0
		ap.speed_scale = 1.0
		ap.play(clip_name)
		for i in steps:
			ap.seek(clip.length * float(i) / float(steps), true)
			await process_frame
			var lp := skel.global_transform * skel.get_bone_global_pose(left).origin
			var rp := skel.global_transform * skel.get_bone_global_pose(right).origin
			var hp := skel.global_transform * skel.get_bone_global_pose(hips).origin
			var low := minf(lp.y, rp.y)
			lo = minf(lo, low)
			hi = maxf(hi, low)
			hips_lo = minf(hips_lo, hp.y)
			hips_hi = maxf(hips_hi, hp.y)
			sep_max = maxf(sep_max, Vector2(lp.x - rp.x, lp.z - rp.z).length())
		# Alturas relativas al origen del titán, en metros de mundo.
		print("  %-14s len=%.2f  pie_bajo=%.2f..%.2f  cadera=%.2f..%.2f  sep_max=%.2f  -> paso=%.2f m/s" % [
			clip_name, clip.length,
			lo - base_y, hi - base_y, hips_lo - base_y, hips_hi - base_y,
			sep_max, (sep_max * 2.0) / maxf(clip.length, 0.001)])

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await physics_frame

	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var titans := {}
	for n in names:
		var t: Node3D = world.get_node_or_null(n)
		titans[n] = {"node": t, "avoid_frames": 0, "events": 0, "prev": false}

	for f in 600:
		await physics_frame
		for n in titans.keys():
			var d: Dictionary = titans[n]
			var t: Node3D = d["node"]
			if t == null:
				continue
			var active: bool = float(t.get("_avoid_time_left")) > 0.0
			if active:
				d["avoid_frames"] = int(d["avoid_frames"]) + 1
			if active and not bool(d["prev"]):
				d["events"] = int(d["events"]) + 1
				print("AVOID inicio frame=", f, " ", n,
					" pos=", t.global_position.snapped(Vector3.ONE * 0.1))
			d["prev"] = active

	for n in titans.keys():
		var d: Dictionary = titans[n]
		print("RES ", n, " eventos=", d["events"], " frames=", d["avoid_frames"])
	quit()

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(world)
	for i in 30:
		await process_frame
	var names := ["TITAN1", "CharacterBody3D2", "TITAN3"]
	var titans := []
	for n in names:
		titans.append(world.get_node_or_null(n))
	var player := world.get_node_or_null("Player")
	print("INICIO player=", player.global_position.snapped(Vector3.ONE * 0.1))
	for t in titans:
		if t == null:
			continue
		var shape := t.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var cap := shape.shape as CapsuleShape3D if shape != null else null
		var altura := 0.0
		if cap != null:
			altura = cap.height * t.global_transform.basis.get_scale().y
		print("  ", t.name, " pos=", t.global_position.snapped(Vector3.ONE * 0.1),
			" scale=", t.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01),
			" radio=", ( snappedf(cap.radius, 0.2) if cap != null else -1.0 ),
			" altura=", snappedf(altura, 0.1))

	for i in 60:
		await process_frame
	print("FINAL player=", player.global_position.snapped(Vector3.ONE * 0.1))
	for t in titans:
		if t == null:
			continue
		var ap := t.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var speed := -1.0
		if ap != null:
			speed = ap.speed_scale
		print("  ", t.name, " pos=", t.global_position.snapped(Vector3.ONE * 0.1),
			" anim=", ap.current_animation if ap != null else "null",
			" speed=", snappedf(speed, 0.01), " vivo=", is_instance_valid(t))
	quit()

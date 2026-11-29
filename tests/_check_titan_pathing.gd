extends SceneTree
## Comprueba que los titanes pueden atravesar el bosque: coloca al jugador en
## medio de los árboles y mide cuánto avanza cada titán en 25 s de física.

var _world: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_world = load("res://scenes/mundo/world.tscn").instantiate()
	get_root().add_child(_world)
	for i in 60:
		await physics_frame

	var player := _world.get_node_or_null("Player") as CharacterBody3D
	var titans: Array = []
	for c in _world.get_children():
		if c is CharacterBody3D and c != player:
			titans.append(c)

	if player != null:
		# Congela al jugador dentro del bosque del oeste para obligar a los
		# titanes a cruzar los árboles.
		player.set_physics_process(false)
		player.global_position = Vector3(-150.0, 2.0, 100.0)

	var start: Dictionary = {}
	for t in titans:
		var shape := t.get_node_or_null("CollisionShape3D") as CollisionShape3D
		var capsule := shape.shape as CapsuleShape3D if shape != null else null
		var s: Vector3 = t.global_transform.basis.get_scale()
		var box := AABB()
		var first := true
		for mi in t.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		print("TITAN %s escala=%s pos=%s radio_local=%.2f radio_mundo=%.2f alto_mundo=%.2f modelo=%s" % [
			t.name, s, t.global_position,
			capsule.radius if capsule != null else -1.0,
			capsule.radius * s.x if capsule != null else -1.0,
			capsule.height * s.y if capsule != null else -1.0,
			box.size])
		start[t] = t.global_position

	for i in 60 * 25:
		await physics_frame

	for t in titans:
		var moved: float = t.global_position.distance_to(start[t])
		var to_player: float = t.global_position.distance_to(player.global_position) if player != null else -1.0
		var gap := _nearest_tree_gap(t.global_position)
		print("TITAN %s avanzó=%.1f m dist_jugador=%.1f m árbol_más_cercano=%.1f m" % [
			t.name, moved, to_player, gap])

	print("PATHING_DONE")
	quit()


func _nearest_tree_gap(pos: Vector3) -> float:
	var forest := _world.get_node_or_null("Forest")
	if forest == null:
		return -1.0
	var best := 1e20
	for c in forest.get_children():
		if c is Node3D:
			var d := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
			best = minf(best, d)
	return best

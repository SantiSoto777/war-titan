extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var sound := root.get_node_or_null("AotSound")

	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/ui/pause_menu.tscn"]:
		var scene := load(path) as PackedScene
		var inst := scene.instantiate()
		root.add_child(inst)
		for i in 8:
			await process_frame

		print(path, " has_method=", inst.has_method("_ui_click"),
			" sound=", sound != null, " children0=", sound.get_child_count() if sound else -1)
		var click := _count_children(sound, "AotSound_ui_click")
		var back := _count_children(sound, "AotSound_ui_click_back")

		# Llama directamente a los ayudantes: los reproductores se crean en el
		# mismo frame, antes de que terminen y se liberen.
		var before_total := sound.get_child_count()
		inst.call("_ui_click")
		var after_click := sound.get_child_count()
		inst.call("_ui_back")
		var after_back := sound.get_child_count()
		print(path, " click=", after_click - before_total,
			" back=", after_back - after_click)

		inst.queue_free()
		await process_frame

	sound.call("stop_all")
	quit(0)


func _count_children(node: Node, prefix: String) -> int:
	if node == null:
		return 0
	var n := 0
	for child in node.get_children():
		if child.name.begins_with(prefix):
			n += 1
	return n

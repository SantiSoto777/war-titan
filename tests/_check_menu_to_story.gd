extends SceneTree
## Entra al modo historia exactamente como el jugador: menú principal ->
## "MODO HISTORIA" -> pantalla de carga -> Trost con el director.
## Uso: godot --headless --path . -s res://tests/_check_menu_to_story.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	for i in 10:
		await process_frame
	var menu := current_scene
	menu.call("_show_mode_select")
	await process_frame
	# Pulsa el botón "MODO HISTORIA" del panel de modos.
	var pressed := false
	for b in menu.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("MODO HISTORIA"):
			(b as Button).pressed.emit()
			pressed = true
			break
	print("botón MODO HISTORIA pulsado: ", pressed)
	var t0 := Time.get_ticks_msec()
	var ok := false
	var last_status := ""
	while Time.get_ticks_msec() - t0 < 120000:
		await process_frame
		var cs := current_scene
		if cs == null:
			continue
		var label := cs.get_node_or_null("Panel/VBox/StatusLabel") as Label
		if label != null and label.text != last_status:
			last_status = label.text
			if last_status.begins_with("Error") or last_status.begins_with("No se pudo"):
				print("PANTALLA DE CARGA: ", last_status)
				break
		if cs.scene_file_path == "res://scenes/historia/trost.tscn" and cs.get_node_or_null("StoryDirector") != null:
			ok = true
			break
	print("escena actual: ", current_scene.scene_file_path if current_scene else "-")
	print("RESULTADO: ", "OK — la historia arranca en Trost" if ok else "FALLA")
	quit(0 if ok else 1)

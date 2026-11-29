extends SceneTree
## Ejecuta una escena suelta de la historia (intro / thomas / marco) y saca
## capturas cada pocos segundos. Escena: variable STORY_SCENE; carpeta: SHOTS_OUT.

var _out := "user://shots_story/"


func _initialize() -> void:
	if OS.get_environment("SHOTS_OUT") != "":
		_out = OS.get_environment("SHOTS_OUT").replace("\\", "/") + "/"
	DirAccess.make_dir_recursive_absolute(_out if _out.is_absolute_path() else ProjectSettings.globalize_path(_out))
	_run.call_deferred()


func _run() -> void:
	var which := OS.get_environment("STORY_SCENE") if OS.get_environment("STORY_SCENE") != "" else "intro"
	var every := float(OS.get_environment("SHOT_EVERY")) if OS.get_environment("SHOT_EVERY") != "" else 2.5
	root.set_meta("game_mode", "story")
	root.set_meta("story_start_chapter", 0)
	root.set_meta("story_test_scene", which)
	root.set_meta("story_test_done", false)
	change_scene_to_file("res://scenes/historia/trost.tscn")
	var t := 0.0
	var next := float(OS.get_environment("SHOT_START")) if OS.get_environment("SHOT_START") != "" else 3.0
	var n := 0
	var advance := 0.0
	while t < 240.0 and not bool(root.get_meta("story_test_done", false)):
		await process_frame
		var dt := 1.0 / 60.0
		t += dt
		# Pasa los diálogos como lo haría el jugador (Espacio) cada 3 s.
		advance += dt
		if advance > 3.0:
			advance = 0.0
			var ui := current_scene.find_child("StoryUI", true, false) if current_scene != null else null
			if ui != null and ui.has_signal("advance_pressed"):
				ui.emit_signal("advance_pressed")
		if t >= next:
			next += every
			await RenderingServer.frame_post_draw
			n += 1
			root.get_texture().get_image().save_png(_out + "%s_%02d.png" % [which, n])
	print("escena ", which, " terminada en ", snappedf(t, 0.1), " s  capturas=", n, "  completa=", root.get_meta("story_test_done", false))
	quit()

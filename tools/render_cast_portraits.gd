extends SceneTree
## Renderiza el retrato (busto) de cada personaje del reparto en
## assets/ui/retratos/cast/<id>.png. Ejecutar SIN --headless (necesita GPU):
##   Godot_console.exe --path . --resolution 1280x720 -s res://tools/render_cast_portraits.gd

const Roster := preload("res://scripts/personajes/aot_roster.gd")
const Actor := preload("res://scripts/personajes/aot_character.gd")
const OUT_DIR := "res://assets/ui/retratos/cast/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var vp := Node3D.new()
	get_root().add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.13, 0.1)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.8, 0.72)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.92, 0.8)
	key.rotation_degrees = Vector3(-25, 35, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.7
	rim.light_color = Color(0.7, 0.8, 1.0)
	rim.rotation_degrees = Vector3(-10, 200, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.current = true

	for id: String in Roster.ORDER:
		var a := Actor.new()
		a.model = load(Roster.glb_path(id))
		a.odm_gear = false
		a.gravity = 0.0
		vp.add_child(a)
		for i in 8:
			await process_frame
		await process_frame
		var head := a.get_node("Hitboxes/Head") as Node3D
		var hp := head.global_position + Vector3(0, -0.05, 0)
		cam.global_position = hp + Vector3(0.18, 0.08, 1.3)
		cam.look_at(hp + Vector3(0, 0.0, 0), Vector3.UP)
		for i in 30:
			await process_frame
		var full := get_root().get_texture().get_image()
		var side := mini(full.get_width(), full.get_height())
		var img := full.get_region(Rect2i((full.get_width() - side) / 2, (full.get_height() - side) / 2, side, side))
		img.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + id + ".png"))
		print("retrato ", id, " cabeza=", hp.snapped(Vector3.ONE * 0.01), " cam=", cam.global_position.snapped(Vector3.ONE * 0.01), " current=", cam.current)
		a.queue_free()
		await process_frame
	quit()

extends Control

@export_file("*.tscn") var target_scene_path: String = "res://scenes/mundo/world.tscn"

@onready var progress_bar: ProgressBar = $Panel/VBox/ProgressBar
@onready var status_label: Label = $Panel/VBox/StatusLabel

var _loading := false


const AOT := preload("res://scripts/ui/aot_theme.gd")


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Fondo propio (la muralla y el Colosal) y barra con el estilo AoT.
	var bg := get_node_or_null("Background") as TextureRect
	if bg != null and AOT.tex("bg_carga") != null:
		bg.texture = AOT.tex("bg_carga")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	AOT.apply(self)
	if progress_bar != null:
		progress_bar.add_theme_stylebox_override("background", AOT.box("bar_frame", 16, 0, 0, 0))
		progress_bar.add_theme_stylebox_override("fill", AOT.box("bar_gold", 16, 0, 0, 0))
	if status_label != null:
		status_label.add_theme_font_override("font", AOT.font())
		status_label.add_theme_color_override("font_color", AOT.GOLD)
	_start_loading()


## Cambia la escena a cargar (aunque ya hubiera empezado con otra: el menú
## añade esta pantalla y luego le dice si es el arcade o Trost).
func start_loading(scene_path: String) -> void:
	if scene_path == target_scene_path and _loading:
		return
	target_scene_path = scene_path
	_loading = false
	_start_loading()


func _start_loading() -> void:
	if _loading:
		return
	_loading = true
	if progress_bar:
		progress_bar.value = 0
	if status_label:
		status_label.text = "Cargando..."
	var err := ResourceLoader.load_threaded_request(target_scene_path)
	if err != OK:
		if status_label:
			status_label.text = "Error al cargar la escena."
		_loading = false


func _process(_delta: float) -> void:
	if not _loading:
		return

	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(target_scene_path, progress)

	if progress_bar and progress.size() > 0:
		progress_bar.value = float(progress[0]) * 100.0

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if status_label and progress.size() > 0:
				status_label.text = "Cargando... %d%%" % int(float(progress[0]) * 100.0)
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			if progress_bar:
				progress_bar.value = 100.0
			if status_label:
				status_label.text = "Completado"
			var res := ResourceLoader.load_threaded_get(target_scene_path)
			if res is PackedScene:
				get_tree().change_scene_to_packed(res)
			else:
				if status_label:
					status_label.text = "No se pudo abrir la escena."
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = false
			if status_label:
				status_label.text = "Error al cargar la escena."

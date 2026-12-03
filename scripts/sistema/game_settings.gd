extends Node

const CONFIG_PATH := "user://settings.cfg"
const DEFAULT_SENSITIVITY := 0.002
const DEFAULT_VOLUME := 1.0
const DEFAULT_RESOLUTION_SCALE := 1.0

const REMAPPABLE_ACTIONS := [
	"move_left",
	"move_forward",
	"move_back",
	"move_right",
	"sprint",
	"jump",
	"climb",
	"hook_left",
	"hook_right",
	"attack",
	"attack_heavy",
	"transform",
	"eren_transform",
	"roar",
]

const ACTION_LABELS := {
	"move_left": "Mover izquierda",
	"move_forward": "Mover adelante",
	"move_back": "Mover atrás",
	"move_right": "Mover derecha",
	"sprint": "Correr",
	"jump": "Saltar / Impulso",
	"climb": "Deslizarse",
	"hook_left": "Gancho izquierdo",
	"hook_right": "Gancho derecho",
	"attack": "Atacar (clic izquierdo)",
	"attack_heavy": "Atacar fuerte (clic derecho)",
	"transform": "Habilidad (cadetes)",
	"eren_transform": "Transformarse (Eren, H)",
	"roar": "Rugido de Eren (G)",
}

## Calidad gráfica. AUTO elige BAJO en GPUs integradas (Intel UHD/Iris,
## AMD Vega/Radeon Graphics) y ALTO en tarjetas dedicadas.
enum Quality { AUTO = -1, LOW = 0, MEDIUM = 1, HIGH = 2, ULTRA = 3 }
const QUALITY_NAMES := {
	Quality.AUTO: "Automática",
	Quality.LOW: "Baja (GPU integrada)",
	Quality.MEDIUM: "Media",
	Quality.HIGH: "Alta",
	Quality.ULTRA: "Ultra (GPU dedicada)",
}
## Escala de render recomendada por calidad (se usa si el jugador no la tocó).
const QUALITY_RESOLUTION := {Quality.LOW: 0.7, Quality.MEDIUM: 0.85, Quality.HIGH: 1.0, Quality.ULTRA: 1.0}

var mouse_sensitivity: float = DEFAULT_SENSITIVITY
var master_volume: float = DEFAULT_VOLUME
var resolution_scale: float = DEFAULT_RESOLUTION_SCALE
var quality_setting: int = Quality.AUTO
## Cámara con el eje vertical invertido (opción de Ajustes).
var invert_camera_y: bool = false
## True si el jugador movió el slider de resolución a mano.
var resolution_custom: bool = false

var _fps_layer: CanvasLayer = null
var _fps_label: Label = null
var _fps_left: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_all()
	set_process(false)


func apply_all() -> void:
	apply_volume()
	apply_graphics()


# ==========================================
# CALIDAD GRÁFICA
# ==========================================

func is_integrated_gpu() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or kind == RenderingDevice.DEVICE_TYPE_CPU:
		return true
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	for hint in ["intel", "uhd", "iris", "radeon(tm) graphics", "vega", "radeon graphics", "llvmpipe"]:
		if adapter.contains(hint):
			return true
	return false


## Calidad real que se aplica (resuelve AUTO).
func get_quality() -> int:
	if quality_setting != Quality.AUTO:
		return clampi(quality_setting, Quality.LOW, Quality.ULTRA)
	return Quality.LOW if is_integrated_gpu() else Quality.HIGH


func set_quality(value: int) -> void:
	quality_setting = clampi(value, Quality.AUTO, Quality.ULTRA)
	if not resolution_custom:
		resolution_scale = QUALITY_RESOLUTION[get_quality()]
	apply_graphics()
	# Lo que depende del mundo (sombras, niebla, árboles) se reaplica en caliente.
	var scene := get_tree().current_scene if get_tree() else null
	if scene != null:
		apply_graphics_to_world(scene)


## Ajustes globales del render (no dependen de la escena cargada).
func apply_graphics() -> void:
	var q := get_quality()
	apply_resolution_scale()

	var vp := _root_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_2X if q == Quality.ULTRA else (Viewport.MSAA_DISABLED if q < Quality.HIGH else vp.msaa_3d)
		# Más agresivo con el LOD automático de las mallas importadas.
		vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][q]
		vp.use_occlusion_culling = false

	var shadow_size: int = [1024, 2048, 4096, 4096][q]
	RenderingServer.directional_shadow_atlas_set_size(shadow_size, true)
	var filter: int = [
		RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	][q]
	RenderingServer.directional_soft_shadow_filter_set_quality(filter)
	RenderingServer.positional_soft_shadow_filter_set_quality(filter)

	# LODs del bosque (los lee forest.gd al generar los árboles). Los árboles
	# miden ~50 m, así que los cortes van más lejos que en el plugin.
	# Los árboles gigantes miden ~80 m: el LOD se mide desde el centro de su
	# caja (≈40 m de altura), así que los cortes van lejos.
	ProjectSettings.set_setting("cosmo_tree_gen/generator/lod1_distance", [100.0, 130.0, 160.0, 220.0][q])
	ProjectSettings.set_setting("cosmo_tree_gen/generator/lod2_distance", [200.0, 260.0, 320.0, 420.0][q])
	ProjectSettings.set_setting("cosmo_tree_gen/generator/lod_end_distance", [650.0, 0.0, 0.0, 0.0][q])
	# OJO: el plugin agranda cada hoja √(1/proporción). Con 0,1 las hojas
	# lejanas salían 3,2 veces más grandes y se veían como manchas: se
	# conserva al menos un 30 % (hojas como mucho 1,8 veces mayores).
	ProjectSettings.set_setting("cosmo_tree_gen/generator/lod1_ratio", [0.55, 0.6, 0.7, 0.8][q])
	ProjectSettings.set_setting("cosmo_tree_gen/generator/lod2_ratio", [0.3, 0.35, 0.4, 0.5][q])


## El bosque genera LODs en calidad baja y media (en alta se ve a tope).
func forest_uses_lod() -> bool:
	return get_quality() < Quality.HIGH


## Ajustes que dependen del mundo: entorno, luz, cámaras y árboles. Lo llama
## world_character_selector.gd cuando el mundo ya está listo.
func apply_graphics_to_world(root: Node) -> void:
	if root == null:
		return
	var q := get_quality()

	for node in root.find_children("*", "WorldEnvironment", true, false):
		var env := (node as WorldEnvironment).environment
		if env == null:
			continue
		if not env.has_meta("orig_fog_density"):
			env.set_meta("orig_fog_density", env.fog_density)
			env.set_meta("orig_glow", env.glow_enabled)
		if not env.has_meta("orig_ssao"):
			env.set_meta("orig_ssao", env.ssao_enabled)
			env.set_meta("orig_ssr", env.ssr_enabled)
			env.set_meta("orig_ssil", env.ssil_enabled)
			env.set_meta("orig_sdfgi", env.sdfgi_enabled)
			env.set_meta("orig_vfog", env.volumetric_fog_enabled)
		# Alta: lo que traiga el mapa. Ultra: además oclusión ambiental y reflejos.
		env.ssao_enabled = (bool(env.get_meta("orig_ssao")) and q >= Quality.HIGH) or q == Quality.ULTRA
		env.ssr_enabled = (bool(env.get_meta("orig_ssr")) and q >= Quality.HIGH) or q == Quality.ULTRA
		env.ssil_enabled = bool(env.get_meta("orig_ssil")) and q >= Quality.HIGH
		env.sdfgi_enabled = bool(env.get_meta("orig_sdfgi")) and q >= Quality.HIGH
		env.volumetric_fog_enabled = bool(env.get_meta("orig_vfog")) and q >= Quality.HIGH
		env.glow_enabled = bool(env.get_meta("orig_glow")) and q > Quality.LOW
		# La niebla tapa el corte de distancia de la cámara y de los árboles.
		var fog := float(env.get_meta("orig_fog_density"))
		env.fog_density = [maxf(fog, 0.0045), maxf(fog, 0.003), fog, fog][q]
		# Mapas sin bosque (Trost) piden menos niebla: se ve el Colosal a lo lejos.
		if env.has_meta("fog_cap"):
			env.fog_density = minf(env.fog_density, float(env.get_meta("fog_cap")))

	for node in root.find_children("*", "DirectionalLight3D", true, false):
		var light := node as DirectionalLight3D
		if not light.has_meta("orig_shadow_distance"):
			light.set_meta("orig_shadow_distance", light.directional_shadow_max_distance)
			light.set_meta("orig_shadow_mode", light.directional_shadow_mode)
		if q >= Quality.HIGH:
			light.directional_shadow_max_distance = float(light.get_meta("orig_shadow_distance"))
			light.directional_shadow_mode = int(light.get_meta("orig_shadow_mode"))
		else:
			# 2 cascadas en vez de 4: los árboles se dibujan la mitad de veces.
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			light.directional_shadow_max_distance = [90.0, 160.0][q]

	for node in root.find_children("*", "Node3D", true, false):
		if node is Camera3D or _is_tpc_rig(node):
			_apply_camera_far(node)
	# El jugador crea su cámara de tercera persona más tarde (plugin TPC):
	# también se ajustan las cámaras que entren después en el árbol.
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)

	var forest := root.get_node_or_null(^"Forest")
	if forest != null:
		for tree in forest.get_children():
			_apply_tree_quality(tree, q)


func _on_node_added(node: Node) -> void:
	if node is Camera3D or _is_tpc_rig(node):
		# Diferido: el código que crea la cámara suele copiar su `far` justo
		# después de añadirla.
		_apply_camera_far.call_deferred(node)


## El rig ThirdPersonCamera (addon TPC) copia su propiedad `far` a la cámara
## en cada frame, así que hay que cambiarla en el rig, no solo en la cámara.
func _is_tpc_rig(node: Node) -> bool:
	var script := node.get_script() as Script
	return script != null and script.resource_path.ends_with("ThirdPersonCamera.gd")


func _apply_camera_far(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var far: float = [700.0, 1500.0, 4000.0, 5000.0][get_quality()]
	if _is_tpc_rig(node):
		if float(node.get("far")) > 300.0:
			node.set("far", far)
		return
	var cam := node as Camera3D
	# Las cámaras auxiliares (minimapas, viewports) se dejan como están.
	if cam != null and cam.far > 300.0:
		cam.far = far


func _apply_tree_quality(tree: Node, q: int) -> void:
	if not tree.has_method("get_meshes"):
		return
	# Solo el LOD 0 (árboles cercanos) proyecta sombra en baja/media: las
	# sombras de 131 árboles de ~8000 triángulos eran el mayor coste del juego.
	for lod in [1, 2]:
		for mi in tree.call("get_meshes", lod):
			(mi as GeometryInstance3D).cast_shadow = (
				GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q >= Quality.HIGH
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _root_viewport() -> Viewport:
	var vp := get_viewport()
	if vp == null and get_tree() and get_tree().root:
		vp = get_tree().root
	return vp


func apply_resolution_scale() -> void:
	var vp := _root_viewport()
	if vp == null:
		return
	var scale := clampf(resolution_scale, 0.5, 1.0)
	vp.scaling_3d_scale = scale
	# FSR 1.0 reescala con nitidez; a 100 % no hace falta.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.4


# ==========================================
# CONTADOR DE FPS (F3)
# ==========================================

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		toggle_fps_counter()


func toggle_fps_counter() -> void:
	if _fps_layer == null:
		_fps_layer = CanvasLayer.new()
		_fps_layer.layer = 120
		_fps_label = Label.new()
		_fps_label.position = Vector2(12, 8)
		_fps_label.add_theme_font_size_override("font_size", 18)
		_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_fps_label.add_theme_constant_override("outline_size", 6)
		_fps_layer.add_child(_fps_label)
		add_child(_fps_layer)
		_fps_layer.visible = false
	_fps_layer.visible = not _fps_layer.visible
	set_process(_fps_layer.visible)


func _process(delta: float) -> void:
	_fps_left -= delta
	if _fps_left > 0.0 or _fps_label == null:
		return
	_fps_left = 0.5
	var fps := Engine.get_frames_per_second()
	_fps_label.text = "%d FPS · calidad %s" % [fps, QUALITY_NAMES[get_quality()]]
	_fps_label.add_theme_color_override("font_color",
		Color(0.4, 1.0, 0.4) if fps >= 30 else Color(1.0, 0.5, 0.3))


## Fila "Calidad gráfica" para los menús de ajustes (se inserta tras `after`).
func build_quality_row(after: Node) -> OptionButton:
	if after == null or after.get_parent() == null:
		return null
	var parent := after.get_parent()
	var existing := parent.get_node_or_null(^"QualityRow")
	if existing != null:
		return existing.get_node(^"QualityOption") as OptionButton
	var row := HBoxContainer.new()
	row.name = "QualityRow"
	var lbl := Label.new()
	lbl.text = "Calidad gráfica"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var opt := OptionButton.new()
	opt.name = "QualityOption"
	for value in [Quality.AUTO, Quality.LOW, Quality.MEDIUM, Quality.HIGH, Quality.ULTRA]:
		opt.add_item(QUALITY_NAMES[value], value + 1)
	opt.selected = quality_setting + 1
	opt.item_selected.connect(func(index: int) -> void:
		set_quality(index - 1)
		save_settings())
	row.add_child(opt)
	parent.add_child(row)
	parent.move_child(row, after.get_index() + 1)
	_build_invert_row(row)
	return opt


## Fila "Invertir cámara (eje Y)" justo debajo de la calidad gráfica.
func _build_invert_row(after: Node) -> void:
	var parent := after.get_parent()
	if parent.get_node_or_null(^"InvertRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "InvertRow"
	var lbl := Label.new()
	lbl.text = "Invertir cámara (eje Y)"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var check := CheckButton.new()
	check.name = "InvertCheck"
	check.button_pressed = invert_camera_y
	check.toggled.connect(func(on: bool) -> void:
		invert_camera_y = on
		save_settings())
	row.add_child(check)
	parent.add_child(row)
	parent.move_child(row, after.get_index() + 1)


func apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus == -1:
		return
	var linear := clampf(master_volume, 0.0, 1.0)
	if linear <= 0.001:
		AudioServer.set_bus_mute(bus, true)
		AudioServer.set_bus_volume_db(bus, -80.0)
	else:
		AudioServer.set_bus_mute(bus, false)
		AudioServer.set_bus_volume_db(bus, linear_to_db(linear))


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	apply_volume()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.0002, 0.02)


func set_resolution_scale(value: float) -> void:
	resolution_scale = clampf(value, 0.5, 1.0)
	resolution_custom = true
	apply_resolution_scale()


func get_action_label(action: StringName) -> String:
	return ACTION_LABELS.get(String(action), String(action))


func get_action_events_text(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "Sin asignar"
	var parts: Array[String] = []
	for ev in events:
		parts.append(ev.as_text())
	return ", ".join(parts)


func set_action_event(action: StringName, new_event: InputEvent) -> void:
	if not InputMap.has_action(action):
		return
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, new_event)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_camera_y", invert_camera_y)
	cfg.set_value("graphics", "resolution_scale", resolution_scale)
	cfg.set_value("graphics", "resolution_custom", resolution_custom)
	cfg.set_value("graphics", "quality", quality_setting)
	for action in REMAPPABLE_ACTIONS:
		var events := InputMap.action_get_events(action)
		if events.size() > 0:
			cfg.set_value("keybinds", action, events[0])
	cfg.save(CONFIG_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(CONFIG_PATH)
	if err != OK:
		mouse_sensitivity = DEFAULT_SENSITIVITY
		master_volume = DEFAULT_VOLUME
		quality_setting = Quality.AUTO
		resolution_custom = false
		resolution_scale = QUALITY_RESOLUTION[get_quality()]
		return

	master_volume = float(cfg.get_value("audio", "master_volume", DEFAULT_VOLUME))
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", DEFAULT_SENSITIVITY))
	invert_camera_y = bool(cfg.get_value("controls", "invert_camera_y", false))
	quality_setting = int(cfg.get_value("graphics", "quality", Quality.AUTO))
	resolution_scale = float(cfg.get_value("graphics", "resolution_scale", DEFAULT_RESOLUTION_SCALE))
	# Configs antiguas: si el slider ya no estaba al 100 %, se respeta.
	resolution_custom = bool(cfg.get_value("graphics", "resolution_custom", resolution_scale < 0.99))
	if not resolution_custom:
		resolution_scale = QUALITY_RESOLUTION[get_quality()]

	for action in REMAPPABLE_ACTIONS:
		if not cfg.has_section_key("keybinds", action):
			continue
		var ev = cfg.get_value("keybinds", action)
		if ev is InputEvent:
			set_action_event(action, ev)

extends SceneTree
## "Hornea" en sus escenas el diseño AoT que antes se montaba por código, para
## poder editarlo en el editor: HUD (player_hud.tscn), menú principal y menú
## de pausa. Cada escena queda marcada con la meta "aot_baked" y su script ya
## no vuelve a montar el diseño. Ejecutar con ventana (una vez):
##   godot --path . -s res://tools/bake_ui_scenes.gd
##
## Lo que se crea al vuelo con conexiones a otros sistemas (fila de calidad
## gráfica, lista de teclas) se quita antes de guardar: el juego lo vuelve a
## crear con sus conexiones.

const SCENES := [
	"res://scenes/ui/player_hud.tscn",
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/pause_menu.tscn",
]
const RUNTIME_ONLY := ["QualityRow", "InvertRow"]


func _initialize() -> void:
	_run.call_deferred()


func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		# Los nodos de subescenas instanciadas ya tienen su dueño.
		if c.owner == null:
			c.owner = owner
		if c.scene_file_path == "" or c.owner == owner:
			_own(c, owner)


func _run() -> void:
	for path: String in SCENES:
		var ps := load(path) as PackedScene
		var inst := ps.instantiate()
		if inst.has_meta("aot_baked"):
			print("ya horneada: ", path)
			inst.free()
			continue
		root.add_child(inst)
		for i in 6:
			await process_frame
		var music := inst.get_node_or_null("MenuMusic") as AudioStreamPlayer
		if music != null:
			music.stop()
		for name: String in RUNTIME_ONLY:
			for n in inst.find_children(name, "", true, false):
				n.get_parent().remove_child(n)
				n.free()
		var kb := inst.find_child("KeybindsList", true, false)
		if kb != null:
			for c in kb.get_children():
				kb.remove_child(c)
				c.free()
		# Paneles visibles como en el editor.
		if inst is Control:
			(inst as Control).visible = true
		inst.set_meta("aot_baked", true)
		_own(inst, inst)
		root.remove_child(inst)
		var out := PackedScene.new()
		var err := out.pack(inst)
		if err == OK:
			err = ResourceSaver.save(out, path)
		print("horneada ", path, " -> ", error_string(err))
		inst.free()
	quit()

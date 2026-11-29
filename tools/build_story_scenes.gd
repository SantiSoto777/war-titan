extends SceneTree
## Crea las escenas editables de la historia:
##   scenes/historia/mapa_murallas.tscn  (maqueta de las murallas de la intro)
## Ejecutar una vez:
##   godot --headless --path . -s res://tools/build_story_scenes.gd

const MAP_SCRIPT := preload("res://scripts/historia/mapa_murallas.gd")


func _initialize() -> void:
	var map := Node3D.new()
	map.name = "MapaMurallas"
	map.set_script(MAP_SCRIPT)
	map.call("build")
	_own(map, map)
	var ps := PackedScene.new()
	var err := ps.pack(map)
	if err == OK:
		err = ResourceSaver.save(ps, "res://scenes/historia/mapa_murallas.tscn")
	print("mapa de las murallas: ", error_string(err))
	map.free()
	quit()


func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)

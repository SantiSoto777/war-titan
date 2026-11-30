extends Node

## El menú guarda la elección en el viewport antes de cargar el mundo.
## Este script la aplica antes de que la partida empiece: sustituye el Player
## fijo de world.tscn por Levi o Eren y actualiza la referencia de los titanes.
##
## Modos (meta "game_mode" del viewport):
## - "arcade" (por defecto): juego libre con el personaje elegido.
## - "story": arco de Trost (scripts/historia/story_director.gd), que puede
##   cambiar de personaje entre capítulos con spawn_player().

const SCENE_LEVI := "res://scenes/personajes/player.tscn"
const SCENE_EREN := "res://scenes/personajes/eren.tscn"
const META_CHARACTER := "selected_character"
const META_MODE := "game_mode"
const QUIPS_SCRIPT := preload("res://scripts/jugador/character_quips.gd")
const TOWN_SCENE := "res://scenes/mundo/aot_town.tscn"
const LEVI_MOVES_SCRIPT := preload("res://scripts/jugador/levi_moves.gd")
const SWIM_SCRIPT := preload("res://scripts/jugador/swim_controller.gd")
const RIVER_PHYSICS_SCRIPT := preload("res://scripts/mundo/river_physics.gd")
const STORY_DIRECTOR := "res://scripts/historia/story_director.gd"
const ROSTER := preload("res://scripts/personajes/aot_roster.gd")
const CAST_SCENE_DIR := "res://scenes/personajes/cast/"

## Mapa del arcade (world.tscn): añade el pueblo y el río si faltan.
## El mapa de Trost (trost.tscn) los desactiva: tiene su propio distrito.
@export var add_town: bool = true
@export var add_river: bool = true
## Arcade por oleadas (quita los titanes fijos de la escena).
@export var use_waves: bool = true
const WAVES_SCRIPT := preload("res://scripts/mundo/arcade_waves.gd")
## Personaje si el menú no eligió ninguno.
@export var default_character: String = "levi"


func _ready() -> void:
	# Pueblo AoT al otro lado del río. Normalmente ya viene en world.tscn; si
	# la escena se guardó sin él, se añade aquí para no perderlo.
	if add_town and get_node_or_null(^"Town") == null and ResourceLoader.exists(TOWN_SCENE):
		var town := (load(TOWN_SCENE) as PackedScene).instantiate()
		town.name = "Town"
		add_child(town)

	# Física del río: flotación de escombros, nado y titanes vadeando.
	if add_river and get_node_or_null(^"RiverPhysics") == null:
		var river_physics := Node.new()
		river_physics.set_script(RIVER_PHYSICS_SCRIPT)
		river_physics.name = "RiverPhysics"
		add_child(river_physics)

	var choice := String(get_tree().root.get_meta(META_CHARACTER, default_character)).to_lower()
	var old_player := get_node_or_null(^"Player") as Node3D
	var spawn_transform := old_player.global_transform if old_player != null else Transform3D.IDENTITY
	spawn_player(choice, spawn_transform)

	# Calidad gráfica (sombras, niebla, distancia de cámara, LOD del bosque).
	# Se aplica en diferido para incluir la cámara que crea el jugador.
	var settings := get_node_or_null(^"/root/GameSettings")
	if settings != null and settings.has_method("apply_graphics_to_world"):
		settings.call_deferred("apply_graphics_to_world", self)

	# Arcade: oleadas de titanes (1..9) y el Titán Bestia como jefe final.
	# Las pruebas de titanes colocados a mano desactivan las oleadas con esta meta.
	var waves_off := bool(get_tree().root.get_meta("arcade_waves_off", false))
	if String(get_tree().root.get_meta(META_MODE, "arcade")) != "story" and use_waves and not waves_off:
		var waves := Node.new()
		waves.set_script(WAVES_SCRIPT)
		waves.name = "ArcadeWaves"
		add_child(waves)

	# Modo historia: el director toma el control de la partida.
	if String(get_tree().root.get_meta(META_MODE, "arcade")) == "story" and ResourceLoader.exists(STORY_DIRECTOR):
		var director := Node.new()
		director.set_script(load(STORY_DIRECTOR))
		director.name = "StoryDirector"
		add_child(director)


## Crea (o sustituye) al jugador: "levi", "eren" (titán) o cualquier id del
## reparto (aot_roster.gd: "armin", "jean", "pixis"...). Devuelve el Player.
func spawn_player(choice: String, spawn_transform: Transform3D) -> Node3D:
	var scene_path := SCENE_EREN if choice == "eren" else SCENE_LEVI
	if ROSTER.has(choice) and ResourceLoader.exists(CAST_SCENE_DIR + choice + ".tscn"):
		scene_path = CAST_SCENE_DIR + choice + ".tscn"
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("WorldCharacterSelector: no se pudo cargar %s" % scene_path)
		return null

	var old_player := get_node_or_null(^"Player") as Node3D
	var insert_index := old_player.get_index() if old_player != null else get_child_count()
	if old_player != null:
		remove_child(old_player)
		old_player.queue_free()

	var player := packed.instantiate() as Node3D
	player.name = "Player"
	add_child(player)
	move_child(player, mini(insert_index, get_child_count() - 1))
	player.global_transform = spawn_transform
	# Levi y Eren (escenas propias) también tienen sus estadísticas.
	if ROSTER.HERO_STATS.has(choice) and player.has_method("apply_character_stats"):
		player.call("apply_character_stats", ROSTER.HERO_STATS[choice])
	# Solo Levi ignora la velocidad mínima del corte de nuca; el resto de
	# personajes (cadetes y Eren) siguen necesitando golpear a cierta velocidad.
	if choice == "levi":
		player.set_meta("nape_speed_exempt", true)

	_refresh_titan_references(player)

	# Burbujas con consejos (Levi) / «¡Tatakae!» (Eren transformado).
	var quips := CanvasLayer.new()
	quips.set_script(QUIPS_SCRIPT)
	quips.name = "CharacterQuips"
	player.add_child(quips)

	# Nado (Levi y Eren humano; Eren titán solo vadea).
	var swim := Node.new()
	swim.set_script(SWIM_SCRIPT)
	swim.name = "SwimController"
	player.add_child(swim)

	# Levi: giros, volteretas, combos, ejecución y estelas al estilo del anime.
	if not player.has_method("get_form"):
		var moves := Node.new()
		moves.set_script(LEVI_MOVES_SCRIPT)
		moves.name = "LeviMoves"
		player.add_child(moves)

	var settings := get_node_or_null(^"/root/GameSettings")
	if settings != null and settings.has_method("apply_graphics_to_world"):
		settings.call_deferred("apply_graphics_to_world", self)
	return player


func _refresh_titan_references(player: Node) -> void:
	for titan in get_tree().get_nodes_in_group("titan"):
		if "player" in titan:
			titan.player = player
		if titan.has_method("set_player"):
			titan.call("set_player", player)

extends RefCounted
## Librería de animaciones compartida para los personajes humanos de AoT.
##
## Los GLB de los cadetes/guarnición traen esqueleto Mixamo pero ninguna
## animación. Aquí se toman los clips Mixamo de Levi (andar, correr, saltar,
## caer, espadas, muerte...) y los de combate de Eren titán (puñetazo,
## patada, recibir golpe) y se re-apuntan al Skeleton3D de cada modelo: los
## nombres de hueso (mixamorig_*) coinciden, solo cambia la ruta del nodo.
##
## Uso:  var lib := AotAnimLibrary.library_for(anim_player, skeleton)
##       anim_player.add_animation_library(&"aot", lib)
##       anim_player.play(&"aot/idle")

const SOURCES := {
	"res://assets/characters/LEVI/LEVI ANIMACIONES.glb": {
		"idle": "Idle", "walk": "Walking", "run": "Fast Run", "jump": "Jumping",
		"fall": "Fall A Loop", "land": "Fall A Land To Standing Idle 02",
		"attack": "SWORD ATTACK", "attack2": "Sword And Shield Attack", "dash": "dash",
		"death": "DEATH", "death_back": "Falling Back Death", "give_up": "GIVE UP",
	},
	"res://assets/characters/EREN TITAN/EREN TITAN.glb": {
		"punch": "Boxing 1", "punch2": "Boxing 2", "kick": "Mma Kick", "hit": "Hit To Body",
	},
}
const LOOPING := ["idle", "walk", "run", "fall", "dash"]

## clip -> Animation con rutas "SKEL:hueso" (marcador SKEL a sustituir).
static var _templates: Dictionary = {}
static var _cache: Dictionary = {}


static func _load_templates() -> void:
	if not _templates.is_empty():
		return
	for path in SOURCES.keys():
		if not ResourceLoader.exists(path):
			continue
		var inst := (load(path) as PackedScene).instantiate()
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap == null:
			inst.free()
			continue
		var names: Dictionary = SOURCES[path]
		for key in names.keys():
			var clip_name := StringName(names[key])
			if not ap.has_animation(clip_name):
				continue
			var clip := ap.get_animation(clip_name).duplicate(true) as Animation
			for t in clip.get_track_count():
				var p := String(clip.track_get_path(t))
				var sep := p.find(":")
				if sep >= 0:
					clip.track_set_path(t, NodePath("SKEL" + p.substr(sep)))
				if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					for k in clip.track_get_key_count(t):
						var q: Quaternion = clip.track_get_key_value(t, k)
						clip.track_set_key_value(t, k, q.normalized() if q.length_squared() > 0.000001 else Quaternion.IDENTITY)
			_flatten_root_motion(clip)
			clip.loop_mode = Animation.LOOP_LINEAR if String(key) in LOOPING else Animation.LOOP_NONE
			_templates[key] = clip
		inst.free()


## Los clips de Mixamo desplazan la cadera (root motion). Los personajes se
## mueven por código, así que se fija el desplazamiento horizontal.
static func _flatten_root_motion(clip: Animation) -> void:
	for t in clip.get_track_count():
		if clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if not String(clip.track_get_path(t)).contains("Hips"):
			continue
		var n := clip.track_get_key_count(t)
		if n == 0:
			continue
		var first: Vector3 = clip.track_get_key_value(t, 0)
		var lo := first
		var hi := first
		for i in n:
			var v: Vector3 = clip.track_get_key_value(t, i)
			lo = Vector3(minf(lo.x, v.x), minf(lo.y, v.y), minf(lo.z, v.z))
			hi = Vector3(maxf(hi.x, v.x), maxf(hi.y, v.y), maxf(hi.z, v.z))
		for i in n:
			var v: Vector3 = clip.track_get_key_value(t, i)
			if hi.x - lo.x > 20.0:
				v.x = first.x
			if hi.y - lo.y > 20.0:
				v.y = first.y
			if hi.z - lo.z > 20.0:
				v.z = first.z
			clip.track_set_key_value(t, i, v)


## Librería con todos los clips apuntando al esqueleto de este modelo.
static func library_for(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> AnimationLibrary:
	_load_templates()
	var root := anim_player.get_node_or_null(anim_player.root_node)
	if root == null:
		root = anim_player.get_parent()
	var skel_path := String(root.get_path_to(skeleton))
	if _cache.has(skel_path):
		return _cache[skel_path]
	var lib := AnimationLibrary.new()
	for key in _templates.keys():
		var clip := (_templates[key] as Animation).duplicate(true) as Animation
		for t in clip.get_track_count():
			clip.track_set_path(t, NodePath(String(clip.track_get_path(t)).replace("SKEL", skel_path)))
		lib.add_animation(StringName(key), clip)
	_cache[skel_path] = lib
	return lib

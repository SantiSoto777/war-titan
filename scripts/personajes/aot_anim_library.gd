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
		var source_skeleton := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		var names: Dictionary = SOURCES[path]
		for key in names.keys():
			var clip_name := StringName(names[key])
			if not ap.has_animation(clip_name):
				continue
			var clip := ap.get_animation(clip_name).duplicate(true) as Animation
			# Los clips que vienen de GLB apuntan a los nodos de hueso del rig
			# original. Conserva solo esas pistas y marca el hueso, en vez de
			# reescribir cualquier propiedad con subnombre como si fuera un hueso.
			for t in range(clip.get_track_count() - 1, -1, -1):
				var p := String(clip.track_get_path(t))
				var sep := p.find(":")
				if sep >= 0:
					var bone_path := p.substr(sep + 1)
					if source_skeleton != null:
						var source_bone := _find_compatible_bone(source_skeleton, bone_path)
						if source_bone < 0:
							clip.remove_track(t)
							continue
						bone_path = source_skeleton.get_bone_name(source_bone)
					clip.track_set_path(t, NodePath("SKEL:" + bone_path))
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


## Resuelve rigs que comparten nombres Mixamo aunque uno use prefijo o separador
## distinto (por ejemplo, `mixamorig_Hips` y `mixamorig:Hips`).
static func _find_compatible_bone(skeleton: Skeleton3D, requested: String) -> int:
	var exact := skeleton.find_bone(requested)
	if exact >= 0:
		return exact
	var short_name := requested
	var colon := short_name.rfind(":")
	if colon >= 0:
		short_name = short_name.substr(colon + 1)
	var underscore := short_name.rfind("_")
	if underscore >= 0:
		short_name = short_name.substr(underscore + 1)
	for i in skeleton.get_bone_count():
		var candidate := skeleton.get_bone_name(i)
		if candidate == short_name or candidate.ends_with("_" + short_name) or candidate.ends_with(":" + short_name):
			return i
	return -1


## Librería con todos los clips apuntando al esqueleto de este modelo.
static func library_for(anim_player: AnimationPlayer, skeleton: Skeleton3D) -> AnimationLibrary:
	_load_templates()
	var root := anim_player.get_node_or_null(anim_player.root_node)
	if root == null:
		root = anim_player.get_parent()
	var skel_path := String(root.get_path_to(skeleton))
	# El path puede ser igual para modelos con rigs distintos. Incluye sus huesos
	# en la clave para que la primera malla cargada no imponga su rig a las demás.
	var cache_key := skel_path
	for i in skeleton.get_bone_count():
		cache_key += "|" + skeleton.get_bone_name(i)
	if _cache.has(cache_key):
		return _cache[cache_key]
	var lib := AnimationLibrary.new()
	for key in _templates.keys():
		var clip := (_templates[key] as Animation).duplicate(true) as Animation
		for t in range(clip.get_track_count() - 1, -1, -1):
			var track_path := String(clip.track_get_path(t))
			if not track_path.begins_with("SKEL:"):
				continue
			var requested_bone := track_path.substr(track_path.find(":") + 1)
			var target_bone := _find_compatible_bone(skeleton, requested_bone)
			if target_bone < 0:
				# Una pista a un hueso inexistente provoca warnings y poses rotas.
				clip.remove_track(t)
				continue
			clip.track_set_path(t, NodePath(skel_path + ":" + skeleton.get_bone_name(target_bone)))
		lib.add_animation(StringName(key), clip)
	_cache[cache_key] = lib
	return lib

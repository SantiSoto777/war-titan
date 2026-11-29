extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var dirs := ["res://assets/characters/levi", "res://assets/characters"]
	var seen := {}
	_scan("res://assets/characters", seen)
	var keys := seen.keys()
	keys.sort()
	for path in keys:
		var clips: Array = seen[path]
		var names := []
		for a in clips:
			names.append(a.get("name"))
		print(path, " => ", ", ".join(names))
	quit(0)


func _scan(path: String, seen: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := path.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with("."):
				_scan(full, seen)
		elif name.ends_with(".glb") or name.ends_with(".fbx"):
			var res := ResourceLoader.load(full)
			if res is AnimationLibrary:
				seen[full] = _library_clips(res)
			elif res is PackedScene:
				var state := (res as PackedScene).instantiate()
				var ap := _find_anim_player(state)
				if ap:
					var clips := []
					for lib_name in ap.get_animation_library_list():
						clips.append_array(_library_clips(ap.get_animation_library(lib_name)))
					seen[full] = clips
				state.free()
		name = dir.get_next()


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null


func _library_clips(lib: AnimationLibrary) -> Array:
	var out := []
	if lib == null:
		return out
	for name in lib.get_animation_list():
		var anim := lib.get_animation(name)
		out.append({"name": String(name), "length": anim.length})
	return out

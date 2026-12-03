extends SceneTree
## Auditoría de animaciones: para cada personaje jugable, a qué clip real se
## resuelve cada acción (idle, walk, attack...) y qué acciones distintas
## acaban reproduciendo el MISMO clip. Uso:
##   godot --headless --path . -s res://tests/_audit_anims.gd

const STATES := ["idle_animation", "walk_animation", "run_animation", "jump_animation",
	"slide_animation", "air_action_animation", "land_animation", "death_animation",
	"left_attack_animation", "right_attack_animation", "hooked_both_animation",
	"air_brake_animation", "hard_land_animation", "fall_land_animation",
	"caught_eat_animation", "attack_release_high_animation", "reload_animation",
	"reload_animation_run", "reload_animation_air", "salute_animation"]


## Firma del movimiento: duración + rotaciones de unos huesos en 3 instantes.
func _signature(a: Animation) -> String:
	if a == null:
		return "null"
	var parts := [snappedf(a.length, 0.01)]
	var n := 0
	for t in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		for k: float in [0.25, 0.5, 0.75]:
			var q: Quaternion = a.rotation_track_interpolate(t, a.length * k)
			parts.append(str(snappedf(q.x, 0.01), snappedf(q.y, 0.01)))
		n += 1
		if n >= 6:
			break
	return str(parts)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids := (OS.get_environment("AUDIT_IDS") if OS.get_environment("AUDIT_IDS") != "" else "levi,eren,armin,mikasa,reiner").split(",")
	root.set_meta("arcade_waves_off", true)
	for id: String in ids:
		root.set_meta("selected_character", id)
		var world: Node3D = load("res://scenes/mundo/world.tscn").instantiate()
		root.add_child(world)
		for i in 30:
			await process_frame
		var p := world.get_node_or_null("Player")
		if p == null:
			print("SIN JUGADOR ", id)
			world.queue_free()
			continue
		var ap := p.get("animation_player") as AnimationPlayer
		var clips: Array = ap.get_animation_list() if ap != null else []
		print("=== ", id, "  clips disponibles: ", clips.size())
		if "_cached_form_clip_names" in p:
			print("  CACHE ", p.get("_cached_form_clip_names"))
		if OS.get_environment("AUDIT_LIST") == "1":
			for c in clips:
				var an := ap.get_animation(c)
				print("  CLIP ", c, "  ", snappedf(an.length, 0.01), "s  firma=", _signature(an).substr(0, 12))
		var by_clip := {}
		for s: String in STATES:
			if not (s in p):
				continue
			var want := StringName(p.get(s))
			var got: StringName = p.call("_resolve_animation", want) if want != &"" else &""
			var exact := ap != null and want != &"" and ap.has_animation(want)
			print("  %-30s %-22s -> %s%s" % [s, String(want), String(got) if got != &"" else "(NINGUNO)", "" if exact or got == &"" else "   [por subcadena]"])
			if got != &"":
				if not by_clip.has(got):
					by_clip[got] = []
				(by_clip[got] as Array).append(s)
		for c in by_clip:
			if (by_clip[c] as Array).size() > 1:
				print("  ** mismo clip '", c, "' para: ", by_clip[c])
		# Contenido: clips con nombres distintos pero movimiento idéntico.
		var sigs := {}
		for c in by_clip:
			var sig := _signature(ap.get_animation(c))
			if not sigs.has(sig):
				sigs[sig] = []
			(sigs[sig] as Array).append(String(c))
		for sg in sigs:
			if (sigs[sg] as Array).size() > 1:
				print("  ** MISMO MOVIMIENTO con nombres distintos: ", sigs[sg])
		world.queue_free()
		for i in 5:
			await process_frame
	quit()

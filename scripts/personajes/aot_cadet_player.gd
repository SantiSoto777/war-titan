extends "res://scripts/jugador/player.gd"
## Jugador con cualquiera de los personajes del reparto (cadetes de la
## promoción 104, Guarnición y Pixis). Usa el mismo control de Levi (ganchos,
## espadas, combos), pero con el modelo GLB del personaje, sus estadísticas y
## su habilidad especial (tecla G). Datos en scripts/personajes/aot_roster.gd.

const Roster := preload("res://scripts/personajes/aot_roster.gd")
const AnimLib := preload("res://scripts/personajes/aot_anim_library.gd")
const FX := preload("res://scripts/efectos/titan_fx.gd")

@export var character_id: String = "armin"

## Lo leen sword_hitbox.gd (daño) y take_damage (daño recibido).
var damage_taken_factor: float = 1.0
var ability_cooldown: float = 0.0
var ability_active: float = 0.0
var character_info: Dictionary = {}

var _base_damage_mul: float = 1.0
var _base_run_speed: float = 10.0
var _base_walk_speed: float = 6.0
var _base_boost: float = 2.6
var _base_boost_impulse: float = 14.0
var _heal_left: float = 0.0
var _next_hit_bonus: bool = false
var _ability_label: Label = null
var _time_slow_left: float = 0.0

const COOLDOWN := 22.0


func _ready() -> void:
	character_info = Roster.info(character_id)
	var sword_offsets := _levi_sword_offsets()
	_swap_visual()
	_apply_stats()
	super._ready()
	_rebind_swords(sword_offsets)
	if animation_player != null:
		var skel := _find_skeleton_recursive(visual) if visual != null else null
		if skel != null and not animation_player.has_animation_library(&"aot"):
			animation_player.add_animation_library(&"aot", AnimLib.library_for(animation_player, skel))
	_apply_hud_identity.call_deferred()
	_build_ability_hud.call_deferred()


## Las espadas de player.tscn se colocaron en las manos de Levi. Se guarda
## su posición respecto al hueso de cada mano (mismo esqueleto Mixamo) para
## volver a ponerlas en las manos del nuevo personaje.
func _levi_sword_offsets() -> Dictionary:
	var out := {}
	var old := get_node_or_null(^"Visual") as Node3D
	if old == null:
		return out
	var skel := _find_skeleton_recursive(old)
	if skel == null:
		return out
	for sword_name: String in ["sword_left", "sword_right"]:
		var sword := get_node_or_null(NodePath(sword_name)) as Node3D
		var bone := skel.find_bone("mixamorig_LeftHand" if sword_name == "sword_left" else "mixamorig_RightHand")
		if sword == null or bone < 0:
			continue
		var hand := _local_to_player(skel) * skel.get_bone_global_rest(bone)
		hand = Transform3D(hand.basis.orthonormalized(), hand.origin)
		out[sword_name] = hand.affine_inverse() * sword.transform
	return out


func _local_to_player(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != self:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _rebind_swords(offsets: Dictionary) -> void:
	var att := get_node_or_null(^"PlayerAttachments")
	if att == null or offsets.is_empty() or not att.has_method("get_swords"):
		return
	# PlayerAttachments coloca las espadas un par de frames después de _ready.
	var waited := 0
	while not bool(att.get("_setup_done")) and waited < 30:
		await get_tree().process_frame
		waited += 1
	for entry: Dictionary in att.call("get_swords"):
		var node := entry.get("node") as Node3D
		if node != null and offsets.has(String(node.name)):
			entry["offset"] = offsets[String(node.name)]


## Sustituye el modelo de Levi por el del personaje antes de que player.gd
## configure animaciones, espadas y equipo.
func _swap_visual() -> void:
	var path := Roster.glb_path(character_id)
	if not ResourceLoader.exists(path):
		push_warning("AotCadetPlayer: falta el modelo %s" % path)
		return
	var old := get_node_or_null(^"Visual") as Node3D
	var xf := old.transform if old != null else Transform3D.IDENTITY
	var idx := old.get_index() if old != null else 0
	if old != null:
		remove_child(old)
		old.free()
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Visual"
	model.transform = xf
	add_child(model)
	move_child(model, idx)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		# Unidades locales del Armature (escala 0.01 = cm): ±4 m alrededor.
		(mi as MeshInstance3D).custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 400, 800))
	# El GLB solo trae una pose estática: se elimina para que no tape los clips.
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		for lib_name in ap.get_animation_library_list():
			var lib := ap.get_animation_library(lib_name)
			for clip in lib.get_animation_list():
				if String(clip) == "mixamo_com":
					lib.remove_animation(clip)
	visual = model
	animation_player = _find_animation_player()


func _apply_stats() -> void:
	var s: Dictionary = character_info.get("stats", {})
	max_health = 100.0 * float(s.get("health", 1.0))
	walk_speed *= float(s.get("speed", 1.0))
	run_speed *= float(s.get("speed", 1.0))
	hook_range *= float(s.get("hook", 1.0))
	original_hook_range *= float(s.get("hook", 1.0))
	gas_max *= float(s.get("gas", 1.0))
	gas_start = gas_max
	_base_damage_mul = float(s.get("damage", 1.0))
	damage_multiplier = _base_damage_mul
	_base_run_speed = run_speed
	_base_walk_speed = walk_speed
	_base_boost = hook_boost_multiplier
	_base_boost_impulse = boost_impulse


func _apply_hud_identity() -> void:
	var hud := get_node_or_null(^"HUD")
	if hud == null:
		return
	var name_label := hud.find_child("NameLabel", true, false) as Label
	if name_label != null:
		name_label.text = String(character_info.get("name", character_id.to_upper()))
	var portrait := hud.find_child("Portrait", true, false) as TextureRect
	if portrait != null:
		# Mismo retrato que en la selección arcade; cast/ sigue como respaldo.
		portrait.texture = Roster.portrait(character_id, true)


func _build_ability_hud() -> void:
	var hud := get_node_or_null(^"HUD") as CanvasLayer
	if hud == null:
		return
	_ability_label = Label.new()
	_ability_label.name = "AbilityLabel"
	_ability_label.add_theme_font_size_override("font_size", 15)
	_ability_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_ability_label.add_theme_constant_override("outline_size", 5)
	_ability_label.anchor_left = 0.0
	_ability_label.anchor_top = 1.0
	_ability_label.anchor_bottom = 1.0
	_ability_label.offset_left = 24
	_ability_label.offset_top = -78
	_ability_label.offset_bottom = -52
	_ability_label.offset_right = 520
	hud.add_child(_ability_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("transform") and not dead:
		use_ability()
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


func take_damage(amount: float, from_grab: bool = false) -> void:
	super.take_damage(amount * damage_taken_factor, from_grab)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_tick_ability(delta)


# ==========================================
# HABILIDADES
# ==========================================

func use_ability() -> bool:
	if ability_cooldown > 0.0 or ability_active > 0.0:
		return false
	var kind := String(character_info.get("ability", ""))
	ability_cooldown = COOLDOWN
	var quips := get_node_or_null(^"CharacterQuips")
	# Frase propia de la habilidad (con su voz); si no hay, el nombre de la habilidad.
	if quips != null and not (quips.has_method("say") and bool(quips.call("say", "ability", true))):
		if quips.has_method("say_text"):
			quips.call("say_text", character_id, "¡%s!" % String(character_info.get("ability_name", "")), "", self)
	match kind:
		"ackerman":
			# Mikasa: el poder de los Ackerman (daño, velocidad e impulsos).
			ability_active = 8.0
			damage_multiplier = _base_damage_mul * 2.2
			run_speed = _base_run_speed * 1.3
			hook_boost_multiplier = _base_boost * 1.4
			FX.steam(get_tree(), global_position + Vector3.UP, 1.0, 0.5)
		"furia":
			ability_active = 8.0
			damage_multiplier = _base_damage_mul * 2.0
			run_speed = _base_run_speed * 1.2
			FX.steam(get_tree(), global_position + Vector3.UP, 1.2, 0.6)
		"estrategia":
			ability_active = 4.0
			_time_slow_left = 4.0
			Engine.time_scale = 0.45
		"liderazgo":
			gas = gas_max
			blades_ready = true
			health = minf(health + 25.0, max_health)
			_update_health_hud()
			ability_active = 0.5
		"agilidad":
			ability_active = 6.0
			hook_boost_multiplier = _base_boost * 1.6
			boost_impulse = _base_boost_impulse * 1.7
		"instinto":
			ability_active = 5.0
			_next_hit_bonus = true
			damage_multiplier = _base_damage_mul * 2.5
			var fwd := -global_transform.basis.z
			if camera != null:
				fwd = -camera.global_transform.basis.z
			velocity = fwd.normalized() * 28.0 + Vector3.UP * 9.0
		"apoyo":
			ability_active = 6.0
			_heal_left = 45.0
		"armadura":
			ability_active = 7.0
			damage_taken_factor = 0.2
		"vapor":
			ability_active = 1.0
			FX.steam(get_tree(), global_position + Vector3.UP, 4.0, 2.0, 2.0)
			_stagger_titans(25.0, 1.6)
		"patada":
			ability_active = 1.1
			anim_override = &"aot/kick"
			anim_override_speed = 1.3
			_kick_nearest(14.0)
		"valor":
			ability_active = 10.0
			damage_multiplier = _base_damage_mul * 1.5
		"elite":
			ability_active = 8.0
			damage_multiplier = _base_damage_mul * 1.3
		"bengala":
			ability_active = 1.0
			_fire_flare()
		"señuelo":
			ability_active = 6.0
			damage_taken_factor = 0.4
			for t in get_tree().get_nodes_in_group("titan"):
				if is_instance_valid(t) and (t as Node3D).global_position.distance_to(global_position) < 70.0 and t.has_method("enrage"):
					t.call("enrage", 6.0)
		"orden":
			ability_active = 1.0
			_stagger_titans(60.0, 1.2)
		_:
			ability_cooldown = 0.0
			return false
	return true


func _tick_ability(delta: float) -> void:
	# El cronómetro de "estrategia" va en tiempo real aunque el juego vaya lento.
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	if _time_slow_left > 0.0:
		_time_slow_left -= real_delta
		if _time_slow_left <= 0.0:
			Engine.time_scale = 1.0
	if ability_cooldown > 0.0:
		ability_cooldown = maxf(ability_cooldown - real_delta, 0.0)
	if ability_active > 0.0:
		ability_active -= real_delta
		if String(character_info.get("ability", "")) in ["elite", "ackerman"]:
			gas = gas_max
		if _heal_left > 0.0:
			var h := minf(_heal_left, 7.5 * real_delta)
			_heal_left -= h
			health = minf(health + h, max_health)
			_update_health_hud()
		if ability_active <= 0.0:
			_end_ability()
	if _ability_label != null:
		var label_name := String(character_info.get("ability_name", "HABILIDAD"))
		if ability_active > 0.0:
			_ability_label.text = "[G] %s  ·  activa %d s" % [label_name, ceili(ability_active)]
			_ability_label.modulate = Color(1.0, 0.85, 0.4)
		elif ability_cooldown > 0.0:
			_ability_label.text = "[G] %s  ·  %d s" % [label_name, ceili(ability_cooldown)]
			_ability_label.modulate = Color(0.7, 0.7, 0.7)
		else:
			_ability_label.text = "[G] %s  ·  LISTA" % label_name
			_ability_label.modulate = Color(0.55, 1.0, 0.6)


func _end_ability() -> void:
	ability_active = 0.0
	damage_multiplier = _base_damage_mul
	damage_taken_factor = 1.0
	run_speed = _base_run_speed
	hook_boost_multiplier = _base_boost
	boost_impulse = _base_boost_impulse
	_heal_left = 0.0
	_next_hit_bonus = false
	if anim_override == &"aot/kick":
		anim_override = &""
		anim_override_speed = 1.0


func _exit_tree() -> void:
	if _time_slow_left > 0.0:
		Engine.time_scale = 1.0


func _titans_near(radius: float) -> Array:
	var out := []
	for t in get_tree().get_nodes_in_group("titan"):
		if is_instance_valid(t) and t is Node3D and not bool(t.get("is_dead")):
			if (t as Node3D).global_position.distance_to(global_position) <= radius:
				out.append(t)
	return out


func _stagger_titans(radius: float, strength: float) -> void:
	for t in _titans_near(radius):
		if t.has_method("apply_hit_reaction"):
			var dir: Vector3 = (t as Node3D).global_position - global_position
			t.call("apply_hit_reaction", dir, strength)


func _kick_nearest(radius: float) -> void:
	var best: Node3D = null
	var best_d := INF
	for t in _titans_near(radius):
		var d := (t as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = t
	if best == null:
		return
	if best.has_method("receive_zone_hit"):
		best.call("receive_zone_hit", 30.0 * damage_multiplier, false, best.global_position + Vector3.UP * 2.0, self)
	if best.has_method("apply_hit_reaction"):
		best.call("apply_hit_reaction", best.global_position - global_position, 1.8, best.global_position + Vector3.UP)


func _fire_flare() -> void:
	# Bengala: estela de humo que sube y deja ciegos (aturdidos) a los titanes.
	var col := FX.steam_column(get_tree(), global_position + Vector3.UP * 2.0, 3.0, 0.6)
	if col != null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.3, 0.15, 0.9))
		ramp.set_color(1, Color(0.8, 0.25, 0.15, 0.0))
		col.color_ramp = ramp
		var tw := col.create_tween()
		tw.tween_property(col, "global_position", col.global_position + Vector3.UP * 60.0, 2.5)
		tw.tween_property(col, "emitting", false, 0.0)
		tw.tween_interval(3.5)
		tw.tween_callback(col.queue_free)
	_stagger_titans(45.0, 1.5)

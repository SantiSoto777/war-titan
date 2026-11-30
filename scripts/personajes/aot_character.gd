extends CharacterBody3D
## Personaje humano de AoT para las escenas del modo historia (actor):
## modelo GLB con esqueleto Mixamo + animaciones compartidas
## (aot_anim_library.gd) + poses propias de la serie.
##
## - Colisión: cápsula ajustada a su altura (capa 64 "personajes").
## - Hitboxes: Hitboxes/Head y Hitboxes/Body (Area3D, capa 128) que siguen
##   a los huesos; los usan los agarres de titán y el retrato en directo.
## - Animaciones: idle, walk, run, jump, fall, land, attack, attack2, dash,
##   death, death_back, give_up, punch, punch2, kick, hit.
## - Poses de la serie: "salute" (saludo del Cuerpo: puño al corazón y el otro
##   brazo a la espalda), "arms_crossed", "hands_behind" (Pixis), "cower"
##   (encogido de miedo). Se superponen a la animación de reposo.

signal arrived
signal died

const AnimLib := preload("res://scripts/personajes/aot_anim_library.gd")
const PROPULSOR := "res://assets/odm/propulsor.glb"
const SWORD_SCENE := preload("res://scenes/personajes/anti_titan_sword.tscn")
const SWORD_SCRIPT := preload("res://scripts/personajes/anti_titan_sword.gd")
## Equipo de maniobras propio (editable en el editor), ajustado a cada cuerpo.
const ODM_SCENE := "res://scenes/personajes/equipo_odm.tscn"
var _gear: Node3D = null


func _attach_gear() -> void:
	if skeleton == null or not ResourceLoader.exists(ODM_SCENE):
		return
	_gear = (load(ODM_SCENE) as PackedScene).instantiate() as Node3D
	_gear.name = "ODM"
	_gear.set("character_id", scene_file_path.get_file().get_basename())
	add_child(_gear)
	if not bool(_gear.call("attach", skeleton)):
		_gear.queue_free()
		_gear = null

@export var model: PackedScene
@export var display_name: String = ""
## "cadete" | "guarnicion" | "exploracion" | "comandante"
@export var faction: String = "cadete"
## Pose propia al estar quieto ("" = solo respirar).
@export var signature_pose: String = ""
## Lleva el equipo de maniobras visible.
@export var odm_gear: bool = true
@export var walk_speed: float = 1.6
@export var run_speed: float = 5.5
@export var gravity: float = 20.0

var visual: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var is_dead: bool = false
var _pose: String = ""
var _target: Vector3 = Vector3.INF
var _running: bool = false
var _look_at: Vector3 = Vector3.INF
var _head_area: Area3D
var _body_area: Area3D
var _bones: Dictionary = {}
var _hand_swords: Array[Dictionary] = []
var _swords_visible: bool = true


func _ready() -> void:
	add_to_group("aot_character")
	collision_layer = 64
	collision_mask = 1
	if model == null:
		return
	visual = model.instantiate() as Node3D
	visual.name = "Visual"
	add_child(visual)
	skeleton = visual.find_child("Skeleton3D", true, false) as Skeleton3D
	anim = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for mi in visual.find_children("*", "MeshInstance3D", true, false):
		# Mismo problema de culling que los titanes con malla con piel.
		# El Armature viene a escala 0.01: la caja va en unidades locales (cm).
		(mi as MeshInstance3D).custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 400, 800))
	if anim != null and skeleton != null:
		anim.add_animation_library(&"aot", AnimLib.library_for(anim, skeleton))
		anim.playback_default_blend_time = 0.2
	process_priority = 100
	for key in ["Hips", "Spine2", "Head", "LeftArm", "LeftForeArm", "RightArm", "RightForeArm", "LeftHand", "RightHand", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]:
		_bones[key] = _bone(key)
	_build_collision()
	_build_hitboxes()
	if odm_gear and faction != "comandante":
		_attach_gear()
	play(&"idle")
	if signature_pose != "":
		set_pose(signature_pose)
	if odm_gear:
		_attach_hand_swords()


func _bone(suffix: String) -> int:
	if skeleton == null:
		return -1
	var idx := skeleton.find_bone("mixamorig_" + suffix)
	if idx >= 0:
		return idx
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).ends_with(suffix):
			return i
	return -1


func _build_collision() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.85
	cs.shape = cap
	cs.position = Vector3(0, 0.93, 0)
	add_child(cs)


func _build_hitboxes() -> void:
	var holder := Node3D.new()
	holder.name = "Hitboxes"
	add_child(holder)
	_head_area = _area(holder, "Head", BoxShape3D.new(), Vector3(0.26, 0.3, 0.28))
	_body_area = _area(holder, "Body", BoxShape3D.new(), Vector3(0.45, 0.7, 0.3))


func _area(parent: Node, area_name: String, shape: BoxShape3D, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = area_name
	a.collision_layer = 128
	a.collision_mask = 0
	a.monitoring = false
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = shape
	a.add_child(cs)
	parent.add_child(a)
	return a


func _bone_world(key: String) -> Vector3:
	var idx := int(_bones.get(key, -1))
	if idx < 0 or skeleton == null:
		return global_position + Vector3.UP
	return skeleton.global_transform * skeleton.get_bone_global_pose(idx).origin


# ==========================================
# API PARA LAS CINEMÁTICAS
# ==========================================

func play(clip: StringName, speed: float = 1.0) -> void:
	if anim == null:
		return
	var full := StringName("aot/" + String(clip))
	if anim.has_animation(full):
		anim.play(full, -1, speed)


## Camina (o corre) hasta `point`; emite `arrived` al llegar.
func move_to(point: Vector3, run: bool = false) -> void:
	_target = point
	_running = run
	clear_pose()
	play(&"run" if run else &"walk")


func stop() -> void:
	# Si iba volando con el equipo de maniobras, termina el vuelo ya (así la
	# cinemática puede recolocarlo sin que el vuelo lo arrastre después).
	if _fly_tween != null and _fly_tween.is_valid() and _fly_tween.is_running():
		_fly_tween.custom_step(999.0)
	_target = Vector3.INF
	play(&"idle")


func face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length_squared() > 0.001:
		rotation.y = atan2(d.x, d.z)


func look_at_point(point: Vector3) -> void:
	_look_at = point
	face(point)


var _pose_blend: float = 0.0
var _talk_left: float = 0.0


## Mueve el brazo como al hablar durante 	ime s (sin pisar una pose de cine).
func talk(time: float) -> void:
	if is_dead or _flying:
		return
	if _pose == "" or _pose == "talk":
		if _pose != "talk":
			_pose_blend = 0.0
		_pose = "talk"
		_talk_left = time


func set_pose(pose: String) -> void:
	# Una pose pedida desde fuera (cinemática) manda sobre la vida propia.
	_amb_pose_left = 0.0
	if pose != _pose:
		_pose_blend = 0.0
	_pose = pose


func clear_pose() -> void:
	_pose = ""
	if skeleton != null:
		for key in _bones.keys():
			var idx := int(_bones[key])
			if idx >= 0:
				skeleton.set_bone_global_pose_override(idx, Transform3D.IDENTITY, 0.0, false)


# ==========================================
# VIDA, CHARLA Y COMBATE (misiones)
# ==========================================

signal hurt(amount: float)

@export var max_health: float = 100.0
var health: float = 100.0
## Habla cuando el jugador pasa cerca (consejos con su voz).
var chatty: bool = false
var _chat_cd: float = 4.0
## Aliado que lucha: vuela a la nuca de los titanes cercanos.
var fighter: bool = false
var guard_target: Node3D = null
var _fight_cd: float = 2.0
var _fighting: bool = false
## Pausa entre ataques (s) y probabilidad de matar de un tajo. Los aliados de
## apoyo atacan menos y sobre todo aturden, para que el jugador remate.
var fight_cooldown := Vector2(3.5, 6.0)
var kill_chance: float = 0.55


## Los titanes llaman a esto al morder/golpear (como al jugador).
func take_damage(amount: float, _from_grab: bool = false) -> void:
	if is_dead or amount <= 0.0:
		return
	health -= amount * 0.5
	hurt.emit(amount)
	TitanFX.human_blood(get_tree(), global_position + Vector3.UP * 1.2, Vector3.UP, 1.0)
	if health <= 0.0:
		die(true)
	elif not _flying:
		play(&"hit", 1.2)
		get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
			if not is_dead and not _flying and _target == Vector3.INF:
				play(&"idle"))


func _player_node() -> Node3D:
	var scene := get_tree().current_scene
	return scene.get_node_or_null(^"Player") as Node3D if scene != null else null


func _say(event: String, cooldown: float) -> void:
	var p := _player_node()
	if p == null:
		return
	var quips := p.get_node_or_null(^"CharacterQuips")
	var id := String(get_meta("cast_id", ""))
	if quips != null and id != "" and quips.has_method("say_external"):
		quips.call("say_external", id, event, self, cooldown)


func _tick_mission_ai(delta: float) -> void:
	if is_dead:
		return
	if ambient and not _flying and not _fighting:
		_tick_ambient(delta)
	var p := _player_node()
	if chatty and p != null:
		_chat_cd -= delta
		if _chat_cd <= 0.0 and p.global_position.distance_to(global_position) < 9.0:
			_chat_cd = 18.0
			face(p.global_position)
			_say("tip", 20.0)
	if fighter and not _fighting:
		_fight_cd -= delta
		if _fight_cd <= 0.0:
			_fight_cd = randf_range(fight_cooldown.x, fight_cooldown.y)
			_attack_nearest_titan()


func _attack_nearest_titan() -> void:
	var center := guard_target.global_position if guard_target != null and is_instance_valid(guard_target) else global_position
	var best: Node3D = null
	var best_d := 75.0
	for t in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(t) or bool(t.get("is_dead")):
			continue
		var d := (t as Node3D).global_position.distance_to(center)
		if d < best_d:
			best_d = d
			best = t
	if best == null:
		return
	var hb := best.get("hitboxes") as Node
	var nape := hb.get_node_or_null(^"Nape") as Node3D if hb != null else null
	if nape == null:
		return
	_fighting = true
	var back := -best.global_transform.basis.z
	back.y = 0.0
	var spot := nape.global_position + back.normalized() * 2.0
	await odm_fly(spot, 1.3, 6.0, 1.5, true)
	if is_instance_valid(best) and not bool(best.get("is_dead")) and not is_dead:
		if randf() < 0.55:
			best.call("receive_zone_hit", 0.0, true, nape.global_position, self)
			_say("kill", 8.0)
		else:
			best.call("receive_zone_hit", 12.0, false, nape.global_position, self)
			if best.has_method("apply_hit_reaction"):
				best.call("apply_hit_reaction", best.global_position - global_position, 0.8)
	# Vuelve junto a quien protege.
	if guard_target != null and is_instance_valid(guard_target) and not is_dead:
		var home := guard_target.global_position + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
		await odm_fly(_ground_at(home), 1.4, 8.0, 0.5)
	_fighting = false


# ==========================================
# VIDA PROPIA (fuera de las cinemáticas)
# ==========================================
# En vez de quedarse tiesos en la calle: suben a un tejado a vigilar, siguen
# con la mirada a los titanes y al jugador, señalan peligros, cambian de
# postura (brazos cruzados, oteando, espadas listas, saludando) y dan algún
# paso. El director lo enciende al acabar cada cinemática.

var ambient: bool = false
var _amb_cd: float = 2.0
var _amb_pose_left: float = 0.0
var _amb_perched: bool = false
const AMBIENT_POSES := ["arms_crossed", "lookout", "ready", "hands_behind"]


func set_ambient(on: bool, perch: bool = true) -> void:
	ambient = on
	_amb_cd = randf_range(1.0, 3.0)
	if not on:
		if _amb_pose_left > 0.0:
			_amb_pose_left = 0.0
			clear_pose()
		return
	if perch and odm_gear and not fighter and not _amb_perched and not is_dead:
		_perch.call_deferred()


## Sube con el equipo de maniobras al tejado más alto cercano para mirar.
func _perch() -> void:
	if is_dead or _flying or not is_inside_tree():
		return
	var best := Vector3.INF
	var best_y := global_position.y + 4.0
	for i in 14:
		var a := randf() * TAU
		var d := randf_range(6.0, 24.0)
		var g := _ground_at(global_position + Vector3(cos(a) * d, 0.0, sin(a) * d))
		if g.y > best_y and g.y < global_position.y + 28.0:
			best = g
			best_y = g.y
	if best == Vector3.INF:
		return
	_amb_perched = true
	await odm_fly(best, 1.4, 6.0, 0.6)


func _nearest_titan(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for t in get_tree().get_nodes_in_group("titan"):
		if not is_instance_valid(t) or bool(t.get("is_dead")):
			continue
		var d := (t as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = t
	return best


func _turn_to(point: Vector3, delta: float) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * 2.5, 0.0, 1.0))


func _amb_pose(pose: String, time: float) -> void:
	if pose != _pose:
		_pose_blend = 0.0
	_pose = pose
	_amb_pose_left = time


func _tick_ambient(delta: float) -> void:
	# Una pose de cinemática (no ambiental) se respeta.
	if _pose != "" and _amb_pose_left <= 0.0:
		return
	var walking := _target != Vector3.INF
	var titan := _nearest_titan(90.0)
	var p := _player_node()
	# Mirada: el titán más cercano; si no, el jugador cuando está cerca.
	if not walking:
		if titan != null:
			_turn_to(titan.global_position, delta)
		elif p != null and p.global_position.distance_to(global_position) < 16.0:
			_turn_to(p.global_position, delta)
	if _amb_pose_left > 0.0:
		_amb_pose_left -= delta
		if _amb_pose_left <= 0.0:
			clear_pose()
	_amb_cd -= delta
	if _amb_cd > 0.0 or walking:
		return
	_amb_cd = randf_range(4.0, 8.0)
	if titan != null and titan.global_position.distance_to(global_position) < 55.0:
		# ¡Ahí viene uno!: lo señala y avisa de vez en cuando.
		_amb_pose("point", 2.5)
		if randf() < 0.3:
			_say("tip", 25.0)
		return
	var r := randf()
	if p != null and p.global_position.distance_to(global_position) < 12.0 and r < 0.25:
		_amb_pose("wave", 2.2)
	elif r < 0.75:
		_amb_pose(AMBIENT_POSES[randi() % AMBIENT_POSES.size()], randf_range(3.0, 5.5))
	elif not _amb_perched:
		# Unos pasos hacia otro sitio de la calle (si el suelo es llano).
		var a := randf() * TAU
		var dest := _ground_at(global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(2.5, 6.0))
		if absf(dest.y - global_position.y) < 0.6:
			move_to(dest)


func _ground_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 300, p.z), Vector3(p.x, -50, p.z))
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p


func die(backwards: bool = true) -> void:
	if is_dead:
		return
	is_dead = true
	clear_pose()
	_target = Vector3.INF
	play(&"death_back" if backwards else &"death")
	if _head_area != null:
		_head_area.collision_layer = 0
		_body_area.collision_layer = 0
	died.emit()


# ==========================================
# VUELO CON EL EQUIPO DE MANIOBRAS (estilo Wings of Freedom)
# ==========================================

signal landed

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

var _flying: bool = false
var _cables: MeshInstance3D = null
var _anchors: Array = []


## Vuela en arco hasta `to`: dispara los dos ganchos a un punto alto, sale
## despedido con un chorro de gas, gira en el aire (barrena) y aterriza.
## `spin` = vueltas de barrena; `slash` = ataca al pasar (corte en el aire).
func odm_fly(to: Vector3, time: float = 1.6, height: float = 10.0, spin: float = 1.0, slash: bool = false) -> void:
	if is_dead:
		return
	clear_pose()
	_target = Vector3.INF
	_flying = true
	var from := global_position
	var mid := (from + to) * 0.5 + Vector3.UP * height
	_anchors = [mid + Vector3(-3, 6, 0), mid + Vector3(3, 6, 0)]
	_ensure_cables()
	_cables.visible = true
	face(to)
	play(&"jump", 1.4)
	# Brazos atrás con las espadas durante el vuelo (pose "fly").
	_pose = "fly"
	_pose_blend = 0.0
	_gas_burst()
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "hook_fire", global_position, -2.0, 1.1, 0.08, 80.0)
		snd.call("play_3d", "gas_burst", global_position, -4.0, 1.0, 0.08, 80.0)
	var base_yaw := rotation.y
	_fly = {"from": from, "mid": mid, "to": to, "spin": spin, "slash": slash, "clip": ""}
	var tw := create_tween()
	_fly_tween = tw
	tw.tween_method(_fly_step, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_fly_tween = null
	if visual != null:
		visual.rotation = Vector3.ZERO
		visual.position = Vector3.ZERO
	rotation.y = base_yaw
	_cables.visible = false
	_flying = false
	if _pose == "fly":
		clear_pose()
	velocity = Vector3.ZERO
	play(&"land", 1.3)
	TitanFX.dust(get_tree(), global_position, 0.8, 6)
	await get_tree().create_timer(0.6, false).timeout
	if not _flying and not is_dead:
		play(&"idle")
		if signature_pose != "":
			set_pose(signature_pose)
	landed.emit()


var _fly: Dictionary = {}
var _fly_tween: Tween = null


func _fly_step(k: float) -> void:
	var a: Vector3 = (_fly["from"] as Vector3).lerp(_fly["mid"], k)
	var b: Vector3 = (_fly["mid"] as Vector3).lerp(_fly["to"], k)
	global_position = a.lerp(b, k)
	if visual != null:
		# Barrena: el cuerpo gira sobre su eje de vuelo a mitad del arco.
		var sk := smoothstep(0.15, 0.75, k)
		# Vuelo con equipo de maniobras: el cuerpo se inclina hacia delante
		# siguiendo la trayectoria, con un ladeo suave. La voltereta completa
		# queda para los vuelos acrobáticos (spin >= 1.4).
		var spin := float(_fly["spin"])
		var lean := deg_to_rad(-62.0) * sin(k * PI)
		var roll := sk * TAU if spin >= 1.4 else sin(k * PI) * 0.3 * signf(spin - 0.5)
		visual.rotation = Vector3(lean, 0.0, roll)
		# Gira alrededor de la cadera, no de los pies.
		visual.position = Vector3.UP * 1.0 - visual.basis * (Vector3.UP * 1.0)
	var clip := ""
	if k > 0.25 and k < 0.85:
		clip = "attack" if bool(_fly["slash"]) and k > 0.45 else "fall"
	if clip != "" and clip != String(_fly["clip"]):
		_fly["clip"] = clip
		play(StringName(clip), 1.6)
		if clip == "attack":
			var snd := get_node_or_null("/root/AotSound")
			if snd != null:
				snd.call("play_3d", "sword_slash", global_position, -2.0, 1.0, 0.1, 60.0)
	if k > 0.55:
		_cables.visible = false
	else:
		_draw_cables()


func _gas_burst() -> void:
	var fallback := global_position + Vector3.UP - global_transform.basis.z * 0.4
	var p: Vector3 = _gear.call("gas_position", fallback) if _gear != null and is_instance_valid(_gear) else fallback
	TitanFX.steam(get_tree(), p, 1.0, 0.8, 0.9)


func _ensure_cables() -> void:
	if _cables != null:
		return
	_cables = MeshInstance3D.new()
	_cables.name = "Cables"
	_cables.top_level = true
	_cables.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.15, 0.15, 0.16)
	_cables.material_override = m
	_cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cables)


func _draw_cables() -> void:
	var im := _cables.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var hip := global_position + Vector3.UP * 1.0
	for a: Vector3 in _anchors:
		im.surface_add_vertex(hip)
		im.surface_add_vertex(a)
	im.surface_end()


func _physics_process(delta: float) -> void:
	_tick_mission_ai(delta)
	if _flying:
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0
	if _target != Vector3.INF and not is_dead:
		var to := _target - global_position
		to.y = 0.0
		if to.length() < 0.6:
			_target = Vector3.INF
			velocity.x = 0.0
			velocity.z = 0.0
			play(&"idle")
			arrived.emit()
		else:
			var dir := to.normalized()
			var spd := run_speed if _running else walk_speed
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 8.0, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 10.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 10.0)
	move_and_slide()


func _process(_delta: float) -> void:
	if skeleton == null:
		return
	# Hitboxes pegadas a la cabeza y al pecho.
	if _head_area != null:
		_head_area.global_position = _bone_world("Head") + Vector3.UP * 0.08
		_body_area.global_position = _bone_world("Spine2")
	# Las poses entran y salen con un fundido corto (no de golpe).
	_pose_blend = move_toward(_pose_blend, 1.0 if _pose != "" else 0.0, _delta * 4.0)
	# Gesto al hablar (lo pide el director con talk()).
	if _talk_left > 0.0:
		_talk_left -= _delta
		if _talk_left <= 0.0 and _pose == "talk":
			clear_pose()
	if _pose != "" and not is_dead and (not _flying or _pose == "fly"):
		_apply_pose()
	_sync_hand_swords()


func _hand_transform(bone_idx: int) -> Transform3D:
	if skeleton == null or bone_idx < 0:
		return global_transform
	var world := skeleton.global_transform * skeleton.get_bone_global_pose(bone_idx)
	return Transform3D(world.basis.orthonormalized(), world.origin)


func _attach_hand_swords() -> void:
	if skeleton == null:
		return
	var alignment: Basis = SWORD_SCRIPT.hand_alignment()
	var grip: Vector3 = SWORD_SCRIPT.grip_point()
	for side: Array in [["LeftHand", "left"], ["RightHand", "right"]]:
		var bone_idx := _bone(String(side[0]))
		if bone_idx < 0:
			continue
		var sword := SWORD_SCENE.instantiate() as Node3D
		if sword == null:
			continue
		sword.name = "StorySword_" + String(side[1])
		add_child(sword)
		sword.visible = _swords_visible
		var hand := _hand_transform(bone_idx)
		var basis := hand.basis * alignment
		var desired := Transform3D(basis, hand.origin - basis * grip)
		sword.global_transform = desired
		_hand_swords.append({
			"node": sword,
			"bone": bone_idx,
			"offset": hand.affine_inverse() * desired,
		})


## El reparto de cinemática guarda sus hojas mientras se reproduce la escena.
func set_swords_visible(value: bool) -> void:
	_swords_visible = value
	for entry: Dictionary in _hand_swords:
		var sword := entry.get("node") as Node3D
		if sword != null and is_instance_valid(sword):
			sword.visible = value


func _sync_hand_swords() -> void:
	for entry: Dictionary in _hand_swords:
		var sword := entry.get("node") as Node3D
		if sword == null or not is_instance_valid(sword):
			continue
		var hand := _hand_transform(int(entry.get("bone", -1)))
		var offset: Transform3D = entry.get("offset", Transform3D.IDENTITY)
		sword.global_transform = hand * offset


# ==========================================
# POSES DE LA SERIE
# ==========================================

## Dirección en mundo según el frente del personaje (mira a +Z local).
func _dir(right: float, up: float, fwd: float) -> Vector3:
	var b := global_transform.basis
	return (-b.x * right + b.y * up + b.z * fwd).normalized()


## Gira el hueso para que apunte (hacia su hijo) en la dirección `world_dir`,
## partiendo de la pose animada del padre (encadena brazo -> antebrazo).
func _aim(key: String, child_key: String, world_dir: Vector3, parent_override: Transform3D = Transform3D()) -> Transform3D:
	var idx := int(_bones.get(key, -1))
	var cidx := int(_bones.get(child_key, -1))
	if idx < 0 or cidx < 0:
		return Transform3D()
	var parent := skeleton.get_bone_parent(idx)
	var parent_g := parent_override if parent_override != Transform3D() else (skeleton.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY)
	var g := parent_g * skeleton.get_bone_pose(idx)
	var child_local := skeleton.get_bone_pose(cidx).origin
	var cur := (g.basis * child_local).normalized()
	var target := (skeleton.global_transform.basis.inverse() * world_dir).normalized()
	var axis := cur.cross(target)
	if axis.length_squared() > 0.000001:
		g.basis = Basis(axis.normalized(), cur.angle_to(target)) * g.basis
	skeleton.set_bone_global_pose_override(idx, g, _pose_blend, true)
	return g


func _apply_pose() -> void:
	match _pose:
		"salute":
			# 心臓を捧げよ: puño derecho al corazón, brazo izquierdo a la espalda.
			var ua := _aim("RightArm", "RightForeArm", _dir(0.15, -0.55, 0.8))
			_aim("RightForeArm", "RightHand", _dir(-1.0, 0.3, -0.15), ua)
			var la := _aim("LeftArm", "LeftForeArm", _dir(-0.1, -0.8, -0.55))
			_aim("LeftForeArm", "LeftHand", _dir(1.0, 0.15, -0.35), la)
		"arms_crossed":
			var r := _aim("RightArm", "RightForeArm", _dir(0.1, -0.75, 0.6))
			_aim("RightForeArm", "RightHand", _dir(-1.0, 0.15, 0.1), r)
			var l := _aim("LeftArm", "LeftForeArm", _dir(-0.1, -0.75, 0.6))
			_aim("LeftForeArm", "LeftHand", _dir(1.0, 0.2, 0.05), l)
		"hands_behind":
			var r2 := _aim("RightArm", "RightForeArm", _dir(0.2, -0.85, -0.45))
			_aim("RightForeArm", "RightHand", _dir(-1.0, 0.1, -0.3), r2)
			var l2 := _aim("LeftArm", "LeftForeArm", _dir(-0.2, -0.85, -0.45))
			_aim("LeftForeArm", "LeftHand", _dir(1.0, 0.1, -0.3), l2)
		"cower":
			# Brazos sobre la cabeza, protegiéndose.
			var r3 := _aim("RightArm", "RightForeArm", _dir(0.4, 0.8, 0.4))
			_aim("RightForeArm", "RightHand", _dir(-0.9, 0.2, 0.3), r3)
			var l3 := _aim("LeftArm", "LeftForeArm", _dir(-0.4, 0.8, 0.4))
			_aim("LeftForeArm", "LeftHand", _dir(0.9, 0.2, 0.3), l3)
		"fly":
			# Brazos hacia atrás y abajo, con las espadas a los lados.
			var rf := _aim("RightArm", "RightForeArm", _dir(0.35, -0.45, -0.8))
			_aim("RightForeArm", "RightHand", _dir(0.2, -0.35, -1.0), rf)
			var lf := _aim("LeftArm", "LeftForeArm", _dir(-0.35, -0.45, -0.8))
			_aim("LeftForeArm", "LeftHand", _dir(-0.2, -0.35, -1.0), lf)
		"talk":
			# Gesto natural con la mano derecha mientras habla.
			var tt := Time.get_ticks_msec() * 0.001
			var g := sin(tt * 3.1) * 0.25
			var rt := _aim("RightArm", "RightForeArm", _dir(0.25, -0.8, 0.35 + g * 0.3))
			_aim("RightForeArm", "RightHand", _dir(-0.25 + g, 0.25 + absf(g), 0.9), rt)
		"lookout":
			# Mano sobre los ojos, oteando el horizonte.
			var ro := _aim("RightArm", "RightForeArm", _dir(0.35, 0.3, 0.55))
			_aim("RightForeArm", "RightHand", _dir(-0.85, 0.35, 0.3), ro)
			var lo := _aim("LeftArm", "LeftForeArm", _dir(-0.2, -0.9, 0.15))
			_aim("LeftForeArm", "LeftHand", _dir(0.1, -0.9, 0.3), lo)
		"ready":
			# Espadas listas: brazos bajos y hacia delante.
			var rr := _aim("RightArm", "RightForeArm", _dir(0.3, -0.6, 0.45))
			_aim("RightForeArm", "RightHand", _dir(0.2, -0.25, 1.0), rr)
			var lr := _aim("LeftArm", "LeftForeArm", _dir(-0.3, -0.6, 0.45))
			_aim("LeftForeArm", "LeftHand", _dir(-0.2, -0.25, 1.0), lr)
		"wave":
			# Saluda con la mano en alto.
			var s := sin(Time.get_ticks_msec() * 0.009) * 0.45
			var rw := _aim("RightArm", "RightForeArm", _dir(0.6, 0.7, 0.15))
			_aim("RightForeArm", "RightHand", _dir(s, 1.0, 0.2), rw)
		"point":
			# Señalando hacia delante (órdenes, como Pixis o Rico).
			_aim("RightArm", "RightForeArm", _dir(0.2, 0.15, 1.0))
			var la4 := _aim("LeftArm", "LeftForeArm", _dir(-0.1, -0.85, -0.45))
			_aim("LeftForeArm", "LeftHand", _dir(1.0, 0.1, -0.3), la4)

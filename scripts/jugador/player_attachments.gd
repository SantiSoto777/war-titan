extends Node
## Adjuntos del jugador:
##  - Hace que el nodo "ODM" siga al personaje.
##  - Hace que los nodos "sword" sigan a las manos del esqueleto.
##  - Les añade una hitbox de ataque (el daño se hace desde la espada).
##
## Funciona con los nodos que ya existan en la escena y, si no existen,
## crea unos por defecto para que el jugador nunca se quede sin espadas.

const SWORD_HITBOX_SCRIPT := preload("res://scripts/jugador/sword_hitbox.gd")

@export_group("Espadas")
## Si no se encuentra ningún nodo "sword", crea dos con la espada nativa.
@export var auto_create_swords: bool = true
@export var sword_scene: PackedScene = preload("res://scenes/personajes/anti_titan_sword.tscn")
## Escala en metros de la espada nativa.
@export var sword_scale: float = 1.0
## Ajuste fino de la espada creada automáticamente, en espacio de la mano.
@export var sword_position_offset: Vector3 = Vector3.ZERO
@export var sword_rotation_offset_degrees: Vector3 = Vector3.ZERO
## Punto de la empuñadura que se alinea con el centro de la mano.
## Vector3.ZERO = automático (detecta el agarre a partir de la geometría).
@export var sword_grip_offset: Vector3 = Vector3(0.0, 0.063, 0.0)
@export var sword_damage: float = 10.0
@export var sword_attack_duration: float = 0.35
@export var attack_mask: int = 4

@export_group("ODM")
## Posición del nodo ODM respecto al jugador si no existe en la escena.
@export var odm_offset: Vector3 = Vector3(0.0, 1.0, 0.0)
@export var odm_rotation_offset_degrees: Vector3 = Vector3.ZERO
@export var create_odm_if_missing: bool = true

@export_group("Equipo (propulsor / arnes)")
## Nodos de equipo que deben seguir la cadera del personaje.
@export var gear_names: Array[String] = ["propulsor", "base_basic_pbr", "base_basic_pbr2"]
@export var gear_follow_hips: bool = true

var _player: Node3D = null
var _skeleton: Skeleton3D = null
var _visual: Node3D = null
## Transformada con la que el usuario ve el modelo en el editor.
var _scene_visual_transform: Transform3D = Transform3D.IDENTITY
var _has_scene_visual_transform: bool = false
var _left_bone: int = -1
var _right_bone: int = -1
var _hips_bone: int = -1

## Cada entrada: { "node": Node3D, "bone": int, "offset": Transform3D, "hitbox": Area3D }
var _swords: Array[Dictionary] = []

var _odm_nodes: Array[Node3D] = []
var _odm_locals: Dictionary = {}

## Cada entrada: { "node": Node3D, "offset": Transform3D }
var _gear: Array[Dictionary] = []

var _setup_done: bool = false

## Efectos del equipo ODM original (gas de las boquillas y chispas de recarga).
var _gas_particles: GPUParticles3D = null
var _gas_emit_timer: float = 0.0
var _reload_sparks: GPUParticles3D = null
var _reload_sparks_timer: float = 0.0
var _blades_deployed: bool = true


func _ready() -> void:
	_player = get_parent() as Node3D
	if _player == null:
		return

	_visual = _player.get_node_or_null(^"Visual") as Node3D
	# PlayerAttachments es hijo de Player, así que su _ready corre ANTES del
	# _ready del jugador: aquí Visual todavía conserva la transformada del
	# editor. Esa es la referencia contra la que se colocaron espadas/equipo.
	if _visual != null and not _has_scene_visual_transform:
		_scene_visual_transform = _visual.transform
		_has_scene_visual_transform = true

	# Se ejecuta después de AnimationPlayer para que las manos ya estén posadas.
	process_priority = 100
	set_process(true)

	# El esqueleto importado aplica su escala global en el primer frame.
	await get_tree().process_frame
	await get_tree().process_frame

	_setup_skeleton()
	_setup_odm()
	_setup_gear()
	_setup_swords()
	_setup_gear_fx()

	_setup_done = true


func _process(delta: float) -> void:
	if not _setup_done:
		return

	_sync_swords()
	_sync_gear()
	_sync_odm()
	_update_gear_fx(delta)


## El jugador llama a esto con la transformada de Visual capturada antes de
## aplicar model_position_offset / model_rotation_offset.
func set_scene_visual_transform(scene_transform: Transform3D) -> void:
	_scene_visual_transform = scene_transform
	_has_scene_visual_transform = true


# ==========================================
# API PÚBLICA
# ==========================================

## Lanza el ataque de todas las espadas. Devuelve true si alguna lo hizo.
## `forced_target` fija el único titán que puede recibir daño en este swing
## (lo usa el insta-kill de nuca para que la otra espada no mate a otro titán).
func attack(forced_target: Node = null) -> bool:
	var any_sword := false
	# Diccionario compartido: un titán recibe un solo golpe por swing aunque
	# lo toquen las dos espadas.
	var swing := {"swing": true}
	if forced_target != null and is_instance_valid(forced_target):
		swing["target"] = forced_target

	for entry in _swords:
		var hitbox: Area3D = entry.get("hitbox")
		if is_instance_valid(hitbox) and hitbox.has_method("start_attack"):
			hitbox.start_attack(swing)
			any_sword = true

	return any_sword


func get_swords() -> Array[Dictionary]:
	return _swords


# ==========================================
# ESQUELETO / MANOS
# ==========================================

func _setup_skeleton() -> void:
	_skeleton = _player.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		_skeleton = _find_first_skeleton(_player)

	if _skeleton == null:
		push_warning("PlayerAttachments: no se encontró Skeleton3D en el jugador.")
		return

	_left_bone = _find_bone(["mixamorig_LeftHand", "LeftHand", "hand_l", "left_hand"])
	_right_bone = _find_bone(["mixamorig_RightHand", "RightHand", "hand_r", "right_hand"])

	if _left_bone < 0:
		push_warning("PlayerAttachments: no se encontró el hueso de la mano izquierda.")
	if _right_bone < 0:
		push_warning("PlayerAttachments: no se encontró el hueso de la mano derecha.")


func _find_first_skeleton(node: Node) -> Skeleton3D:
	for child in node.get_children():
		if child is Skeleton3D:
			return child
		var found := _find_first_skeleton(child)
		if found != null:
			return found
	return null


func _find_bone(candidates: Array) -> int:
	if _skeleton == null:
		return -1

	for candidate in candidates:
		var idx := _skeleton.find_bone(String(candidate))
		if idx >= 0:
			return idx

	# Coincidencia por sufijo ignorando mayúsculas, guiones y guiones bajos.
	var wanted: Array[String] = []
	for candidate in candidates:
		wanted.append(_normalize_bone_name(String(candidate)))

	for i in _skeleton.get_bone_count():
		var bone_name := _normalize_bone_name(_skeleton.get_bone_name(i))
		for candidate in wanted:
			if bone_name.ends_with(candidate):
				return i

	return -1


func _normalize_bone_name(bone_name: String) -> String:
	return bone_name.to_lower().replace("_", "").replace("-", "").replace(".", "")


func _hand_transform(bone_idx: int, rest: bool = false) -> Transform3D:
	if _skeleton == null or bone_idx < 0:
		return _player.global_transform

	var local := _skeleton.get_bone_global_rest(bone_idx) if rest else _skeleton.get_bone_global_pose(bone_idx)
	var world := _skeleton.global_transform * local
	# El esqueleto importado trae escala (0.01); se quita para trabajar en metros.
	return Transform3D(world.basis.orthonormalized(), world.origin)


## Transformada del hueso en la pose que se ve en el editor (con la
## transformada guardada de Visual, no la que aplica el runtime).
func _editor_hand_transform(bone_idx: int, rest: bool = true) -> Transform3D:
	if _skeleton == null or bone_idx < 0:
		return _player.global_transform

	var local := _skeleton.get_bone_global_rest(bone_idx) if rest else _skeleton.get_bone_global_pose(bone_idx)
	var visual_local := _scene_visual_transform
	if not _has_scene_visual_transform and _visual != null:
		visual_local = _visual.transform

	# Skeleton relativo a Visual (independiente de dónde esté Visual en el mundo).
	var visual_node: Node3D = _visual if _visual != null else _player
	var skeleton_to_visual := visual_node.global_transform.affine_inverse() * _skeleton.global_transform
	var world := _player.global_transform * visual_local * skeleton_to_visual * local
	return Transform3D(world.basis.orthonormalized(), world.origin)


# ==========================================
# EQUIPO (PROPULSOR / ARNÉS)
# ==========================================

## Ancla el propulsor y las bases del ODM a la cadera usando la pose del
## editor como referencia. Así quedan donde el usuario los colocó y siguen
## el movimiento/animación del cuerpo.
## Equipo de maniobras nuevo (scenes/personajes/equipo_odm.tscn), anclado a
## los huesos y ajustado a cada cuerpo. Desactívalo para volver al antiguo.
@export var use_new_odm_gear: bool = true
const ODM_SCENE := "res://scenes/personajes/equipo_odm.tscn"
var _new_gear: Node3D = null


func _setup_gear() -> void:
	if _skeleton == null:
		return
	if use_new_odm_gear and ResourceLoader.exists(ODM_SCENE):
		# Fuera el equipo antiguo de la escena del jugador.
		for gear_name in gear_names:
			var old := _player.find_child(gear_name, true, false) as Node3D
			if old != null:
				old.visible = false
		_new_gear = (load(ODM_SCENE) as PackedScene).instantiate() as Node3D
		_new_gear.name = "EquipoODM"
		var cid := String(_player.get("character_id")) if "character_id" in _player else String(_player.name).to_lower()
		_new_gear.set("character_id", cid)
		_player.add_child(_new_gear)
		if bool(_new_gear.call("attach", _skeleton)):
			return
		_new_gear.queue_free()
		_new_gear = null
	if not gear_follow_hips:
		return

	_hips_bone = _find_bone(["mixamorig_Hips", "Hips", "hips", "pelvis"])
	if _hips_bone < 0:
		push_warning("PlayerAttachments: no se encontró el hueso de la cadera para el equipo.")
		return

	var rest := _editor_hand_transform(_hips_bone, true)

	for gear_name in gear_names:
		var node := _player.find_child(gear_name, true, false) as Node3D
		if node == null:
			continue

		var already := false
		for entry in _gear:
			if entry.get("node") == node:
				already = true
				break
		if already:
			continue

		var offset := rest.affine_inverse() * node.global_transform
		_gear.append({"node": node, "offset": offset})


func _sync_gear() -> void:
	if _hips_bone < 0:
		return

	var hips := _hand_transform(_hips_bone)

	for entry in _gear:
		var node: Node3D = entry.get("node")
		if not is_instance_valid(node):
			continue

		var offset: Transform3D = entry.get("offset", Transform3D.IDENTITY)
		node.global_transform = hips * offset


# ==========================================
# ESPADAS
# ==========================================

func _setup_swords() -> void:
	if _skeleton == null:
		return

	var found := _find_named_nodes(_player, "sword")

	# Sustituye los renders importados por las espadas nativas para que las
	# animaciones no arrastren su jerarquía ni su escala defectuosa.
	if auto_create_swords:
		for imported_sword in found:
			imported_sword.visible = false
		_create_default_sword(true)
		_create_default_sword(false)
		return
	if found.is_empty():
		return

	var left_taken := false
	var right_taken := false

	for sword in found:
		var side := _guess_side(sword)

		if side == 1 and left_taken:
			side = -1
		elif side == 0 and right_taken:
			side = -1

		if side == -1:
			var left_pos := _hand_transform(_left_bone, true).origin
			var right_pos := _hand_transform(_right_bone, true).origin
			var dl := sword.global_position.distance_to(left_pos)
			var dr := sword.global_position.distance_to(right_pos)
			side = 1 if dl <= dr else 0

			if side == 1 and left_taken:
				side = 0
			elif side == 0 and right_taken:
				side = 1

		if side == 1:
			left_taken = true
		else:
			right_taken = true

		_bind_sword(sword, side)


func _guess_side(sword: Node3D) -> int:
	var node_name := sword.name.to_lower()

	if node_name.contains("left") or node_name.ends_with("_l") or node_name.ends_with(" l"):
		return 1
	if node_name.contains("right") or node_name.ends_with("_r") or node_name.ends_with(" r"):
		return 0

	return -1


func _bind_sword(sword: Node3D, side: int) -> void:
	var bone_idx := _left_bone if side == 1 else _right_bone
	if bone_idx < 0:
		return

	# Se guarda el diseño actual de la espada respecto a la mano en la pose
	# del editor, así sigue a la mano "tal como se diseñó" sin desalinearse.
	var rest := _editor_hand_transform(bone_idx, true)
	var offset := rest.affine_inverse() * sword.global_transform

	var hitbox := _ensure_hitbox(sword)
	sword.visible = _blades_deployed
	hitbox.monitoring = _blades_deployed

	_swords.append({
		"node": sword,
		"bone": bone_idx,
		"offset": offset,
		"hitbox": hitbox,
	})


func _create_default_sword(side: int) -> void:
	if sword_scene == null:
		return

	var sword := sword_scene.instantiate() as Node3D
	if sword == null:
		return

	sword.name = "sword_left" if side == 1 else "sword_right"
	_player.add_child(sword)

	var bone_idx := _left_bone if side == 1 else _right_bone
	var hand := _hand_transform(bone_idx, true)
	var blade := _blade_aabb(sword)

	# Punto de agarre: la empuñadura (extremo donde está la guarda).
	var grip := _grip_point(sword, blade)

	var extra := Basis.from_euler(Vector3(
		deg_to_rad(sword_rotation_offset_degrees.x),
		deg_to_rad(sword_rotation_offset_degrees.y),
		deg_to_rad(sword_rotation_offset_degrees.z)
	))
	# La punta de la hoja se alinea con la dirección de los dedos (eje +Y
	# del hueso de la mano).
	var align := _sword_align_basis(sword, blade)
	var basis := hand.basis * extra * align * Basis.IDENTITY.scaled(Vector3.ONE * sword_scale)

	var origin := hand.origin + hand.basis * sword_position_offset - basis * grip
	var desired := Transform3D(basis, origin)

	sword.global_transform = desired

	var offset := hand.affine_inverse() * desired
	var hitbox := _ensure_hitbox(sword, blade)

	_swords.append({
		"node": sword,
		"bone": bone_idx,
		"offset": offset,
		"hitbox": hitbox,
	})


func _sync_swords() -> void:
	for entry in _swords:
		var sword: Node3D = entry.get("node")
		if not is_instance_valid(sword):
			continue

		var bone_idx := int(entry.get("bone", -1))
		var offset: Transform3D = entry.get("offset", Transform3D.IDENTITY)
		sword.global_transform = _hand_transform(bone_idx) * offset


# ==========================================
# HITBOX DE LAS ESPADAS
# ==========================================

func _player_damage_override() -> float:
	if _player == null or not is_instance_valid(_player):
		return 0.0
	var value: Variant = _player.get("attack_damage_override")
	return value if value is float else 0.0


func _ensure_hitbox(sword: Node3D, blade_aabb: AABB = AABB()) -> Area3D:
	var hitbox := _find_existing_hitbox(sword)
	var override := _player_damage_override()

	if hitbox == null:
		hitbox = Area3D.new()
		hitbox.name = "AttackHitbox"
		hitbox.set_script(SWORD_HITBOX_SCRIPT)
		hitbox.set("damage", sword_damage)
		hitbox.set("damage_override", override)
		hitbox.set("attack_mask", attack_mask)
		hitbox.set("attack_duration", sword_attack_duration)

		var shape := _make_blade_shape(sword, blade_aabb)
		if shape != null:
			hitbox.add_child(shape)

		sword.add_child(hitbox)
	else:
		hitbox.set("damage", sword_damage)
		hitbox.set("damage_override", override)
		hitbox.set("attack_mask", attack_mask)
		hitbox.set("attack_duration", sword_attack_duration)

		if not _has_collision_shape(hitbox):
			var shape := _make_blade_shape(sword, blade_aabb)
			if shape != null:
				hitbox.add_child(shape)

	return hitbox


func _find_existing_hitbox(sword: Node3D) -> Area3D:
	for child in sword.get_children():
		if child is Area3D:
			var child_name := child.name.to_lower()
			if child_name.contains("hit") or child_name.contains("attack") or child_name.contains("damage"):
				return child
	return null


func _has_collision_shape(node: Node) -> bool:
	for child in node.get_children():
		if child is CollisionShape3D and child.shape != null:
			return true
	return false


func _make_blade_shape(sword: Node3D, blade_aabb: AABB) -> CollisionShape3D:
	var aabb := blade_aabb
	if aabb.size == Vector3.ZERO:
		aabb = _blade_aabb(sword)

	if aabb.size == Vector3.ZERO:
		return null

	var full := _full_aabb(sword)
	if full.size == Vector3.ZERO:
		full = aabb

	var axis := _long_axis(full.size)
	var size := aabb.size
	var other_a := size[(axis + 1) % 3]
	var other_b := size[(axis + 2) % 3]
	var thickness := maxf(other_a, other_b)

	# La cápsula va desde la empuñadura hasta la punta (no detrás de la mano).
	var grip := _grip_point(sword, aabb)
	var sign := _grip_sign(sword, aabb)
	var tip_coord := _axis_value(aabb.position, axis) if sign > 0.0 else _axis_value(aabb.end, axis)
	var length := absf(tip_coord - _axis_value(grip, axis))

	var capsule := CapsuleShape3D.new()
	capsule.radius = maxf(thickness * 0.75, 0.01)
	capsule.height = maxf(length, capsule.radius * 2.0)

	var center := aabb.get_center()
	center = _with_axis(center, axis, (_axis_value(grip, axis) + tip_coord) * 0.5)

	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = capsule
	shape.transform = Transform3D(_axis_basis(axis), center)

	return shape


func _axis_basis(axis: int) -> Basis:
	match axis:
		0:
			# Cápsula (eje Y) hacia X.
			return Basis(Vector3.BACK, -PI * 0.5)
		2:
			# Cápsula (eje Y) hacia Z.
			return Basis(Vector3.RIGHT, PI * 0.5)
		_:
			return Basis.IDENTITY


# ==========================================
# AABB DEL MODELO
# ==========================================

## AABB de la hoja (la malla más alargada) en espacio local de la espada.
func _blade_aabb(sword: Node3D) -> AABB:
	var best := AABB()
	var best_length := -1.0

	for mesh in sword.find_children("*", "MeshInstance3D", true, false):
		var mesh_aabb := _mesh_aabb_local(sword, mesh as MeshInstance3D)
		var size := mesh_aabb.size
		var longest := maxf(size.x, maxf(size.y, size.z))
		if longest > best_length:
			best_length = longest
			best = mesh_aabb

	return best


func _mesh_aabb_local(sword: Node3D, mesh: MeshInstance3D) -> AABB:
	var relative := sword.global_transform.affine_inverse() * mesh.global_transform
	var local_aabb := mesh.get_aabb()

	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)

	for i in 8:
		var point := relative * local_aabb.get_endpoint(i)
		lo.x = minf(lo.x, point.x)
		lo.y = minf(lo.y, point.y)
		lo.z = minf(lo.z, point.z)
		hi.x = maxf(hi.x, point.x)
		hi.y = maxf(hi.y, point.y)
		hi.z = maxf(hi.z, point.z)

	return AABB(lo, hi - lo)


## AABB combinado de todas las mallas del modelo, en espacio local de la espada.
func _full_aabb(sword: Node3D) -> AABB:
	var result := AABB()
	var first := true

	for mesh in sword.find_children("*", "MeshInstance3D", true, false):
		var box := _mesh_aabb_local(sword, mesh as MeshInstance3D)
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)

	return result


## AABB del resto de piezas (guarda, empuñadura), sin la hoja más alargada.
func _rest_geometry_aabb(sword: Node3D, blade: AABB) -> AABB:
	var result := AABB()
	var first := true

	for mesh in sword.find_children("*", "MeshInstance3D", true, false):
		var box := _mesh_aabb_local(sword, mesh as MeshInstance3D)
		if box.is_equal_approx(blade):
			continue
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)

	return result


func _long_axis(size: Vector3) -> int:
	if size.x >= size.y and size.x >= size.z:
		return 0
	if size.y >= size.x and size.y >= size.z:
		return 1
	return 2


func _axis_value(v: Vector3, axis: int) -> float:
	match axis:
		0:
			return v.x
		1:
			return v.y
		_:
			return v.z


func _with_axis(v: Vector3, axis: int, value: float) -> Vector3:
	var result := v
	match axis:
		0:
			result.x = value
		1:
			result.y = value
		_:
			result.z = value
	return result


## +1 si la empuñadura está en el extremo positivo del eje largo, -1 si no.
func _grip_sign(sword: Node3D, blade: AABB) -> float:
	var full := _full_aabb(sword)
	if full.size == Vector3.ZERO:
		full = blade

	var axis := _long_axis(full.size)
	var center := full.get_center()
	var rest := _rest_geometry_aabb(sword, blade)
	var rest_center := rest.get_center() if rest.size != Vector3.ZERO else center

	return 1.0 if _axis_value(rest_center, axis) >= _axis_value(center, axis) else -1.0


## Punto del modelo que se coloca en la mano (la empuñadura).
func _grip_point(sword: Node3D, blade: AABB) -> Vector3:
	if sword_grip_offset != Vector3.ZERO:
		return sword_grip_offset

	var full := _full_aabb(sword)
	if full.size == Vector3.ZERO:
		return blade.get_center()

	var axis := _long_axis(full.size)
	var size := full.size
	var center := full.get_center()
	var sign := _grip_sign(sword, blade)

	# Un poco por dentro del extremo del mango (incluye la guarda en la hitbox).
	var grip := _with_axis(center, axis, _axis_value(center, axis) + sign * (size[axis] * 0.5 - size[axis] * 0.04))
	return grip


## Rotación que lleva la punta de la hoja a la dirección de los dedos (+Y de la mano).
func _sword_align_basis(sword: Node3D, blade: AABB) -> Basis:
	var full := _full_aabb(sword)
	if full.size == Vector3.ZERO:
		full = blade

	var axis := _long_axis(full.size)
	var sign := _grip_sign(sword, blade)

	var tip_dir := Vector3.ZERO
	tip_dir = _with_axis(tip_dir, axis, -sign)

	var to_minus_x := Basis.IDENTITY
	if tip_dir.is_equal_approx(Vector3(-1, 0, 0)):
		to_minus_x = Basis.IDENTITY
	elif tip_dir.is_equal_approx(Vector3(1, 0, 0)):
		to_minus_x = Basis(Vector3.UP, PI)
	else:
		to_minus_x = Basis(Quaternion(tip_dir, Vector3(-1, 0, 0)))

	# -X del modelo (punta) pasa a +Y de la mano.
	return Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)) * to_minus_x


# ==========================================
# ODM
# ==========================================

func _setup_odm() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		root = _player.get_parent()
	if root == null:
		root = _player

	var found := _find_named_nodes(root, "odm")

	for odm in found:
		if odm == _player or odm.is_ancestor_of(_player):
			continue

		# Si ya es hijo del jugador, ya lo sigue automáticamente.
		if _player.is_ancestor_of(odm):
			continue

		var relative := _player.global_transform.affine_inverse() * odm.global_transform

		# Si estaba muy lejos, se coloca en el offset configurado.
		if relative.origin.length() > 5.0:
			relative = Transform3D(
				Basis.from_euler(_degrees_to_radians(odm_rotation_offset_degrees)),
				odm_offset
			)

		_odm_nodes.append(odm)
		_odm_locals[odm] = relative

	if found.is_empty() and create_odm_if_missing:
		var odm := Node3D.new()
		odm.name = "ODM"
		_player.add_child(odm)
		odm.transform = Transform3D(
			Basis.from_euler(_degrees_to_radians(odm_rotation_offset_degrees)),
			odm_offset
		)


func _sync_odm() -> void:
	for odm in _odm_nodes:
		if not is_instance_valid(odm):
			continue

		var relative: Transform3D = _odm_locals.get(odm, Transform3D.IDENTITY)
		odm.global_transform = _player.global_transform * relative


# ==========================================
# EFECTOS DEL EQUIPO ODM (GAS / CHISPAS / HOJAS)
# ==========================================

## Crea las boquillas de gas y las chispas de recarga como nodos editables.
func _setup_gear_fx() -> void:
	if _player == null:
		return

	_gas_particles = _make_particles("GasVFX", Vector3(0.0, 1.15, 0.28), Color(0.85, 0.9, 1.0, 0.55), 0.07)
	_reload_sparks = _make_particles("ReloadSparks", Vector3(0.35, 1.2, 0.0), Color(1.0, 0.75, 0.25, 0.9), 0.035)


func _make_particles(node_name: String, offset: Vector3, color: Color, size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.position = offset
	particles.amount = 24
	particles.lifetime = 0.45
	particles.one_shot = false
	particles.emitting = false
	particles.explosiveness = 0.3

	var process_mat := ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_mat.emission_sphere_radius = 0.12
	process_mat.direction = Vector3(0.0, -0.3, 1.0)
	process_mat.spread = 18.0
	process_mat.initial_velocity_min = 3.0
	process_mat.initial_velocity_max = 8.0
	process_mat.gravity = Vector3(0.0, -2.0, 0.0)
	process_mat.scale_min = 0.6
	process_mat.scale_max = 1.4
	particles.process_material = process_mat

	var sphere := SphereMesh.new()
	sphere.radius = size
	sphere.rings = 4
	sphere.radial_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = mat
	particles.draw_pass_1 = sphere

	_player.add_child(particles)
	return particles


func _update_gear_fx(delta: float) -> void:
	if _gas_emit_timer > 0.0:
		_gas_emit_timer = maxf(_gas_emit_timer - delta, 0.0)
		if _gas_particles != null:
			_gas_particles.emitting = true
	elif _gas_particles != null and _gas_particles.emitting:
		_gas_particles.emitting = false

	if _reload_sparks_timer > 0.0:
		_reload_sparks_timer = maxf(_reload_sparks_timer - delta, 0.0)
		if _reload_sparks != null:
			_reload_sparks.emitting = true
	elif _reload_sparks != null and _reload_sparks.emitting:
		_reload_sparks.emitting = false


## Activa el humo de las boquillas del ODM (lo llama player.gd al impulsarse).
func set_gas_emit(active: bool, duration: float = 0.4) -> void:
	if active:
		_gas_emit_timer = maxf(_gas_emit_timer, maxf(duration, 0.05))
	elif _gas_particles != null:
		_gas_particles.emitting = false
		_gas_emit_timer = 0.0


## Chispas al extraer/reinsertar las hojas durante la recarga.
func flash_reload_sparks(duration: float = 0.45) -> void:
	_reload_sparks_timer = maxf(_reload_sparks_timer, maxf(duration, 0.05))


## Las hojas se pueden guardar/fundir. Las hitboxes se desactivan al guardar.
func set_blades_deployed(value: bool) -> void:
	_blades_deployed = value
	for entry in _swords:
		var sword: Node3D = entry.get("node")
		if is_instance_valid(sword):
			sword.visible = value
		var hitbox: Area3D = entry.get("hitbox")
		if is_instance_valid(hitbox):
			hitbox.monitoring = value


func is_blades_deployed() -> bool:
	return _blades_deployed


# ==========================================
# UTILIDADES
# ==========================================

func _find_named_nodes(root: Node, wanted: String) -> Array[Node3D]:
	var result: Array[Node3D] = []
	_collect_named(root, wanted, result)
	return result


func _collect_named(node: Node, wanted: String, result: Array[Node3D]) -> void:
	for child in node.get_children():
		if child == self:
			continue

		if child is Node3D and child.name.to_lower().contains(wanted):
			result.append(child)
			# No se buscan espadas dentro de otra espada.
			continue

		_collect_named(child, wanted, result)


func _degrees_to_radians(degrees: Vector3) -> Vector3:
	return Vector3(
		deg_to_rad(degrees.x),
		deg_to_rad(degrees.y),
		deg_to_rad(degrees.z)
	)

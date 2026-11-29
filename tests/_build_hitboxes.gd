extends SceneTree


const TITANS := {
	"res://scenes/titanes/TITAN1.tscn": "res://scenes/titanes/hitboxes/TITAN1_hitboxes.tscn",
	"res://scenes/titanes/TITAN2.tscn": "res://scenes/titanes/hitboxes/TITAN2_hitboxes.tscn",
	"res://scenes/titanes/TITAN3.tscn": "res://scenes/titanes/hitboxes/TITAN3_hitboxes.tscn",
}

const LAYER := 4


func _initialize() -> void:
	_run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/titanes/hitboxes"))

	for titan_path in TITANS:
		await _build(titan_path, TITANS[titan_path])

	quit(0)


func _build(titan_path: String, out_path: String) -> void:
	print("### ", titan_path)
	var inst := (load(titan_path) as PackedScene).instantiate()
	root.add_child(inst)
	await process_frame

	var sk: Skeleton3D = null
	for node in inst.find_children("*", "Skeleton3D", true, false):
		sk = node

	if sk == null:
		print("  SIN SKELETON")
		inst.queue_free()
		await process_frame
		return

	var root_xf := (inst as Node3D).global_transform.affine_inverse()
	var p := {}
	for bone in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
			"LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
			"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		var idx := sk.find_bone(bone)
		if idx >= 0:
			p[bone] = root_xf * (sk.global_transform * sk.get_bone_global_rest(idx).origin)

	var box := _aabb(inst)
	var height: float = box.size.y if box.size.y > 0.1 else 1.8
	var shoulder_width: float = (p["LeftArm"] - p["RightArm"]).length() if p.has("LeftArm") and p.has("RightArm") else height * 0.25
	var torso_width: float = maxf(shoulder_width * 1.05, height * 0.18)
	var torso_depth: float = maxf(box.size.z * 0.65, height * 0.12)
	var limb_r: float = height * 0.035
	var thigh_r: float = height * 0.06
	var shin_r: float = height * 0.05
	var foot_r: float = height * 0.04
	var hand_r: float = height * 0.025

	var head_seg: Vector3 = p["Head"] - p["Neck"]
	var head_size: float = clampf(head_seg.length() * 2.2, height * 0.09, height * 0.22)
	var head_up: Vector3 = head_seg.normalized() if head_seg.length() > 0.001 else Vector3.UP
	var head_center: Vector3 = p["Head"] + head_up * head_size * 0.40
	var neck_center: Vector3 = (p["Neck"] + p["Head"]) * 0.5
	var nape_center: Vector3 = head_center + Vector3(0.0, 0.0, -head_size * 0.45) + Vector3(0.0, -head_size * 0.08, 0.0)

	var hitboxes := Node3D.new()
	hitboxes.name = "Hitboxes"

	# Cabeza, nuca y cuello.
	_add_box(hitboxes, "Head", head_center, Vector3(head_size, head_size, head_size), 15.0, false, Color(1.0, 0.45, 0.1))
	_add_box(hitboxes, "Nape", nape_center, Vector3(head_size * 0.62, head_size * 0.55, head_size * 0.18), 0.0, true, Color(1.0, 0.0, 0.0))
	_add_box(hitboxes, "Neck", neck_center, Vector3(head_size * 0.62, head_seg.length() * 1.15, head_size * 0.62), 10.0, false, Color(1.0, 0.75, 0.1))

	# Torso en tres secciones.
	var chest_center: Vector3 = (p["Spine2"] + p["Neck"]) * 0.5
	var chest_height: float = maxf((p["Neck"] - p["Spine2"]).length() * 1.25, height * 0.10)
	_add_box(hitboxes, "Chest", chest_center, Vector3(torso_width, chest_height, torso_depth), 5.0, false, Color(0.2, 0.6, 1.0))

	var abdomen_center: Vector3 = (p["Spine"] + p["Spine2"]) * 0.5
	var abdomen_height: float = maxf((p["Spine2"] - p["Spine"]).length() * 1.3, height * 0.10)
	_add_box(hitboxes, "Abdomen", abdomen_center, Vector3(torso_width * 0.85, abdomen_height, torso_depth * 0.92), 5.0, false, Color(0.15, 0.5, 1.0))

	var pelvis_center: Vector3 = (p["Hips"] + p["Spine"]) * 0.5
	var pelvis_height: float = maxf((p["Spine"] - p["Hips"]).length() * 1.35, height * 0.10)
	_add_box(hitboxes, "Pelvis", pelvis_center, Vector3(torso_width * 0.80, pelvis_height, torso_depth * 0.92), 5.0, false, Color(0.1, 0.4, 0.9))

	# Brazos: hombro-codo, codo-mano y mano.
	_add_capsule(hitboxes, "UpperArmL", p["LeftArm"], p["LeftForeArm"], limb_r, 5.0, Color(1.0, 0.85, 0.2))
	_add_capsule(hitboxes, "UpperArmR", p["RightArm"], p["RightForeArm"], limb_r, 5.0, Color(1.0, 0.85, 0.2))
	_add_capsule(hitboxes, "ForearmL", p["LeftForeArm"], p["LeftHand"], limb_r * 0.85, 5.0, Color(1.0, 0.9, 0.35))
	_add_capsule(hitboxes, "ForearmR", p["RightForeArm"], p["RightHand"], limb_r * 0.85, 5.0, Color(1.0, 0.9, 0.35))

	var hand_len_l: float = (p["LeftHand"] - p["LeftForeArm"]).length() * 0.55
	var hand_len_r: float = (p["RightHand"] - p["RightForeArm"]).length() * 0.55
	_add_capsule(hitboxes, "HandL", p["LeftHand"], p["LeftHand"] + (p["LeftHand"] - p["LeftForeArm"]).normalized() * hand_len_l, hand_r, 5.0, Color(1.0, 0.95, 0.5))
	_add_capsule(hitboxes, "HandR", p["RightHand"], p["RightHand"] + (p["RightHand"] - p["RightForeArm"]).normalized() * hand_len_r, hand_r, 5.0, Color(1.0, 0.95, 0.5))

	# Piernas: muslo, espinilla y pie.
	_add_capsule(hitboxes, "ThighL", p["LeftUpLeg"], p["LeftLeg"], thigh_r, 10.0, Color(0.2, 1.0, 0.3))
	_add_capsule(hitboxes, "ThighR", p["RightUpLeg"], p["RightLeg"], thigh_r, 10.0, Color(0.2, 1.0, 0.3))
	_add_capsule(hitboxes, "ShinL", p["LeftLeg"], p["LeftFoot"], shin_r, 10.0, Color(0.1, 0.85, 0.25))
	_add_capsule(hitboxes, "ShinR", p["RightLeg"], p["RightFoot"], shin_r, 10.0, Color(0.1, 0.85, 0.25))
	_add_capsule(hitboxes, "FootL", p["LeftFoot"], p["LeftToeBase"], foot_r, 10.0, Color(0.05, 0.7, 0.2))
	_add_capsule(hitboxes, "FootR", p["RightFoot"], p["RightToeBase"], foot_r, 10.0, Color(0.05, 0.7, 0.2))

	# Empaquetar y guardar.
	for child in hitboxes.get_children():
		child.owner = hitboxes
		print("    zone ", child.name, " children=", child.get_child_count())
		for sub in child.get_children():
			sub.owner = hitboxes

	var packed := PackedScene.new()
	var err := packed.pack(hitboxes)
	if err == OK:
		err = ResourceSaver.save(packed, out_path)
	print("  GUARDADO ", out_path, " err=", err, " zonas=", hitboxes.get_child_count(), " height=", height)

	hitboxes.free()
	inst.queue_free()
	await process_frame


func _add_box(parent: Node3D, zone_name: String, center: Vector3, size: Vector3, damage: float, is_nape: bool, _color: Color) -> void:
	var area := Area3D.new()
	area.name = zone_name
	area.collision_layer = LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.transform = Transform3D(Basis.IDENTITY, center)
	area.set_meta("zone_damage", damage)
	area.set_meta("is_nape", is_nape)
	parent.add_child(area)

	var shape_node := CollisionShape3D.new()
	shape_node.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	area.add_child(shape_node)


func _add_capsule(parent: Node3D, zone_name: String, a: Vector3, b: Vector3, radius: float, damage: float, _color: Color) -> void:
	var distance := (b - a).length()
	if distance < 0.001:
		return

	var area := Area3D.new()
	area.name = zone_name
	area.collision_layer = LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.transform = _capsule_transform(a, b)
	area.set_meta("zone_damage", damage)
	area.set_meta("is_nape", false)
	parent.add_child(area)

	var shape_node := CollisionShape3D.new()
	shape_node.name = "Shape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = distance + radius * 2.0
	shape_node.shape = capsule
	area.add_child(shape_node)


func _capsule_transform(a: Vector3, b: Vector3) -> Transform3D:
	var mid := (a + b) * 0.5
	var dir := (b - a).normalized()
	var x: Vector3
	if absf(dir.dot(Vector3.UP)) > 0.999:
		x = Vector3.RIGHT
	else:
		x = Vector3.UP.cross(dir).normalized()
	var z := x.cross(dir).normalized()
	return Transform3D(Basis(x, dir, z), mid)


func _aabb(node: Node) -> AABB:
	var result := AABB()
	var has := false
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := (node as Node3D).global_transform.affine_inverse() * mi.global_transform
		var b: AABB = xf * mi.get_aabb()
		result = b if not has else result.merge(b)
		has = true
	return result

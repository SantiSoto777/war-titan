extends Node3D
## Titán Colosal para las cinemáticas y la misión 1 del arco de Trost.
##
## El GLB trae esqueleto pero ninguna animación y viene en pose T: aquí se
## posa por código (brazos abajo) y se anima la patada contra la puerta.
## Echa vapor sin parar; puede aparecer (con relámpago) y desvanecerse en una
## explosión de vapor, como en el anime.

signal kick_impact

const MODEL := preload("res://assets/titans/colossal/colossal_titan.glb")
const TitanFX := preload("res://scripts/efectos/titan_fx.gd")

## Altura total en metros. En el anime la cabeza y los hombros asoman por
## encima de la muralla; aquí la casa-puerta mide 57 m y el terreno de fuera
## está 3 m más bajo, así que hacen falta ~82 m para que se vea igual.
@export var height_m: float = 82.0

var _model: Node3D
var _skel: Skeleton3D
var _scale: float = 1.0
var _steam: CPUParticles3D = null
var _body: StaticBody3D = null
var _arm_l := -1
var _arm_r := -1
var _leg_r := -1
var _head := -1


func _ready() -> void:
	_model = MODEL.instantiate()
	add_child(_model)
	_skel = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	# El GLB tiene una escala interna que la caja de la malla no refleja (decía
	# 168 m y en realidad, ya con la piel aplicada, mide ~19): se mide la
	# altura real de los vértices deformados y se escala a `height_m`.
	var real_height := _measure_skinned_height()
	_scale = height_m / maxf(real_height, 0.01)
	_model.scale = Vector3.ONE * _scale
	# Igual que los titanes: la caja de la malla con piel no incluye la pose
	# real y el motor la descartaba (el Colosal no se veía). Caja enorme fija.
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_arm_l = _bone("LeftArm")
	_arm_r = _bone("RightArm")
	_leg_r = _bone("RightUpLeg")
	_head = _bone("Head")
	_pose_arms_down()
	_add_collision()
	visible = false


## Altura (Y) de la malla ya deformada por el esqueleto, en unidades del
## modelo sin escalar. Se toma una muestra de vértices (rápido).
func _measure_skinned_height() -> float:
	var lo := INF
	var hi := -INF
	var inv := global_transform.affine_inverse()
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones = arrays[Mesh.ARRAY_BONES]
			var weights = arrays[Mesh.ARRAY_WEIGHTS]
			var step := maxi(1, verts.size() / 1500)
			var i := 0
			while i < verts.size():
				var p := verts[i]
				if skel != null and mi.skin != null and bones != null and weights != null:
					var v := Vector3.ZERO
					for k in 4:
						var w: float = weights[i * 4 + k]
						if w > 0.0001:
							var b: int = bones[i * 4 + k]
							v += (skel.get_bone_global_rest(b) * mi.skin.get_bind_pose(b) * p) * w
					p = inv * (skel.global_transform * v)
				else:
					p = inv * (mi.global_transform * p)
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
				i += step
	return hi - lo if hi > lo else 168.6


func _bone(suffix: String) -> int:
	if _skel == null:
		return -1
	for i in _skel.get_bone_count():
		var n := _skel.get_bone_name(i)
		if n.contains("mixamorig_" + suffix + "_"):
			return i
	return -1


## Gira un hueso (en espacio del esqueleto) para que apunte en otra dirección.
func _aim_bone(bone: int, child_dir_target: Vector3, amount: float) -> void:
	if bone < 0:
		return
	var rest := _skel.get_bone_global_rest(bone)
	var child := -1
	for i in _skel.get_bone_count():
		if _skel.get_bone_parent(i) == bone:
			child = i
			break
	if child < 0:
		return
	var dir := (_skel.get_bone_global_rest(child).origin - rest.origin).normalized()
	var axis := dir.cross(child_dir_target.normalized())
	if axis.length_squared() < 0.0001:
		return
	var angle := dir.angle_to(child_dir_target.normalized()) * amount
	var r := Basis(axis.normalized(), angle)
	var pose := Transform3D(r * rest.basis, rest.origin)
	_skel.set_bone_global_pose_override(bone, pose, 1.0, true)


func _pose_arms_down() -> void:
	# Brazos caídos y algo separados del cuerpo (pose del anime).
	_aim_bone(_arm_l, Vector3(0.25, -1.0, 0.1), 0.85)
	_aim_bone(_arm_r, Vector3(-0.25, -1.0, 0.1), 0.85)


func _add_collision() -> void:
	# Cuerpo para engancharse con el ODM (capa 1, como el mundo).
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = height_m * 0.12
	cap.height = height_m * 0.85
	cs.shape = cap
	cs.position = Vector3(0, height_m * 0.45, 0)
	_body.add_child(cs)
	add_child(_body)


## Punto de la nuca (detrás de la cabeza) en coordenadas globales.
func nape_point() -> Vector3:
	var head_pos := global_position + Vector3.UP * height_m * 0.9
	if _head >= 0:
		head_pos = _skel.global_transform * _skel.get_bone_global_pose(_head).origin
	return head_pos - global_transform.basis.z.normalized() * height_m * 0.06 - Vector3.UP * height_m * 0.02


## Aparece tras un relámpago: sube un poco entre vapor.
func appear() -> void:
	visible = true
	var target := position
	position = target - Vector3.UP * height_m * 0.25
	_start_steam()
	var tw := create_tween()
	tw.tween_property(self, "position", target, 1.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await tw.finished


## Patada a la puerta: la pierna derecha sube hacia delante y golpea.
func kick() -> void:
	if _leg_r < 0:
		await get_tree().create_timer(0.8, false).timeout
		kick_impact.emit()
		return
	var fwd := Vector3(0, -0.35, 1.0)  # el modelo mira a +Z
	var tw := create_tween()
	var apply := func(k: float) -> void:
		_aim_bone(_leg_r, fwd, k)
	tw.tween_method(apply, 0.0, 0.25, 0.6).set_ease(Tween.EASE_OUT)  # cargar
	tw.tween_method(apply, 0.25, 0.9, 0.25).set_ease(Tween.EASE_IN)   # golpe
	tw.tween_callback(func() -> void: kick_impact.emit())
	tw.tween_interval(0.5)
	tw.tween_method(apply, 0.9, 0.0, 1.0).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_skel.set_bone_global_pose_override(_leg_r, Transform3D.IDENTITY, 0.0, false)


func _start_steam() -> void:
	if _steam != null and is_instance_valid(_steam):
		return
	_steam = TitanFX.steam_column(get_tree(), global_position + Vector3.UP * height_m * 0.55, 30.0, height_m * 0.25)


## Se desvanece en una explosión de vapor (como hace cinco años).
func vanish() -> void:
	var tree := get_tree()
	for i in 4:
		TitanFX.steam(tree, global_position + Vector3.UP * height_m * (0.3 + i * 0.18), 30.0, 3.0, 3.5)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play_3d", "steam_loop", global_position + Vector3.UP * 30.0, 6.0, 0.8, 0.0, 300.0)
	await tree.create_timer(0.8, false).timeout
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3.ONE * _scale * 0.02, 1.6).set_ease(Tween.EASE_IN)
	await tw.finished
	visible = false
	if _body != null:
		_body.queue_free()
		_body = null
	if _steam != null and is_instance_valid(_steam):
		_steam.emitting = false
		var s := _steam
		tree.create_timer(4.0, false).timeout.connect(s.queue_free)

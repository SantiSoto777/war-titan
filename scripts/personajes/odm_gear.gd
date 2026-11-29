extends Node3D
## Equipo de maniobras tridimensionales (escena scenes/personajes/equipo_odm.tscn).
##
## La escena tiene tres grupos de piezas, cada uno colocado RELATIVO A SU HUESO:
##   Cadera   -> hueso Hips      (cinturón, unidad central y carretes, cajas de
##                                espadas con sus bombonas de gas)
##   Muslo_L  -> hueso LeftUpLeg (correa del muslo izquierdo)
##   Muslo_R  -> hueso RightUpLeg
## Ábrela en el editor y mueve/escala las piezas: las medidas están en metros
## para un cuerpo de referencia (cadera de REF_HIP_WIDTH m de ancho).
##
## Al ponérselo a un personaje, attach() engancha cada grupo a su hueso con un
## BoneAttachment3D, así el equipo sigue la animación, y lo escala según la
## anchura real de su cadera. `per_character` permite retocarlo por personaje.

## Anchura de cadera (entre los huesos de los muslos) del cuerpo de referencia.
const REF_HIP_WIDTH := 0.19

## Id del personaje (armin, reiner...) para los ajustes finos.
@export var character_id: String = ""
## Escalar el equipo según el cuerpo de cada personaje.
@export var fit_to_body: bool = true
## Ajustes finos por personaje: {"id": {"scale": 1.0, "offset": Vector3()}}.
## "offset" desplaza el grupo de la cadera (metros, ejes del hueso).
@export var per_character: Dictionary = {
	"reiner": {"scale": 1.1},
	"bertholdt": {"scale": 1.04, "offset": Vector3(0, 0.02, 0)},
	"mitabi": {"scale": 1.08},
	"pixis": {"scale": 1.05},
	"armin": {"scale": 0.95},
	"annie": {"scale": 0.94},
	"connie": {"scale": 0.96},
	"sasha": {"scale": 0.97},
}

const GROUPS := [["Cadera", "Hips"], ["Muslo_L", "LeftUpLeg"], ["Muslo_R", "RightUpLeg"]]

## Punto desde el que sale el gas (lo usa el efecto de impulso).
var gas_point: Node3D = null
var _holders: Array = []
var _fit: float = 1.0


static func _find_bone(sk: Skeleton3D, suffix: String) -> int:
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var i := sk.find_bone(prefix + suffix)
		if i >= 0:
			return i
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with(suffix):
			return i
	return -1


## Engancha el equipo al esqueleto del personaje. Devuelve false si no puede.
func attach(sk: Skeleton3D) -> bool:
	if sk == null:
		return false
	var hips := _find_bone(sk, "Hips")
	if hips < 0:
		return false
	_fit = 1.0
	if fit_to_body:
		var l := _find_bone(sk, "LeftUpLeg")
		var r := _find_bone(sk, "RightUpLeg")
		if l >= 0 and r >= 0:
			var gl := sk.global_transform * sk.get_bone_global_pose(l).origin
			var gr := sk.global_transform * sk.get_bone_global_pose(r).origin
			var w := gl.distance_to(gr)
			if w > 0.05:
				_fit = clampf(w / REF_HIP_WIDTH, 0.8, 1.3)
	var tweak: Dictionary = per_character.get(character_id, {})
	_fit *= float(tweak.get("scale", 1.0))
	gas_point = get_node_or_null("Cadera/Unidad") as Node3D
	for pair: Array in GROUPS:
		var group := get_node_or_null(String(pair[0])) as Node3D
		var bone := _find_bone(sk, String(pair[1]))
		if group == null or bone < 0:
			continue
		var ba := BoneAttachment3D.new()
		ba.name = "ODM_" + String(pair[0])
		sk.add_child(ba)
		ba.bone_name = sk.get_bone_name(bone)
		var holder := Node3D.new()
		holder.name = "Equipo"
		ba.add_child(holder)
		var xf := group.transform
		remove_child(group)
		holder.add_child(group)
		group.transform = xf
		if String(pair[0]) == "Cadera" and tweak.has("offset"):
			group.position += tweak["offset"]
		_holders.append(holder)
	if gas_point == null:
		gas_point = sk.get_node_or_null("ODM_Cadera") as Node3D
	# La escala real del hueso (el Armature de Mixamo va a 0.01) se corrige en
	# cuanto el esqueleto coloca los BoneAttachment3D.
	_normalize_scale.call_deferred()
	return true


func _normalize_scale() -> void:
	for h in _holders:
		var holder := h as Node3D
		if not is_instance_valid(holder) or not holder.is_inside_tree():
			continue
		var cur := holder.global_transform.basis.get_scale().x
		if cur > 0.000001:
			holder.scale *= _fit / cur
	# Las piezas ya cuelgan de los huesos: este nodo queda vacío.
	visible = false


## Posición global de la que sale el chorro de gas.
func gas_position(fallback: Vector3) -> Vector3:
	if gas_point != null and is_instance_valid(gas_point) and gas_point.is_inside_tree():
		return gas_point.global_position
	return fallback

extends Node3D
## Genera colisiones automáticamente para todas las estructuras importadas
## (GLB/FBX) como ciudades, murallas y titanes que sean hijos de este nodo.

enum CollisionType {
	TRIMESH, ## Precisa: ideal para terreno, muros y edificios grandes.
	CONVEX,  ## Ligera: ideal para objetos móviles o titanes de formas complejas.
}

@export var generar_al_iniciar: bool = true
@export var tipo_de_colision: CollisionType = CollisionType.TRIMESH
@export var capa_de_colision: int = 1
@export var mascara_de_colision: int = 1


func _ready() -> void:
	if generar_al_iniciar:
		# Se usa call_deferred para asegurar que los hijos carguen completamente antes de generar
		generar_colisiones.call_deferred()


func generar_colisiones() -> void:
	var creadas := 0
	for malla in _buscar_mallas(self):
		if _crear_cuerpo_estatico(malla):
			creadas += 1
	print("[CollisionGenerator] Colisiones creadas para %d mallas (Murallas, Ciudad y Titanes)." % creadas)


func _buscar_mallas(nodo: Node) -> Array[MeshInstance3D]:
	var encontradas: Array[MeshInstance3D] = []
	if nodo is MeshInstance3D and nodo.mesh != null and nodo.mesh.get_surface_count() > 0:
		encontradas.append(nodo)
	for hijo in nodo.get_children():
		encontradas.append_array(_buscar_mallas(hijo))
	return encontradas


func _crear_cuerpo_estatico(malla: MeshInstance3D) -> bool:
	for hijo in malla.get_children():
		if hijo is StaticBody3D:
			return false

	var shape: Shape3D = null
	match tipo_de_colision:
		CollisionType.TRIMESH:
			shape = malla.mesh.create_trimesh_shape()
		CollisionType.CONVEX:
			shape = malla.mesh.create_convex_shape()
	
	if shape == null:
		push_warning("[CollisionGenerator] No se pudo crear forma de colisión para '%s'." % malla.name)
		return false

	var cuerpo := StaticBody3D.new()
	cuerpo.name = "StaticBody3D"
	cuerpo.collision_layer = capa_de_colision
	cuerpo.collision_mask = mascara_de_colision

	var forma := CollisionShape3D.new()
	forma.name = "CollisionShape3D"
	forma.shape = shape
	cuerpo.add_child(forma)

	malla.add_child(cuerpo)
	return true

extends SceneTree
## Analiza las capturas nuevas sin ventana:
##  - detecta la retícula verde (árbol) y naranja (titán) y su posición,
##  - comprueba que el HUD del aviso tiene texto claro abajo a la izquierda,
##  - mide la altura de copa visible en el plano de árboles altos.


func _initialize() -> void:
	_analyze("res://tests/capturas/_hook_aim_tree.png", "ARBOL", Color(0.5, 1.0, 0.45))
	_analyze("res://tests/capturas/_hook_aim_titan.png", "TITAN", Color(1.0, 0.62, 0.22))
	_hud("res://tests/capturas/_nape_burst_hud.png")
	_tall("res://tests/capturas/_tall_trees.png")
	quit()


func _analyze(path: String, label: String, target: Color) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		print(label, " NO_CARGA")
		return

	var w := img.get_width()
	var h := img.get_height()
	var count := 0
	var sx := 0.0
	var sy := 0.0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			var d := absf(c.r - target.r) + absf(c.g - target.g) + absf(c.b - target.b)
			if d < 0.35 and c.a > 0.5:
				count += 1
				sx += x
				sy += y

	var cx := 0.0
	var cy := 0.0
	if count > 0:
		cx = sx / float(count)
		cy = sy / float(count)
	print("%s %dx%d pixeles_retícula=%d centro=(%.0f,%.0f) rel=(%.2f,%.2f)" % [
		label, w, h, count, cx, cy, cx / float(w), cy / float(h)])


func _hud(path: String) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		print("HUD NO_CARGA")
		return

	# Zona inferior izquierda donde se dibuja el texto de la asistencia.
	var w := img.get_width()
	var h := img.get_height()
	var bright := 0
	for y in range(h - 80, h - 10):
		for x in range(10, 700):
			var c := img.get_pixel(x, y)
			if c.r > 0.72 and c.g > 0.8 and c.b > 0.75:
				bright += 1
	print("HUD pixeles_texto_claro=%d" % bright)


func _tall(path: String) -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		print("ALTO NO_CARGA")
		return

	var w := img.get_width()
	var h := img.get_height()
	var green := 0
	var top_green := h
	var bottom_green := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			if c.g > c.r * 1.08 and c.g > c.b * 1.08 and c.g > 0.14:
				green += 1
				top_green = mini(top_green, y)
				bottom_green = maxi(bottom_green, y)
	print("ALTOS %dx%d verde=%.1f%% copa_y=%d..%d (%.0f%% alto)" % [
		w, h, green * 100.0 / (w * h * 0.25), top_green, bottom_green,
		(bottom_green - top_green) * 100.0 / float(h)])

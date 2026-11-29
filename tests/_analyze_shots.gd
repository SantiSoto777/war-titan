extends SceneTree
## Analiza las capturas guardadas (sin ventana): color medio y proporción de
## píxeles de agua / verde / piedra, para detectar imágenes vacías o erróneas.


func _initialize() -> void:
	var paths := [
		"res://tests/capturas/_check_river_01_gameplay.png",
		"res://tests/capturas/_check_river_02_breach.png",
		"res://tests/capturas/_check_river_03_breach_close.png",
		"res://tests/capturas/_check_river_04_south_gate.png",
		"res://tests/capturas/_check_river_05_forest.png",
		"res://tests/capturas/_check_river_05b_forest_wide.png",
		"res://tests/capturas/_check_river_07_trunk.png",
		"res://tests/capturas/_check_river_08_wall_height.png",
		"res://tests/capturas/_check_river_06_top.png",
	]
	for path in paths:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null:
			print(path, " NO_CARGA")
			continue
		var w := img.get_width()
		var h := img.get_height()
		var water := 0
		var green := 0
		var stone := 0
		var dark := 0
		var sum := Vector3.ZERO
		var total := 0
		for y in range(0, h, 2):
			for x in range(0, w, 2):
				var c := img.get_pixel(x, y)
				total += 1
				sum += Vector3(c.r, c.g, c.b)
				if c.b > 0.14 and c.b > c.r * 1.12 and c.g > c.r * 0.85 and c.b > c.g * 0.55:
					water += 1
				elif c.g > c.r * 1.10 and c.g > c.b * 1.10 and c.g > 0.15:
					green += 1
				elif absf(c.r - c.g) < 0.06 and absf(c.g - c.b) < 0.06 and c.r > 0.18:
					stone += 1
				if c.r + c.g + c.b < 0.12:
					dark += 1
		var mean := sum / float(total)
		print("%s %dx%d medio=(%.2f,%.2f,%.2f) agua=%.0f%% verde=%.0f%% piedra=%.0f%% negro=%.0f%%" % [
			path.get_file(), w, h, mean.x, mean.y, mean.z,
			water * 100.0 / total, green * 100.0 / total,
			stone * 100.0 / total, dark * 100.0 / total])
	quit()

extends Node
## Modo ARCADE por oleadas.
##   Oleada N (1-9): N titanes (como mucho 5 vivos a la vez; el resto entra
##   cuando caen otros). Entre oleadas hay una cuenta atrás.
##   Oleada 10: el JEFE FINAL, el Titán Bestia, aparece tras un rayo.
## Al vencerlo: pantalla de victoria y vuelta al menú.
##
## Lo crea world_character_selector.gd en modo arcade (world.tscn y trost.tscn).

const TitanFX := preload("res://scripts/efectos/titan_fx.gd")
const TITAN_SCENES := ["res://scenes/titanes/TITAN1.tscn", "res://scenes/titanes/TITAN2.tscn",
	"res://scenes/titanes/nuevos/TITAN_3.tscn", "res://scenes/titanes/nuevos/TITAN_4.tscn",
	"res://scenes/titanes/nuevos/TITAN_5.tscn", "res://scenes/titanes/nuevos/TITAN_6.tscn",
	"res://scenes/titanes/nuevos/TITAN_7.tscn", "res://scenes/titanes/nuevos/TITAN_8.tscn"]
const TITAN_SCALES := [9.0, 10.0, 9.0, 9.5, 10.0, 9.0, 9.5, 9.0]
const BOSS_SCENE := "res://scenes/titanes/TITAN3.tscn"
const BOSS_SCALE := 19.0
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const WallSpawn := preload("res://scripts/mundo/wall_spawn.gd")

@export var total_waves: int = 10
@export var max_alive: int = 5
@export var break_time: float = 5.0

var wave: int = 0
var _to_spawn: int = 0
var _alive: Array = []
var _killed_in_wave: int = 0
var _wave_total: int = 0
var _state: String = "start"
var _timer: float = 3.0
var _spawn_cd: float = 0.0
var _boss: Node3D = null
var _boss_spawned: bool = false
var _world: Node3D
var _bounds: Rect2 = Rect2(-195, -225, 390, 380)
var _area_check_left: float = 0.0
var _ui: CanvasLayer
var _top: Label
var _banner: Label
var _banner_div: Control
var _banner_tween: Tween = null
const AOT := preload("res://scripts/ui/aot_theme.gd")
var _sub: Label
var _counter: int = 0
var kills: int = 0
var _score: CanvasLayer = null
const SCORE_SCRIPT := preload("res://scripts/sistema/score_system.gd")
var _revives_left: int = 1
const DEATH_SCREEN := preload("res://scripts/ui/death_screen.gd")


func _ready() -> void:
	_world = get_parent() as Node3D
	# En Trost el área jugable es el distrito; en el mapa grande, el valle.
	if _world.get_node_or_null(^"TrostMap") != null:
		_bounds = Rect2(-215, -180, 430, 290)
	# Fuera los titanes colocados en la escena: aquí mandan las oleadas.
	for t in get_tree().get_nodes_in_group("titan"):
		(t as Node).queue_free()
	_build_ui()
	_score = CanvasLayer.new()
	_score.set_script(SCORE_SCRIPT)
	_score.name = "Puntuacion"
	add_child(_score)
	_show_banner("PREPÁRATE", "Sobrevive a %d oleadas de titanes" % total_waves)
	_hook_player.call_deferred()


## El arcade gestiona la muerte: pantalla de muerte con revivir / reintentar / menú.
func _hook_player() -> void:
	var p := _player()
	if p == null or not p.has_signal("player_died"):
		return
	p.set("auto_respawn", false)
	if not p.is_connected("player_died", _on_player_died):
		p.connect("player_died", _on_player_died)


func _on_player_died() -> void:
	if get_tree().get_first_node_in_group("death_screen") != null:
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = null
	_banner.modulate.a = 0.0
	_sub.modulate.a = 0.0
	if _banner_div != null:
		_banner_div.modulate.a = 0.0
	var ds := CanvasLayer.new()
	ds.set_script(DEATH_SCREEN)
	ds.set("player", _player())
	ds.set("revives_left", _revives_left)
	ds.set("subtitle", "Oleada %d de %d  ·  Titanes abatidos: %d  ·  Puntos: %s" % [maxi(wave, 1), total_waves, kills, _score.call("_fmt", int(_score.get("score")))])
	ds.connect("choice_made", _on_death_choice)
	_world.add_child(ds)


func _on_death_choice(choice: String) -> void:
	if choice != "revive":
		return
	_revives_left -= 1
	var p := _player()
	if p == null:
		return
	p.call("revive_here", 0.5)
	# Respiro: los titanes cercanos salen despedidos hacia atrás.
	for t in _alive:
		if is_instance_valid(t) and (t as Node3D).global_position.distance_to(p.global_position) < 30.0 and t.has_method("apply_hit_reaction"):
			t.call("apply_hit_reaction", (t as Node3D).global_position - p.global_position, 1.6)
	TitanFX.steam(get_tree(), p.global_position + Vector3.UP, 2.0, 1.5)
	_show_banner("¡DE VUELTA!", "Última oportunidad · 50 % de vida", 1.6)


func _player() -> Node3D:
	return _world.get_node_or_null(^"Player") as Node3D


# ==========================================
# BUCLE
# ==========================================

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var before := _alive.size()
	_alive = _alive.filter(func(t: Variant) -> bool:
		if not is_instance_valid(t):
			return false
		var dead: Variant = (t as Node).get("is_dead")
		return dead == null or not bool(dead))
	kills += before - _alive.size()
	match _state:
		"start", "break":
			_timer -= delta
			if _state == "break":
				_top.text = "OLEADA %d SUPERADA  ·  Siguiente en %d" % [wave, ceili(_timer)]
			if _timer <= 0.0:
				_next_wave()
		"fight":
			_spawn_cd -= delta
			_area_check_left -= delta
			if _area_check_left <= 0.0:
				_area_check_left = 1.0
				_keep_titans_inside()
			if _to_spawn > 0 and _alive.size() < max_alive and _spawn_cd <= 0.0:
				_spawn_cd = 1.2
				_to_spawn -= 1
				_spawn_titan()
			var left := _to_spawn + _alive.size()
			_top.text = "OLEADA %d / %d  ·  Titanes: %d" % [wave, total_waves, left]
			# Se espera a que acabe la cinemática del último corte.
			if left == 0 and _world.get_node_or_null(^"KillCam") == null:
				_wave_cleared()
		"boss":
			if not _boss_spawned:
				_top.text = "OLEADA %d / %d  ·  Algo se acerca..." % [wave, total_waves]
			elif _boss != null and is_instance_valid(_boss) and not bool(_boss.get("is_dead")):
				_top.text = "OLEADA %d / %d  ·  JEFE FINAL: TITÁN BESTIA" % [wave, total_waves]
			elif _timer <= 0.0:
				_victory()
			else:
				_timer -= delta
		"done":
			pass


func _next_wave() -> void:
	wave += 1
	if wave >= total_waves:
		_start_boss()
		return
	_wave_total = wave
	_to_spawn = wave
	_state = "fight"
	_spawn_cd = 0.0
	_area_check_left = 0.0
	_show_banner("OLEADA %d" % wave, "%d titán%s" % [wave, "" if wave == 1 else "es"])
	_sfx_stomp()


func _wave_cleared() -> void:
	_state = "break"
	_timer = break_time
	var p := _player()
	if p != null:
		# Recompensa: vida y gas al completar la oleada.
		if "health" in p and "max_health" in p:
			p.set("health", minf(float(p.get("health")) + float(p.get("max_health")) * 0.35, float(p.get("max_health"))))
			if p.has_method("_update_health_hud"):
				p.call("_update_health_hud")
		if "gas" in p and "gas_max" in p:
			p.set("gas", float(p.get("gas_max")))
	_show_banner("¡OLEADA %d SUPERADA!" % wave, "+35 % de vida · gas recargado")


# ==========================================
# TITANES
# ==========================================

## La muralla del mapa grande es un arco (forest.gd), no un rectángulo:
## centro (0,-312) y radio 478. WallSpawn valida ese arco y el suelo antes
## de devolver cualquier punto; aquí solo se pasan el mundo y los límites.

func _inside_walls(p: Vector2) -> bool:
	return WallSpawn.inside_walls(p)


func _ground_position(x: float, z: float, origin: Vector3, min_d: float) -> Variant:
	return WallSpawn.ground_position(_world, x, z, origin, min_d)


func _spawn_point(min_d: float, max_d: float) -> Vector3:
	return WallSpawn.spawn_point(_world, _player(), _bounds, min_d, max_d)


## Si un titán acaba fuera del área jugable (o en el cauce), lo devuelve a un
## punto seguro. Sin esto, un solo titán inalcanzable mantiene `left > 0` y la
## oleada —típicamente la 6, con 6 titanes y tope de 5 vivos— nunca avanza.
func _keep_titans_inside() -> void:
	var p := _player()
	for t in _alive:
		if not is_instance_valid(t):
			continue
		var titan := t as Node3D
		if titan == null:
			continue
		var xz := Vector2(titan.global_position.x, titan.global_position.z)
		if WallSpawn.inside_playable(xz) \
				and titan.global_position.y >= WallSpawn.MIN_GROUND_Y - 2.0 \
				and titan.global_position.y <= 20.0:
			continue
		var dest := _spawn_point(60.0, 100.0)
		titan.global_position = dest
		if "velocity" in titan:
			titan.set("velocity", Vector3.ZERO)
		TitanFX.steam(get_tree(), dest + Vector3.UP * 4.0, 6.0, 1.0)


func _spawn_titan() -> void:
	# Las primeras oleadas usan los titanes clásicos; luego entran todos.
	var kind := randi() % mini(TITAN_SCENES.size(), 2 + wave)
	var titan := (load(TITAN_SCENES[kind]) as PackedScene).instantiate() as Node3D
	_counter += 1
	titan.name = "Titan_%d" % _counter
	var pos := _spawn_point(60.0, 110.0)
	titan.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * TITAN_SCALES[kind]), pos)
	titan.set("arm_regrow_delay", 10.0 + float(kind % 3))
	# Como en RAoTFG: sin velocidad suficiente el corte de nuca no mata.
	titan.set("nape_min_speed", 12.0)
	# Cada oleada, algo más duros.
	if "max_health" in titan:
		titan.set("max_health", float(titan.get("max_health")) * (1.0 + wave * 0.06))
	_world.add_child(titan)
	if "current_health" in titan:
		titan.set("current_health", float(titan.get("max_health")))
	titan.set("player", _player())
	TitanFX.steam(get_tree(), pos + Vector3.UP * 6.0, 10.0, 1.4)
	_alive.append(titan)


## Rayo + vapor + el Titán Bestia ruge.
func _start_boss() -> void:
	_state = "boss"
	_timer = 4.0
	_show_banner("OLEADA FINAL", "Ha llegado el Titán Bestia")
	var pos := _spawn_point(90.0, 130.0)
	await get_tree().create_timer(1.6, false).timeout
	_lightning(pos)
	await get_tree().create_timer(0.35, false).timeout
	var boss := (load(BOSS_SCENE) as PackedScene).instantiate() as Node3D
	boss.name = "TitanBestia"
	boss.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * BOSS_SCALE), pos)
	boss.set("arm_regrow_delay", 12.0)
	boss.set("nape_min_speed", 16.0)
	boss.set("grab_chance", 0.35)
	_world.add_child(boss)
	var p := _player()
	boss.set("player", p)
	if p != null:
		boss.look_at(Vector3(p.global_position.x, boss.global_position.y, p.global_position.z), Vector3.UP)
		boss.rotate_y(PI)
		boss.scale = Vector3.ONE * BOSS_SCALE
	if boss.has_method("_wake_boss"):
		boss.call("_wake_boss")
	TitanFX.steam(get_tree(), pos + Vector3.UP * 10.0, 30.0, 3.0, 4.0)
	_boss = boss
	# Que cuente también en los "titanes abatidos" del subtítulo de muerte.
	_alive.append(boss)
	_boss_spawned = true


func _lightning(pos: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	bolt.name = "Rayo"
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.5)
	mat.emission_energy_multiplier = 8.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Zigzag del cielo al suelo (cinta gruesa con ramas).
	var pts := []
	var top := pos + Vector3(randf_range(-20, 20), 220, randf_range(-20, 20))
	var n := 14
	for i in n + 1:
		var k := float(i) / n
		var p := top.lerp(pos, k)
		if i > 0 and i < n:
			p += Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
		pts.append(p)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	for i in n:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var w := lerpf(2.4, 0.8, float(i) / n)
		for off: Vector3 in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
			im.surface_add_vertex(a - off)
			im.surface_add_vertex(a + off)
			im.surface_add_vertex(b + off)
			im.surface_add_vertex(a - off)
			im.surface_add_vertex(b + off)
			im.surface_add_vertex(b - off)
	im.surface_end()
	bolt.mesh = im
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(bolt)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.9, 0.7)
	light.light_energy = 16.0
	light.omni_range = 220.0
	light.position = pos + Vector3.UP * 40.0
	_world.add_child(light)
	# Destello de pantalla y trueno.
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.7)
	tw.tween_callback(flash.queue_free)
	var lt := create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.9)
	lt.tween_callback(light.queue_free)
	var bt := create_tween()
	bt.tween_interval(0.25)
	bt.tween_property(bolt, "transparency", 1.0, 0.5)
	bt.tween_callback(bolt.queue_free)
	for i in 5:
		TitanFX.dust(get_tree(), pos + Vector3(randf_range(-12, 12), 1, randf_range(-12, 12)), 10.0, 24)
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "stomp", 8.0, 0.3, 0.0)
		snd.call("play", "impact_concrete", 6.0, 0.25, 0.0)
	var p := _player()
	if p != null and p.has_method("_shake_camera_impulse"):
		p.call("_shake_camera_impulse", 1.2)


func _victory() -> void:
	_state = "done"
	_top.text = "¡VICTORIA!"
	var best: Array = _score.call("save_best", _world.scene_file_path.get_file().get_basename())
	var r := String(_score.call("rank", total_waves))
	_show_banner("¡VICTORIA!  ·  RANGO %s" % r, "Puntos: %s  ·  Mejor racha: x%d  ·  %s" % [_score.call("_fmt", int(_score.get("score"))), int(_score.get("best_streak")), "¡NUEVO RÉCORD!" if bool(best[1]) else "Récord: %s" % _score.call("_fmt", int(best[0]))], 6.0)
	await get_tree().create_timer(7.0, false).timeout
	get_tree().root.set_meta("game_mode", "arcade")
	get_tree().change_scene_to_file(MENU_SCENE)


# ==========================================
# INTERFAZ
# ==========================================

func _serif(size: int, color: Color) -> Label:
	var l := Label.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Times New Roman"])
	font.font_weight = 700
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 20
	_ui.add_to_group("hide_on_pause")
	add_child(_ui)
	# Estandarte rojo con filo dorado detrás del contador de oleada.
	var plate := NinePatchRect.new()
	plate.texture = AOT.tex("banner")
	plate.patch_margin_left = 70
	plate.patch_margin_right = 70
	plate.patch_margin_top = 18
	plate.patch_margin_bottom = 18
	plate.anchor_left = 0.5
	plate.anchor_right = 0.5
	plate.offset_left = -218
	plate.offset_right = 218
	plate.offset_top = 8
	plate.offset_bottom = 58
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(plate)
	_top = _serif(18, Color(0.96, 0.86, 0.6))
	_top.anchor_left = 0.5
	_top.anchor_right = 0.5
	_top.offset_left = -200
	_top.offset_right = 200
	_top.offset_top = 15
	_top.offset_bottom = 50
	_top.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ui.add_child(_top)
	var div := AOT.divider(560)
	div.set_anchors_preset(Control.PRESET_CENTER)
	div.offset_left = -280
	div.offset_right = 280
	div.offset_top = -44
	div.offset_bottom = -26
	_ui.add_child(div)
	_banner_div = div
	div.modulate.a = 0.0
	_banner = _serif(64, Color(0.98, 0.86, 0.55))
	_banner.set_anchors_preset(Control.PRESET_CENTER)
	_banner.offset_left = -500
	_banner.offset_right = 500
	_banner.offset_top = -120
	_banner.offset_bottom = -40
	_banner.pivot_offset = Vector2(500, 40)
	_ui.add_child(_banner)
	_sub = _serif(22, Color(0.92, 0.88, 0.78))
	_sub.set_anchors_preset(Control.PRESET_CENTER)
	_sub.offset_left = -500
	_sub.offset_right = 500
	_sub.offset_top = -24
	_sub.offset_bottom = 12
	_ui.add_child(_sub)
	_banner.modulate.a = 0.0
	_sub.modulate.a = 0.0


func _show_banner(title: String, sub: String, hold: float = 2.2) -> void:
	_banner.text = title
	_sub.text = sub
	_banner.scale = Vector2(1.4, 1.4)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	var tw := create_tween().set_parallel(true)
	_banner_tween = tw
	tw.tween_property(_banner, "modulate:a", 1.0, 0.25)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.35)
	tw.tween_property(_banner_div, "modulate:a", 1.0, 0.35)
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(_banner, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_sub, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(_banner_div, "modulate:a", 0.0, 0.5)


func _sfx_stomp() -> void:
	var snd := get_node_or_null("/root/AotSound")
	if snd != null:
		snd.call("play", "stomp", 2.0, 0.6, 0.0)

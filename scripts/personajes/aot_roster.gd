extends RefCounted
## Reparto de AoT: modelos GLB entregados por el usuario + datos de cada
## personaje (facción, estadísticas, habilidad especial con la tecla G y
## pose característica). Lo usan el menú arcade, las escenas jugables
## (scripts/personajes/aot_cadet_player.gd) y el modo historia.

const CHAR_DIR := "res://assets/characters/"
const PORTRAIT_DIR := "res://assets/ui/retratos/cast/"
const USER_PORTRAIT_DIR := "res://assets/ui/retratos/"

## Retratos entregados por el usuario ("<NOMBRE> CHARACTER"), preferidos en
## la selección arcade. Se respetan los nombres reales de los archivos,
## incluidas las erratas históricas: BERTHOLD y RIKO.
const USER_PORTRAITS := {
	"levi": "LEVI CHARACTER.jpg",
	"eren": "EREN CHARACTER.jpg",
	"eren_jaeger": "EREN CHILD CHARACTER.jpg",
	"mikasa": "MIKASA CHARACTER.jpg",
	"armin": "ARMIN CHARACTER.jpg",
	"jean": "JEAN CHARACTER.jpg",
	"connie": "CONNIE CHARACTER.jpg",
	"sasha": "SASHA CHARACTER.jpg",
	"marco": "MARCO CHARACTER.jpg",
	"reiner": "REINER CHARACTER.jpg",
	"bertholdt": "BERTHOLD CHARACTER.jpg",
	"annie": "ANNIE CHARACTER.jpg",
	"thomas": "THOMAS CHARACTER.jpg",
	"ian": "IAN CHARACTER.jpg",
	"rico": "RIKO CHARACTER.jpg",
	"mitabi": "MITABI CHARACTER.jpg",
	"pixis": "PIXIS CHARACTER.jpg",
}

## stats: multiplicadores sobre el jugador base. Levi es el personaje más
## fuerte (ejecución de nuca instantánea); Mikasa es la segunda mejor.
const CAST := {
	"eren_jaeger": {
		"name": "EREN JAEGER", "glb": "Eren Jaeger/EREN JAEGER.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Impulsivo y temerario. Juró exterminar a todos los titanes.",
		"ability": "furia", "ability_name": "FURIA", "ability_desc": "Daño x2 y más velocidad durante 8 s.",
		"stats": {"health": 1.05, "speed": 1, "hook": 0.95, "gas": 0.85, "damage": 1.2},
		"pose": "arms_crossed",
	},
	"mikasa": {
		"name": "MIKASA ACKERMAN", "glb": "Mikasa Ackerman/MIKASA ACKERMAN.glb", "faction": "cadete",
		"rank": "Cadete · N.º 1 de la promoción 104 · 2.ª mejor",
		"desc": "La segunda mejor combatiente tras Levi. Protegerá a Eren cueste lo que cueste.",
		"ability": "ackerman", "ability_name": "PODER ACKERMAN", "ability_desc": "Durante 8 s: daño x2,2, más velocidad y gas infinito.",
		"stats": {"health": 1.5, "speed": 1.5, "hook": 1.4, "gas": 1.25, "damage": 1.8},
		"pose": "",
	},
	"armin": {
		"name": "ARMIN ARLERT", "glb": "Armin Arlet/ARMIN ARLET.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Débil en combate, brillante como estratega.",
		"ability": "estrategia", "ability_name": "ESTRATEGIA", "ability_desc": "El tiempo se ralentiza 4 s para planear el corte.",
		"stats": {"health": 0.75, "speed": 0.9, "hook": 1.05, "gas": 1.3, "damage": 0.75},
		"pose": "hands_behind",
	},
	"jean": {
		"name": "JEAN KIRSTEIN", "glb": "Jean Kirstein/JEAN KIRSTEIN.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Realista y buen líder. El mejor con el equipo de maniobras tras Mikasa.",
		"ability": "liderazgo", "ability_name": "LIDERAZGO", "ability_desc": "Recarga gas y hojas y recupera 25 de vida.",
		"stats": {"health": 1, "speed": 1.1, "hook": 1.2, "gas": 1.2, "damage": 1.05},
		"pose": "arms_crossed",
	},
	"connie": {
		"name": "CONNIE SPRINGER", "glb": "Connie Springer/CONNIE SPRINGER.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Bajito y ágil: giros rápidos con el equipo.",
		"ability": "agilidad", "ability_name": "AGILIDAD", "ability_desc": "Impulsos de gas mucho más fuertes durante 6 s.",
		"stats": {"health": 0.85, "speed": 1.25, "hook": 0.95, "gas": 0.95, "damage": 0.9},
		"pose": "",
	},
	"sasha": {
		"name": "SASHA BLOUSE", "glb": "Sasha Braus/SASHA BRAUS.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Cazadora del bosque con un instinto salvaje.",
		"ability": "instinto", "ability_name": "INSTINTO DE CAZADORA", "ability_desc": "Salto felino hacia delante; el siguiente corte hace x2.5.",
		"stats": {"health": 0.85, "speed": 1.15, "hook": 1, "gas": 0.9, "damage": 1.05},
		"pose": "",
	},
	"marco": {
		"name": "MARCO BOTT", "glb": "Marco Bot/MARCO BOT.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Amable y sereno; sabe ver lo que el grupo necesita.",
		"ability": "apoyo", "ability_name": "APOYO", "ability_desc": "Recupera 45 de vida poco a poco.",
		"stats": {"health": 1.05, "speed": 0.95, "hook": 1.05, "gas": 1.15, "damage": 0.9},
		"pose": "hands_behind",
	},
	"reiner": {
		"name": "REINER BRAUN", "glb": "Reiner Braun/REINER BRAUN.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "El hermano mayor del grupo. Resiste lo que sea.",
		"ability": "armadura", "ability_name": "CUERPO BLINDADO", "ability_desc": "Recibe un 80 % menos de daño durante 7 s.",
		"stats": {"health": 1.5, "speed": 0.85, "hook": 0.9, "gas": 1, "damage": 1.2},
		"pose": "arms_crossed",
	},
	"bertholdt": {
		"name": "BERTHOLDT HOOVER", "glb": "Berthold Hoover/BERTHOLD HOOVER.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Alto, callado y con un potencial que nadie ve.",
		"ability": "vapor", "ability_name": "VAPOR ARDIENTE", "ability_desc": "Estalla en vapor y aturde a los titanes cercanos.",
		"stats": {"health": 1.25, "speed": 0.95, "hook": 1.15, "gas": 1, "damage": 1.05},
		"pose": "hands_behind",
	},
	"annie": {
		"name": "ANNIE LEONHART", "glb": "Annie Leonhart/ANNIE LEONNHART.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Fría y solitaria. Domina la lucha cuerpo a cuerpo.",
		"ability": "patada", "ability_name": "PATADA DE ANNIE", "ability_desc": "Patada barrida que derriba al titán más cercano.",
		"stats": {"health": 1, "speed": 1.15, "hook": 1.05, "gas": 1, "damage": 1.3},
		"pose": "arms_crossed",
	},
	"thomas": {
		"name": "THOMAS WAGNER", "glb": "Thomas Wagner/THOMAS WAGNER.glb", "faction": "cadete",
		"rank": "Cadete · Promoción 104",
		"desc": "Uno de los compañeros de escuadra de Eren en Trost.",
		"ability": "valor", "ability_name": "VALOR", "ability_desc": "Daño x1.5 durante 10 s.",
		"stats": {"health": 0.8, "speed": 1, "hook": 0.9, "gas": 0.95, "damage": 0.85},
		"pose": "",
	},
	"ian": {
		"name": "IAN DIETRICH", "glb": "Ian Dietrech/IAN DIETRECH.glb", "faction": "guarnicion",
		"rank": "Jefe de escuadrón · Guarnición",
		"desc": "Dirigió la escolta de Eren en la operación de la roca.",
		"ability": "elite", "ability_name": "ESCUADRÓN DE ÉLITE", "ability_desc": "Gas infinito y daño x1.3 durante 8 s.",
		"stats": {"health": 1.2, "speed": 1.1, "hook": 1.1, "gas": 1.15, "damage": 1.2},
		"pose": "hands_behind",
	},
	"rico": {
		"name": "RICO BRZENSKA", "glb": "Riko Brzenska/RIKO BRZENSKA.glb", "faction": "guarnicion",
		"rank": "Jefa de escuadrón · Guarnición",
		"desc": "Seria y precisa. Disparó la bengala amarilla del éxito.",
		"ability": "bengala", "ability_name": "BENGALA DE HUMO", "ability_desc": "Dispara una bengala: los titanes cercanos quedan cegados.",
		"stats": {"health": 1.05, "speed": 1.1, "hook": 1.25, "gas": 1.1, "damage": 1.1},
		"pose": "arms_crossed",
	},
	"mitabi": {
		"name": "MITABI JARNACH", "glb": "Mitabi Jarnach/MITABI JARNACH.glb", "faction": "guarnicion",
		"rank": "Jefe de escuadrón · Guarnición",
		"desc": "Veterano de la Guarnición: atraía a los titanes lejos de la roca.",
		"ability": "señuelo", "ability_name": "SEÑUELO", "ability_desc": "Los titanes te persiguen enfurecidos, pero con -60 % de daño recibido 6 s.",
		"stats": {"health": 1.35, "speed": 0.95, "hook": 1, "gas": 1.05, "damage": 1.15},
		"pose": "",
	},
	"pixis": {
		"name": "DOT PIXIS", "glb": "Dot Pixis/DOT PIXIS .glb", "faction": "comandante",
		"rank": "Comandante de la región sur",
		"desc": "Excéntrico estratega. Ordenó sellar Trost con el titán de Eren.",
		"ability": "orden", "ability_name": "ORDEN DEL COMANDANTE", "ability_desc": "Todos los titanes a 60 m se tambalean.",
		"stats": {"health": 1, "speed": 0.8, "hook": 0.85, "gas": 1.4, "damage": 0.8},
		"pose": "hands_behind",
	},
}

## Orden para el menú arcade.
const ORDER := ["eren_jaeger", "mikasa", "armin", "jean", "connie", "sasha", "marco", "reiner", "bertholdt", "annie", "thomas", "ian", "rico", "mitabi", "pixis"]


static func has(id: String) -> bool:
	return CAST.has(id)


static func info(id: String) -> Dictionary:
	return CAST.get(id, {})


static func glb_path(id: String) -> String:
	return CHAR_DIR + String(info(id).get("glb", ""))


static func portrait_path(id: String) -> String:
	return PORTRAIT_DIR + id + ".png"


static func user_portrait_path(id: String) -> String:
	var file := String(USER_PORTRAITS.get(id, ""))
	return USER_PORTRAIT_DIR + file if file != "" else ""


## Encuadre común de todas las fotos (4:3, como la mayoría de los retratos).
## Las imágenes cuadradas —Levi y Eren titán— se agrandan con un marco del
## mismo color de fondo para que el personaje no se vea más grande que el resto.
const PORTRAIT_ASPECT := 4.0 / 3.0
static var _framed_portraits: Dictionary = {}


static func _load_portrait_texture(path: String) -> Texture2D:
	# En una exportación los archivos res:// viven dentro del PCK: leer por
	# ruta absoluta falla. ResourceLoader es la única vía fiable.
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE) as Texture2D
	return null


static func _framed_portrait(path: String) -> Texture2D:
	if _framed_portraits.has(path):
		return _framed_portraits[path]
	var original := _load_portrait_texture(path)
	if original == null:
		return null
	var size := original.get_size()
	var w := int(size.x)
	var h := int(size.y)
	if w <= 0 or h <= 0:
		return null
	var target_w := w
	var target_h := h
	if float(w) / float(h) < PORTRAIT_ASPECT:
		target_w = roundi(float(h) * PORTRAIT_ASPECT)
	elif float(w) / float(h) > PORTRAIT_ASPECT:
		target_h = roundi(float(w) / PORTRAIT_ASPECT)
	if target_w == w and target_h == h:
		_framed_portraits[path] = original
		return original
	# Solo hace falta decodear a Image cuando hay que añadir el marco.
	var img := original.get_image()
	if img == null:
		return null
	# Los JPG llegan como RGB8; sin convertir, blit_rect no copia nada.
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var bg := Color(
		(img.get_pixel(0, 0).r + img.get_pixel(w - 1, 0).r
		+ img.get_pixel(0, h - 1).r + img.get_pixel(w - 1, h - 1).r) / 4.0,
		(img.get_pixel(0, 0).g + img.get_pixel(w - 1, 0).g
		+ img.get_pixel(0, h - 1).g + img.get_pixel(w - 1, h - 1).g) / 4.0,
		(img.get_pixel(0, 0).b + img.get_pixel(w - 1, 0).b
		+ img.get_pixel(0, h - 1).b + img.get_pixel(w - 1, h - 1).b) / 4.0)
	var framed := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
	framed.fill(bg)
	framed.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((target_w - w) / 2, (target_h - h) / 2))
	var tex := ImageTexture.create_from_image(framed)
	_framed_portraits[path] = tex
	return tex


static func portrait(id: String, prefer_user: bool = false) -> Texture2D:
	var p := ""
	if prefer_user:
		p = user_portrait_path(id)
	# Si no hay retrato del usuario (o no se puede leer), se usa el de cast/.
	if p == "" or not (ResourceLoader.exists(p) or FileAccess.file_exists(ProjectSettings.globalize_path(p))):
		p = portrait_path(id)
	if p == "":
		return null
	var tex := _framed_portrait(p)
	if tex != null:
		return tex
	return _load_portrait_texture(p)


## Estadísticas de los dos personajes que no son cadetes (escenas propias).
## Levi supera a todo el reparto en las cinco estadísticas; Mikasa queda justo
## por detrás. Eren compensa con el rugido que detiene a los titanes.
const HERO_STATS := {
	"levi": {"health": 1.6, "speed": 1.7, "hook": 1.6, "gas": 1.5, "damage": 2.2},
	"eren": {"health": 1.45, "speed": 0.85, "hook": 0.9, "gas": 1.0, "damage": 1.35},
}

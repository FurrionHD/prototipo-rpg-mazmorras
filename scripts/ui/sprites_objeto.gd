# ============================================================
#  sprites_objeto.gd  (se usa por preload desde IconoItem, sin class_name)
#  LOS DIBUJOS DE LOS OBJETOS SUELTOS: el mineral, el lingote, la piel, el libro, el cristal...
#  Sustituyen al cubo de color de toda la vida, que decia "aqui hay algo marron" y nada mas.
#
#  PIXEL-ART CON FACETAS, como todo el juego (lo pidio el jefe: pixel siempre). Cada objeto se
#  describe como unas pocas FACETAS -- poligonos en coordenadas 0..1, cada uno con su papel de tono
#  (brillo, luz, base, sombra...) -- y aqui se RASTERIZAN a una rejilla de pixeles:
#    1. cada celda coge el tono de la ULTIMA faceta que la cubre (el orden es la profundidad);
#    2. las lineas (vetas, grietas, costuras) se trazan despues, solo sobre lo ya pintado;
#    3. el CONTORNO sale solo, alrededor de la silueta, como en el muñeco.
#  Asi las variantes y los cristales que crecen con el tier salen de mover y escalar facetas, no de
#  redibujar cada uno letra a letra.
#
#  DOS RESOLUCIONES: 32 en la celda, el banner y la vitrina; 16 en el SUELO de la mazmorra, que es lo
#  que mide alli un objeto. Es la misma descripcion pasada a otra rejilla -- encoger la de 32 a la
#  mitad se comeria el contorno.
#
#  EL COLOR NO VA EN EL DIBUJO: los papeles de tono salen del color del propio objeto (el naranja del
#  cobre, el gris del hierro), aclarado y oscurecido. Lo que no es del material (el papel de un libro,
#  el metal de una hebilla) lleva su color fijo en FIJOS.
#
#  NO SE PINTA COMO TEXTURA: el proyecto filtra las texturas en lineal y un pixel-art ampliado saldria
#  borroso. Van rectangulos, uno por racha de pixeles iguales de cada fila, con los bordes redondeados
#  a pixel entero -- nitido a cualquier escala, sin rendijas entre vecinos.
# ============================================================
extends RefCounted

const RES_GRANDE := 32
const RES_SUELO := 16
# Por debajo de este lado en pantalla se usa la rejilla del suelo.
const LADO_SUELO := 28.0

# ---- LOS PAPELES DE TONO ----
#   o contorno · d sombra honda · s sombra · b base · l luz · h brillo · v veta (otro color)
#   c grieta (se traza con la sombra honda del propio objeto)
#   y los FIJOS de abajo. Un "." en una faceta BORRA (sirve para agujeros: una anilla, un asa).
const FIJOS := {
	"w": Color(0.93, 0.90, 0.80), "x": Color(0.72, 0.68, 0.58),   # papel y su sombra
	"m": Color(0.82, 0.81, 0.76), "z": Color(0.50, 0.50, 0.50),   # metal claro de hebillas y remaches
	"g": Color(0.95, 0.80, 0.42), "G": Color(0.70, 0.52, 0.20),   # oro de la marca de un libro
	"W": Color(1.0, 1.0, 1.0), "Y": Color(1.0, 0.95, 0.72),       # el destello del PURO
	"F": Color(0.46, 0.74, 0.30), "f": Color(0.27, 0.52, 0.20),   # la hojita del tronco y de la rama
	"L": Color(1.0, 0.50, 0.12), "K": Color(1.0, 0.86, 0.36),     # las grietas encendidas de la lava
	"P": Color(0.88, 0.60, 0.62), "p": Color(0.64, 0.38, 0.42),   # la carne rosa de colas y orejas
	"R": Color(0.92, 0.18, 0.16), "E": Color(1.0, 0.84, 0.24),    # ojos: rojo de araña, amarillo de fiera
	"I": Color(0.95, 0.92, 0.82), "i": Color(0.70, 0.64, 0.52),   # marfil de cuernos y colmillos
	# la MADERA de los mangos y su cuerda de atar: son de madera sea cual sea el metal de la cabeza
	"u": Color(0.56, 0.37, 0.20), "U": Color(0.36, 0.22, 0.12), "j": Color(0.72, 0.52, 0.30),
	"k": Color(0.82, 0.68, 0.42),
	# el VIDRIO de los frascos y su sombra
	"T": Color(0.80, 0.87, 0.92), "t": Color(0.56, 0.64, 0.72),
	# el CRISTAL AZUL del farolillo de tier 3
	"Q": Color(0.82, 0.96, 1.0), "C": Color(0.44, 0.78, 1.0), "q": Color(0.20, 0.42, 0.82),
	# el BARRO de ollas y cazuelas: luz, medio y sombra
	"B": Color(0.80, 0.54, 0.34), "M": Color(0.64, 0.38, 0.24), "Z": Color(0.42, 0.24, 0.15),
	# el MORADO DE UVA y su sombra, para la uva que va encima de un plato de otro color (la tarta)
	"V": Color(0.58, 0.32, 0.68), "X": Color(0.34, 0.16, 0.42),
}
# 'A' y 'N' son la CARNE CLARA de la madera cortada y sus ANILLOS. No son fijos: salen del color de
# cada madera (ver _paleta), porque el corte de un tronco negro no es del mismo tono que el de un pino.

static var _cache: Dictionary = {}   # clave de forma + resolucion -> PackedByteArray de la rejilla

# (06/11) LOS LIBROS van en pixel art de verdad, uno por tomo_id (ver libros_pixel.gd). El 'libro_<marca>' de
# las facetas se queda solo para un libro nuevo que aun no tenga su dibujo.
const LibrosPixel = preload("res://scripts/ui/libros_pixel.gd")


# ============================================================
#  QUE SE PINTA PARA CADA OBJETO
# ============================================================
# Pinta 'item' si tiene dibujo aqui y devuelve true; false = que lo pinte IconoItem a su manera.
# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/sprites_objeto/. LO NUEVO VA EN SU TEMA, no aqui.
const _TEncargosDibujo = preload("res://scripts/ui/sprites_objeto/encargos_dibujo.gd")   # el encargo de cada objeto
const _TFormasBasicas = preload("res://scripts/ui/sprites_objeto/formas_basicas.gd")   # formas basicas
const _TPielesUtensilios = preload("res://scripts/ui/sprites_objeto/pieles_utensilios.gd")   # pieles y utensilios
const _TFarolesPociones = preload("res://scripts/ui/sprites_objeto/faroles_pociones.gd")   # faroles, frascos y cebos
const _TComidaDibujo = preload("res://scripts/ui/sprites_objeto/comida_dibujo.gd")   # comida
const _TDespensaDibujo = preload("res://scripts/ui/sprites_objeto/despensa_dibujo.gd")   # la despensa, la baba y el carbon
const _TImagenesSueltas = preload("res://scripts/ui/sprites_objeto/imagenes_sueltas.gd")   # imagenes sueltas
const _TNucleoCristal = preload("res://scripts/ui/sprites_objeto/nucleo_cristal.gd")   # nucleos y cristales
const _TRasterizar = preload("res://scripts/ui/sprites_objeto/rasterizar.gd")   # rasterizar
# <<< FIN DE LOS TEMAS >>>


static func pintar_item(ci: CanvasItem, centro: Vector2, lado: float, item: Resource) -> bool:
	var e: Dictionary = _TEncargosDibujo._encargo(item)
	if e.is_empty():
		return false
	if e.has("libro"):
		return LibrosPixel.pintar(ci, centro, lado * 0.92, e["libro"])
	if e.has("herramienta"):
		_TImagenesSueltas._pintar_imagen(ci, centro, lado, _TEncargosDibujo._imagen_herramienta(e), true)
		return true
	if e.has("planta") or e.has("pez"):
		var img: Image = _TImagenesSueltas._imagen_pez(e["pez"], e["color"], int(e.get("grietas", 0))) if e.has("pez") \
			else _TImagenesSueltas._imagen_planta(int(e["planta"]), e["color"], int(e.get("grietas", 0)))
		_TImagenesSueltas._pintar_imagen(ci, centro, lado, img)
		if bool(e.get("puro", false)):
			_TRasterizar._destello(ci, centro, lado, RES_SUELO if lado < LADO_SUELO else RES_GRANDE)
		return true
	var res: int = RES_SUELO if lado < LADO_SUELO else RES_GRANDE
	var clave: String = "%s|%d|%d" % [e["forma"], int(e.get("grietas", 0)), res]
	var celdas: PackedByteArray = _cache.get(clave, PackedByteArray())
	if celdas.is_empty():
		celdas = _TRasterizar._rasterizar(_TEncargosDibujo._facetas(String(e["forma"])), int(e.get("grietas", 0)), res)
		_cache[clave] = celdas
	_TRasterizar._pintar(ci, centro, lado, celdas, res, _TRasterizar._paleta(e["color"], e.get("veta", Color(0, 0, 0, 0))))
	if bool(e.get("puro", false)):
		_TRasterizar._destello(ci, centro, lado, res)
	return true


# ============================================================
#  EL DIBUJO YA HECHO IMAGEN (para las rejillas)
# ============================================================
# Pintar un icono rectangulo a rectangulo cuesta cientos de draw_rect, y una rejilla con seiscientos
# montones (el baul lleno) se llevaba MEDIO SEGUNDO solo en eso cada vez que se abria la pestaña --
# medido. Aqui cada dibujo se pinta UNA vez en una imagen y se guarda: la celda solo la enseña, en un
# TextureRect con filtro NEAREST (el pixel sale nitido aunque se amplie).
#
# Devuelve {tex, caja} -- 'caja' es cuanto del hueco ocupa (el dibujo en rejilla trae su aire; la
# planta y el pez vienen recortados) -- o {} si ese objeto no tiene dibujo aqui.
static var _cache_tex: Dictionary = {}

static func textura_item(item: Resource) -> Dictionary:
	var e: Dictionary = _TEncargosDibujo._encargo(item)
	if e.is_empty():
		return {}
	var clave: String = clave_icono(item)
	if _cache_tex.has(clave):
		return _cache_tex[clave]
	var caja: float = 0.92 if (e.has("pez") or e.has("planta")) else 1.0
	# HORNEADO PRIMERO, como los enemigos y el jugador: si el PNG esta en disco se carga (ver
	# hornear_iconos); si no -- algo nuevo que aun no ha pasado por el horno --, se genera al vuelo.
	# EL LIBRO no pasa por el horno: su PNG ya es el dibujo (sale de tools/libros_pixel.py).
	var ruta: String = LibrosPixel.ruta(e["libro"]) if e.has("libro") else ruta_icono(clave, item)
	var tex: Texture2D = null
	if ResourceLoader.exists(ruta):
		tex = load(ruta) as Texture2D
	if tex == null:
		tex = ImageTexture.create_from_image(_imagen_de(e))
		# El pixel art se amplia por un ENTERO (RetratoPieza.encajar), como el que viene de disco.
		if e.has("herramienta"):
			tex.set_meta("pixel", true)
	var out: Dictionary = {"tex": tex, "caja": caja}
	_cache_tex[clave] = out
	return out


# La clave con la que se cachea y se hornea el icono de 'item' ("" si no tiene dibujo aqui).
static func clave_icono(item: Resource) -> String:
	var e: Dictionary = _TEncargosDibujo._encargo(item)
	if e.is_empty():
		return ""
	return "%s|%s|%d|%s|%s" % [String(e.get("forma", "")), (e["color"] as Color).to_html(),
		int(e.get("grietas", 0)), bool(e.get("puro", false)),
		String(e["pez"].id) if e.has("pez") else (String(e["libro"]) if e.has("libro") else str(e.get("planta", "")))]


const CARPETA_ICONOS := "res://assets/sprites/iconos/"

# EN SU CARPETA, no todos juntos (lo pidio el jefe): 663 ficheros en un solo sitio no hay quien los
# mire. materiales/<tipo>, consumibles/<clase> y cristales.
static func ruta_icono(clave: String, item: Resource) -> String:
	return CARPETA_ICONOS + _carpeta_de(item) + "/" + clave.replace("|", "_").replace(" ", "") + ".png"


const CARPETA_TIPO := {
	MaterialData.Tipo.MINERAL: "minerales", MaterialData.Tipo.LINGOTE: "lingotes",
	MaterialData.Tipo.MADERA: "maderas", MaterialData.Tipo.TABLON: "tablones",
	MaterialData.Tipo.CUERO: "cueros", MaterialData.Tipo.NUCLEO: "nucleos",
	MaterialData.Tipo.BABA: "babas", MaterialData.Tipo.PLANTA: "plantas",
	MaterialData.Tipo.COMBUSTIBLE: "carbon", MaterialData.Tipo.CARNE: "carne",
	MaterialData.Tipo.PESCADO: "pescado", MaterialData.Tipo.DESPENSA: "despensa",
	MaterialData.Tipo.RUNA: "runas",
}

static func _carpeta_de(item: Resource) -> String:
	var d: MaterialData = (item as MaterialItem).data if item is MaterialItem else item as MaterialData
	if d != null:
		return "materiales/" + String(CARPETA_TIPO.get(int(d.tipo), "otros"))
	if item is Cristal:
		return "cristales"
	if item is ConsumableData:
		var c := item as ConsumableData
		if c.es_grimorio():
			return "consumibles/grimorios"
		if c.es_tocho():
			return "consumibles/tochos"
		if c.es_plato():
			return "consumibles/platos"
		if c.es_cebo():
			return "consumibles/cebos"
		if c.es_untura():
			return "consumibles/unturas"
		if c.es_vuelta_pueblo():
			return "consumibles/piedras"
		return "consumibles/pociones"
	if item is ToolData:
		return "herramientas"
	return "otros"


# El dibujo de un encargo, hecho imagen (lo que se hornea y lo que se genera al vuelo).
static func _imagen_de(e: Dictionary) -> Image:
	var col: Color = e["color"]
	var img: Image
	if e.has("libro"):
		return LibrosPixel.imagen(e["libro"]).duplicate()
	if e.has("herramienta"):
		return _TEncargosDibujo._imagen_herramienta(e).duplicate()
	if e.has("pez") or e.has("planta"):
		img = (_TImagenesSueltas._imagen_pez(e["pez"], col, int(e.get("grietas", 0))) if e.has("pez")
			else _TImagenesSueltas._imagen_planta(int(e["planta"]), col, int(e.get("grietas", 0)))).duplicate()
	else:
		var celdas: PackedByteArray = _celdas_de(String(e["forma"]), int(e.get("grietas", 0)), RES_GRANDE)
		img = _a_imagen(celdas, RES_GRANDE, _TRasterizar._paleta(col, e.get("veta", Color(0, 0, 0, 0))))
	if bool(e.get("puro", false)):
		_destello_en(img)
	return img


# Todo lo que puede salir en una rejilla con su dibujo: cada material en sus cuatro estados, cada
# consumible y los cristales T1..T10 en sus estados. Lo usan el horno y la precarga.
static func items_con_icono() -> Array:
	var out: Array = []
	for r in Game.plantillas_item.rutas_materiales():
		var d: MaterialData = load(r) as MaterialData
		if d == null:
			continue
		for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
				MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]:
			out.append(MaterialItem.crear(d, cal))
	for r in Game.plantillas_item.rutas_consumibles():
		var c: Resource = load(r)
		if c != null:
			out.append(c)
	for t in range(1, 11):
		for cal in [Cristal.Calidad.INTACTO, Cristal.Calidad.NORMAL, Cristal.Calidad.DANADO]:
			var cr := Cristal.new()
			cr.categoria = t
			cr.calidad = cal
			out.append(cr)
	return out


# EL HORNO DE LOS ICONOS (lo llama tools/hornear_sprites.gd): los guarda en PNG y tira los que ya no
# genera nadie. Devuelve cuantos ha escrito.
static func hornear_iconos() -> int:
	var hechas: Dictionary = {}   # ruta -> true
	for it in items_con_icono():
		var clave: String = clave_icono(it)
		if clave == "" or _TEncargosDibujo._encargo(it).has("libro") or _TEncargosDibujo._encargo(it).has("herramienta"):
			continue
		var ruta: String = ruta_icono(clave, it)
		if hechas.has(ruta):
			continue
		DirAccess.make_dir_recursive_absolute(ruta.get_base_dir())
		_imagen_de(_TEncargosDibujo._encargo(it)).save_png(ProjectSettings.globalize_path(ruta))
		hechas[ruta] = true
	_limpiar_iconos(CARPETA_ICONOS.trim_suffix("/"), hechas)
	return hechas.size()


# Tira, carpeta por carpeta, los PNG que ya no genera nadie (y su .import).
static func _limpiar_iconos(carpeta: String, hechas: Dictionary) -> void:
	var dir := DirAccess.open(carpeta)
	if dir == null:
		return
	for f in dir.get_files():
		var ruta: String = carpeta + "/" + f
		if f.ends_with(".png") and not hechas.has(ruta):
			dir.remove(f)
			if dir.file_exists(f + ".import"):
				dir.remove(f + ".import")
	for sub in dir.get_directories():
		_limpiar_iconos(carpeta + "/" + sub, hechas)


# LA PRECARGA: genera en segundo plano los dibujos de todo lo que puede salir en una rejilla (cada
# material en sus cuatro estados y cada consumible), unos pocos por fotograma, para que la primera
# vez que se abre una pestaña llena ya esten hechos. Sin esto, esa primera vez se llevaba ~230 ms
# generandolos todos de golpe (medido con el baul lleno). Se llama una vez; si ya esta en marcha o
# hecha, no hace nada.
static var _precarga_hecha: bool = false

static func precargar(arbol: SceneTree, por_fotograma: int = 10) -> void:
	if _precarga_hecha:
		return
	_precarga_hecha = true
	# Tambien la CARGA de los .tres va repartida: cargar los ~250 de golpe antes de empezar era un
	# tiron de 43 ms en un solo fotograma (medido).
	var n: int = 0
	for r in Game.plantillas_item.rutas_materiales() + Game.plantillas_item.rutas_consumibles():
		var res: Resource = load(r)
		if res is MaterialData:
			for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
					MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]:
				textura_item(MaterialItem.crear(res as MaterialData, cal))
				n += 1
		elif res != null:
			textura_item(res)
			n += 1
		if n >= por_fotograma:
			n = 0
			# SI SE CIERRA EL JUEGO A MEDIAS, el arbol ya no existe y esperar a su siguiente fotograma
			# revienta ("process_frame on null instance"). Se comprueba antes y despues de esperar: el
			# cierre puede llegar justo durante la espera.
			if not is_instance_valid(arbol):
				return
			await arbol.process_frame
			if not is_instance_valid(arbol):
				return


static func _celdas_de(forma: String, grietas: int, res: int) -> PackedByteArray:
	var clave: String = "%s|%d|%d" % [forma, grietas, res]
	var celdas: PackedByteArray = _cache.get(clave, PackedByteArray())
	if celdas.is_empty():
		celdas = _TRasterizar._rasterizar(_TEncargosDibujo._facetas(forma), grietas, res)
		_cache[clave] = celdas
	return celdas


static func _a_imagen(celdas: PackedByteArray, res: int, pal: Dictionary) -> Image:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in celdas.size():
		var c: int = celdas[i]
		if c != 0 and pal.has(c):
			img.set_pixel(i % res, i / res, pal[c])
	return img


# El destello del puro, pintado DENTRO de la imagen (el mismo dibujo que _destello, en pixeles).
static func _destello_en(img: Image) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var oro: Color = FIJOS["Y"]
	var pon := func(x: int, y: int, c: Color) -> void:
		if x >= 0 and y >= 0 and x < w and y < h:
			img.set_pixel(x, y, c if c.a >= 1.0 else img.get_pixel(x, y).blend(c))
	var brazo: int = maxi(2, w / 10)
	var cx: int = int(w * 0.78)
	var cy: int = int(h * 0.20)
	for d in range(1, brazo + 1):
		var c: Color = oro if d < brazo else Color(oro, 0.6)
		pon.call(cx + d, cy, c)
		pon.call(cx - d, cy, c)
		pon.call(cx, cy + d, c)
		pon.call(cx, cy - d, c)
	for dd in [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		pon.call(cx + dd.x, cy + dd.y, Color(oro, 0.7))
	pon.call(cx, cy, FIJOS["W"])

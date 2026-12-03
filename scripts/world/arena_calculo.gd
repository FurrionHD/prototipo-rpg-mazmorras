# ============================================================
#  arena_calculo.gd
#  EL RECTANGULO DE LA ARENA: dado el trazado de un piso y donde ha empezado una pelea, decide en
#  que trozo de suelo se pelea. Datos puros, sin un solo nodo -- por eso se puede probar sin montar
#  el juego (ver tools/prueba_arena_tactica.tscn). Quien lo dibuja y le pone muros es
#  scripts/world/arena_combate.gd.
#
#  EL TAMAÑO ES CASI FIJO (08/10, playtest: "el area era gigante; cuando mataba un enemigo aparecia otro
#  por el otro lado; con el rango maximo de movimiento son unos 10 turnos"): 11x9 y como mucho una celda
#  mas por lado por cada TRES enemigos. Ni el jefe ni tu grupo la agrandan: "los jefes no son tan grandes
#  como para necesitar mas espacio que el de base".
#
#  DOS CAMINOS para encontrar el rectangulo, y el orden importa:
#    1) LA SALA. Si la pelea cae dentro de una sala, la arena es esa sala recortada a lo que se
#       pide. Es el caso de la inmensa mayoria de las peleas y sale de un dato que el generador ya
#       tiene calculado (zonas[i].rect), asi que es exacto y gratis.
#    2) CRECER. En un pasillo, o en una sala que se ha quedado pequeña, se crece desde la semilla
#       lado a lado mientras la fila o columna nueva sea suelo. Cuando un lado topa con roca, ese
#       lado se para. Da el mayor rectangulo de suelo que contiene la semilla.
#
#  Y UNA SALIDA HONESTA: si no llega ni a ARENA_MIN, `cabe()` dice que no y la pelea se abre con la
#  pantalla de siempre. En un pasillo de tres celdas no se pelea en tactico, y es mejor decirlo aqui
#  desde el primer dia que parchearlo el dia que esto salga a la mazmorra.
# ============================================================

extends RefCounted
class_name ArenaCalculo

# El rectangulo de partida, en CELDAS. Impar a proposito en los dos lados: asi hay una celda central
# de verdad y la semilla puede quedar en medio sin desempates raros.
const TAM_BASE := Vector2i(11, 9)

# Por debajo de esto no se pelea en tactico. Con menos, el radio de movimiento no cabe y la pelea se
# convierte en la de siempre pero con pasos: no aporta nada y se ve peor.
const ARENA_MIN := Vector2i(7, 5)

# Cada TRES enemigos, una celda mas de lado. Solo enemigos: los tuyos no la agrandan.
const ENEMIGOS_POR_CELDA := 3

# Al crecer se tolera ESTA cantidad de roca en la fila o columna nueva. Es para las estalagmitas,
# que son de 1x1 (ver dungeon_floor.geometria.FORMACION_CAJA): una sola no deberia partir una arena en dos.
# Mas de una ya es una pared de verdad y ahi el lado se para.
const ROCA_TOLERADA := 1

# Cuanto se busca suelo alrededor si la semilla cae sobre roca (pasa: el centroide de un grupo que
# rodea una columna puede caer justo en la columna). En celdas.
const BUSQUEDA_SUELO := 6


# LO MAS QUE CRECE LA ZONA (30/10, playtest en multi: "nos entraban de una esquina y de otra del recuadro todo el rato
# porque es muy grande"; el jefe: "que se quede con el tamaño de maximo 13x11, un poco mas de la base pero no tanto").
# Crecia por dos lados: +1 por lado cada tres enemigos (los brotes sacan mas con mas jugadores) y, sobre todo, al
# ESTIRARSE para meter a todos los que empiezan (el grupo del otro jugador a menos de 320 px). Lo que se quede fuera
# entra andando hasta el borde (CombatTactico._entrar_andando). Un PASILLO conserva su largo (03/10, "maximo 20"): el
# tope es para lo que CRECE, no para la forma del sitio (ver _limitar).
const TAM_MAX := Vector2i(13, 11)


# El tamaño que PIDE esta pelea, en celdas: la base y +1 por lado cada ENEMIGOS_POR_CELDA enemigos, hasta TAM_MAX.
static func tam_deseado(enemigos: int) -> Vector2i:
	var extra: int = maxi(0, enemigos) / ENEMIGOS_POR_CELDA
	return (TAM_BASE + Vector2i(extra, extra)).min(TAM_MAX)


# La celda que contiene un punto en pixeles. Mismo criterio que DungeonFloor._TAvisosPiso.celda_de_px (floor):
# si los dos no coinciden, la arena se dibuja medio desplazada respecto a donde estan los cuerpos.
static func celda_de_px(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / float(DungeonGenerator.CELDA)),
		floori(p.y / float(DungeonGenerator.CELDA)))


# El centro en pixeles de un rectangulo de celdas.
static func centro_px(rect: Rect2i) -> Vector2:
	return Vector2(float(rect.position.x) + float(rect.size.x) * 0.5,
		float(rect.position.y) + float(rect.size.y) * 0.5) * float(DungeonGenerator.CELDA)


# El rectangulo en pixeles de un rectangulo de celdas (para dibujar y para poner los muros).
static func rect_px(rect: Rect2i) -> Rect2:
	var c: float = float(DungeonGenerator.CELDA)
	return Rect2(Vector2(rect.position) * c, Vector2(rect.size) * c)


# LA SEMILLA de una pelea: el centro de gravedad de los que la empiezan. Se pasa una lista de
# posiciones en pixeles (los bichos y los tuyos). Si sale vacia, devuelve la primera que haya.
static func semilla_de(posiciones: Array) -> Vector2:
	if posiciones.is_empty():
		return Vector2.ZERO
	var suma: Vector2 = Vector2.ZERO
	for p in posiciones:
		suma += p as Vector2
	return suma / float(posiciones.size())


# ¿Se puede pelear en tactico aqui? Es la pregunta que hace Game antes de montar nada.
static func cabe(gen: DungeonGenerator, semilla_px: Vector2, deseado: Vector2i) -> bool:
	var r: Rect2i = rect_de_arena(gen, semilla_px, deseado)
	return r.size.x >= ARENA_MIN.x and r.size.y >= ARENA_MIN.y


# EL RECTANGULO. Devuelve un Rect2i en CELDAS; Rect2i() vacio si ni siquiera hay suelo donde plantar
# la semilla.
static func rect_de_arena(gen: DungeonGenerator, semilla_px: Vector2,
		deseado: Vector2i) -> Rect2i:
	if gen == null or gen.ancho <= 0 or gen.alto <= 0:
		return Rect2i()
	var semilla: Vector2i = _suelo_cerca(gen, celda_de_px(semilla_px))
	if semilla.x < 0:
		return Rect2i()

	# 1) LA SALA. Solo si es una sala (un pasillo tiene rect, pero es un rect en L que en su mayor
	#    parte es roca: recortarlo daria una arena con media pared dentro).
	var z: int = gen.zona_en(semilla)
	if z >= 0 and z < gen.zonas.size() and String(gen.zonas[z]["tipo"]) == "sala":
		var sala: Rect2i = gen.zonas[z]["rect"]
		if sala.size.x >= ARENA_MIN.x and sala.size.y >= ARENA_MIN.y:
			return _recortar(sala, semilla, deseado)

	# 2) CRECER desde la semilla.
	return _crecer(gen, semilla, deseado)


# ============================================================
#  LA ARENA EN LA MAZMORRA: LA FORMA DEL SITIO (03/10/2026, ideas del jefe)
#  Primero fue "la misma superficie que en la arena de pruebas"; jugandolo le parecio DEMASIADO GRANDE (en un
#  pasillo largo se estiraba casi 2.000 px y metia a enemigos de muy lejos). La regla que quedo, suya:
#    - EN UNA SALA: la sala RECORTADA a tam_deseado alrededor de donde empieza (08/10). Fue la sala entera
#      hasta el playtest del 07/10: en el piso 6 las salas llegan a 27x18 y cruzarla eran diez turnos.
#      (sala_entera = true sigue existiendo para quien la quiera entera; nadie la pide ya.)
#    - EN UN PASILLO: el pasillo, sin meterse en las salas, y como mucho PASILLO_TOPE celdas hacia cada lado
#      desde donde empieza la pelea (unas 20 de largo, ~640 px: "maximo 20"). Si el tramo es tan corto que
#      no llega a PASILLO_MIN_LARGO de largo, coge de la sala de al lado lo que le falte ("minimo 12").
#  Devuelve {"rect": Rect2i, "mascara": PackedByteArray}: el rectangulo que la envuelve y, fila a fila,
#  1 en las celdas que son arena. Mascara VACIA = el rectangulo entero. rect vacio = aqui no se pelea en tactico.
# ============================================================
const PASILLO_TOPE := 10          # celdas hacia cada lado desde la semilla (unas 20 de largo)
const PASILLO_MIN_LARGO := 12     # por debajo de este largo, se coge de la sala
# Lo que da ese largo en un pasillo de los estrechos (3 de ancho, DungeonFloor.ancho_pasillo): el minimo de
# celdas. En los pasillos mas anchos de los pisos hondos ese minimo se cumple antes, que es lo justo: ya hay sitio.
const PASILLO_MIN_CELDAS := PASILLO_MIN_LARGO * 3

# 'dentro_px' (05/10, playtest: el enemigo en la boca de la sala y el grupo en fila en el pasillo -> la zona era la sala
# y los tuyos se quedaban FUERA, sin poder andar y con Huir de golpe): los que EMPIEZAN la pelea. Al que se quede fuera
# de la forma se le añade lo suyo: su trozo de pasillo (con el mismo tope) o su trozo de sala (ver abajo).
static func forma_de_arena(gen: DungeonGenerator, semilla_px: Vector2, deseado: Vector2i,
		sala_entera: bool = false, dentro_px: Array = []) -> Dictionary:
	traza.clear()
	var base: Dictionary = _forma_base(gen, semilla_px, deseado, sala_entera)
	var rect: Rect2i = base["rect"]
	traza.append("base: rect %s, %d celdas, %d trozo(s)" % [rect, celdas_de(rect, base["mascara"]),
			trozos(rect, base["mascara"]).size()])
	if not rect.has_area() or dentro_px.is_empty():
		return base
	var fuera: Array[Vector2i] = []
	for k in dentro_px.size():
		var bruta: Vector2i = celda_de_px(dentro_px[k] as Vector2)
		var c: Vector2i = _suelo_cerca(gen, bruta)
		var dentro: bool = c.x >= 0 and en_forma(rect, base["mascara"], c)
		traza.append("  punto %d: %s -> celda %s%s, %s, %s" % [k, dentro_px[k], bruta,
				"" if c == bruta else " (roca: suelo mas cercano %s)" % c, _zona_txt(gen, c),
				"DENTRO" if dentro else "FUERA"])
		if c.x >= 0 and not dentro:
			fuera.append(c)
	if fuera.is_empty():
		return base
	# Todo a celdas sueltas y se vuelve a empaquetar con mascara.
	var celdas: Dictionary = {}
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if en_forma(rect, base["mascara"], c) and gen.es_suelo(c):
				celdas[c] = true
	for c in fuera:
		if celdas.has(c):
			continue
		var suyo: Array[Vector2i] = []
		if _es_sala(gen, c):
			# YA NO SU SALA ENTERA (08/10: con la sala recortada, uno de los tuyos a dos pasos del borde metia la sala
			# completa). Si esta en la MISMA sala que la arena, se estira la arena hasta el (sin salir de la sala); si
			# esta en otra, un recorte del tamaño pedido alrededor de el.
			var sala: Rect2i = gen.zonas[gen.zona_en(c)]["rect"]
			var suyo_r: Rect2i = _recortar(sala, c, deseado)
			if sala.encloses(rect):
				suyo_r = rect.merge(Rect2i(c, Vector2i.ONE).grow(1)).intersection(sala)
			for y in range(suyo_r.position.y, suyo_r.end.y):
				for x in range(suyo_r.position.x, suyo_r.end.x):
					suyo.append(Vector2i(x, y))
			traza.append("  + por %s: su trozo de SALA %s" % [c, suyo_r])
		else:
			suyo = _rellenar(gen, c, 1 << 30, PASILLO_TOPE, false)
			traza.append("  + por %s: su trozo de PASILLO (%d celdas)" % [c, suyo.size()])
		for v in suyo:
			if gen.es_suelo(v):
				celdas[v] = true
	var lista: Array[Vector2i] = []
	for c in celdas:
		lista.append(c)
	return _limitar(_empaquetar(lista), rect, _suelo_cerca(gen, celda_de_px(semilla_px)))


# EL TOPE AL ESTIRARSE (ver TAM_MAX): la forma estirada no pasa de TAM_MAX por lado, o del tamaño de la base si esta ya
# era mayor (un pasillo largo). Se queda la ventana de ese tamaño centrada en la semilla (donde empieza la pelea).
static func _limitar(forma: Dictionary, base: Rect2i, semilla: Vector2i) -> Dictionary:
	var rect: Rect2i = forma["rect"]
	var tope: Vector2i = TAM_MAX.max(base.size)
	if rect.size.x <= tope.x and rect.size.y <= tope.y:
		return forma
	var tam: Vector2i = rect.size.min(tope)
	var centro: Vector2i = semilla if semilla.x >= 0 else rect.get_center()
	var pos: Vector2i = (centro - tam / 2).clamp(rect.position, rect.end - tam)
	var ventana := Rect2i(pos, tam)
	var lista: Array[Vector2i] = []
	for y in range(ventana.position.y, ventana.end.y):
		for x in range(ventana.position.x, ventana.end.x):
			var c := Vector2i(x, y)
			if en_forma(rect, forma["mascara"], c):
				lista.append(c)
	traza.append("  tope: %s -> ventana %s (%d celdas)" % [rect, ventana, lista.size()])
	if lista.is_empty():
		return forma
	return _empaquetar(lista)


static func _forma_base(gen: DungeonGenerator, semilla_px: Vector2, deseado: Vector2i,
		sala_entera: bool) -> Dictionary:
	var nada: Dictionary = {"rect": Rect2i(), "mascara": PackedByteArray()}
	if gen == null or gen.ancho <= 0 or gen.alto <= 0:
		return nada
	var semilla: Vector2i = _suelo_cerca(gen, celda_de_px(semilla_px))
	if semilla.x < 0:
		return nada
	traza.append("semilla: %s -> celda %s, %s, deseado %s" % [semilla_px, semilla, _zona_txt(gen, semilla), deseado])
	if _es_sala(gen, semilla):
		var sala: Rect2i = gen.zonas[gen.zona_en(semilla)]["rect"]
		if not sala_entera:
			return {"rect": _recortar(sala, semilla, deseado), "mascara": PackedByteArray()}
		return {"rect": sala, "mascara": PackedByteArray()}
	# EL PASILLO: primero solo pasillo, hasta el tope; si no llega al minimo, sigue por la sala hasta llegar.
	var celdas: Array[Vector2i] = _rellenar(gen, semilla, 1 << 30, PASILLO_TOPE, false)
	if celdas.size() < PASILLO_MIN_CELDAS:
		celdas = _rellenar(gen, semilla, PASILLO_MIN_CELDAS, PASILLO_TOPE, true)
	if celdas.size() < 4:
		return nada
	return _empaquetar(celdas)


# ---- EL LOG DE LA ZONA (07/10, playtest: "a veces salen dos cuadrados de combate separados, uno en la sala de
# arriba, sin pasillo entre medias") ----------------------------------------------------------------------------
# forma_de_arena deja aqui, paso a paso, de donde ha salido cada trozo; Game lo vuelca al log con el dibujo
# (ver Game.arena_mapa._log_forma_arena). Solo diagnostico: no cambia nada de la forma.
static var traza: Array[String] = []


static func _zona_txt(gen: DungeonGenerator, c: Vector2i) -> String:
	if c.x < 0:
		return "SIN SUELO cerca"
	var z: int = gen.zona_en(c)
	if z < 0 or z >= gen.zonas.size():
		return "zona ?"
	return "%s #%d %s" % [String(gen.zonas[z]["tipo"]), z, gen.zonas[z]["rect"]]


static func celdas_de(rect: Rect2i, mascara: PackedByteArray) -> int:
	if mascara.is_empty():
		return rect.size.x * rect.size.y
	var n: int = 0
	for b in mascara:
		if b != 0:
			n += 1
	return n


# Los TROZOS de la forma: grupos de celdas que se tocan en cruz. Una pelea sana es UN trozo. Cada uno:
# {"celdas": int, "rect": Rect2i que lo envuelve}, el mas grande primero.
static func trozos(rect: Rect2i, mascara: PackedByteArray) -> Array:
	var out: Array = []
	if not rect.has_area():
		return out
	var visto: Dictionary = {}
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c0 := Vector2i(x, y)
			if visto.has(c0) or not en_forma(rect, mascara, c0):
				continue
			visto[c0] = true
			var pila: Array[Vector2i] = [c0]
			var lo: Vector2i = c0
			var hi: Vector2i = c0
			var n: int = 0
			while not pila.is_empty():
				var c: Vector2i = pila.pop_back()
				n += 1
				lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
				hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var v: Vector2i = c + d
					if not visto.has(v) and en_forma(rect, mascara, v):
						visto[v] = true
						pila.append(v)
			out.append({"celdas": n, "rect": Rect2i(lo, hi - lo + Vector2i.ONE)})
	out.sort_custom(func(a, b): return int(a["celdas"]) > int(b["celdas"]))
	return out


# El dibujo de la forma con 'margen' celdas alrededor: '#' roca, '.' suelo fuera, 'o' arena, y encima las
# 'marcas' {Vector2i: "letra"} (quien esta donde).
static func dibujo(gen: DungeonGenerator, rect: Rect2i, mascara: PackedByteArray, marcas: Dictionary,
		margen: int = 3) -> Array[String]:
	var out: Array[String] = []
	var r: Rect2i = rect.grow(margen)
	for c in marcas:
		r = r.expand(c as Vector2i)
	for y in range(r.position.y, r.end.y + 1):
		var fila: String = "%4d " % y
		for x in range(r.position.x, r.end.x + 1):
			var c := Vector2i(x, y)
			if marcas.has(c):
				fila += String(marcas[c])
			elif en_forma(rect, mascara, c):
				fila += "o"
			elif gen.es_suelo(c):
				fila += "."
			else:
				fila += "#"
		out.append(fila)
	out.push_front("     x desde %d" % r.position.x)
	return out


static func _es_sala(gen: DungeonGenerator, c: Vector2i) -> bool:
	var z: int = gen.zona_en(c)
	return z >= 0 and z < gen.zonas.size() and String(gen.zonas[z]["tipo"]) == "sala"


# EL RELLENO: desde la semilla, por suelo y en cruz (sin cortar esquinas de roca), coge siempre la celda
# de la frontera MAS CERCANA en linea recta a la semilla, hasta 'objetivo' celdas. 'tope' = no se pasa de
# esa distancia (en celdas) a la semilla; 'con_salas' = false no entra en las salas (solo pasillo).
static func _rellenar(gen: DungeonGenerator, semilla: Vector2i, objetivo: int, tope: int,
		con_salas: bool) -> Array[Vector2i]:
	var vistas: Dictionary = {semilla: true}
	var out: Array[Vector2i] = [semilla]
	var frontera: Array[Vector2i] = []
	var cruz: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var tope2: int = tope * tope
	var c: Vector2i = semilla
	while out.size() < objetivo:
		for d in cruz:
			var v: Vector2i = c + d
			if vistas.has(v):
				continue
			vistas[v] = true
			if not gen.es_suelo(v) or (v - semilla).length_squared() > tope2:
				continue
			if not con_salas and _es_sala(gen, v):
				continue
			frontera.append(v)
		if frontera.is_empty():
			break
		# La mas cercana; a igual distancia, la primera que entro (determinista: la misma en todas las maquinas).
		var mejor: int = 0
		var mejor_d: int = (frontera[0] - semilla).length_squared()
		for k in range(1, frontera.size()):
			var dd: int = (frontera[k] - semilla).length_squared()
			if dd < mejor_d:
				mejor = k
				mejor_d = dd
		c = frontera[mejor]
		frontera.remove_at(mejor)
		out.append(c)
	return out


static func _empaquetar(celdas: Array[Vector2i]) -> Dictionary:
	var lo: Vector2i = celdas[0]
	var hi: Vector2i = celdas[0]
	for c in celdas:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var r := Rect2i(lo, hi - lo + Vector2i.ONE)
	var m := PackedByteArray()
	m.resize(r.size.x * r.size.y)
	m.fill(0)
	for c in celdas:
		m[(c.y - r.position.y) * r.size.x + (c.x - r.position.x)] = 1
	return {"rect": r, "mascara": m}


# ¿La celda 'c' es arena? Con la mascara vacia, todo el rectangulo lo es.
# ¿Se va de 'a' a 'b' en linea recta pisando solo suelo? Por CELDAS y no con un rayo de fisica: lo usa
# tambien la sala, que no tiene jugador. Es la pared entre dos salas lo que corta (11/10:
# el compañero de la sala de al lado ni se queda quieto ni estira la zona hasta el, ver Game).
static func linea_por_suelo(gen: DungeonGenerator, a: Vector2, b: Vector2) -> bool:
	var pasos: int = maxi(1, ceili(a.distance_to(b) / 8.0))
	for i in pasos + 1:
		if not gen.es_suelo(celda_de_px(a.lerp(b, float(i) / float(pasos)))):
			return false
	return true


static func en_forma(rect: Rect2i, mascara: PackedByteArray, c: Vector2i) -> bool:
	if not rect.has_point(c):
		return false
	if mascara.is_empty():
		return true
	var i: int = (c.y - rect.position.y) * rect.size.x + (c.x - rect.position.x)
	return i >= 0 and i < mascara.size() and mascara[i] != 0


# Recorta 'sala' a 'deseado' dejando la semilla lo mas centrada que se pueda sin salirse. Si la sala
# ya es mas pequeña que lo pedido en un eje, en ese eje se queda la sala entera.
static func _recortar(sala: Rect2i, semilla: Vector2i, deseado: Vector2i) -> Rect2i:
	var tam: Vector2i = Vector2i(mini(deseado.x, sala.size.x), mini(deseado.y, sala.size.y))
	var pos: Vector2i = Vector2i(semilla.x - tam.x / 2, semilla.y - tam.y / 2)
	# Y se empuja dentro de la sala: centrar en la semilla puede sacar el rectangulo por un borde
	# cuando la pelea empieza pegada a la pared.
	pos.x = clampi(pos.x, sala.position.x, sala.position.x + sala.size.x - tam.x)
	pos.y = clampi(pos.y, sala.position.y, sala.position.y + sala.size.y - tam.y)
	return Rect2i(pos, tam)


# Crece un rectangulo desde la semilla, un lado cada vez y por turnos, mientras la fila o columna
# nueva sea suelo. Por turnos y no un lado entero primero: si no, la arena sale pegada a un borde y
# la semilla acaba en una esquina.
static func _crecer(gen: DungeonGenerator, semilla: Vector2i, deseado: Vector2i) -> Rect2i:
	var r := Rect2i(semilla, Vector2i.ONE)
	# izquierda, derecha, arriba, abajo
	var lados: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	var vivos: Array[bool] = [true, true, true, true]
	while vivos.has(true):
		for i in lados.size():
			if not vivos[i]:
				continue
			var d: Vector2i = lados[i]
			# ¿Ya tengo lo que pedia en este eje? Entonces este lado se da por acabado.
			if (d.x != 0 and r.size.x >= deseado.x) or (d.y != 0 and r.size.y >= deseado.y):
				vivos[i] = false
				continue
			var candidato: Rect2i = _estirar(r, d)
			if _linea_pisable(gen, candidato, d):
				r = candidato
			else:
				vivos[i] = false
	return r


# El rectangulo con un lado estirado una celda hacia 'd'.
static func _estirar(r: Rect2i, d: Vector2i) -> Rect2i:
	var out: Rect2i = r
	if d == Vector2i.LEFT:
		out.position.x -= 1
		out.size.x += 1
	elif d == Vector2i.RIGHT:
		out.size.x += 1
	elif d == Vector2i.UP:
		out.position.y -= 1
		out.size.y += 1
	else:
		out.size.y += 1
	return out


# ¿La fila (o columna) que acaba de aparecer en 'r' al estirar hacia 'd' se puede pisar? Se tolera
# hasta ROCA_TOLERADA celdas de roca: una estalagmita suelta no tiene por que cortar la arena.
static func _linea_pisable(gen: DungeonGenerator, r: Rect2i, d: Vector2i) -> bool:
	var roca: int = 0
	if d.x != 0:
		var x: int = r.position.x if d == Vector2i.LEFT else r.position.x + r.size.x - 1
		for y in range(r.position.y, r.position.y + r.size.y):
			if gen.es_solido(Vector2i(x, y)):
				roca += 1
				if roca > ROCA_TOLERADA:
					return false
	else:
		var y2: int = r.position.y if d == Vector2i.UP else r.position.y + r.size.y - 1
		for x2 in range(r.position.x, r.position.x + r.size.x):
			if gen.es_solido(Vector2i(x2, y2)):
				roca += 1
				if roca > ROCA_TOLERADA:
					return false
	return true


# La celda de suelo mas cercana a 'c' (la propia si ya lo es). Busca en anillos cuadrados. Devuelve
# (-1,-1) si no hay suelo a la vista, que solo puede pasar con un piso roto.
static func _suelo_cerca(gen: DungeonGenerator, c: Vector2i) -> Vector2i:
	if gen.es_suelo(c):
		return c
	for radio in range(1, BUSQUEDA_SUELO + 1):
		for dy in range(-radio, radio + 1):
			for dx in range(-radio, radio + 1):
				# Solo el borde del anillo: el interior ya se miro en la vuelta anterior.
				if absi(dx) != radio and absi(dy) != radio:
					continue
				var p := Vector2i(c.x + dx, c.y + dy)
				if gen.es_suelo(p):
					return p
	return Vector2i(-1, -1)


# LA MINIMA (03/12): ARENA_MIN centrada en el suelo mas cercano. Para cuando no cabe nada: en el mapa se pelea siempre.
static func minima(gen: DungeonGenerator, px: Vector2) -> Rect2i:
	var c: Vector2i = celda_de_px(px)
	if gen != null:
		var s: Vector2i = _suelo_cerca(gen, c)
		if s != Vector2i(-1, -1):
			c = s
	return Rect2i(c - ARENA_MIN / 2, ARENA_MIN)

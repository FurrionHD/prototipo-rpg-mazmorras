# ============================================================
# ESTOQUE: estocadas, guardia, paso ligero, punzada y danza de acero
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# La hoja del estoque: LARGA y FINA, al reves que la daga (corta y con cuerpo). Es lo que separa las
# dos armas de un vistazo aunque las dos entren rectas.
const LARGO_ESTOQUE := 1.15
# 0.075 y no 0.042. Con el ancho viejo la hoja medía unos 3,6 px de medio ancho a tamaño de tarjeta:
# una raya gris. Y como el resto del gesto era un ovalito con el borde teñido, la queja fue exacta --
# "un borde de color y ya". Sigue siendo la hoja MAS FINA del juego (la daga va a 0.085 y la espada
# larga a 0.105), que es lo que la separa de las demas; pero ya se ve.
const ANCHO_ESTOQUE := 0.075


# LA ESTELA DE LA PUNTA: por donde acaba de pasar el acero. Es el equivalente de _tajo para algo que
# PINCHA -- una cinta estrecha y RECTA en la direccion de entrada, gorda en la punta y afilandose
# hacia atras.
#
# Sin esto el estoque era lo unico del juego sin movimiento: una hoja quieta que cambiaba de sitio de
# un frame al siguiente. Los tajos se ven bien porque lo que se pinta es el RASTRO, no el arma; aqui
# faltaba justo eso.
#
# NO CRUZA NI SE CURVA, que es lo que la mantiene siendo una estocada y no un tajo fino: entra recta
# y se acaba donde esta la punta.
func _estela_punta(punta: Vector2, dir: Vector2, largo: float, col: Color, alfa: float,
		grosor: float, elem: int, sem: float) -> void:
	if largo < 2.0 or alfa <= 0.02:
		return
	var lado := Vector2(-dir.y, dir.x)
	var f: Color = _c.piezas_arma._filo_col(col)
	var n: int = 10
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for i in n + 1:
		var s: float = float(i) / float(n)          # 0 = cola, 1 = punta
		var p: Vector2 = punta - dir * largo * (1.0 - s)
		# Se afila hacia la cola con el mismo perfil que la cinta de un tajo: lo viejo ya se borra.
		var w: float = grosor * pow(s, 1.2)
		izq.append(p + lado * w)
		der.append(p - lado * w)
	var pts := PackedVector2Array(izq)
	for i in range(der.size() - 1, -1, -1):
		pts.append(der[i])
	Poligono.relleno(_c, pts, Color(f.r, f.g, f.b, 0.30 * alfa))
	_c.draw_polyline(izq, Color(f.r, f.g, f.b, 0.75 * alfa), maxf(1.0, grosor * 0.45), true)
	_c.draw_polyline(der, Color(f.r, f.g, f.b, 0.55 * alfa), maxf(1.0, grosor * 0.35), true)
	# EL ELEMENTO tambien en la estela, no solo en la hoja: es la mitad del recorrido y dejarla limpia
	# hacia que el fuego se quedase pegado al acero y no acompañase al golpe.
	_c.piezas_arma._elemento_en_metal(pts, elem, col, 0.75 * alfa, sem, sem * 0.7, grosor * 1.1)


# EL GESTO BASE DE TODA ESTOCADA: la punta se arma atras, sale disparada, se hunde y vuelve.
# Devuelve [avance 0..1, alfa, punta, direccion] o avance < 0 si todavia se esta armando (en cuyo
# caso ya ha pintado la hoja esperando).
#
# 'prof' = cuanto se hunde, en fracciones de la caja. 'coleta' tiene que ser la misma constante que
# devuelva _vida para este estilo.
func _estocada_base(e: Dictionary, coleta: float, prof: float, largo_mult: float = 1.0,
		desvio_ang: float = 0.7) -> Array:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Entra desde abajo, con el angulo desviado por la semilla: dos estocadas seguidas no caen
	# calcadas una encima de otra.
	var ang: float = -PI * 0.5 + sin(g * 2.9) * desvio_ang
	var dir := Vector2(cos(ang), sin(ang))
	var b: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.09
	var largo: float = caja * LARGO_ESTOQUE * largo_mult
	var ancho: float = caja * ANCHO_ESTOQUE
	if t < dur:
		# ARMANDO: la hoja espera echada atras, temblando. Este instante es lo que hace que se lea
		# como una estocada apuntada.
		var w: float = clampf(t / dur, 0.0, 1.0)
		var atras: float = caja * (0.85 - 0.20 * w) + sin(t * 44.0) * caja * 0.015
		_c.piezas_arma._hoja(b - dir * atras, dir, largo, ancho, col, 0.5 + 0.5 * w, 0.0,
			int(e.get("elem", 0)), t)
		return [-1.0, 0.0, Vector2.ZERO, dir]
	var v: float = clampf((t - dur) / coleta, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.60 else 1.0 - (v - 0.60) / 0.40
	if alfa <= 0.0:
		return [-1.0, 0.0, Vector2.ZERO, dir]
	# La entrada se come el primer cuarto y luego la hoja se queda clavada un momento.
	var k: float = clampf(v / 0.25, 0.0, 1.0)
	var hundido: float = 1.0 - pow(1.0 - k, 3.0)
	var punta: Vector2 = b - dir * caja * 0.70 * (1.0 - hundido) + dir * caja * prof * hundido
	# LA ESTELA, mientras la punta se mueve: es lo que le faltaba a esta arma para tener gesto. Se
	# mide desde donde arranco, asi que crece con la entrada y se queda quieta al clavarse.
	var recorrido: float = caja * (0.70 + prof) * hundido
	# MAS ANCHA QUE LA HOJA (0.14 contra los 0.075 de ANCHO_ESTOQUE), o no se ve: con el mismo ancho
	# quedaba exactamente DEBAJO del acero, tapada de punta a cola. Sobresaliendo por los lados hace
	# de halo del recorrido, que es lo que da la sensacion de velocidad.
	_estela_punta(punta, dir, recorrido, col, alfa * (1.0 - k * 0.45), caja * 0.14,
		int(e.get("elem", 0)), g)
	# Y LA HOJA. Mientras VUELA va medio borrada (lo que se lee es la estela, no el arma) y al pararse
	# queda nitida: es la regla de siempre -- el arma se dibuja donde esta QUIETA.
	_c.piezas_arma._hoja(punta, dir, largo, ancho, col, alfa * (0.45 + 0.55 * k), 0.0, int(e.get("elem", 0)), t)
	return [v, alfa, punta, dir]


# EL AGUJERO que deja una punta. Un ovalo alargado en la direccion de entrada, oscuro por dentro y
# con el borde del color de lo que lleve el arma. Lo comparten todas las del estoque.
func _pinchazo(p: Vector2, dir: Vector2, r: float, col: Color, alfa: float) -> void:
	var lado := Vector2(-dir.y, dir.x)
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL FOGONAZO DE LA ENTRADA, alargado en el eje por el que ha entrado el acero. Es lo que hace que
	# el pinchazo se lea: antes esto era SOLO el agujero -- un ovalo diminuto con el borde teñido --,
	# que a tamaño real parecia una cuenta pegada a la punta.
	var destello := PackedVector2Array()
	for i in 12:
		var a: float = TAU * float(i) / 12.0
		# Muy estirado a lo largo (3.4) y estrecho a lo ancho: por ahi ha entrado algo fino y rapido.
		destello.append(p + lado * cos(a) * r * 0.55 + dir * sin(a) * r * 3.4)
	Poligono.relleno(_c, destello, Color(f.r, f.g, f.b, 0.40 * alfa))
	# LA ONDA, corta y PERPENDICULAR al eje: es el unico trazo que se abre a lo ancho y por eso marca
	# el punto exacto de la entrada.
	_c.draw_line(p - lado * r * 1.5, p + lado * r * 1.5, Color(f.r, f.g, f.b, 0.55 * alfa),
		maxf(1.0, r * 0.28), true)
	# Y EL AGUJERO, que sigue siendo el centro de todo pero ahora con algo alrededor.
	var pts := PackedVector2Array()
	for i in 12:
		var a2: float = TAU * float(i) / 12.0
		pts.append(p + lado * cos(a2) * r + dir * sin(a2) * r * 1.8)
	Poligono.relleno(_c, pts, Color(Mod._TEspadas._SANGRE.r * 0.5, Mod._TEspadas._SANGRE.g * 0.3, Mod._TEspadas._SANGRE.b * 0.3, 0.85 * alfa))
	var cerrado := PackedVector2Array(pts)
	cerrado.append(pts[0])
	_c.draw_polyline(cerrado, Color(f.r, f.g, f.b, 0.9 * alfa), maxf(1.5, r * 0.30), true)
	_c.draw_circle(p, maxf(1.0, r * 0.45), Color(1.0, 0.99, 0.96, 0.85 * alfa))


# ESTOCADA. Tres habilidades comparten painter porque las tres son la misma jugada con distinto
# tamaño: el basico pincha, las Fintas pinchan dos veces seguidas y la Penetrante ATRAVIESA.
func _pintar_estocada(e: Dictionary) -> void:
	var estilo: int = int(e["estilo"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var coleta: float = Mod.COLETA_ESTOCADA
	var prof: float = 0.24
	var largo_mult: float = 1.0
	if estilo == CombatFX.Estilo.FINTAS:
		coleta = Mod.COLETA_FINTAS
		prof = 0.18
		largo_mult = 0.92
	elif estilo == CombatFX.Estilo.ESTOCADA_PENETRANTE:
		coleta = Mod.COLETA_PENETRANTE
		prof = 0.62      # hasta el fondo: la punta sale por el otro lado
		largo_mult = 1.15
	var r0: Array = _estocada_base(e, coleta, prof, largo_mult)
	var v: float = r0[0]
	if v < 0.0:
		return
	var alfa: float = r0[1]
	var punta: Vector2 = r0[2]
	var dir: Vector2 = r0[3]
	var k: float = clampf(v / 0.25, 0.0, 1.0)
	if k > 0.5:
		var w: float = (k - 0.5) / 0.5
		_pinchazo(punta, dir, caja * 0.055 * w, col, alfa)
	# LA PENETRANTE, ademas, revienta la guardia: un destello en el punto de entrada y la punta
	# asomando por detras. Es la jugada gorda del estoque y tiene que verse como tal.
	if estilo == CombatFX.Estilo.ESTOCADA_PENETRANTE and k > 0.4:
		var fuera: Color = col if _c.piezas_arma._imbuido(col) else Color(0.95, 0.22, 0.16)
		var dentro: Color = Color(minf(1.0, fuera.r + 0.35), minf(1.0, fuera.g + 0.30),
			minf(1.0, fuera.b + 0.25))
		e["mordida_c"] = punta
		_c.mordiscos._destello(e, 0.14 + v * 0.60, fuera, dentro, 0.85)
	# LAS FINTAS SON DOS GOLPES, y cada golpe trae UNA estocada: la segunda entra desplazada porque
	# su evento tiene otra semilla. Antes este painter dibujaba las dos, asi que con los dos golpes
	# de la habilidad salian CUATRO estoques.


# EN GUARDIA. No es un golpe: es una POSTURA. La hoja se levanta delante de ti y se queda quieta,
# con el arco de la guardia abriendose alrededor. Se pinta sobre tu propia tarjeta.
func _pintar_en_guardia(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var monta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_GUARDIA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.75 else 1.0 - (v - 0.75) / 0.25
	if alfa <= 0.0:
		return
	# LA HOJA EN ALTO, apuntando arriba y un poco ladeada: la posicion de saludo del duelista.
	var ang: float = -PI * 0.5 + 0.30 + sin(g) * 0.10
	var dir := Vector2(cos(ang), sin(ang))
	var p: Vector2 = b + Vector2(caja * 0.10, caja * (0.45 - 0.45 * monta))
	_c.piezas_arma._hoja(p, dir, caja * LARGO_ESTOQUE * 0.95, caja * ANCHO_ESTOQUE, col, alfa, 0.0,
		int(e.get("elem", 0)), float(e["t"]))
	# EL ARCO DE LA GUARDIA: el semicirculo que barre la punta al cubrirse. Se abre al montar y
	# respira mientras dura.
	var f: Color = _c.piezas_arma._filo_col(col)
	var r: float = caja * (0.30 + 0.32 * monta) * (1.0 + 0.04 * sin(t * 5.0 + g))
	var arco := PackedVector2Array()
	for i in 17:
		var a: float = PI * 1.15 + PI * 0.70 * float(i) / 16.0
		arco.append(b + Vector2(cos(a) * r, sin(a) * r * 0.85))
	_c.draw_polyline(arco, Color(f.r, f.g, f.b, 0.55 * alfa), maxf(1.5, caja * 0.025), true)
	# Y las dos marcas de los pies: el paso de duelo, uno delante y otro detras.
	for i in 2:
		var lado: float = 1.0 if i == 0 else -1.0
		_c.draw_line(b + Vector2(lado * caja * 0.22, caja * 0.62),
			b + Vector2(lado * caja * 0.38, caja * 0.62),
			Color(f.r, f.g, f.b, 0.35 * alfa * monta), maxf(1.5, caja * 0.02), true)


# PASO LIGERO. La estocada se da MIENTRAS te apartas: se ve la silueta de la hoja donde estabas,
# desvaneciendose, y la de verdad ya desplazada a un lado.
func _pintar_paso_ligero(e: Dictionary) -> void:
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var r0: Array = _estocada_base(e, Mod.COLETA_PASO, 0.20, 0.95)
	var v: float = r0[0]
	if v < 0.0:
		return
	var alfa: float = r0[1]
	var punta: Vector2 = r0[2]
	var dir: Vector2 = r0[3]
	# EL RASTRO: dos siluetas de la hoja detras, cada vez mas transparentes y mas atras, en la
	# direccion del paso. Es lo que cuenta que te has movido.
	var paso := Vector2(1.0 if sin(g * 5.7) > 0.0 else -1.0, -0.25).normalized()
	for i in 2:
		var d: float = caja * 0.22 * float(i + 1)
		_c.piezas_arma._hoja(punta - paso * d, dir, caja * LARGO_ESTOQUE * 0.95, caja * ANCHO_ESTOQUE,
			col, alfa * (0.30 - 0.10 * float(i)))   # sin elemento: es un rastro, no la hoja
	var k: float = clampf(v / 0.25, 0.0, 1.0)
	if k > 0.5:
		_pinchazo(punta, dir, caja * 0.048 * ((k - 0.5) / 0.5), col, alfa)


# PUNZADA AL NERVIO. No busca el organo, busca el cable: un pinchazo fino y, desde el, un latigazo
# que recorre al bicho en zigzag -- el nervio que se dispara.
func _pintar_punzada_nervio(e: Dictionary) -> void:
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var r0: Array = _estocada_base(e, Mod.COLETA_NERVIO, 0.26, 0.95, 0.45)
	var v: float = r0[0]
	if v < 0.0:
		return
	var alfa: float = r0[1]
	var punta: Vector2 = r0[2]
	var dir: Vector2 = r0[3]
	var k: float = clampf(v / 0.25, 0.0, 1.0)
	if k > 0.5:
		_pinchazo(punta, dir, caja * 0.042 * ((k - 0.5) / 0.5), col, alfa)
	# EL NERVIO: una linea quebrada que sale del pinchazo y sube, como una descarga. Crece por
	# tramos, que es lo que hace que se lea como algo que RECORRE y no como un dibujo puesto.
	if v <= 0.35:
		return
	var w: float = clampf((v - 0.35) / 0.45, 0.0, 1.0)
	var f: Color = _c.piezas_arma._filo_col(col)
	var n: int = 7
	var linea := PackedVector2Array()
	for i in n + 1:
		var s: float = float(i) / float(n) * w
		# SUBE POR EL CUERPO del bicho, no por la hoja. Iba en la direccion de la estocada (o sea de
		# vuelta hacia el mango) y el zigzag caia justo encima del arma: parecia que la hoja estaba
		# rota, no que algo recorriera al que lo ha recibido.
		linea.append(punta + Vector2(sin(g + s * 11.0) * caja * 0.13 * s, -caja * 0.75 * s))
	if linea.size() >= 2:
		_c.draw_polyline(linea, Color(f.r, f.g, f.b, 0.85 * alfa), maxf(1.5, caja * 0.022), true)
		# Los nudos del recorrido: donde el latigazo salta, un punto mas gordo.
		for i in range(1, linea.size(), 2):
			_c.draw_circle(linea[i], caja * 0.022, Color(f.r, f.g, f.b, 0.7 * alfa))


# DANZA DE ACERO. Tres tiempos encadenados sin bajar la punta: tres estocadas en abanico que entran
# escalonadas, como las garras del zarpazo, pero de punta.
func _pintar_danza_acero(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var b: Vector2 = e["b"]
	if t < dur:
		# Se arma UNA vez, apuntando al centro: las tres salen de la misma guardia.
		var w0: float = clampf(t / dur, 0.0, 1.0)
		_c.piezas_arma._hoja(b + Vector2(0.0, caja * (0.90 - 0.20 * w0)), Vector2.UP,
			caja * LARGO_ESTOQUE, caja * ANCHO_ESTOQUE, col, 0.5 + 0.5 * w0, 0.0,
			int(e.get("elem", 0)), t)
		return
	var v: float = clampf((t - dur) / Mod.COLETA_DANZA, 0.0, 1.0)
	var alfa_g: float = 1.0 if v < 0.62 else 1.0 - (v - 0.62) / 0.38
	if alfa_g <= 0.0:
		return
	# UN TIEMPO POR GOLPE. La habilidad pega TRES veces y cada una clava en su sitio del abanico.
	# Pintando los tres tiempos en cada golpe salian NUEVE estocadas para una habilidad de tres.
	var i: int = mini(int(e.get("golpe", 0)), 2)
	var k: float = clampf(v / 0.28, 0.0, 1.0)
	if k <= 0.0:
		return
	# EL ABANICO SE ABRE POR DONDE CLAVA, no por el mango. Girando la direccion desde un mismo
	# punto, las tres puntas acababan JUNTAS arriba y los mangos abiertos abajo: salia un tripode
	# con los tres pinchazos apilados en el mismo sitio. Lo que hace falta es al reves -- tres
	# sitios distintos donde clavar, y las hojas entrando casi paralelas desde abajo.
	var destino: Vector2 = b + Vector2((float(i) - 1.0) * caja * 0.30,
		sin(g + float(i) * 2.1) * caja * 0.10)
	var ang: float = -PI * 0.5 + (float(i) - 1.0) * 0.12 + sin(g + float(i)) * 0.05
	var dir := Vector2(cos(ang), sin(ang))
	var hundido: float = 1.0 - pow(1.0 - k, 3.0)
	var punta: Vector2 = destino - dir * caja * 0.75 * (1.0 - hundido) \
		+ dir * caja * 0.14 * hundido
	var alfa: float = alfa_g * (1.0 if k < 0.75 else 1.0 - (k - 0.75) / 0.25 * 0.45)
	_c.piezas_arma._hoja(punta, dir, caja * LARGO_ESTOQUE * 0.90, caja * ANCHO_ESTOQUE, col, alfa, 0.0,
		int(e.get("elem", 0)), float(e["t"]))
	if k > 0.6:
		_pinchazo(punta, dir, caja * 0.040 * ((k - 0.6) / 0.4), col, alfa)

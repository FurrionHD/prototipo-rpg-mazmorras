# ============================================================
# MANDOBLE: tajo, devastador, molinete, grito, verdugo, segar, doble tajo y acero en alto
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# El tajo del mandoble: el mismo trazo de siempre pero ENORME y con mucha comba, que es lo que hace
# que se lea como un espadon y no como una espada mas.
func _pintar_mandoble_tajo(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_MANDOBLE, 0.08)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = (-PI * 0.22 + sin(g * 3.3) * 0.24) * sentido
	var k: float = 1.0 - pow(1.0 - v, 2.0)
	_c.piezas_arma._tajo(b, ang, caja * 2.05, 0.07 * sentido, k, col, alfa, caja * 0.135, int(e.get("elem", 0)), float(e["semilla"]))


# TAJO DEVASTADOR. El descendente con toda la masa del espadon. Cae a plomo y, al llegar, levanta
# una onda gorda: es el golpe mas bruto del arsenal y tiene que verse el impacto, no solo el corte.
func _pintar_devastador(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_DEVASTADOR, 0.06)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var inclina: float = sin(g * 3.3) * 0.28
	var dir_caida := Vector2(sin(inclina), 1.0).normalized()
	var k: float = clampf(v / 0.30, 0.0, 1.0)
	var caida: float = 1.0 - pow(1.0 - k, 2.8)
	var arriba: Vector2 = b - dir_caida * caja * 1.55
	_c.piezas_arma._tajo(arriba.lerp(b, 0.5), dir_caida.angle(), arriba.distance_to(b), 0.0, caida,
		col, alfa, caja * 0.16, int(e.get("elem", 0)), float(e["semilla"]))
	# LA ONDA del impacto: dos anillos bajos que se abren. Es lo que dice "esto ha pesado".
	if v <= 0.32:
		return
	var w: float = (v - 0.32) / 0.68
	for i in 2:
		var kk: float = clampf(w - float(i) * 0.22, 0.0, 1.0)
		if kk <= 0.0:
			continue
		var rr: float = caja * (0.28 + 1.05 * kk)
		_c.piezas_arma._anillo(b + Vector2(0.0, caja * 0.24), rr, rr * 0.28,
			Color(0.74, 0.70, 0.64, 0.5 * alfa * (1.0 - kk)),
			maxf(1.5, caja * 0.034 * (1.0 - kk * 0.5)))


# MOLINETE. DOS barridos que cruzan la fila entera de lado a lado. Empezo siendo un giro completo
# alrededor de los alcanzados y, aunque el aro quedaba vistoso, no se entendia lo que hacia: un
# molinete reparte TAJOS por delante, y lo que se tiene que ver es el filo pasando por encima de
# todos, no un circulo rodeandolos.
#
# Es de grupo, asi que e["ancho"] trae el ancho de TODO lo alcanzado: los barridos lo cruzan entero.
func _pintar_molinete(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_MOLINETE, 0.05)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var largo: float = _c.bichos._radio_grupo(e, 1.15, caja * 1.40)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	# UN BARRIDO POR GOLPE. El espadon va y vuelve: el primer golpe cruza en un sentido y por arriba,
	# el segundo en el contrario y mas abajo. Pintar las dos pasadas en cada golpe sacaba cuatro
	# barridos para una habilidad que da dos.
	var i: int = mini(int(e.get("golpe", 0)), 1)
	var lado: float = sentido if i == 0 else -sentido
	var ang: float = (-0.16 + sin(g * 2.3 + float(i)) * 0.10) * lado
	var alto: float = caja * (-0.16 if i == 0 else 0.18)
	var c: Vector2 = b + Vector2(0.0, alto)
	var kk: float = 1.0 - pow(1.0 - clampf(v / 0.46, 0.0, 1.0), 2.0)
	_c.piezas_arma._tajo(c, ang, largo, 0.04 * lado, kk, col, alfa, caja * 0.125,
		int(e.get("elem", 0)), float(e["semilla"]))


# GRITO DE GUERRA. Igual que el CHILLIDO de los bichos, porque es lo mismo: la onda SALE DEL QUE
# GRITA y barre la fila de enfrente. Ni espada ni nada que se le parezca -- el arma no toca a nadie.
#
# Se intento dos veces por el otro camino y las dos salio mal: primero pintando el espadon en alto
# sobre el que RECIBE el grito (parecia que le pegabas con el arma) y despues quitandolo de ahi pero
# poniendolo sobre el que grita, con lo que en pantalla seguia habiendo una espada y las ondas
# seguian naciendo en el enemigo. Lo que hace falta es lo que ya hacian los bichos: mirar
# _pintar_chillido y hacer lo mismo.
func _pintar_grito_guerra(e: Dictionary) -> void:
	var a: Vector2 = e["a"]          # el que grita
	var b: Vector2 = e["b"]          # a donde llega
	var col: Color = e["col"]
	var t: float = float(e["t"])
	var u: float = clampf(t / maxf(float(e["dur"]) + Mod.COLETA_GRITO, 0.05), 0.0, 1.0)
	if u >= 1.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# Hasta donde tiene que llegar: la fila alcanzada entera y un margen, igual que el chillido.
	var alcance: float = a.distance_to(b) + maxf(40.0, float(e["ancho"]) * 0.6)
	# CUATRO ondas desfasadas saliendo de su garganta. Mas anchas que altas: recorren la fila, no se
	# inflan como una burbuja.
	for i in 4:
		var k: float = u - float(i) * 0.15
		if k <= 0.0 or k >= 1.0:
			continue
		var rad: float = alcance * k
		_c.piezas_arma._anillo(a, rad * 1.15, rad * 0.70,
			Color(f.r, f.g, f.b, 0.6 * (1.0 - k)), maxf(2.0, 7.0 * (1.0 - k)))
	# El fogonazo en la garganta, que es de donde sale todo.
	var p: float = 1.0 - clampf(u / 0.28, 0.0, 1.0)
	if p > 0.0:
		_c.draw_circle(a, 11.0 * p, Color(f.r, f.g, f.b, 0.55 * p))


# TAJO DEL VERDUGO. Se anuncia un TURNO ENTERO y es lo mas gordo del mandoble, asi que no corta:
# REVIENTA. La referencia es el impacto de manga -- la columna de luz bajando, el anillo de choque
# abriendose a ras de suelo, los cascotes gordos saltando y las esquirlas subiendo del crater.
#
# LO MISMO VALE PARA EL MARTILLO (Golpe sismico, Temblor): esto es el lenguaje de "algo enorme ha
# caido aqui", no un adorno de esta habilidad. Cuando toque el martillo, se saca a un helper.
func _pintar_verdugo(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_VERDUGO, 0.04)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA CAIDA: recta, sin inclinacion. No hay finta que valga.
	var k: float = clampf(v / 0.24, 0.0, 1.0)
	var caida: float = 1.0 - pow(1.0 - k, 3.2)
	var arriba: Vector2 = b - Vector2.DOWN * caja * 2.40
	# EL TRAZO DE LA CAIDA, y SOLO MIENTRAS CAE: en cuanto toca el suelo lo releva la columna de luz.
	# Dejandolo puesto quedaba una raya fina de mas pegada a la columna, que no contaba nada.
	if k < 1.0:
		_c.piezas_arma._tajo(arriba.lerp(b, 0.5), PI * 0.5, arriba.distance_to(b), 0.0, caida, col, alfa,
			caja * 0.24, int(e.get("elem", 0)), float(e["semilla"]))
		return   # sigue bajando: el reventon es AL LLEGAR
	var w: float = clampf((v - 0.24) / 0.76, 0.0, 1.0)
	var suelo: Vector2 = b + Vector2(0.0, caja * 0.30)
	# LA COLUMNA DE LUZ. Lo que mas cuenta de todo: una barra vertical enorme que sube del crater y
	# se estrecha arriba. Entra de golpe y se apaga.
	var brillo: float = (w / 0.16) if w < 0.16 else maxf(0.0, 1.0 - (w - 0.16) / 0.84)
	if brillo > 0.0:
		var alto: float = caja * 3.4 * (0.55 + 0.45 * brillo)
		var ancho: float = caja * 0.30 * brillo
		for capa in 3:
			var m: float = 1.0 - float(capa) * 0.32
			var c: Color = Color(f.r, f.g, f.b, 0.35 * alfa * brillo) if capa == 0 				else Color(1.0, 0.99, 0.95, (0.65 if capa == 1 else 1.0) * alfa * brillo)
			var pts := PackedVector2Array([
				suelo + Vector2(-ancho * m, 0.0),
				suelo + Vector2(-ancho * m * 0.35, -alto),
				suelo + Vector2(ancho * m * 0.35, -alto),
				suelo + Vector2(ancho * m, 0.0)])
			Poligono.relleno(_c, pts, c)
	# Y TODO LO DEMAS -- el anillo, el crater, las esquirlas y los cascotes -- es el lenguaje de "algo
	# enorme ha caido aqui", que no es de esta habilidad: lo comparte con el martillo entero.
	_reventon_de_suelo(suelo, caja, f, alfa, w, g, 1.0)
	# Y EL FOGONAZO en la base, que es de donde sale todo. Este si es suyo: va con la columna.
	if brillo > 0.0:
		_c.mordiscos._estrella(suelo, caja * 0.85 * brillo, caja * 0.30 * brillo, 0.45,
			Color(f.r, f.g, f.b, 0.7 * alfa * brillo))
		_c.draw_circle(suelo, maxf(2.0, caja * 0.14 * brillo), Color(1.0, 1.0, 0.98, alfa * brillo))


# ALGO ENORME HA CAIDO AQUI: el anillo de choque a ras, el crater agrietado, las esquirlas subiendo y
# los cascotes saltando en parabola. Todo lo que pasa EN EL SUELO cuando le llega un golpe que pesa.
#
# Nacio dentro del Tajo del verdugo y se saco aqui al llegar el MARTILLO GRANDE, que es el arma que
# vive de esto: tres de sus cinco tecnicas (Golpe sismico, Onda expansiva, Temblor) no golpean al
# bicho, golpean el suelo y se propagan. Es justo lo que lo separa de la maza -- la maza pega al
# CUERPO y el martillo al SUELO.
#
# NO INCLUYE la columna de luz ni el fogonazo: esos se quedan en el verdugo, que es su firma.
#
# 'esc' escala el alcance: 1.0 es el reventon del verdugo y valores mayores lo abren mas (un temblor
# que coge a cuatro tiene que llegar a los cuatro).
func _reventon_de_suelo(suelo: Vector2, caja: float, f: Color, alfa: float, w: float, g: float,
		esc: float) -> void:
	# EL ANILLO DE CHOQUE a ras de suelo: dos elipses abriendose, la de dentro mas viva.
	for i in 2:
		var kk: float = clampf((w - float(i) * 0.10) / 0.80, 0.0, 1.0)
		if kk <= 0.0:
			continue
		var rr: float = caja * (0.25 + 1.85 * kk) * esc
		_c.piezas_arma._anillo(suelo, rr, rr * 0.26,
			Color(f.r, f.g, f.b, (0.75 if i == 0 else 0.45) * alfa * (1.0 - kk)),
			maxf(2.0, caja * 0.055 * (1.0 - kk * 0.55)))
	# EL CRATER: grietas gordas y negras saliendo del punto de impacto.
	for i in 6:
		var lado: float = -1.0 if i % 2 == 0 else 1.0
		var largo: float = caja * (0.50 + 1.15 * w) * esc * (0.6 + 0.5 * absf(sin(g + float(i) * 1.7)))
		var grieta := PackedVector2Array()
		for j in 5:
			var s: float = float(j) / 4.0
			grieta.append(suelo + Vector2(
				lado * largo * s * (0.55 + 0.45 * float(i) / 5.0),
				sin(g + float(i) * 2.1 + s * 6.0) * caja * 0.07 * s))
		# El grosor NO se escala con 'esc': si no, un temblor que coge a cuatro pinta grietas de 30 px
		# de gruesas y parecen vigas. (El mismo tope que ya lleva el pisoton de los bichos.)
		_c.draw_polyline(grieta, Color(0.09, 0.08, 0.10, 0.9 * alfa * (1.0 - w * 0.3)),
			maxf(2.0, caja * 0.045 * (1.0 - w * 0.35)), true)
	# LAS ESQUIRLAS: agujas finas que salen despedidas hacia arriba desde el crater.
	for i in 9:
		var ang: float = -PI * 0.5 + (float(i) - 4.0) * 0.19 + sin(g + float(i)) * 0.07
		var u := Vector2(cos(ang), sin(ang))
		# EL ALCANCE VERTICAL TAMBIEN VA POR 'esc'. Sin escalarlo, un mazazo normal lanzaba esquirlas a
		# 1,5 cajas de altura -- o sea muy por encima de la tarjeta -- porque estos numeros salieron del
		# Tajo del verdugo, que es un espectaculo y se lo puede permitir.
		var d0: float = caja * (0.20 + 1.10 * w) * esc
		var d1: float = d0 + caja * (0.22 + 0.30 * (1.0 - w)) * esc 			* (0.6 + 0.6 * absf(sin(g * 2.0 + float(i))))
		_c.draw_line(suelo + u * d0, suelo + u * d1,
			Color(f.r, f.g, f.b, 0.85 * alfa * (1.0 - w)), maxf(1.5, caja * 0.020), true)
	# LOS CASCOTES: trozos GORDOS de suelo levantados, subiendo y cayendo en parabola.
	for i in 7:
		var ang2: float = -PI * 0.5 + (float(i) - 3.0) * 0.26 + sin(g * 1.7 + float(i)) * 0.10
		var u2 := Vector2(cos(ang2), sin(ang2))
		var d: float = caja * (0.28 + 1.35 * w) * esc
		var p: Vector2 = suelo + u2 * d + Vector2(0.0, caja * 0.70 * w * w * esc)
		var tam: float = caja * 0.085 * (1.0 - w * 0.35) * (0.7 + 0.5 * absf(sin(g + float(i) * 3.1)))
		var giro: float = w * 5.0 * (1.0 if i % 2 == 0 else -1.0)
		var roca := PackedVector2Array()
		for j in 5:
			var a: float = TAU * float(j) / 5.0 + giro
			var rad: float = tam * (0.75 + 0.35 * absf(sin(g + float(i) + float(j) * 2.3)))
			roca.append(p + Vector2(cos(a) * rad, sin(a) * rad))
		Poligono.relleno(_c, roca, Color(0.34, 0.31, 0.29, 0.95 * alfa * (1.0 - w * 0.8)))
		var cerr := PackedVector2Array(roca)
		cerr.append(roca[0])
		_c.draw_polyline(cerr, Color(0.10, 0.09, 0.11, 0.8 * alfa * (1.0 - w * 0.8)),
			maxf(1.0, tam * 0.20), true)


# SEGAR. Dos barridos BAJOS, a la altura de las piernas: el trazo va casi horizontal y muy abajo, y
# cruza a todos los alcanzados de lado a lado.
func _pintar_segar(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_SEGAR, 0.05)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# ABAJO del todo: esto va a las piernas, no al pecho.
	var b: Vector2 = Vector2(float(e["b"].x), float(e["b"].y) + caja * 0.34)
	# De lado a lado de TODO lo alcanzado (por eso es de grupo).
	var largo: float = _c.bichos._radio_grupo(e, 1.05, caja * 1.30)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = (0.10 + sin(g * 2.3) * 0.07) * sentido
	var k: float = 1.0 - pow(1.0 - v, 2.0)
	_c.piezas_arma._tajo(b, ang, largo, 0.03 * sentido, k, col, alfa, caja * 0.135, int(e.get("elem", 0)), float(e["semilla"]))


# DOBLE TAJO. La habilidad pega DOS golpes y cada golpe es UNO de los dos cortes: el primero deja
# su corte puesto, el segundo entra cruzandolo y, al cerrarse la cruz, DESTELLA. Una sola estrella
# por habilidad, no una por golpe.
#
# Antes cada golpe pintaba la cruz entera con su destello, asi que salian dos aspas y dos estrellas
# encima -- justo el doble de lo que hace la habilidad.
func _pintar_doble_tajo(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	if t < dur:
		return
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var b: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.08
	var v: float = clampf((t - dur) / Mod.COLETA_DOBLE_TAJO, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.72 else 1.0 - (v - 0.72) / 0.28
	if alfa <= 0.0:
		return
	# CUAL DE LOS DOS ES. El segundo cruza al primero y es el que remata con el destello.
	var segundo: bool = int(e.get("golpe", 0)) > 0
	var f: Color = _c.piezas_arma._filo_col(col)
	var largo: float = caja * 1.60
	var ang: float = (PI * 0.28 if segundo else -PI * 0.28) + sin(g * 3.3) * 0.06
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.34, 0.0, 1.0), 2.2)
	_c.piezas_arma._tajo(b, ang, largo, 0.03 * (-1.0 if segundo else 1.0), k, col, alfa, caja * 0.090,
		int(e.get("elem", 0)), g)
	# EL DESTELLO lo suelta SOLO el segundo, cuando el aspa ya esta cerrada.
	if not segundo or v <= 0.42:
		return
	var w: float = clampf((v - 0.42) / 0.30, 0.0, 1.0)
	var brillo: float = (w / 0.22) if w < 0.22 else maxf(0.0, 1.0 - (w - 0.22) / 0.78)
	if brillo <= 0.0:
		return
	# Las dos barras del aspa encendidas: la cruz entera, aunque este golpe solo haya trazado una.
	for i in 2:
		var a2: float = (-PI * 0.28 if i == 0 else PI * 0.28) + sin(g * 3.3) * 0.06
		var dir := Vector2(cos(a2), sin(a2))
		var lado := Vector2(-dir.y, dir.x)
		var ancho: float = caja * 0.115 * brillo
		var pts := PackedVector2Array([
			b + dir * largo * 0.5 + lado * ancho * 0.25,
			b + lado * ancho,
			b - dir * largo * 0.5 + lado * ancho * 0.25,
			b - dir * largo * 0.5 - lado * ancho * 0.25,
			b - lado * ancho,
			b + dir * largo * 0.5 - lado * ancho * 0.25])
		Poligono.relleno(_c, pts, Color(f.r, f.g, f.b, 0.55 * alfa * brillo))
		_c.draw_line(b - dir * largo * 0.5, b + dir * largo * 0.5,
			Color(1.0, 0.99, 0.96, 0.95 * alfa * brillo), maxf(2.0, caja * 0.045 * brillo), true)
	# El nucleo y las agujas, donde se cruzan los dos filos.
	_c.mordiscos._estrella(b, caja * 1.45 * brillo, caja * 1.15 * brillo, 0.38,
		Color(f.r, f.g, f.b, 0.55 * alfa * brillo))
	_c.mordiscos._estrella(b, caja * 0.72 * brillo, caja * 0.58 * brillo, 0.62,
		Color(f.r, f.g, f.b, 0.85 * alfa * brillo))
	_c.mordiscos._estrella(b, caja * 0.34 * brillo, caja * 0.28 * brillo, 1.15,
		Color(1.0, 0.99, 0.96, alfa * brillo))
	_c.draw_circle(b, maxf(2.0, caja * 0.085 * brillo), Color(1.0, 1.0, 1.0, alfa * brillo))


# EL ACERO EN ALTO. Lo que se echa encima el que grita (Grito de guerra, por fx_sobre_mi): el
# espadon levantado por encima de la cabeza. Va sobre SU tarjeta -- dibujarlo sobre el que recibe el
# grito parecia que le estabas pegando con el arma, que es justo lo que no hace esta habilidad.
func _pintar_acero_en_alto(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sube: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_ACERO_ALTO, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.70 else 1.0 - (v - 0.70) / 0.30
	if alfa <= 0.0:
		return
	# Sube durante el vuelo y se queda arriba, temblando un poco: el brazo aguanta el peso.
	var alto: float = caja * (0.10 + 0.62 * sube) + sin(t * 9.0 + g) * caja * 0.02 * sube
	_c.piezas_arma._hoja(b + Vector2(sin(g) * caja * 0.06, -alto), Vector2.UP,
		caja * 1.05, caja * 0.105, col, alfa, 0.0, int(e.get("elem", 0)), t)
	# El destello del filo al levantarlo, que es lo que hace que se lea el gesto.
	if v <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	var brillo: float = maxf(0.0, 1.0 - v / 0.5)
	if brillo > 0.0:
		_c.mordiscos._estrella(b + Vector2(sin(g) * caja * 0.06, -alto - caja * 0.95),
			caja * 0.30 * brillo, caja * 0.24 * brillo, 0.55,
			Color(f.r, f.g, f.b, 0.8 * alfa * brillo))

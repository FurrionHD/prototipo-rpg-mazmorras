# ============================================================
# PUÑOS, EMBESTIDA Y APOYOS: provocacion, guardia de carne, cobertura, purificar, egida, rodela, escolta y muro guardian
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# EL PUÑETAZO. Un porrazo pequeño y dos lineas de nudillo, y ya. Reusa el _porrazo de la maza porque
# es lo mismo -- algo romo que entra -- solo que a la escala de una mano.
#
# Lo que lo separa del mazazo es el TAMAÑO y las dos rayitas: sin ellas, un puñetazo pequeño y un
# mazazo pequeño son el mismo dibujo, y con ellas se lee que ha entrado un puño.
func _pintar_punos(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_PUNOS, 0.14)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Entra de golpe: un puñetazo es lo mas rapido que hay aqui.
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.16, 0.0, 1.0), 3.0)
	_c.maza._porrazo(b, caja * 0.155 * (0.35 + 0.65 * k), col, alfa, v, g, int(e.get("elem", 0)))
	if v <= 0.18:
		return
	# LOS NUDILLOS: dos rayas cortas y paralelas junto al impacto, en la direccion del brazo. Es la
	# unica pista de que esto lo ha dado una MANO.
	var w: float = (v - 0.18) / 0.82
	var f: Color = _c.piezas_arma._filo_col(col)
	var ang: float = -PI * 0.25 + sin(g * 3.3) * 0.5
	var dir := Vector2(cos(ang), sin(ang))
	var lado := Vector2(-dir.y, dir.x)
	for i in 2:
		var o: Vector2 = lado * (float(i) * 2.0 - 1.0) * caja * 0.055
		_c.draw_line(b + o - dir * caja * 0.20, b + o - dir * caja * (0.06 + 0.10 * w),
			Color(f.r, f.g, f.b, 0.6 * alfa * (1.0 - w)), maxf(1.5, caja * 0.024), true)


# EMBESTIDA. "Bajas el hombro detras del escudo y le entras encima." NO ES UN ESCUDAZO -- ese es el
# empujon seco de la plancha, que ya tiene su gesto (ESCUDAZO, 60) y lo comparten media docena de
# habilidades. Esto es una CARGA: lo que hace daño no es el escudo, es todo tu peso llegando.
#
# Y por eso existe AbilityData.es_toda_de_escudo: un golpe de escudo se dibuja como escudazo por
# defecto, y esta habilidad necesitaba poder decir que no.
#
# Se cuenta con el RECORRIDO: lineas de velocidad que vienen de lejos, el escudo llegando de canto y
# el impacto con el polvo saliendo hacia atras.
func _pintar_embestida_escudo(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var b: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.06
	var f: Color = _c.piezas_arma._filo_col(col)
	var lado: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	# DURANTE EL VUELO: se ve VENIR. Es lo unico que la separa de un empujon, asi que el adelanto se
	# usa entero para eso en vez de para armar el golpe.
	if t < dur:
		var u: float = clampf(t / dur, 0.0, 1.0)
		var desde: Vector2 = b - Vector2(lado * caja * 1.30 * (1.0 - u), 0.0)
		# El alfa aqui es 1: durante el vuelo todavia no hay coleta de la que sacarlo.
		_c.escudos._escudo_cara(desde, caja * 0.30, col, 0.35 + 0.65 * u, -lado * 0.35,
			int(e.get("escudo", -1)), int(e.get("elem", 0)), t)
		# Las lineas de velocidad, detras y a distintas alturas.
		for i in 4:
			var y: float = (float(i) - 1.5) * caja * 0.16
			var lg: float = caja * (0.25 + 0.45 * u) * (0.6 + 0.5 * absf(sin(g + float(i))))
			_c.draw_line(desde + Vector2(-lado * caja * 0.30, y),
				desde + Vector2(-lado * (caja * 0.30 + lg), y),
				Color(f.r, f.g, f.b, 0.35 * (0.3 + 0.7 * u)), maxf(1.5, caja * 0.020), true)
		return
	var v: float = clampf((t - dur) / Mod.COLETA_EMBESTIDA, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.55 else 1.0 - (v - 0.55) / 0.45
	if alfa <= 0.0:
		return
	# EL CHOQUE. El escudo llega, se para y rebota un poco.
	var retro: float = 0.0 if v < 0.28 else minf((v - 0.28) / 0.40, 1.0) * 0.22
	_c.escudos._escudo_cara(b - Vector2(lado * caja * retro, 0.0), caja * 0.34, col, alfa, -lado * 0.20,
		int(e.get("escudo", -1)), int(e.get("elem", 0)), t)
	# Y EL PESO que llega detras: un porrazo ancho y el polvo escapando hacia atras, que es por donde
	# venia. Sin el polvo esto se queda en un escudo apoyado en el bicho.
	_c.maza._porrazo(b + Vector2(lado * caja * 0.20, 0.0), caja * 0.30 * (1.0 - v * 0.25), col, alfa, v, g,
		int(e.get("elem", 0)))
	for i in 7:
		var a: float = PI * (0.5 if lado > 0.0 else -0.5) + (float(i) - 3.0) * 0.22
		var u2 := Vector2(cos(a) * -lado, sin(a) * 0.5)
		var d: float = caja * (0.20 + 0.85 * v) * (0.5 + 0.6 * absf(sin(g * 1.9 + float(i))))
		_c.draw_circle(b + u2 * d, maxf(1.0, caja * 0.030 * (1.0 - v)),
			Color(0.70, 0.66, 0.60, 0.40 * alfa * (1.0 - v)))


# PROVOCACION. "Golpeas el escudo y ruges, y te cubres tras el." Sobre TI, y con los tres tiempos
# puestos: el golpe en la plancha, la onda del grito saliendo, y el escudo quedandose delante.
#
# La onda usa el mismo lenguaje que el Grito de guerra y el Chillido de los bichos -- anillos que
# salen del que grita -- porque es lo mismo: algo que se oye. Lo que cambia es que aqui NO barre la
# fila de enfrente, se queda alrededor tuyo: no ataca a nadie, solo llama la atencion.
func _pintar_provocacion(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sale: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_PROVOCACION, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.68 else 1.0 - (v - 0.68) / 0.32
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL ESCUDO, delante de ti y temblando por el golpe que le acabas de dar. El temblor se apaga.
	var tiembla: float = maxf(0.0, 1.0 - v / 0.30) * sale
	var d := Vector2(sin(t * 34.0 + g), cos(t * 27.0 + g) * 0.5) * caja * 0.030 * tiembla
	_c.escudos._escudo_cara(b + d, caja * 0.34, col, alfa, sin(g) * 0.10, int(e.get("escudo", -1)),
		int(e.get("elem", 0)), t)
	# LOS ANILLOS del grito, saliendo de ti y quedandose CERCA: cuatro, escalonados y muy achatados.
	for i in 4:
		var k: float = clampf(sale * 0.5 + v * 1.4 - float(i) * 0.15, 0.0, 1.0)
		if k <= 0.0 or k >= 1.0:
			continue
		var rr: float = caja * (0.34 + 0.80 * k)
		_c.piezas_arma._anillo(b, rr, rr * 0.62, Color(f.r, f.g, f.b, 0.6 * alfa * (1.0 - k)),
			maxf(2.0, caja * 0.034 * (1.0 - k * 0.5)))
	# Y LAS MIRADAS QUE ATRAE: tres flechas cortas apuntandote desde fuera. Es lo unico que dice para
	# que sirve esto -- sin ellas es un grito mas, y lo que hace es que le peguen A EL.
	if v <= 0.20:
		return
	var w: float = clampf((v - 0.20) / 0.45, 0.0, 1.0)
	for i in 3:
		var a: float = -PI * 0.5 + (float(i) - 1.0) * 0.85 + sin(g + float(i)) * 0.12
		var u := Vector2(cos(a), sin(a) * 0.7)
		var d0: float = caja * (1.15 - 0.45 * w)
		var punta: Vector2 = b + u * d0
		_c.draw_line(punta + u * caja * 0.26, punta, Color(f.r, f.g, f.b, 0.7 * alfa * w),
			maxf(1.5, caja * 0.022), true)
		var perp := Vector2(-u.y, u.x)
		Poligono.relleno(_c, PackedVector2Array([punta, punta + u * caja * 0.11 + perp * caja * 0.055,
			punta + u * caja * 0.11 - perp * caja * 0.055]),
			Color(f.r, f.g, f.b, 0.85 * alfa * w))


# GUARDIA DE CARNE. "Te abres la guardia a proposito y te plantas." Sobre TI, y es la unica del juego
# que dibuja algo MALO para quien la usa: aguantas el doble y te duele el doble.
#
# Por eso el escudo se APARTA -- baja y se va a un lado -- y en su sitio quedan los pies clavados y
# el pecho al descubierto. Es el espejo del Voto de guardia de la espada larga, que cierra la guardia
# donde esta la abre; si las dos dibujaran una postura firme se leerian igual.
func _pintar_guardia_carne(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var abre: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_GUARDIA_CARNE, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.80 else 1.0 - (v - 0.80) / 0.20
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL ESCUDO SE APARTA: baja y se va al lado, girando. Que se vea IRSE es medio gesto.
	var fuera: Vector2 = Vector2(caja * 0.62 * abre, caja * 0.34 * abre)
	_c.escudos._escudo_cara(b + fuera, caja * 0.28, col, alfa * (1.0 - abre * 0.45), 0.55 * abre,
		int(e.get("escudo", -1)), int(e.get("elem", 0)), t)
	# LOS PIES CLAVADOS: dos cuñas en el suelo, con unas rayas de agarre. "Te plantas".
	var suelo: Vector2 = b + Vector2(0.0, caja * 0.44)
	for i in 2:
		var s: float = float(i) * 2.0 - 1.0
		var x: float = s * caja * 0.18
		var pie := PackedVector2Array([
			suelo + Vector2(x - caja * 0.10, 0.0), suelo + Vector2(x + caja * 0.10, 0.0),
			suelo + Vector2(x + caja * 0.055, -caja * 0.13),
			suelo + Vector2(x - caja * 0.055, -caja * 0.13)])
		Poligono.relleno(_c, pie, Color(f.r, f.g, f.b, 0.35 * alfa * abre))
		var cerr := PackedVector2Array(pie)
		cerr.append(pie[0])
		_c.draw_polyline(cerr, Color(f.r, f.g, f.b, 0.7 * alfa * abre), maxf(1.5, caja * 0.018), true)
		# Las rayas de agarre, saliendo del pie hacia fuera.
		for j in 2:
			var y2: float = -caja * 0.02 - float(j) * caja * 0.05
			_c.draw_line(suelo + Vector2(x + s * caja * 0.11, y2),
				suelo + Vector2(x + s * caja * (0.11 + 0.13 * abre), y2),
				Color(f.r, f.g, f.b, 0.45 * alfa * abre), maxf(1.0, caja * 0.014), true)
	# EL PECHO AL DESCUBIERTO: un arco ABIERTO por arriba, latiendo. Es lo contrario de la cupula
	# cerrada de una postura defensiva -- ahi esta el aviso de que te va a doler el doble.
	var pulso: float = 0.65 + 0.35 * sin(t * 4.5 + g)
	for i in 2:
		var s2: float = float(i) * 2.0 - 1.0
		var rr: float = caja * (0.40 + 0.06 * float(i))
		var arco := PackedVector2Array()
		for j in 7:
			# Media cupula por lado, y con un HUECO en el medio: la guardia no cierra.
			var a: float = -PI * 0.5 + s2 * (0.30 + PI * 0.42 * float(j) / 6.0)
			arco.append(b + Vector2(cos(a) * rr, sin(a) * rr * 0.92))
		_c.draw_polyline(arco, Color(f.r, f.g, f.b, 0.5 * alfa * abre * pulso),
			maxf(1.5, caja * 0.024), true)


# COBERTURA. "Adelantas el escudo lo justo para que quepan otros detras." Sobre CADA UNO DE LOS TUYOS.
#
# CUIDADO CON EL MURO DE ALIADOS de la maza (73): aplica EL MISMO estado (Baluarte) al MISMO grupo, o
# sea que mecanicamente son gemelas y si se dibujaran parecido pareceria un fallo. Se separan por
# QUIEN pone el hierro:
#   MURO_ALIADOS  son VARIAS placas cerrando la formacion -- cada uno arrima la suya
#   COBERTURA     es UN escudo, el tuyo, adelantado, y los demas metiendose detras
# Por eso aqui hay una sola plancha y lo que se mueve son las siluetas que se refugian.
func _pintar_cobertura(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var adelanta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_COBERTURA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.72 else 1.0 - (v - 0.72) / 0.28
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LAS SILUETAS PRIMERO, que van DETRAS: dos figuras que se arriman al centro y se quedan. Se
	# dibujan antes para que el escudo las tape, que es justo lo que cuenta la habilidad.
	var mete: float = clampf(adelanta * 0.5 + v * 1.6, 0.0, 1.0)
	for i in 2:
		var s: float = float(i) * 2.0 - 1.0
		# SE ARRIMAN, PERO ASOMAN. Con el destino en 0.26 acababan enteras detras de la plancha (que
		# mide 0.46) y desaparecian: quedaba un escudo suelto y no se entendia que hubiera nadie
		# refugiado. Media silueta fuera es lo que cuenta la habilidad -- caben, pero justo.
		var x: float = s * caja * lerpf(0.78, 0.44, mete)
		var alto: float = caja * 0.30
		var fig := PackedVector2Array()
		for j in 9:
			var a: float = PI + PI * float(j) / 8.0
			fig.append(b + Vector2(x + cos(a) * caja * 0.13, caja * 0.10 + sin(a) * alto * 0.55))
		fig.append(b + Vector2(x + caja * 0.13, caja * 0.34))
		fig.append(b + Vector2(x - caja * 0.13, caja * 0.34))
		Poligono.relleno(_c, fig, Color(0.16, 0.17, 0.21, 0.85 * alfa))
		var cerr := PackedVector2Array(fig)
		cerr.append(fig[0])
		_c.draw_polyline(cerr, Color(f.r, f.g, f.b, 0.35 * alfa), maxf(1.0, caja * 0.014), true)
	# EL ESCUDO, uno solo y GRANDE, adelantandose hacia el frente (hacia abajo, que es de donde viene
	# lo que hay que parar).
	var p: Vector2 = b + Vector2(0.0, caja * (0.02 + 0.20 * adelanta))
	_c.escudos._escudo_cara(p, caja * 0.46, col, alfa, sin(g) * 0.06, int(e.get("escudo", -1)),
		int(e.get("elem", 0)), t)
	# Y EL HUECO que deja: dos rayas abriendose a los lados por debajo del escudo. "No paras sus
	# golpes, pero les das donde meterse."
	if v <= 0.18:
		return
	var w: float = clampf((v - 0.18) / 0.40, 0.0, 1.0)
	for i in 2:
		var s2: float = float(i) * 2.0 - 1.0
		var y: float = p.y + caja * 0.30
		_c.draw_line(b + Vector2(s2 * caja * 0.22, y), b + Vector2(s2 * caja * (0.22 + 0.34 * w), y),
			Color(f.r, f.g, f.b, 0.5 * alfa * (1.0 - w * 0.4)), maxf(1.5, caja * 0.020), true)


# PURIFICAR. "Le pones la varita encima y esperas a que se le pase todo." Sobre UN aliado, y limpia
# los debuffs ENTEROS (99), no uno como el Viento limpio del baston.
#
# Se separan por eso mismo: el Viento PASA (rachas cruzando, se lleva algo de cada uno) y esto se
# QUEDA (una columna quieta sobre uno solo hasta que sale limpio). Que uno cruce y el otro se pare es
# lo que dice, sin leer nada, cual es el barato y cual el caro.
func _pintar_purificar(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var baja: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_PURIFICAR, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.80 else 1.0 - (v - 0.80) / 0.20
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA COLUMNA: baja desde arriba y se queda puesta, respirando. No se abre ni se cierra -- es una
	# luz sostenida, que es lo que hace un lanzador que espera a que se le pase.
	var an: float = caja * 0.30 * (0.35 + 0.65 * baja)
	var arriba: float = -caja * 0.72
	var abajo: float = caja * 0.46
	var resp: float = 0.88 + 0.12 * sin(t * 3.4 + g)
	for capa in 3:
		var m: float = (1.0 - float(capa) * 0.30) * resp
		var pts := PackedVector2Array([
			b + Vector2(-an * m * 0.72, arriba), b + Vector2(an * m * 0.72, arriba),
			b + Vector2(an * m, abajo), b + Vector2(-an * m, abajo)])
		Poligono.relleno(_c, pts, Color(f.r, f.g, f.b, (0.10 + 0.07 * float(2 - capa)) * alfa))
	# LO QUE SE LE SACA: motas oscuras que SUBEN por la columna y se apagan arriba. Suben y no caen:
	# lo que se va, se va. (En el Viento limpio salen de lado; aqui salen por arriba, que es la otra
	# forma de decir lo mismo sin repetir el dibujo.)
	for i in 7:
		var kk: float = fposmod(baja * 0.4 + v * 1.25 + float(i) * 0.15, 1.0)
		var x: float = sin(g + float(i) * 2.3) * an * 0.62
		var y: float = lerpf(abajo, arriba, kk)
		# Se van aclarando segun suben: salen sucias y se deshacen en luz.
		var c: Color = Color(0.30, 0.26, 0.22).lerp(Color(f.r, f.g, f.b), kk)
		_c.draw_circle(b + Vector2(x, y), maxf(1.0, caja * 0.030 * (1.0 - kk * 0.6)),
			Color(c.r, c.g, c.b, 0.85 * alfa * sin(PI * kk)))
	# Y EL ANILLO a los pies, que es lo que ancla la columna al que la recibe.
	_c.piezas_arma._anillo(b + Vector2(0.0, abajo), an * 1.25 * resp, an * 0.32 * resp,
		Color(f.r, f.g, f.b, 0.55 * alfa * baja), maxf(1.5, caja * 0.024))


# CHISPA VINCULADA. "Un hilo fino de tu varita a la suya. Va goteando por el lo que a ti te sobra."
#
# EL UNICO GESTO DEL JUEGO QUE VIAJA DE TI A UN COMPAÑERO, y por eso es el unico del jugador que NO
# esta en la lista de los que nacen sobre la tarjeta de destino: necesita los dos puntos, el tuyo y
# el suyo, porque lo que se dibuja es justamente el trecho entre los dos.
#
# Lo que se ve es el HILO y lo que baja por el. Ni impacto ni destino: si al llegar reventara algo,
# se leeria como que le has lanzado un hechizo encima.
func _pintar_chispa_vinculada(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var tiende: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_CHISPA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.74 else 1.0 - (v - 0.74) / 0.26
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL HILO. Se tiende de ti a el durante el vuelo y despues se queda. Va COMBADO -- cuelga un poco
	# por su propio peso -- porque una recta entre dos tarjetas se lee como un rayo o como una linea
	# de interfaz, y esto es un hilo.
	var n: int = 15
	var hilo := PackedVector2Array()
	var caida: float = a.distance_to(b) * 0.14
	for i in n:
		var s: float = float(i) / float(n - 1) * tiende
		var p: Vector2 = a.lerp(b, s)
		p.y += sin(PI * s) * caida + sin(t * 2.4 + s * 5.0 + g) * caja * 0.02
		hilo.append(p)
	if hilo.size() >= 2:
		_c.draw_polyline(hilo, Color(f.r, f.g, f.b, 0.30 * alfa), maxf(2.0, caja * 0.030), true)
		_c.draw_polyline(hilo, Color(f.r, f.g, f.b, 0.85 * alfa), maxf(1.0, caja * 0.012), true)
	# LAS GOTAS que bajan por el. Se calculan sobre la MISMA curva que el hilo (no en linea recta) o
	# irian por su cuenta, al lado de la cuerda.
	if tiende < 1.0:
		return
	for i in 4:
		var kk: float = fposmod(v * 1.15 + float(i) * 0.25 + g * 0.1, 1.0)
		var p2: Vector2 = a.lerp(b, kk)
		p2.y += sin(PI * kk) * caida + sin(t * 2.4 + kk * 5.0 + g) * caja * 0.02
		_c.draw_circle(p2, maxf(1.5, caja * 0.030 * (0.6 + 0.4 * sin(PI * kk))),
			Color(f.r, f.g, f.b, 0.9 * alfa))
	# Y los dos extremos encendidos: tu punta y la suya. Es lo que dice que el hilo esta ATADO a algo
	# por los dos lados y no colgando en el aire.
	for p3 in [a, b]:
		_c.draw_circle(p3, maxf(1.5, caja * 0.045 * (0.85 + 0.15 * sin(t * 5.0 + g))),
			Color(f.r, f.g, f.b, 0.55 * alfa))
		_c.draw_circle(p3, maxf(1.0, caja * 0.020), Color(1.0, 0.99, 0.96, 0.9 * alfa))


# EGIDA MENOR. "Un escudo pequeño de luz, pegado a quien lo necesita."
#
# ES EL TERCER BALUARTE DEL JUEGO -- el mismo estado que el Muro de aliados (maza) y la Cobertura
# (escudo) --, asi que hay que separarlo de los dos a la vez. Las tres se distinguen por DE QUE ESTAN
# HECHAS y a cuantos van:
#   MURO_ALIADOS  varias placas de hierro cerrando la formacion, a todo el grupo
#   COBERTURA     una plancha, la tuya, adelantada, a todo el grupo
#   EGIDA_MENOR   un hexagono de LUZ, pequeño, pegado a UNO solo
# Nada de hierro aqui: esto lo pone un mago con una varita, y "no es gran cosa" -- lo dice su propia
# ficha, asi que tiene que verse modesto al lado de los otros dos.
func _pintar_egida_menor(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var monta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_EGIDA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.74 else 1.0 - (v - 0.74) / 0.26
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA PLACA DE LUZ: un hexagono achatado que se monta y se queda flotando delante, latiendo suave.
	# Pequeño a proposito (0.34 de caja, contra el 0.46 de la Cobertura).
	var r: float = caja * 0.34 * (0.45 + 0.55 * monta)
	var pulso: float = 0.85 + 0.15 * sin(t * 3.2 + g)
	var pts := PackedVector2Array()
	for i in 6:
		var ang: float = g * 0.3 + TAU * float(i) / 6.0 - PI * 0.5
		pts.append(b + Vector2(cos(ang) * r * pulso, sin(ang) * r * 0.86 * pulso))
	Poligono.relleno(_c, pts, Color(f.r, f.g, f.b, 0.16 * alfa * pulso))
	var cerr := PackedVector2Array(pts)
	cerr.append(pts[0])
	_c.draw_polyline(cerr, Color(f.r, f.g, f.b, 0.85 * alfa), maxf(2.0, caja * 0.024), true)
	# LAS COSTURAS: los radios del hexagono, flojos. Es lo que lo hace una placa de luz y no un
	# poligono suelto -- y lo que lo emparenta con el Sello y el Foco del baston, que es de donde
	# viene esta arma.
	for i in 6:
		var a2: float = g * 0.3 + TAU * float(i) / 6.0 - PI * 0.5
		_c.draw_line(b, b + Vector2(cos(a2) * r * 0.9 * pulso, sin(a2) * r * 0.86 * 0.9 * pulso),
			Color(f.r, f.g, f.b, 0.25 * alfa), maxf(1.0, caja * 0.012), true)
	# Y EL DESTELLO de cuando termina de montarse, una vez.
	if v <= 0.0 or v > 0.35:
		return
	var brillo: float = sin(PI * clampf(v / 0.35, 0.0, 1.0))
	_c.mordiscos._estrella(b, r * 1.5 * brillo, r * 1.1 * brillo, 0.55,
		Color(f.r, f.g, f.b, 0.5 * alfa * brillo))


# POSTURA DE RODELA. "La rodela no se planta: se mueve contigo." Sobre TI.
#
# HAY QUE SEPARARLA DE EN GUARDIA (43), que es la postura del estoque y hace lo mismo mecanicamente
# (guardia, esquiva, riposte). Se distinguen por CON QUE te cubres:
#   EN_GUARDIA      la HOJA en alto, quieta, y el arco que barre la punta
#   POSTURA_RODELA  la CHAPA, suelta y GIRANDO, y dos arcos cruzados que no se cierran
# El giro es todo el personaje del escudo pequeño: es lo unico del juego que se cubre moviendose.
func _pintar_postura_rodela(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var monta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_RODELA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.70 else 1.0 - (v - 0.70) / 0.30
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA RODELA, PEQUEÑA Y EN MOVIMIENTO: no se queda delante, orbita. El radio de la orbita es corto
	# (0.16) para que se lea como muñeca suelta y no como que se le ha escapado el escudo.
	var giro: float = g + t * 4.2
	var orb: Vector2 = Vector2(cos(giro), sin(giro) * 0.55) * caja * 0.16 * monta
	# 0.26 de caja: por debajo del 0.34 de la Provocacion y muy por debajo del 0.46 de la Cobertura.
	# El tamaño del dibujo tiene que decir cual de los tres escudos llevas antes de leer nada.
	_c.escudos._escudo_cara(b + orb, caja * 0.26, col, alfa, sin(giro) * 0.22,
		int(e.get("escudo", -1)), int(e.get("elem", 0)), t)
	# LOS DOS ARCOS CRUZADOS que deja la chapa al girar. NO se cierran (queda hueco arriba y abajo):
	# esta guardia no tapa, desvia. Van en sentidos opuestos para que se lea el vaiven.
	for i in 2:
		var s: float = 1.0 if i == 0 else -1.0
		var r: float = caja * (0.30 + 0.16 * monta)
		var arco := PackedVector2Array()
		for j in 13:
			var a: float = giro * s * 0.6 + PI * 0.15 + PI * 0.70 * float(j) / 12.0
			arco.append(b + Vector2(cos(a) * r * s, sin(a) * r * 0.80))
		_c.draw_polyline(arco, Color(f.r, f.g, f.b, 0.42 * alfa * monta),
			maxf(1.5, caja * 0.020), true)
	# Y LA RESPUESTA: dos chispas cortas saliendo HACIA FUERA del borde de la chapa. Es lo unico que
	# dice que esta postura DEVUELVE y no solo aguanta -- sin ellas es una guardia mas.
	if v <= 0.15:
		return
	var w: float = clampf((v - 0.15) / 0.45, 0.0, 1.0)
	for i in 2:
		var a2: float = giro + PI * (0.20 + 0.9 * float(i))
		var u := Vector2(cos(a2), sin(a2) * 0.7)
		var p0: Vector2 = b + orb + u * caja * 0.26
		_c.draw_line(p0, p0 + u * caja * 0.30 * w,
			Color(f.r, f.g, f.b, 0.8 * alfa * (1.0 - w)), maxf(1.5, caja * 0.022), true)


# ESCOLTA. "Te pegas a uno de los tuyos y entras detras de cada golpe suyo." Sobre EL ALIADO.
#
# ES LA UNICA DE LAS TRES QUE NO DIBUJA UN ESCUDO, y es a proposito: la Escolta no para nada, hace
# que el otro pegue MAS. Si saliera una chapa se leeria como proteccion, que es justo lo que no es.
# Lo que se dibuja son DOS MARCAS emparejadas -- la suya delante y la tuya justo detras, desfasada --
# y las cinco muescas de las CARGAS, porque va por entradas y no por turnos: el jugador tiene que
# poder contar cuantas le quedan sin abrir nada.
func _pintar_escolta(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var monta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_ESCOLTA, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.72 else 1.0 - (v - 0.72) / 0.28
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LAS DOS PUNTAS, una detras de otra y a la MISMA altura: van juntos, no uno protegiendo al otro.
	# La segunda entra con retraso (el desfase de 0.22) porque eso es literalmente lo que hace la
	# habilidad: entrar DETRAS del que abre el hueco.
	for i in 2:
		var k: float = clampf(monta * 1.4 - float(i) * 0.22, 0.0, 1.0)
		if k <= 0.0:
			continue
		var x: float = caja * (-0.22 + 0.30 * float(i))
		var y: float = caja * (0.30 - 0.42 * k)
		var punta := b + Vector2(x, y)
		var u := Vector2(0.30, -1.0).normalized()
		_c.draw_line(punta - u * caja * 0.26, punta,
			Color(f.r, f.g, f.b, (0.85 if i == 0 else 0.55) * alfa), maxf(1.5, caja * 0.024), true)
		var perp := Vector2(-u.y, u.x)
		Poligono.relleno(_c, PackedVector2Array([punta,
			punta - u * caja * 0.10 + perp * caja * 0.050,
			punta - u * caja * 0.10 - perp * caja * 0.050]),
			Color(f.r, f.g, f.b, (0.9 if i == 0 else 0.6) * alfa))
	# EL LAZO que las une: una linea corta entre las dos bases. Sin esto son dos golpes sueltos.
	_c.draw_line(b + Vector2(-caja * 0.22, caja * 0.34), b + Vector2(caja * 0.08, caja * 0.34),
		Color(f.r, f.g, f.b, 0.40 * alfa * monta), maxf(1.0, caja * 0.014), true)
	# LAS CINCO MUESCAS DE LAS CARGAS. La Escolta va por ENTRADAS (usos: 5), no por turnos, y esa es
	# su rareza: la unica forma de que se entienda es enseñar cinco cosas contables.
	for i in 5:
		var k2: float = clampf(monta * 2.0 - float(i) * 0.12, 0.0, 1.0)
		var px: float = b.x + (float(i) - 2.0) * caja * 0.13
		var py: float = b.y + caja * 0.50
		_c.draw_line(Vector2(px, py), Vector2(px, py - caja * 0.09 * k2),
			Color(f.r, f.g, f.b, 0.65 * alfa * k2), maxf(1.5, caja * 0.020), true)


# MURO. "Te plantas delante de uno de los tuyos y no te mueves." Sobre EL PROTEGIDO (desde el 15/09/2026:
# la torre aparece encima de a quien defiendes, y la flecha que rebota es el golpe que ya no le llega).
#
# EL DIBUJO ES EL OPUESTO EXACTO DE LA RODELA, y esa es toda la idea: donde aquella gira, esta no se
# mueve; donde aquella es pequeña, esta ocupa media tarjeta. Son el mismo objeto en sus dos extremos.
#
# Y HAY QUE SEPARARLO DE LA COBERTURA (98), que es del escudo normal y tambien saca una plancha:
#   COBERTURA      una plancha adelantandose, y siluetas metiendose detras. Reparte Baluarte al grupo
#   MURO_GUARDIAN  una plancha PLANTADA, con los pies clavados y UNA flecha entrando y desviandose
# La diferencia que hay que leer es que aqui los golpes VIENEN, y por eso la flecha es lo ultimo que
# se dibuja: es la unica de las tres que enseña un golpe llegando.
func _pintar_muro_guardian(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var planta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_MURO_GUARDIAN, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.78 else 1.0 - (v - 0.78) / 0.22
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL PASO ADELANTE: la plancha BAJA hasta su sitio y ahi se queda. Con un rebote corto al final
	# -el peso asentandose- que es lo unico que se mueve en todo el dibujo.
	var asienta: float = 1.0 - pow(1.0 - planta, 3.0)
	var golpe_suelo: float = maxf(0.0, sin(PI * clampf((planta - 0.75) / 0.25, 0.0, 1.0))) * 0.04
	var p: Vector2 = b + Vector2(0.0, caja * (-0.18 + 0.30 * asienta + golpe_suelo))
	# 0.52 de caja: MAS GRANDE que la Cobertura (0.46), que es el segundo mas grande. El escudo
	# grande tiene que ocupar mas que ningun otro dibujo de escudo del juego.
	_c.escudos._escudo_cara(p, caja * 0.52, col, alfa, sin(g) * 0.03, int(e.get("escudo", -1)),
		int(e.get("elem", 0)), t)
	# LOS PIES CLAVADOS: dos cuñas cortas bajo la plancha. Es lo que dice "y no te mueves".
	for i in 2:
		var s: float = float(i) * 2.0 - 1.0
		var px: float = b.x + s * caja * 0.30
		var py: float = b.y + caja * 0.56
		_c.draw_line(Vector2(px, py), Vector2(px + s * caja * 0.16, py),
			Color(f.r, f.g, f.b, 0.55 * alfa * asienta), maxf(2.0, caja * 0.026), true)
	# LA FLECHA QUE ENTRA Y SE DESVIA. Es la razon de ser de la habilidad: un golpe que iba a otro
	# llega aqui y rebota. Viene de arriba, en diagonal, y sale despedida al costado.
	if v <= 0.10:
		return
	var w: float = clampf((v - 0.10) / 0.50, 0.0, 1.0)
	var lado: float = 1.0 if sin(g) >= 0.0 else -1.0
	var entra := Vector2(-lado * 0.55, 1.0).normalized()
	var choque: Vector2 = p + Vector2(lado * caja * 0.10, -caja * 0.06)
	# El tramo que TODAVIA viene, acortandose segun se acerca.
	_c.draw_line(choque - entra * caja * (0.95 - 0.55 * w), choque - entra * caja * (0.30 - 0.10 * w),
		Color(f.r, f.g, f.b, 0.75 * alfa * (1.0 - w * 0.5)), maxf(1.5, caja * 0.024), true)
	# Y EL REBOTE: sale hacia el otro lado y hacia arriba, que es como rebota algo en una plancha.
	if w <= 0.25:
		return
	var r2: float = clampf((w - 0.25) / 0.75, 0.0, 1.0)
	var sale := Vector2(lado * 0.85, -0.62).normalized()
	_c.draw_line(choque, choque + sale * caja * 0.55 * r2,
		Color(f.r, f.g, f.b, 0.65 * alfa * (1.0 - r2 * 0.7)), maxf(1.5, caja * 0.020), true)

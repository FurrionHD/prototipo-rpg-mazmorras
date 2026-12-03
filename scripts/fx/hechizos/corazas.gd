# ============================================================
# CORAZAS Y TRUCOS DE BICHO: caparazon, muralla, escudo, telaraña, enrosque, patas, rodada, mirada y latigazo
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# ============================================================
#  PONERSE A CUBIERTO (Caparazon, Muralla, Endurecerse)
# ============================================================
# Los tres son la MISMA mecanica -Fortaleza sobre uno mismo, 0 de daño-, y por eso los tres pasan
# por _fx_adorno en vez de por el reparto de golpes (ver combat.gd). Lo que cambia es la FORMA,
# porque lo que se cubre no es lo mismo: un bicho con coraza, un coloso de piedra y un muñeco de
# arcilla. Con un aura para los tres, las tres habilidades se veian iguales.
#
# El ciclo lo comparten: se cierra encima (0 -> 1 durante el vuelo), aguanta puesto un rato y se
# desvanece. Devuelve [cerrado 0..1, alfa] o [-1, 0] si ya se ha ido.
func _cubrirse(e: Dictionary) -> Array:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var cierra: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
	# Entra con un rebasamiento corto: cae encima y asienta, en vez de aparecer.
	if cierra < 1.0:
		cierra = 1.0 - pow(1.0 - cierra, 2.2)
	var fuera: float = clampf((t - dur) / 0.70, 0.0, 1.0)
	# Aguanta a tope media vida y despues se apaga.
	var alfa: float = 1.0 if fuera < 0.55 else 1.0 - (fuera - 0.55) / 0.45
	if alfa <= 0.0:
		return [-1.0, 0.0]
	return [cierra, alfa]


# CAPARAZON: el escarabajo visto DESDE ARRIBA, cerrandose sobre el bicho.
#
# La primera version era una elipse oscura con rayas finas y quedaba fatal, porque lo que hace que
# una mancha negra se lea como un escarabajo NO son las estrias:
#   1. LA DIVISION pronoto / elitro. Son dos piezas separadas por una junta clara, y el ojo la pilla
#      antes que nada. Con una sola pieza es un huevo, se le pinte lo que se le pinte encima.
#   2. EL CUERNO asomando por delante del pronoto. Es la silueta que lo hace ESE bicho.
#   3. UN BRILLO ANCHO Y BLANDO. Un caparazon es charolado: el reflejo es una mancha grande, no dos
#      lineas -- dos lineas finas se leen como arañazos, que es justo lo contrario de "coraza".
# Las estrias van al final y sirven de poco; el trabajo lo hacen esas tres.
func _pintar_caparazon(e: Dictionary) -> void:
	var r0: Array = _cubrirse(e)
	var k: float = r0[0]
	if k < 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.9, 50.0, 150.0)
	# Baja desde arriba al cerrarse: es una tapa, no algo que crece.
	var c: Vector2 = b + Vector2(0.0, -caja * 0.62 * (1.0 - k))
	var rx: float = caja * 0.42
	# Corta y con cuerpo: es una daga. Larga y fina se leia como un estoque.
	var largo: float = caja * 0.44      # de la junta hacia abajo (el elitro)
	var y0: float = c.y - largo * 0.30  # donde acaba el pronoto y empieza el elitro
	# Negro charolado, pero NO negro puro: sobre una tarjeta oscura desaparecia. Y translucido,
	# porque esto va sobre el nombre y la barra de vida -- mismo criterio que CapaEstado.
	var quitina := Color(0.13, 0.12, 0.15, 0.80 * alfa)
	var canto := Color(0.62, 0.60, 0.58, 0.85 * alfa)

	# --- EL ELITRO: ancho arriba (donde encaja con el pronoto) y en punta redondeada abajo.
	var eli := PackedVector2Array()
	var n := 20
	for i in n + 1:                       # lado derecho, de arriba abajo
		var s: float = float(i) / float(n)
		eli.append(Vector2(c.x + _hw_elitro(s) * rx, y0 + s * largo))
	for i in n + 1:                       # y de vuelta por el izquierdo
		var s2: float = 1.0 - float(i) / float(n)
		eli.append(Vector2(c.x - _hw_elitro(s2) * rx, y0 + s2 * largo))
	Poligono.relleno(_c, eli, quitina)

	# --- EL BRILLO: una mancha ANCHA por el lomo izquierdo, no una raya.
	var luz := PackedVector2Array()
	for i in 13:
		var s3: float = 0.06 + 0.62 * float(i) / 12.0
		luz.append(Vector2(c.x - _hw_elitro(s3) * rx * 0.62, y0 + s3 * largo))
	for i in 13:
		var s4: float = 0.68 - 0.62 * float(i) / 12.0
		luz.append(Vector2(c.x - _hw_elitro(s4) * rx * 0.16, y0 + s4 * largo))
	Poligono.relleno(_c, luz, Color(0.78, 0.80, 0.86, 0.30 * alfa))

	# --- LA COSTURA por el centro y un par de estrias por lado, cortas y pegadas a ella.
	_c.draw_line(Vector2(c.x, y0 + largo * 0.04), Vector2(c.x, y0 + largo * 0.94),
		Color(0.02, 0.02, 0.03, 0.9 * alfa), maxf(1.5, caja * 0.024), true)
	for i in 4:
		var lado: float = -1.0 if i < 2 else 1.0
		var f: float = 0.34 + 0.30 * float(i % 2)
		var pts2 := PackedVector2Array()
		for j in 7:
			var s5: float = 0.10 + 0.76 * float(j) / 6.0
			pts2.append(Vector2(c.x + lado * _hw_elitro(s5) * rx * f, y0 + s5 * largo))
		_c.draw_polyline(pts2, Color(0.05, 0.05, 0.06, 0.5 * alfa), maxf(1.0, caja * 0.009), true)
	_c.draw_polyline(eli, canto, maxf(1.5, caja * 0.016), true)

	# --- EL PRONOTO: la pieza de delante, mas estrecha, con su propio canto. La JUNTA entre las dos
	# piezas es lo que mas dice "escarabajo", asi que se deja ver.
	var ph: float = largo * 0.34
	var pro := PackedVector2Array()
	for i in 13:
		var s6: float = float(i) / 12.0
		# Trapecio de esquinas redondeadas: estrecho arriba y ancho abajo, donde encaja.
		var w: float = rx * (0.55 + 0.42 * s6) * (1.0 - 0.28 * pow(1.0 - s6, 2.6))
		pro.append(Vector2(c.x + w, y0 - ph + s6 * ph))
	for i in 13:
		var s7: float = 1.0 - float(i) / 12.0
		var w2: float = rx * (0.55 + 0.42 * s7) * (1.0 - 0.28 * pow(1.0 - s7, 2.6))
		pro.append(Vector2(c.x - w2, y0 - ph + s7 * ph))
	Poligono.relleno(_c, pro, Color(quitina.r * 1.25, quitina.g * 1.25, quitina.b * 1.25, quitina.a))
	_c.draw_polyline(pro, canto, maxf(1.5, caja * 0.015), true)
	# Su propio reflejo, arriba a la izquierda.
	_c.draw_circle(Vector2(c.x - rx * 0.34, y0 - ph * 0.55), maxf(1.5, caja * 0.05),
		Color(0.78, 0.80, 0.86, 0.28 * alfa))

	# --- EL CUERNO, asomando por delante y curvado hacia arriba. Es la silueta del bicho.
	var base := Vector2(c.x, y0 - ph * 0.92)
	var cu := PackedVector2Array()
	var cd := PackedVector2Array()
	for i in 9:
		var s8: float = float(i) / 8.0
		var p := Vector2(c.x - largo * 0.10 * s8 * s8, base.y - largo * 0.46 * s8)
		var w3: float = rx * 0.13 * (1.0 - pow(s8, 1.5)) + 0.4
		cu.append(p + Vector2(w3, 0.0))
		cd.append(p - Vector2(w3, 0.0))
	for i in range(cd.size() - 1, -1, -1):
		cu.append(cd[i])
	Poligono.relleno(_c, cu, Color(quitina.r * 1.4, quitina.g * 1.4, quitina.b * 1.4, quitina.a))
	_c.draw_polyline(cu, canto, maxf(1.0, caja * 0.012), true)


# El PERFIL del elitro: media anchura (0..1) segun lo que se ha bajado por el (s: 0 arriba, 1 abajo).
# Ancho arriba, donde encaja con el pronoto, y cerrandose en punta REDONDEADA abajo. Con una elipse
# normal el bicho salia con forma de huevo y no de escarabajo.
func _hw_elitro(s: float) -> float:
	return sqrt(maxf(0.0, 1.0 - pow(clampf(s, 0.0, 1.0), 2.6))) * (0.90 + 0.10 * (1.0 - s))


# MURALLA: un muro de LADRILLO que se levanta delante del coloso, hilada a hilada. Lo que lo lee
# como muro es el APAREJO -las hiladas desplazadas media pieza- y la junta oscura entre ellas, no
# el color; con los ladrillos alineados en rejilla parece un azulejo.
func _pintar_muralla(e: Dictionary) -> void:
	var r0: Array = _cubrirse(e)
	var k: float = r0[0]
	if k < 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.95, 50.0, 160.0)
	var ancho: float = caja * 0.96
	var alto: float = caja * 0.92
	var filas: int = 7
	var h: float = alto / float(filas)
	var abajo: float = b.y + alto * 0.5
	var g: float = float(e["semilla"])
	for f in filas:
		# SE LEVANTA de abajo arriba: cada hilada entra cuando le toca.
		var kf: float = clampf((k - float(f) * 0.09) / 0.55, 0.0, 1.0)
		if kf <= 0.0:
			continue
		var y: float = abajo - h * (float(f) + 1.0)
		# APAREJO A SOGA: las impares van desplazadas MEDIA pieza. Es el escalonado lo que lo
		# convierte en muro.
		var w: float = ancho / 3.4
		var off: float = (w * 0.5) if f % 2 == 1 else 0.0
		var x: float = b.x - ancho * 0.5 - w + off
		while x < b.x + ancho * 0.5:
			var x0: float = maxf(x, b.x - ancho * 0.5)
			var x1: float = minf(x + w, b.x + ancho * 0.5)
			if x1 - x0 > 1.0:
				# Cada pieza con su tono: un muro de ladrillos identicos parece papel pintado.
				var tono: float = 0.46 + 0.10 * sin(g + float(f) * 2.7 + x * 0.07)
				var alto_f: float = h * kf
				# TRANSLUCIDO: un muro opaco tapaba la tarjeta entera durante casi un segundo, o sea
				# el nombre y la barra de vida. Se tiene que leer el bicho DETRAS del muro.
				_c.draw_rect(Rect2(x0 + 1.0, y + (h - alto_f) + 1.0, x1 - x0 - 2.0, alto_f - 2.0),
					Color(tono, tono * 0.97, tono * 0.94, 0.70 * alfa))
			x += w
	# La junta se lee sola por el hueco de 2 px entre piezas, pero el muro necesita SOMBRA abajo
	# para no flotar.
	_c.draw_line(Vector2(b.x - ancho * 0.5, abajo), Vector2(b.x + ancho * 0.5, abajo),
		Color(0.05, 0.05, 0.06, 0.75 * alfa), maxf(2.0, caja * 0.03), true)


# ESCUDO (Endurecerse): placas que se cierran sobre el golem. No es un muro delante ni una coraza
# de bicho: es la propia arcilla que se acartona, asi que son PLACAS que encajan unas con otras.
func _pintar_escudo(e: Dictionary) -> void:
	var r0: Array = _cubrirse(e)
	var k: float = r0[0]
	if k < 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.9, 50.0, 150.0)
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var placas: int = 7
	for i in placas:
		var ang: float = g + TAU * float(i) / float(placas)
		# Vienen de FUERA y encajan hacia dentro: se ve el cierre.
		var d: float = caja * (0.62 - 0.16 * k)
		var c: Vector2 = b + Vector2(cos(ang) * d, sin(ang) * d * 0.72)
		var eje := Vector2(cos(ang), sin(ang) * 0.72).normalized()
		var lado := Vector2(-eje.y, eje.x)
		var largo: float = caja * 0.30
		var ancho2: float = caja * 0.19
		var tono: float = 0.55 + 0.12 * sin(g * 1.7 + float(i) * 2.1)
		Poligono.relleno(_c, PackedVector2Array([
			c - eje * largo * 0.35 - lado * ancho2, c - eje * largo * 0.35 + lado * ancho2,
			c + eje * largo * 0.5 + lado * ancho2 * 0.6,
			c + eje * largo * 0.5 - lado * ancho2 * 0.6,
		]), Color(col.r * tono + 0.18, col.g * tono + 0.16, col.b * tono + 0.12, 0.9 * alfa))
	# Y el nucleo endurecido: un halo apretado que dice que lo de dentro se ha vuelto piedra.
	_c.draw_arc(b, caja * 0.40, 0.0, TAU, 26,
		Color(0.85, 0.8, 0.7, 0.35 * alfa * k), maxf(1.5, caja * 0.03), true)


# ============================================================
#  BICHOS (araña, ciempies, escarabajo)
# ============================================================

# TELARAÑA: lo unico de los insectos que VIAJA de verdad -se la lanzan a uno- y por eso llega
# volando y se despliega al tocar. Lo que la lee como red son los RADIOS mas los hilos en espiral
# entre ellos; una maraña de rayas sueltas no dice "red", dice "arañazos".
func _pintar_telarana(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.62, 34.0, 100.0)
	var hilo := Color(0.92, 0.94, 0.90)
	var u: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
	if u < 1.0:
		# EN VUELO va hecha un ovillo: una red abierta cruzando la pantalla parece una cometa.
		var p: Vector2 = a.lerp(b, u * u)
		var r: float = caja * (0.16 + 0.10 * u)
		_c.draw_arc(p, r, 0.0, TAU, 12, Color(hilo.r, hilo.g, hilo.b, 0.75), 2.0, true)
		_c.draw_arc(p, r * 0.55, 0.0, TAU, 10, Color(hilo.r, hilo.g, hilo.b, 0.5), 1.5, true)
		return
	var v: float = clampf((t - dur) / 0.40, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.5 else 1.0 - (v - 0.5) / 0.5
	if alfa <= 0.0:
		return
	# SE DESPLIEGA de golpe y se queda TIRANTE: crece deprisa hasta su tamaño y ahi se planta.
	var k: float = clampf(v / 0.18, 0.0, 1.0)
	var radios: int = 9
	var rr: float = caja * k
	# Los radios, con el largo desigual: una red de verdad no es un abanico perfecto.
	var largos: Array = []
	for i in radios:
		largos.append(rr * (0.78 + 0.22 * absf(sin(g * 1.7 + float(i) * 2.3))))
	for i in radios:
		var ang: float = g + TAU * float(i) / float(radios)
		_c.draw_line(b, b + Vector2(cos(ang), sin(ang) * 0.8) * float(largos[i]),
			Color(hilo.r, hilo.g, hilo.b, 0.55 * alfa), 1.5, true)
	# Y las vueltas en espiral entre radio y radio, que es lo que la convierte en RED.
	for anillo in range(1, 4):
		var f: float = float(anillo) / 3.5
		var pts := PackedVector2Array()
		for i in radios + 1:
			var idx: int = i % radios
			var ang2: float = g + TAU * float(i) / float(radios)
			# Cada tramo cuelga un poco hacia dentro: los hilos no van tensos entre radios.
			pts.append(b + Vector2(cos(ang2), sin(ang2) * 0.8) * float(largos[idx]) * f * 0.94)
		_c.draw_polyline(pts, Color(hilo.r, hilo.g, hilo.b, 0.42 * alfa), 1.5, true)


# ENROSQUE: el ciempies se enrolla alrededor y APRIETA. La clave es que los anillos se CIERREN --
# si se quedaran del mismo tamaño seria un adorno; lo que duele es que encojan.
func _pintar_enrosque(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, 0.40, 0.05)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.62, 34.0, 100.0)
	var claro := Color(minf(1.0, col.r + 0.28), minf(1.0, col.g + 0.22), minf(1.0, col.b + 0.2), 1.0)
	# APRIETA: de 1.15 a 0.62 del tamaño. Ese encogimiento ES la habilidad.
	var apriete: float = 1.15 - 0.53 * clampf(v / 0.45, 0.0, 1.0)
	for i in 3:
		var f: float = 1.0 - float(i) * 0.16
		var y: float = (float(i) - 1.0) * caja * 0.34
		_c.piezas_arma._anillo(b + Vector2(0.0, y), caja * apriete * f, caja * 0.20 * f,
			Color(col.r, col.g, col.b, 0.85 * alfa), maxf(2.5, caja * 0.11))
		# El brillo del lomo, arriba de cada vuelta: le da bulto de cuerpo y no de aro pintado.
		_c.piezas_arma._anillo(b + Vector2(0.0, y - caja * 0.04), caja * apriete * f * 0.97, caja * 0.19 * f,
			Color(claro.r, claro.g, claro.b, 0.35 * alfa), maxf(1.0, caja * 0.035))
	# Y las PATAS agarrando por fuera del anillo del medio: es un ciempies, no una serpiente.
	for i in 14:
		var s: float = float(i) / 13.0 - 0.5
		var x: float = s * caja * apriete * 1.9
		var lado: float = -1.0 if i % 2 == 0 else 1.0
		var base := Vector2(b.x + x, b.y + lado * caja * 0.18)
		_c.draw_line(base, base + Vector2(sin(g + float(i)) * caja * 0.05, lado * caja * 0.16),
			Color(claro.r, claro.g, claro.b, 0.6 * alfa), maxf(1.0, caja * 0.03), true)


# OLEADA DE PATAS: decenas de patas finas recorriendote de arriba abajo. Cada una pincha poco -por
# eso son finas y muchas-, y lo que se lee es la CANTIDAD y el barrido, no cada pinchazo.
func _pintar_patas(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, 0.30, 0.10)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var claro := Color(minf(1.0, col.r + 0.3), minf(1.0, col.g + 0.26), minf(1.0, col.b + 0.2), 1.0)
	# El barrido BAJA por la tarjeta: la franja de patas activas recorre de arriba abajo. El
	# recorrido se queda DENTRO de la caja (-0.48 a 0.48): pasandose, la ultima mitad de las patas
	# salia por debajo de la tarjeta y parecia que pinchaban el suelo.
	var frente: float = -0.48 + 0.96 * v
	for i in 22:
		var s: float = float(i) / 21.0 - 0.5
		# Cada pata entra cuando el frente pasa por su altura, y se apaga detras.
		var y: float = sin(g * 1.3 + float(i) * 1.9) * 0.42
		var d: float = absf(y - frente)
		if d > 0.30:
			continue
		var k: float = 1.0 - d / 0.30
		var lado: float = -1.0 if i % 2 == 0 else 1.0
		var base := Vector2(b.x + s * caja * 1.5, b.y + y * caja)
		# En gancho: un tramo recto y una uña corta al final. Una raya suelta no pincha.
		var pta: Vector2 = base + Vector2(lado * caja * 0.28 * k, caja * 0.19 * k)
		_c.draw_line(base, pta, Color(claro.r, claro.g, claro.b, 0.85 * alfa * k),
			maxf(1.5, caja * 0.032), true)
		_c.draw_line(pta, pta + Vector2(lado * caja * 0.08, -caja * 0.09) * k,
			Color(Mod._TEspadas._HUESO.r, Mod._TEspadas._HUESO.g, Mod._TEspadas._HUESO.b, 0.85 * alfa * k), maxf(1.0, caja * 0.026), true)


# RODADA: el escarabajo se hace una bola y ARROLLA. Es la carga con giro, asi que lo que la separa
# de una embestida normal son las estelas circulares y el polvo saliendo por debajo.
func _pintar_rodada(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, 0.34, 0.06)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	# UNA BOLA ES DEL TAMAÑO DE UNA BOLA. Lo que crece cuando arrolla a varios no es su diametro,
	# es SU RECORRIDO: por eso el radio va CAPADO y lo que sale del ancho del grupo es el trayecto.
	# Sacando el radio de _radio_grupo a secas, un arrollamiento a cuatro pintaba una bola de 500 px
	# quieta en el centro, que no rueda ni arrolla: solo tapa.
	var r: float = clampf(_c.bichos._radio_grupo(e, 0.28, 22.0), 22.0, 46.0)
	var span: float = maxf(float(e["ancho"]) * 0.5 - r, 0.0)
	# CRUZA la fila mientras dura: entra por un lado y sale por el otro.
	var cx: float = b.x + lerpf(-span, span, clampf(v / 0.75, 0.0, 1.0))
	b = Vector2(cx, b.y)
	var claro := Color(minf(1.0, col.r + 0.3), minf(1.0, col.g + 0.28), minf(1.0, col.b + 0.25), 1.0)
	# LA BOLA, con el giro marcado por dentro. El angulo avanza con v: rueda de verdad.
	var giro: float = g + v * 9.0
	_c.draw_circle(b, r, Color(col.r * 0.55 + 0.08, col.g * 0.55 + 0.08, col.b * 0.55 + 0.08,
		0.92 * alfa))
	for i in 4:
		var a2: float = giro + PI * float(i) / 4.0
		_c.draw_line(b - Vector2(cos(a2), sin(a2)) * r * 0.85,
			b + Vector2(cos(a2), sin(a2)) * r * 0.85,
			Color(claro.r, claro.g, claro.b, 0.30 * alfa), maxf(1.5, r * 0.09), true)
	_c.draw_arc(b, r, 0.0, TAU, 26, Color(claro.r, claro.g, claro.b, 0.8 * alfa),
		maxf(2.0, r * 0.10), true)
	# ESTELAS de rotacion: arcos cortos detras, que es lo que dice "esto viene girando".
	for i in 3:
		var off: float = float(i) * 0.55
		var ini: float = giro - 2.4 - off
		_c.draw_arc(b, r * (1.20 + 0.22 * float(i)), ini, ini + 1.1, 12,
			Color(claro.r, claro.g, claro.b, (0.4 - 0.1 * float(i)) * alfa),
			maxf(1.0, r * 0.06), true)
	# Y el polvo que levanta por abajo.
	for i in 6:
		var ang: float = g * 2.1 + TAU * float(i) / 6.0
		_c.draw_circle(b + Vector2(cos(ang) * r * (1.1 + 0.5 * v), absf(sin(ang)) * r * 0.55),
			maxf(1.0, r * 0.10 * (1.0 - v)), Color(claro.r, claro.g, claro.b, 0.3 * alfa))


# MIRADA: se abre un OJO en el que mira y de el sale una onda hasta el objetivo. Lo usan la Mirada
# petrea de la gargola y la Mirada del vacio de la aberracion -- las dos son lo mismo: no te tocan,
# te MIRAN, y el efecto viaja por la vista.
#
# Es de las pocas de bicho que viaja de verdad, asi que NO embiste y SI enciende la tarjeta del que
# mira mientras la onda cruza (queda fuera de _CUERPO_A_CUERPO a proposito).
func _pintar_mirada(e: Dictionary) -> void:
	var a: Vector2 = e["a"]
	var b: Vector2 = e["b"]
	var col: Color = e["col"]
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var caja: float = clampf(float(e["ancho"]) * 0.5, 30.0, 80.0)
	var claro := Color(minf(1.0, col.r + 0.45), minf(1.0, col.g + 0.42), minf(1.0, col.b + 0.5), 1.0)
	var u: float = clampf(t / maxf(dur, 0.01), 0.0, 1.0)
	var v: float = clampf((t - dur) / 0.30, 0.0, 1.0)
	var alfa: float = 1.0 if v <= 0.0 else 1.0 - v * v
	if alfa <= 0.0:
		return
	# EL OJO, en el que mira. Se abre (el parpado sube) y se queda mirando.
	var abre: float = clampf(u / 0.45, 0.0, 1.0) * (1.0 - v * 0.7)
	if abre > 0.02:
		var rx: float = caja * 0.42
		var ry: float = caja * 0.30 * abre
		# La almendra: dos arcos enfrentados. Con una elipse sale un huevo, no un ojo.
		var ojo := PackedVector2Array()
		for i in 15:
			var s: float = float(i) / 14.0 * 2.0 - 1.0
			ojo.append(a + Vector2(s * rx, -ry * (1.0 - s * s)))
		for i in 15:
			var s2: float = 1.0 - float(i) / 14.0 * 2.0
			ojo.append(a + Vector2(s2 * rx, ry * (1.0 - s2 * s2)))
		Poligono.relleno(_c, ojo, Color(0.95, 0.95, 0.92, 0.9 * alfa))
		# El iris mira AL OBJETIVO: se desplaza hacia el, que es lo que lo hace inquietante.
		var haz: Vector2 = (b - a).normalized()
		var iris: Vector2 = a + haz * rx * 0.35
		_c.draw_circle(iris, maxf(2.0, ry * 0.75), Color(col.r * 0.5, col.g * 0.5, col.b * 0.6,
			0.95 * alfa))
		_c.draw_circle(iris, maxf(1.0, ry * 0.34), Color(0.03, 0.02, 0.05, alfa))
		_c.draw_polyline(ojo, Color(0.1, 0.09, 0.12, 0.8 * alfa), maxf(1.0, caja * 0.03), true)
	# LA ONDA que sale del ojo y llega al objetivo: anillos que viajan por el trayecto.
	for i in 3:
		var k: float = u - float(i) * 0.22
		if k <= 0.0 or k >= 1.0:
			continue
		var p: Vector2 = a.lerp(b, k)
		var rr: float = caja * (0.22 + 0.55 * k)
		_c.piezas_arma._anillo(p, rr, rr * 0.82, Color(claro.r, claro.g, claro.b, 0.5 * (1.0 - k) * alfa),
			maxf(1.5, caja * 0.06 * (1.0 - k)))
	# Y al llegar, el objetivo queda envuelto un momento.
	if v > 0.0:
		_c.piezas_arma._anillo(b, caja * (0.75 + 0.5 * v), caja * (0.6 + 0.4 * v),
			Color(claro.r, claro.g, claro.b, 0.45 * alfa), maxf(1.5, caja * 0.07 * (1.0 - v)))


# LATIGAZO: el tentaculo azota desde lejos y lo que se ve es LO QUE DEJA -- los verdugones cruzados
# sobre el golpeado. Se reusa el huso de borde dentado del zarpazo (_surco), que es exactamente la
# forma de una marca de azote: gorda por el medio y en punta por los dos extremos.
#
# La diferencia con el zarpazo es que aqui son POCAS marcas, largas y cruzadas en angulos distintos
# (un latigo no da cuatro surcos paralelos), y va con el tentaculo entrando de fuera.
func _pintar_latigazo(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, 0.32, 0.10)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# EL TENTACULO entrando: una linea gruesa y combada que llega de fuera y se retira. Es lo que
	# dice que el golpe viene de LEJOS, que es la gracia de la habilidad.
	var ent: float = clampf(v / 0.30, 0.0, 1.0)
	if v < 0.55:
		var lado: float = 1.0 if sin(g * 2.3) > 0.0 else -1.0
		var desde := b + Vector2(lado * caja * 2.2, -caja * 0.9)
		var pts := PackedVector2Array()
		for i in 9:
			var s: float = float(i) / 8.0
			var p: Vector2 = desde.lerp(b, s * ent)
			# Combado: un latigo no llega recto.
			p.y += sin(s * PI) * caja * 0.42 * (1.0 - ent * 0.5)
			pts.append(p)
		_c.draw_polyline(pts, Color(col.r * 0.7, col.g * 0.6, col.b * 0.75,
			0.7 * alfa * (1.0 - v / 0.55)), maxf(2.0, caja * 0.07), true)
	# LOS VERDUGONES: dos o tres, largos y CRUZADOS en angulos distintos. Escalonados, para que se
	# lean como varios azotes seguidos y no como una equis dibujada de golpe.
	for i in 3:
		var k: float = clampf((v - float(i) * 0.10) / 0.22, 0.0, 1.0)
		if k <= 0.0:
			continue
		var ang: float = -0.9 + sin(g * 1.9 + float(i) * 2.7) * 1.1
		var dir := Vector2(cos(ang), sin(ang))
		var off: Vector2 = Vector2(-dir.y, dir.x) * (float(i) - 1.0) * caja * 0.22
		var largo: float = caja * 1.5 * (0.82 + 0.18 * absf(sin(g + float(i))))
		# Se traza de una punta a la otra, como el zarpazo: un latigo pasa, no aparece.
		var eje: Vector2 = b + off - dir * largo * 0.5
		# En CARNE VIVA, no en hueso: esto no te abre como una garra, te levanta la piel.
		_c.bestias._surco(eje + dir * largo * k * 0.5, dir, largo * k, caja * 0.075, g + float(i) * 5.1,
			alfa, Color(0.82, 0.22, 0.20))

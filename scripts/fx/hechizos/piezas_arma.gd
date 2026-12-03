# ============================================================
# PIEZAS DE ARMA: hojas, tajos, el metal con su elemento (las usan los temas de cada arma)
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


func _anillo(c: Vector2, rx: float, ry: float, col: Color, grosor: float) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var ang: float = TAU * float(i) / 32.0
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
	_c.draw_polyline(pts, col, grosor, true)


# ============================================================
#  EL ELEMENTO SOBRE EL METAL
# ============================================================
# LA IMBUICION NO ES UN TINTE, ES ALGO QUE PASA ENCIMA DEL ARMA. Durante mucho tiempo llevar fuego,
# agua o rayo consistia en que el borde de la hoja o del escudo salia de otro color, y eso se veia
# exactamente igual de flojo con los cuatro: "un borde de color y ya". La regla que ya estaba escrita
# para los trazos (EL ELEMENTO ES UN COMPORTAMIENTO, ver _tajo) no habia llegado al metal.
#
# Esto viste una silueta YA DIBUJADA: se le pasa su contorno cerrado y le pone encima lo que haga el
# elemento. Lo usan los cuatro sitios que pintan metal -- _hoja, _hoja_tumbada, _escudo_cara y
# _cabeza_martillo --, con lo que cubre de una vez el arma en la mano, todas las estocadas y los
# siete gestos de escudo.
#
# EL VENENO TAMBIEN CUENTA, aunque no sea un elemento sino un estado: no llega por 'elem' (ver
# _color_golpe), asi que se reconoce por descarte -- sin elemento pero con el color cambiado. Antes
# se quedaba "verde y limpio" a proposito; ahora chorrea como los demas, que es lo unico que hace que
# se note que la daga lleva algo encima.
#
# 'esc' es el tamaño de referencia de la pieza (media anchura, radio del escudo...): de ahi salen
# todos los tamaños, para que una daga y una torre no lleven las mismas llamas.
func _elemento_en_metal(contorno: PackedVector2Array, elem: int, col: Color, alfa: float,
		t: float, sem: float, esc: float) -> void:
	if contorno.size() < 3 or alfa <= 0.02 or esc < 2.0:
		return
	var f: Color = _filo_col(col)
	var n: int = contorno.size()
	# El centro de la pieza: hace falta para saber que es "hacia fuera" y que es "el borde de abajo".
	var cen := Vector2.ZERO
	for q in contorno:
		cen += q
	cen /= float(n)

	match elem:
		Elementos.Elemento.FUEGO:
			# LENGUAS SUELTAS, NO UN CONTORNO. El primer intento fue un poligono desplazado que
			# abrazaba la silueta, y eso se lee SIEMPRE como un borde de color por muy grueso que sea
			# -- que es justo la queja que habia. El fuego se lee por lo irregular: lenguas separadas,
			# de largos muy distintos, con HUECOS entre ellas y sobresaliendo de verdad.
			var brasa := Color(1.0, 0.42, 0.10)
			for i in range(0, n, 2):
				var p: Vector2 = contorno[i]
				var nr: Vector2 = (p - cen).normalized()
				if nr.length() < 0.01:
					continue
				var lat := Vector2(-nr.y, nr.x)
				# Largos MUY desiguales (0.3 a 1.6) y cada una con su fase: si van parejas parece que
				# la pieza late en vez de arder.
				var fase: float = t * 7.0 + float(i) * 1.7 + sem
				var lg: float = esc * (0.30 + 1.30 * absf(sin(fase)) * (0.45 + 0.55 * absf(sin(sem + float(i)))))
				# La lengua se tuerce: la punta se va de lado y el fuego sube.
				var punta: Vector2 = p + nr * lg + lat * sin(fase * 1.6) * esc * 0.35 					- Vector2(0.0, lg * 0.35)
				var med: Vector2 = p + nr * lg * 0.45 + lat * sin(fase) * esc * 0.18
				var an: float = esc * 0.42
				Poligono.relleno(_c, PackedVector2Array([p + lat * an, med + lat * an * 0.45,
					punta, med - lat * an * 0.45, p - lat * an]),
					Color(brasa.r, brasa.g, brasa.b, 0.55 * alfa))
				# El corazon de la llama, mas corto y mas claro: es lo que le da temperatura.
				Poligono.relleno(_c, PackedVector2Array([p + lat * an * 0.5,
					med.lerp(punta, 0.25), p - lat * an * 0.5]),
					Color(1.0, 0.86, 0.45, 0.65 * alfa))
			# Y las CHISPAS, que son lo unico que se despega de la pieza.
			for i in 5:
				var q2: Vector2 = contorno[(i * 3) % n]
				var sub: float = fposmod(t * 1.7 + float(i) * 0.31 + sem * 0.1, 1.0)
				_c.draw_circle(q2 + Vector2(sin(sem + float(i) * 2.3) * esc * 0.5, -esc * 2.0 * sub),
					maxf(1.0, esc * 0.16 * (1.0 - sub)),
					Color(1.0, 0.74, 0.32, 0.9 * alfa * (1.0 - sub)))
		Elementos.Elemento.AGUA:
			# LA PELICULA: la misma silueta translucida. Sutil a proposito -- lo que se ve del agua es
			# lo que CAE, no un tinte azul encima del metal.
			Poligono.relleno(_c, contorno, Color(0.35, 0.68, 1.0, 0.20 * alfa))
			# LOS REGUEROS: hilos que resbalan por la cara hacia abajo, desde arriba. Es lo que dice
			# que la pieza esta chorreando y no simplemente pintada de azul.
			for i in 3:
				var arr: Vector2 = cen + Vector2((float(i) - 1.0) * esc * 0.7, -esc * 0.8)
				var lgr: float = esc * (1.0 + 0.8 * absf(sin(t * 1.1 + float(i) + sem)))
				var reg := PackedVector2Array()
				for j in 5:
					var u: float = float(j) / 4.0
					reg.append(arr + Vector2(sin(t * 1.4 + u * 3.0 + float(i) + sem) * esc * 0.14,
						lgr * u))
				_c.draw_polyline(reg, Color(0.55, 0.82, 1.0, 0.40 * alfa), maxf(1.0, esc * 0.14), true)
			# Y LAS GOTAS que se sueltan del borde de abajo. GORDAS y pocas: muchas y pequeñas se
			# leian como ruido.
			var puestas: int = 0
			for i in n:
				if puestas >= 4:
					break
				var q3: Vector2 = contorno[i]
				if q3.y < cen.y + esc * 0.20:
					continue
				puestas += 1
				var cae: float = fposmod(t * 1.15 + float(i) * 0.29 + sem * 0.1, 1.0)
				var d: Vector2 = q3 + Vector2(0.0, esc * 2.2 * cae * cae)
				_c.draw_line(q3, d, Color(0.45, 0.75, 1.0, 0.30 * alfa * (1.0 - cae)),
					maxf(1.0, esc * 0.10), true)
				_c.draw_circle(d, maxf(1.5, esc * 0.26 * (1.0 - cae * 0.45)),
					Color(0.58, 0.85, 1.0, 0.95 * alfa * (1.0 - cae * 0.6)))
		Elementos.Elemento.RAYO:
			# EL RAYO SALTA, NO BORDEA. Tambien empezo pegado al contorno y salia -- otra vez -- un
			# borde de color. Un arco electrico va de un punto del metal a OTRO por fuera, cortando el
			# aire, y encima parpadea a tirones.
			var brillo: float = 0.35 + 0.65 * pow(absf(sin(t * 23.0 + sem)), 0.6)
			for k in 3:
				var i0: int = int(fposmod(sem * 3.1 + float(k) * 2.7 + t * 3.0, float(n)))
				var i1: int = (i0 + 3 + k) % n
				var a0: Vector2 = contorno[i0]
				var a1: Vector2 = contorno[i1]
				# El arco se abomba HACIA FUERA de la pieza y se quiebra por el camino.
				var med2: Vector2 = a0.lerp(a1, 0.5)
				var fuera: Vector2 = (med2 - cen).normalized() * esc * (0.9 + 0.7 * absf(sin(sem + float(k))))
				var arco := PackedVector2Array()
				for j in 6:
					var u2: float = float(j) / 5.0
					var base: Vector2 = a0.lerp(a1, u2) + fuera * sin(PI * u2)
					arco.append(base + Vector2(sin(t * 41.0 + float(j) * 2.3 + float(k)),
						cos(t * 37.0 + float(j) * 1.9)) * esc * 0.22 * sin(PI * u2))
				_c.draw_polyline(arco, Color(f.r, f.g, f.b, 0.65 * alfa * brillo),
					maxf(1.5, esc * 0.20), true)
				_c.draw_polyline(arco, Color(1.0, 0.99, 0.92, 0.9 * alfa * brillo),
					maxf(1.0, esc * 0.08), true)
			# Y un chisporroteo pegado al metal, que es lo que ata los arcos a la pieza.
			for i in 4:
				var q4: Vector2 = contorno[(i * 4 + int(t * 9.0)) % n]
				_c.draw_circle(q4, maxf(1.0, esc * 0.13 * brillo),
					Color(1.0, 1.0, 0.94, 0.8 * alfa * brillo))
		_:
			# SIN ELEMENTO. Con el acero no se pinta nada; si el color ha cambiado es un ESTADO -- hoy
			# solo el veneno -- y ese CHORREA.
			if not _imbuido(col):
				return
			# LA CAPA QUE LO CUBRE. FLOJA de verdad (0.18): a 0.30 el escudo y la hoja salian verdes
			# macizos y desaparecia el metal de debajo -- volvia a ser un tinte, que es lo que se
			# estaba quitando. Lo que tiene que verse del veneno son los CHURRETONES.
			Poligono.relleno(_c, contorno, Color(col.r, col.g, col.b, 0.18 * alfa))
			var hechas: int = 0
			for i in n:
				if hechas >= 4:
					break
				var q5: Vector2 = contorno[i]
				if q5.y < cen.y + esc * 0.15:
					continue
				hechas += 1
				# ESPESO: baja DESPACIO (0.45) y la gota ENGORDA en la punta. Eso es lo que separa el
				# veneno del agua, que cae ligera y se suelta enseguida.
				var baja: float = fposmod(t * 0.45 + float(i) * 0.23 + sem * 0.1, 1.0)
				var d2: Vector2 = q5 + Vector2(sin(sem + float(i)) * esc * 0.10, esc * 1.9 * baja)
				_c.draw_line(q5, d2, Color(col.r, col.g, col.b, 0.8 * alfa),
					maxf(1.5, esc * 0.20 * (1.0 - baja * 0.35)), true)
				_c.draw_circle(d2, maxf(1.5, esc * 0.30 * (0.40 + 0.60 * baja)),
					Color(col.r, col.g, col.b, 0.95 * alfa))


# ¿Lleva veneno/fuego encima, o es acero pelado? Cuando NO hay imbuicion el filo se pinta de un
# blanco frio en vez de "gris sobre gris", que no se veia.
#
# Se compara con el gris EXACTO que manda combat.gd. Antes se adivinaba por lo saturado que fuera el
# color y ese mismo gris se colaba como imbuido por un error de coma flotante (ver CombatFX.ACERO):
# el resultado era que la Puñalada sin imbuir destellaba en gris.
func _imbuido(col: Color) -> bool:
	var a: Color = CombatFX.ACERO
	return absf(col.r - a.r) > 0.02 or absf(col.g - a.g) > 0.02 or absf(col.b - a.b) > 0.02


# El color del FILO: el de la imbuicion si la hay, y si no un blanco frio de reflejo.
func _filo_col(col: Color) -> Color:
	return col if _imbuido(col) else Color(0.93, 0.97, 1.0)


# UNA HOJA. Un huso afilado por un extremo y romo por el otro (el mango), en acero, con el filo
# marcado a un lado. 'dir' es hacia donde APUNTA la punta.
#
# Es el ladrillo del que salen todos los cortes: cambiando largo/ancho/curva se pasa de una daga a
# un mandoble sin escribir otro painter.
func _hoja(p: Vector2, dir: Vector2, largo: float, ancho: float, col: Color, alfa: float,
		curva: float = 0.0, elem: int = 0, t: float = 0.0) -> void:
	var lado := Vector2(-dir.y, dir.x)
	var n: int = 10
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for i in n + 1:
		var s: float = float(i) / float(n)       # 0 = punta, 1 = mango
		# El perfil: afilado del todo en la punta y con cuerpo en el resto. El pow bajo mantiene
		# ancha la parte de atras, que es lo que hace que se lea como una hoja y no como una aguja.
		var w: float = ancho * pow(s, 0.55) * (1.0 - 0.25 * s)
		w = maxf(w, ancho * 0.04)
		# La curva desplaza el lomo: con 0 sale recta (estoque, daga), con mas sale de sable.
		var desvio: float = curva * largo * s * s * 0.5
		var eje: Vector2 = p + dir * (-largo * s) + lado * desvio
		izq.append(eje + lado * w)
		der.append(eje - lado * w)
	var pts := PackedVector2Array()
	pts.append_array(izq)
	for i in range(der.size() - 1, -1, -1):
		pts.append(der[i])
	Poligono.relleno(_c, pts, Color(Mod._TMartillo._ACERO.r, Mod._TMartillo._ACERO.g, Mod._TMartillo._ACERO.b, alfa))
	# EL CONTORNO OSCURO ES LO QUE LA HACE VERSE. Sin el, la hoja es acero claro encima de una estela
	# clara y las dos se funden en una cinta: no se distinguia el arma del rastro que deja.
	var cerrado := PackedVector2Array(pts)
	cerrado.append(pts[0])
	_c.draw_polyline(cerrado, Color(Mod._TMartillo._ENCIA.r, Mod._TMartillo._ENCIA.g, Mod._TMartillo._ENCIA.b, 0.75 * alfa),
		maxf(1.0, ancho * 0.24), true)
	# EL FILO, por un solo lado: es la linea que lleva el color de la imbuicion.
	var f: Color = _filo_col(col)
	_c.draw_polyline(izq, Color(f.r, f.g, f.b, alfa), maxf(1.5, ancho * 0.34), true)
	# Y el lomo, mas oscuro que la hoja, que es lo que le da grosor.
	_c.draw_polyline(der, Color(Mod._TMartillo._ACERO_OSCURO.r, Mod._TMartillo._ACERO_OSCURO.g, Mod._TMartillo._ACERO_OSCURO.b, 0.9 * alfa),
		maxf(1.0, ancho * 0.26), true)
	# Y LO QUE LLEVE ENCIMA. Aqui es donde la imbuicion deja de ser "el filo de otro color" y pasa a
	# arder, chorrear o chisporrotear sobre la hoja (ver _elemento_en_metal).
	_elemento_en_metal(pts, elem, col, alfa, t, largo * 0.31 + ancho, ancho * 0.90)


# EL TRAZO de un tajo: la cinta que deja el filo al CRUZAR. Va de un lado al otro pasando por el
# centro de la tarjeta, y va CASI RECTA.
#
# La comba empezo siendo generosa ("el arco que describe el brazo") y estaba mal: nadie corta a
# traves de algo describiendo una curva. El brazo gira, pero el filo que ATRAVIESA entra y sale por
# una linea. Ahora las combas son de 0.03-0.07, lo justo para que el trazo no sea una regla, y la
# unica caida recta del todo es la del Tajo del verdugo, que baja a plomo.
#
# ESTO ES TODO LO QUE SE DIBUJA DE UN CORTE: ni la hoja, ni una marca de herida aparte. Solo el
# trazo. Se probaron las dos y las dos sobran: la hoja parece un objeto flotando y la marca, una
# raya extra pegada al lado que no pinta nada.
# (mas abajo, lo de la hoja)  La hoja NO se pinta. Se intento -- primero apuntando
# hacia donde iba el trazo y despues de canto -- y las dos veces se veia raro: un arma entera
# suspendida a mitad de un arco no se lee como un tajo, se lee como un objeto flotando, y encima
# competia con la propia cinta (las dos son claras y curvas). Lo que cuenta un corte es POR DONDE HA
# PASADO EL FILO. La hoja solo se dibuja donde el arma esta QUIETA y es la protagonista: untando el
# veneno, en la postura de guardia o clavada al final de una estocada.
#
# EMPEZO SIENDO UN ARCO ALREDEDOR del objetivo (centro + radio), y estaba mal: el trazo orbitaba por
# fuera de la tarjeta en vez de atravesarla, asi que el corte se veia AL LADO del bicho y no encima.
# Un tajo cruza; lo que orbita es una honda.
#
# 'k' es cuanto lleva recorrido (0..1): la cabeza va en k y la cola se queda atras.
#
# Devuelve [cabeza, tangente, NORMAL]. La normal es la que hay que darle a _hoja: una espada que
# BARRE va de canto -- la punta apunta hacia AFUERA del arco y lo que avanza es el filo. Poniendola
# en la tangente (o sea apuntando hacia donde va) parecia una lanza volando de lado, y era justo lo
# que hacia que los tajos se vieran raros: el dibujo iba en una direccion y el movimiento en otra.
func _tajo(centro: Vector2, ang: float, largo: float, comba: float, k: float,
		col: Color, alfa: float, grosor: float, elem: int = 0, sem: float = 0.0) -> Array:
	var dir := Vector2(cos(ang), sin(ang))
	var lado := Vector2(-dir.y, dir.x)
	var a: Vector2 = centro - dir * largo * 0.5
	var b: Vector2 = centro + dir * largo * 0.5
	# El punto de control saca la curva de la recta: es lo que convierte el corte en un arco de brazo.
	var ctrl: Vector2 = centro + lado * comba * largo
	# EL ELEMENTO NO ES UN COLOR, ES UN COMPORTAMIENTO. Teñir el mismo trazo de naranja, azul o
	# amarillo no colaba: no parecia ni fuego ni agua ni rayo, parecia el mismo tajo de tres colores.
	# El rayo se QUIEBRA y parpadea, el fuego ONDEA y suelta chispas, el agua GOTEA.
	var es_rayo: bool = elem == Elementos.Elemento.RAYO
	var es_fuego: bool = elem == Elementos.Elemento.FUEGO
	var es_agua: bool = elem == Elementos.Elemento.AGUA
	var n: int = 26 if es_rayo else 14
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	var eje := PackedVector2Array()
	var cabeza: Vector2 = a
	var tang: Vector2 = dir
	var kk: float = maxf(k, 0.001)
	for i in n + 1:
		var s: float = float(i) / float(n) * kk
		var p: Vector2 = _bez(a, ctrl, b, s)
		var t2: Vector2 = (_bez(a, ctrl, b, minf(s + 0.02, 1.0)) - p)
		var d2: Vector2 = t2.normalized() if t2.length() > 0.01 else dir
		var l2 := Vector2(-d2.y, d2.x)
		# EL RAYO NO VA RECTO: el eje se quiebra a un lado y a otro, con los extremos clavados (si no,
		# el trazo se despegaria del arma y del objetivo).
		if es_rayo:
			var borde: float = sin(PI * clampf(float(i) / float(n), 0.0, 1.0))
			var q: float = sin(sem + float(i) * 2.7) * 0.6 + sin(sem * 1.7 + float(i) * 5.3) * 0.4
			p += l2 * q * grosor * 1.9 * borde
		# La cinta es GORDA en la cabeza y se afila hacia la cola: lo viejo del trazo ya se borra.
		var w: float = grosor * pow(float(i) / float(n), 1.1)
		# El FUEGO ondea por el borde de fuera, como una llama tumbada.
		if es_fuego:
			w *= 1.0 + 0.45 * sin(sem * 2.1 + float(i) * 1.9)
		# El AGUA tambien, pero suave y redondeado: es una lamina de liquido, no una llama.
		elif es_agua:
			w *= 1.0 + 0.22 * sin(sem * 1.3 + float(i) * 1.1)
		izq.append(p + l2 * w)
		der.append(p - l2 * w)
		eje.append(p)
		cabeza = p
		tang = d2
	if k > 0.02:
		var pts := PackedVector2Array()
		pts.append_array(izq)
		for i in range(der.size() - 1, -1, -1):
			pts.append(der[i])
		var f: Color = _filo_col(col)
		# El RAYO PARPADEA: no se apaga suave, va a tirones.
		var a2: float = alfa
		if es_rayo:
			a2 *= 0.55 + 0.45 * absf(sin(sem * 9.0 + k * 22.0))
		# El relleno va FLOJO: es aire cortado, no un objeto.
		Poligono.relleno(_c, pts, Color(f.r, f.g, f.b, 0.26 * a2))
		# El canto, mas vivo y fino: es por donde ha pasado el filo.
		_c.draw_polyline(izq, Color(f.r, f.g, f.b, 0.9 * a2), maxf(1.5, grosor * 0.38), true)
		if es_rayo:
			# El nucleo blanco del rayo, por el eje, y unas ramitas que saltan de el.
			_c.draw_polyline(eje, Color(1.0, 0.99, 0.92, 0.9 * a2), maxf(1.5, grosor * 0.25), true)
			for i in range(2, eje.size() - 1, 5):
				var u := Vector2(cos(sem + float(i)), sin(sem * 1.3 + float(i)))
				_c.draw_line(eje[i], eje[i] + u * grosor * 2.6,
					Color(f.r, f.g, f.b, 0.7 * a2), maxf(1.0, grosor * 0.18), true)
		elif es_fuego:
			# CHISPAS saltando del filo hacia arriba, que es lo que dice fuego y no naranja.
			for i in range(1, eje.size(), 3):
				var sube: float = grosor * (1.2 + 2.4 * absf(sin(sem * 3.1 + float(i))))
				var p2: Vector2 = eje[i] + Vector2(sin(sem + float(i) * 2.3) * grosor * 0.8, -sube)
				_c.draw_circle(p2, maxf(1.0, grosor * 0.22 * (1.0 - float(i) / float(eje.size()))),
					Color(1.0, 0.72 + 0.2 * absf(sin(sem + float(i))), 0.30, 0.85 * alfa))
		elif es_agua:
			# GOTAS que se desprenden y caen del trazo. Van cada DOS puntos y gordas: con menos y mas
			# pequeñas era un trazo azul con dos motas, y no se leia el agua.
			for i in range(1, eje.size(), 2):
				var cae: float = grosor * (0.9 + 3.4 * absf(sin(sem * 2.7 + float(i))))
				var p3: Vector2 = eje[i] + Vector2(sin(sem + float(i)) * grosor * 0.6, cae)
				var r3: float = maxf(1.5, grosor * 0.34 * (0.45 + 0.55 * float(i) / float(eje.size())))
				_c.draw_circle(p3, r3, Color(f.r, f.g, minf(1.0, f.b + 0.15), 0.85 * alfa))
				# Y el hilillo por el que resbala, que es lo que la ata al corte.
				_c.draw_line(eje[i], p3, Color(f.r, f.g, minf(1.0, f.b + 0.15), 0.45 * alfa),
					maxf(1.0, grosor * 0.10), true)
	# La normal apunta al lado de la COMBA, que es hacia donde se abre el arco.
	var signo: float = 1.0 if comba >= 0.0 else -1.0
	return [cabeza, tang, tang.rotated(PI * 0.5 * signo)]


# Bezier cuadratica. Godot trae la cubica en Vector2.bezier_interpolate, pero para una comba simple
# la cuadratica es la que se controla con UN solo punto, que es justo lo que se quiere aqui.
func _bez(a: Vector2, c: Vector2, b: Vector2, s: float) -> Vector2:
	var u: float = 1.0 - s
	return a * (u * u) + c * (2.0 * u * s) + b * (s * s)

# ============================================================
# DAGA: corte, puñalada, filo imbuido y desvanecer
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# CORTE DE DAGA. Un tajo corto y rapido: la hoja barre un arco pequeño y deja su estela, y donde ha
# pasado queda el corte abierto. Lo usan el basico y la Rafaga (con la coleta mas corta: son dos
# tajos seguidos y con la larga se pisaban).
#
# El angulo sale de la SEMILLA, asi que dos cortes seguidos caen cruzados sin tener que dibujar la X
# a mano -- y en dual, cada mano trae el suyo.
func _pintar_daga_corte(e: Dictionary) -> void:
	var rapido: bool = int(e["estilo"]) == CombatFX.Estilo.DAGA_RAFAGA
	var coleta: float = 0.20 if rapido else 0.24
	var r0: Array = _c.bestias._golpe_cuerpo(e, coleta, 0.10)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Diagonal con hasta medio radian de desvio, y a veces del otro lado: un picaro no repite el
	# mismo tajo dos veces.
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = (-PI * 0.30 + sin(g * 3.3) * 0.35) * sentido
	# El tajo CRUZA la tarjeta entera y se sale un poco por los lados: un corte que se queda dentro
	# del recuadro parece un rasguño.
	var largo: float = caja * (1.25 if rapido else 1.45)
	# 0.05 como el resto: un corte que atraviesa va recto. Esta se quedo en 0.20 cuando se
	# enderezaron los demas porque la comba iba en una VARIABLE y el barrido buscaba numeros sueltos.
	var comba: float = 0.05 * sentido
	# Entra de golpe y frena: 1-(1-v)^2 pone casi todo el recorrido al principio, que es como pasa
	# una hoja de verdad -- rapidisima al cruzar y lenta al rematar.
	var k: float = 1.0 - pow(1.0 - v, 2.0)
	_c.piezas_arma._tajo(b, ang, largo, comba, k, col, alfa, caja * 0.075, int(e.get("elem", 0)), float(e["semilla"]))
	# EL CORTE que queda en la carne, cuando ya ha pasado la hoja. Dos lineas finas (labio y sombra)
	# y no el huso dentado del zarpazo: una daga deja un tajo limpio, y con el dentado parecia una
	# pluma pegada encima.


# PUÑALADA. NO es un corte: la hoja se arma atras, entra RECTA y se hunde hasta el mango. Por eso no
# tiene estela de arco -- lo que se ve es el retroceso, el pinchazo y la hoja clavada.
func _pintar_punalada(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Entra desde abajo-fuera, con el angulo desviado por la semilla.
	var ang: float = -PI * 0.5 + sin(g * 2.9) * 0.7
	var dir := Vector2(cos(ang), sin(ang))
	var b: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.10
	# Corta y con cuerpo: es una daga. Larga y fina se leia como un estoque.
	var largo: float = caja * 0.44
	if t < dur:
		# ARMANDO: la hoja espera echada atras, temblando. Este instante es lo que la separa de un
		# tajo cualquiera -- se ve que va apuntada.
		var w: float = clampf(t / dur, 0.0, 1.0)
		var atras: float = caja * (0.75 - 0.15 * w) + sin(t * 40.0) * caja * 0.02
		_c.piezas_arma._hoja(b - dir * atras, dir, largo, caja * 0.085, col, 0.55 + 0.45 * w, 0.0,
			int(e.get("elem", 0)), t)
		return
	var v: float = clampf((t - dur) / 0.34, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.62 else 1.0 - (v - 0.62) / 0.38
	if alfa <= 0.0:
		return
	# LA ENTRADA: de golpe y hasta el fondo en el primer tercio.
	var k: float = clampf(v / 0.30, 0.0, 1.0)
	var hundido: float = 1.0 - pow(1.0 - k, 3.0)
	var punta: Vector2 = b - dir * caja * 0.60 * (1.0 - hundido) + dir * caja * 0.28 * hundido
	_c.piezas_arma._hoja(punta, dir, largo, caja * 0.085, col, alfa, 0.0, int(e.get("elem", 0)), t)
	# EL PINCHAZO donde entra. Una puñalada no abre un tajo: hace un AGUJERO, asi que va un ovalo
	# oscuro con el borde del color y nada mas. Antes era el huso dentado del zarpazo y a tamaño real
	# parecia una oruga pegada a la punta -- ese dentado es para algo que te ARRASTRA, no para algo
	# que entra limpio.
	if k > 0.5:
		var w2: float = (k - 0.5) / 0.5
		var f: Color = _c.piezas_arma._filo_col(col)
		# EL DESTELLO. Esta habilidad es la jugada gorda de la daga y tiene que lucir como tal, no
		# quedarse en un agujerito. El color lo pone lo que lleve el arma: SANGRE a pelo, y el de la
		# imbuicion cuando la hay -- verde con veneno, naranja con fuego.
		# Sin imbuicion, ROJO VIVO y no el _SANGRE del catalogo: ese es un granate oscuro pensado para
		# pintarse SOBRE algo (la linea de una herida), y como fogonazo sobre el fondo oscuro de la
		# pelea no se veia -- solo quedaba el nucleo blanco y parecia un destello gris.
		var fuera: Color = col if _c.piezas_arma._imbuido(col) else Color(0.95, 0.22, 0.16)
		var dentro: Color = Color(minf(1.0, fuera.r + 0.35), minf(1.0, fuera.g + 0.30),
			minf(1.0, fuera.b + 0.25))
		# Estalla EN LA PUNTA, no en el centro de la tarjeta: es el fogonazo de la hoja entrando.
		# 'mordida_c' es el campo que _destello ya mira para eso (lo usan las dentelladas).
		e["mordida_c"] = punta
		# EL RELOJ DEL DESTELLO ES 'v', NO 'w2'. w2 sale de la profundidad de la hoja, que se satura a
		# 1 en cuanto se hunde (v > 0.30) y ahi se queda: le llegaba siempre el final de la curva, o
		# sea el fogonazo ya apagado, y no se veia mas que una crucecita suelta. Con 'v' entra por el
		# 0.14 -- el pico de _destello -- justo al hundirse y se va apagando durante todo el resto.
		_c.mordiscos._destello(e, 0.14 + v * 0.60, fuera, dentro, 0.95)
		var lado := Vector2(-dir.y, dir.x)
		var rx: float = caja * 0.075 * w2
		var pts := PackedVector2Array()
		for i in 12:
			var ang2: float = TAU * float(i) / 12.0
			# Alargado en la direccion de entrada: por ahi ha metido la hoja.
			pts.append(punta + lado * cos(ang2) * rx + dir * sin(ang2) * rx * 1.7)
		Poligono.relleno(_c, pts, Color(Mod._TEspadas._SANGRE.r * 0.5, Mod._TEspadas._SANGRE.g * 0.3, Mod._TEspadas._SANGRE.b * 0.3,
			0.85 * alfa))
		var cerrado := PackedVector2Array(pts)
		cerrado.append(pts[0])
		_c.draw_polyline(cerrado, Color(f.r, f.g, f.b, 0.9 * alfa), maxf(1.5, caja * 0.022), true)


# FILO EMPONZOÑADO. La daga TUMBADA y un bote que la recorre de la guarda a la punta echandole el
# veneno: por donde ya ha pasado, la hoja se queda verde.
#
# EMPEZO SIENDO una hoja vertical con el liquido resbalando y no valia: no se entendia de donde
# salia el veneno ni por que la hoja cambiaba de color. Lo que lo cuenta es ver el BOTE moverse y el
# color quedandose DETRAS de el, que es como se unta una hoja de verdad.
#
# El color sale de la imbuicion (verde el veneno), asi que si algun dia se emponzoña con otra cosa,
# se tiñe de lo suyo sin tocar esto.
func _pintar_imbuir_filo(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var v: float = clampf((t - dur) / Mod.COLETA_IMBUIR, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.78 else 1.0 - (v - 0.78) / 0.22
	if alfa <= 0.0:
		return
	# La daga se presenta durante el vuelo (entra desde abajo) y ahi se queda quieta mientras la untan.
	var entra: float = clampf(t / dur, 0.0, 1.0)
	var centro: Vector2 = b + Vector2(0.0, caja * 0.30 * (1.0 - entra) + caja * 0.05)
	var largo: float = caja * 0.92
	var ancho: float = caja * 0.085
	# De izquierda a derecha: mango, guarda y hoja.
	var base := Vector2(centro.x - largo * 0.30, centro.y)      # donde acaba la guarda y empieza la hoja
	var punta := Vector2(base.x + largo, base.y)
	# EL AVANCE DEL BOTE. Se toma su tiempo en la primera mitad de la coleta y luego se queda: asi da
	# tiempo a leer el recorrido y a ver la hoja entera ya verde antes de que se vaya.
	var avance: float = clampf(v / 0.55, 0.0, 1.0)

	# --- LA DAGA -------------------------------------------------------------------------------
	# Mango y pomo, a la izquierda de la guarda.
	var mango_a := Vector2(base.x - largo * 0.20, base.y)
	_c.draw_line(mango_a, base, Color(0.32, 0.24, 0.20, alfa), maxf(2.0, ancho * 0.85), true)
	_c.draw_circle(mango_a, maxf(2.0, ancho * 0.42), Color(0.42, 0.34, 0.26, alfa))
	# La guarda: la cruz vertical entre el mango y la hoja.
	_c.draw_line(base + Vector2(0.0, -ancho * 1.5), base + Vector2(0.0, ancho * 1.5),
		Color(Mod._TMartillo._ACERO_OSCURO.r, Mod._TMartillo._ACERO_OSCURO.g, Mod._TMartillo._ACERO_OSCURO.b, alfa), maxf(2.0, ancho * 0.55), true)
	# La hoja en acero, entera, y encima el tramo ya mojado.
	_hoja_tumbada(base, punta, ancho, 0.0, 1.0, Mod._TMartillo._ACERO, alfa, true)
	if avance > 0.01:
		_hoja_tumbada(base, punta, ancho, 0.0, avance, col, 0.92 * alfa, false,
			int(e.get("elem", 0)), t)

	# --- EL BOTE -------------------------------------------------------------------------------
	# Va por delante del borde mojado, que es lo que hace que se lea que el color sale DE EL.
	var bx: float = lerpf(base.x, punta.x, avance)
	var bote := Vector2(bx, base.y - caja * 0.30)
	var rb: float = caja * 0.11
	# Cuerpo, cuello y tapon: un frasco de boticario, inclinado hacia la hoja.
	var cuerpo := PackedVector2Array()
	for i in 14:
		var a: float = TAU * float(i) / 14.0
		cuerpo.append(bote + Vector2(cos(a) * rb * 0.85, sin(a) * rb))
	# El cristal va TEÑIDO de lo que lleva dentro, no gris a secas: un frasco de veneno se ve verde
	# aunque el vidrio no lo sea. Sin esto el bote se leia como un trozo de piedra al lado de la hoja.
	var vidrio: Color = Color(0.30, 0.36, 0.34).lerp(col, 0.45)
	Poligono.relleno(_c, cuerpo, Color(vidrio.r, vidrio.g, vidrio.b, 0.95 * alfa))
	# El veneno que le queda dentro, por la mitad de abajo.
	var dentro := PackedVector2Array()
	for i in 9:
		var a2: float = PI * float(i) / 8.0
		dentro.append(bote + Vector2(cos(a2) * rb * 0.62, sin(a2) * rb * 0.72))
	Poligono.relleno(_c, dentro, Color(col.r, col.g, col.b, 0.9 * alfa))
	_c.draw_line(bote + Vector2(0.0, rb * 0.6), bote + Vector2(0.0, rb * 1.5),
		Color(vidrio.r, vidrio.g, vidrio.b, 0.95 * alfa), maxf(2.0, rb * 0.5), true)

	# --- EL CHORRO ------------------------------------------------------------------------------
	# Del cuello del bote a la hoja, ondulando un poco. Solo mientras esta echando.
	if avance > 0.0 and avance < 1.0:
		var boca: Vector2 = bote + Vector2(0.0, rb * 1.5)
		var n: int = 7
		var hilo := PackedVector2Array()
		for i in n + 1:
			var s: float = float(i) / float(n)
			hilo.append(Vector2(
				lerpf(boca.x, bx, s) + sin(t * 13.0 + s * 5.0 + g) * caja * 0.012,
				lerpf(boca.y, base.y, s)))
		_c.draw_polyline(hilo, Color(col.r, col.g, col.b, 0.9 * alfa), maxf(1.5, caja * 0.022), true)
		# Y la gota que salpica donde cae.
		_c.draw_circle(Vector2(bx, base.y), caja * 0.03 * (1.0 + 0.3 * sin(t * 16.0 + g)),
			Color(col.r, col.g, col.b, 0.85 * alfa))


# Media daga tumbada: el poligono de la hoja entre dos fracciones de su largo (s0..s1), para poder
# pintar el trozo YA MOJADO encima del acero sin recortes ni mascaras.
#
# 'contorno' solo lo pide la pasada de acero: repetirlo en la del veneno dibujaba un borde oscuro en
# mitad de la hoja, justo por donde iba el bote.
func _hoja_tumbada(base: Vector2, punta: Vector2, ancho: float, s0: float, s1: float,
		col: Color, alfa: float, contorno: bool, elem: int = 0, t: float = -1.0) -> void:
	var n: int = 12
	var arriba := PackedVector2Array()
	var abajo := PackedVector2Array()
	for i in n + 1:
		var s: float = lerpf(s0, s1, float(i) / float(n))
		# Perfil: casi recto y solo se afila al final, que es lo que le da aire de hoja de daga.
		var w: float = ancho * (1.0 - pow(s, 3.0)) * (0.75 + 0.25 * (1.0 - s))
		var p: Vector2 = base.lerp(punta, s)
		arriba.append(Vector2(p.x, p.y - w))
		abajo.append(Vector2(p.x, p.y + w * 0.55))   # el filo va por abajo: mas plano
	var pts := PackedVector2Array()
	pts.append_array(arriba)
	for i in range(abajo.size() - 1, -1, -1):
		pts.append(abajo[i])
	Poligono.relleno(_c, pts, Color(col.r, col.g, col.b, alfa))
	if contorno:
		var cerrado := PackedVector2Array(pts)
		cerrado.append(pts[0])
		_c.draw_polyline(cerrado, Color(Mod._TMartillo._ENCIA.r, Mod._TMartillo._ENCIA.g, Mod._TMartillo._ENCIA.b, 0.7 * alfa),
			maxf(1.0, ancho * 0.22), true)
	# El reloj a -1 = no vestir. Lo pide la pasada de ACERO de esta misma hoja: el elemento tiene que
	# ir SOBRE el trozo ya mojado, no sobre el metal limpio de debajo.
	if t >= 0.0:
		_c.piezas_arma._elemento_en_metal(pts, elem, col, alfa, t, base.x * 0.05, ancho * 0.95)


# DESAPARECER: LA SOMBRA, y solo la sombra. Se pinta sobre TI -- el que se esfuma es el que ataca --
# mientras el corte va por su cuenta contra el enemigo (un DAGA_CORTE normal, ver su fx_estilo).
func _pintar_desvanecer(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# LA SOMBRA se abre durante el vuelo y se deshace en la coleta.
	var abre: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / 0.30, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.5 else 1.0 - (v - 0.5) / 0.5
	if alfa <= 0.0:
		return
	# LA MANCHA. Muchos puntos y poca variacion: con once y un 45% de desvio salia una ESTRELLA de
	# cinco puntas enorme tapando la tarjeta, porque los picos y los valles caian alternos. Una
	# sombra es un borrón de bordes inquietos, no un pentagrama.
	var n: int = 18
	var pts := PackedVector2Array()
	for i in n:
		var ang: float = TAU * float(i) / float(n) + g
		var jiron: float = 1.0 + 0.16 * sin(g * 2.3 + float(i) * 2.1) \
			+ 0.08 * sin(g + float(i) * 5.3)
		var r: float = caja * (0.26 + 0.14 * abre) * jiron * (1.0 + v * 0.5)
		pts.append(b + Vector2(cos(ang) * r, sin(ang) * r * 0.78))
	Poligono.relleno(_c, pts, Color(0.05, 0.04, 0.10, 0.6 * alfa * (1.0 - v * 0.8)))
	# Y LOS JIRONES, aparte: hebras finas que salen despedidas al deshacerse. Van sueltas y no como
	# picos del contorno, que es lo que convertia la mancha en una estrella.
	if v > 0.0:
		for i in 7:
			var ang2: float = TAU * float(i) / 7.0 + g * 1.7
			var largo2: float = caja * (0.20 + 0.42 * v) * (0.7 + 0.5 * absf(sin(g + float(i) * 3.7)))
			var u2 := Vector2(cos(ang2), sin(ang2) * 0.78)
			_c.draw_line(b + u2 * caja * 0.20, b + u2 * (caja * 0.20 + largo2),
				Color(0.06, 0.05, 0.12, 0.55 * alfa * (1.0 - v)), maxf(1.5, caja * 0.035), true)
	# AQUI NO HAY TAJO. El corte de Desaparecer es un DAGA_CORTE normal contra el enemigo (su
	# fx_estilo); esto es solo la sombra, y va sobre TI. Antes se dibujaban las dos cosas juntas
	# sobre el que recibia el golpe, o sea que el humo parecia suyo cuando el que se esfuma eres tu.

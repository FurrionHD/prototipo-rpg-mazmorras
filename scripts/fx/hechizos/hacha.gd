# ============================================================
# HACHA: tajos, hendedura, hachazo, carniceria, desgarro y sed de sangre
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


# LO QUE HACE QUE UN TRAZO SE LEA COMO UN CORTE ES SU PROPORCION, no su tamaño. Esto costo dos
# intentos:
#   1.15 de largo con 0.150 de grosor -> el trazo TERMINA en la tarjeta, asi que toda la cinta queda
#        por detras y cruzaba el fondo entero: salia un triangulo gigante y ni un hachazo.
#   0.78 con 0.115 -> ya cabia, pero la proporcion quedo en 1:3 y una cinta tan corta y tan ancha
#        tampoco es un corte: es una cuña maciza. (El mandoble va a 1:7,6, y por eso el suyo si se
#        lee como un filo pasando.)
# La solucion no era acortar el trazo sino mover DONDE PARA: el filo recorre casi toda la tarjeta
# -- largo de mandoble, proporcion de mandoble -- pero se queda dentro en vez de salir por el otro
# lado. Eso es morder: no es un golpe corto, es un golpe que no termina de salir.
const LARGO_HACHA := 1.20
const GROSOR_HACHA := 0.105
# Hasta donde llega el filo, medido desde el centro de la tarjeta en la direccion del golpe. Positivo
# = pasa del centro y se para antes del borde. El mandoble, para comparar, sale mas de medio ancho
# POR FUERA.
const HASTA_HACHA := 0.30


# EL MORDISCO DEL FILO. Un _tajo normal, pero colocado para que el recorrido TERMINE en el punto que
# se le da en vez de pasar por ahi de largo: el filo entra desde fuera y se queda dentro.
#
# _tajo centra el trazo en el punto que recibe y lo extiende medio largo a cada lado, asi que para
# que el final caiga donde toca hay que retrasar el centro medio largo. Con el centro puesto en la
# tarjeta (que es lo que hacen todas las demas armas) el trazo la cruzaba y salia por el otro lado,
# o sea: salia un mandoble.
#
# Devuelve donde esta la cabeza del filo AHORA (k es cuanto lleva recorrido), que es de donde sale
# todo lo demas: la salpicadura, la brecha, el tiron del Desgarro.
func _mordisco_de_filo(donde: Vector2, ang: float, largo: float, k: float, col: Color,
		alfa: float, grosor: float, elem: int, sem: float, comba: float = 0.05) -> Vector2:
	var dir := Vector2(cos(ang), sin(ang))
	var centro: Vector2 = donde - dir * largo * 0.5
	_c.piezas_arma._tajo(centro, ang, largo, comba, k, col, alfa, grosor, elem, sem)
	return centro - dir * largo * 0.5 + dir * largo * k


# LA SALPICADURA. Gotas que salen despedidas del punto donde el filo ha frenado, abiertas en abanico
# hacia donde iba el golpe. Es la firma del hacha: es la unica arma que sangra de serie.
#
# Van en SANGRE cuando no hay imbuicion y del color de lo que lleve el arma cuando la hay -- un hacha
# envenenada salpica verde, que es lo que se espera. Y cada gota lleva su hilillo, igual que las del
# agua en _tajo: sin el, las motas sueltas parecen confeti.
func _salpicadura(p: Vector2, dir: Vector2, col: Color, alfa: float, w: float, caja: float,
		sem: float, n: int = 7) -> void:
	if w <= 0.0:
		return
	# ROJO OSCURO, no rojo vivo: a tamaño real las gotas claras y gordas se leian como confeti pegado
	# encima del bicho en vez de como sangre saliendo de el.
	var c: Color = col if _c.piezas_arma._imbuido(col) else Color(0.60, 0.07, 0.08)
	for i in n:
		# El abanico se abre alrededor de la marcha del filo: lo que salta, salta hacia donde iba.
		var a: float = dir.angle() + (float(i) - float(n - 1) * 0.5) * 0.30 \
			+ sin(sem * 1.7 + float(i) * 2.3) * 0.12
		var u := Vector2(cos(a), sin(a))
		var d: float = caja * (0.10 + 0.62 * w) * (0.5 + 0.7 * absf(sin(sem + float(i) * 1.9)))
		# CAEN mientras vuelan: sin la parabola las gotas salen en linea recta y parecen chispas.
		var q: Vector2 = p + u * d + Vector2(0.0, caja * 0.30 * w * w)
		# Pequeñas: 0.026 de caja eran bolas de 2-3 px de radio a tamaño real y de 4-5 ampliadas, o sea
		# lunares. Lo que se lee como sangre es MUCHAS y CHICAS, no pocas y gordas.
		var r: float = caja * 0.020 * (0.6 + 0.7 * absf(sin(sem * 2.1 + float(i)))) * (1.0 - w * 0.45)
		_c.draw_line(p + u * caja * 0.04, q, Color(c.r, c.g, c.b, 0.30 * alfa * (1.0 - w)),
			maxf(1.0, r * 0.8), true)
		_c.draw_circle(q, maxf(1.2, r), Color(c.r, c.g, c.b, 0.9 * alfa * (1.0 - w * 0.75)))


# UN FILAMENTO DE GRIETA: una linea QUEBRADA que sale de un punto, se va afinando y se BIFURCA. Es
# lo que convierte un corte en una rasgadura -- la fuerza no se para en el borde, sigue agrietando
# alrededor (sale de una referencia que mando el usuario: una raja en el cielo con el borde lleno de
# ramitas).
#
# 'prof' es cuantas veces mas se puede bifurcar. Con 2 basta y sobra: a 3 ya no se distinguen las
# ramas y el coste se dispara (cada nivel dobla las llamadas), y a 1 se ve un palo torcido y ya.
#
# El azar sale de la SEMILLA, nunca de randf(): _draw puede llamarse varias veces por frame y las
# grietas bailarian.
func _filamento(desde: Vector2, dir: Vector2, largo: float, sem: float, col: Color, alfa: float,
		grosor: float, prof: int) -> void:
	if largo < 1.5 or alfa <= 0.01:
		return
	var n: int = 4
	var pts := PackedVector2Array([desde])
	var p: Vector2 = desde
	var d: Vector2 = dir.normalized()
	for i in n:
		# Se tuerce un poco en cada tramo, siempre para el mismo lado un rato y luego para el otro:
		# eso es lo que hace que parezca una grieta y no un garabato.
		d = d.rotated(sin(sem * 1.9 + float(i) * 2.3) * 0.55)
		p += d * (largo / float(n))
		pts.append(p)
	_c.draw_polyline(pts, Color(col.r, col.g, col.b, alfa), grosor, true)
	if prof <= 0:
		return
	# LA BIFURCACION: sale de un punto intermedio, no de la punta. Saliendo de la punta serian ramas
	# en Y todas iguales; saliendo del medio se lee como una grieta que se ha ido abriendo.
	var i2: int = 1 + int(absf(sin(sem * 3.1)) * 2.0)
	_filamento(pts[i2], (pts[i2] - pts[i2 - 1]).rotated(sin(sem * 2.7) * 0.9 + 0.5),
		largo * 0.55, sem * 1.7 + 3.3, col, alfa * 0.8, maxf(1.0, grosor * 0.7), prof - 1)


# EL HACHAZO BASICO. Entra en diagonal, se hunde y se para. Corto y gordo: lo contrario del barrido
# largo y fino del mandoble.
func _pintar_hacha_tajo(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_HACHA, 0.08)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	# Baja en diagonal: un hacha se lleva arriba y cae, no barre en horizontal.
	var ang: float = (PI * 0.30 + sin(g * 3.3) * 0.18) * sentido
	# Frena de golpe al final (pow 2.6): eso es el hundirse. Con la salida suave del mandoble parecia
	# que el filo seguia de largo.
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.34, 0.0, 1.0), 2.6)
	var dir := Vector2(cos(ang), sin(ang))
	var p: Vector2 = _mordisco_de_filo(b + dir * caja * HASTA_HACHA, ang, caja * LARGO_HACHA, k,
		col, alfa, caja * GROSOR_HACHA, int(e.get("elem", 0)), g, 0.05 * sentido)
	# La sangre sale CUANDO FRENA, no mientras entra.
	if v > 0.26:
		_salpicadura(p, dir, col, alfa, (v - 0.26) / 0.74, caja, g)


# HENDEDURA. El que RAJA: cae en VERTICAL -- es el unico del arma que no entra en diagonal -- y por
# donde ha pasado el filo se separan dos labios. Eso es lo que deja al bicho expuesto (Vulnerable),
# y por eso la brecha se queda abierta en vez de cerrarse.
#
# LOS DOS LABIOS SON EL PROPIO CORTE, no una marca encima: es el mismo corte pintado por sus dos
# bordes, apartandose uno del otro. La regla de "un corte es una sola linea" se sigue cumpliendo
# mientras lo que se separa sea el corte y no un adorno pegado al lado.
func _pintar_hendedura(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_HENDEDURA, 0.06)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var inclina: float = sin(g * 3.3) * 0.16
	var ang: float = PI * 0.5 + inclina
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.30, 0.0, 1.0), 2.8)
	# Cae desde arriba y se para en el centro: parte por la mitad, no atraviesa.
	var p: Vector2 = _mordisco_de_filo(b + Vector2(0.0, caja * (0.10 + HASTA_HACHA)), ang,
		caja * 1.30, k, col, alfa, caja * 0.115, int(e.get("elem", 0)), g, 0.0)
	if v <= 0.26:
		return
	var w: float = (v - 0.26) / 0.74
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA GRIETA. Sale de una referencia que mando el usuario -- una rasgadura vertical en el cielo --
	# y de ella salen las TRES cosas que hacen que esto se lea como algo RAJADO y no como dos rayas:
	#
	#  1. El borde va DENTADO, no liso, y los dos lados con su propio dentado. Dos curvas limpias y
	#     paralelas son un dibujo tecnico; lo que rasga deja los bordes rotos.
	#  2. De los bordes salen FILAMENTOS ramificandose hacia fuera. Es lo que mas cuenta de la
	#     referencia: la fuerza no se para en el corte, sigue agrietando alrededor.
	#  3. La abertura es un HUSO LARGO: ancha en el medio y en punta por los dos extremos. La version
	#     anterior era una cuña (ancha arriba, cerrada abajo) y por eso parecia un trozo de pizza.
	#
	# Lo de dentro va OSCURO y el borde ENCENDIDO: aqui se raja carne, no el espacio, asi que el
	# resplandor se queda en el filo de la herida en vez de salir de ella.
	var largo_gr: float = caja * 1.05
	# Lo bastante ancha para que se vea lo OSCURO de dentro: con menos, la grieta se lee como una
	# raya brillante con pelos y se pierde que es una abertura.
	var an_max: float = caja * 0.135 * w
	var n: int = 15
	var izq := PackedVector2Array()
	var der := PackedVector2Array()
	for i in n:
		var u: float = float(i) / float(n - 1)
		var eje: Vector2 = b + Vector2(sin(inclina) * largo_gr * (u - 0.5),
			largo_gr * (u - 0.5) * cos(inclina))
		# pow 0.65 en vez de un seno pelado: aguanta ancha mas rato por el medio y se cierra de golpe
		# en las puntas, que es como se abre algo desgarrado.
		var perfil: float = pow(sin(PI * u), 0.65)
		# Cada lado con SU dentado, y con dos frecuencias para que no salga un zigzag regular.
		var d_i: float = 1.0 + 0.42 * sin(g * 3.1 + float(i) * 2.7) + 0.20 * sin(g + float(i) * 6.1)
		var d_d: float = 1.0 + 0.42 * sin(g * 5.3 + float(i) * 3.1) + 0.20 * sin(g * 2.0 + float(i) * 5.7)
		izq.append(eje + Vector2(an_max * perfil * d_i, 0.0))
		der.append(eje - Vector2(an_max * perfil * d_d, 0.0))
	var dentro := PackedVector2Array(izq)
	for i in range(der.size() - 1, -1, -1):
		dentro.append(der[i])
	Poligono.relleno(_c, dentro, Color(0.07, 0.02, 0.03, 0.85 * alfa))
	# El borde, en dos pasadas: una gorda y floja (el resplandor) y otra fina y viva (el filo).
	var halo: Color = Color(f.r, f.g, f.b, 0.30 * alfa)
	_c.draw_polyline(izq, halo, maxf(2.0, caja * 0.055), true)
	_c.draw_polyline(der, halo, maxf(2.0, caja * 0.055), true)
	var borde: Color = Color(f.r, f.g, f.b, 0.9 * alfa)
	_c.draw_polyline(izq, borde, maxf(1.5, caja * 0.022), true)
	_c.draw_polyline(der, borde, maxf(1.5, caja * 0.022), true)
	# LOS FILAMENTOS: salen de los dos bordes hacia fuera, se quiebran y se bifurcan. Van escalonados
	# (los del medio salen antes y llegan mas lejos) para que la grieta parezca extenderse.
	for i in range(1, n - 1, 2):
		for lado2 in 2:
			var desde: Vector2 = izq[i] if lado2 == 0 else der[i]
			var s2: float = 1.0 if lado2 == 0 else -1.0
			var centralidad: float = sin(PI * float(i) / float(n - 1))
			var largo_f: float = caja * (0.12 + 0.42 * w) * centralidad \
				* (0.5 + 0.7 * absf(sin(g * 1.7 + float(i) * 2.3 + float(lado2) * 4.1)))
			_filamento(desde, Vector2(s2, 0.0).rotated(sin(g + float(i) * 1.9 + float(lado2)) * 0.7),
				largo_f, g + float(i) * 3.7 + float(lado2) * 11.0, f, 0.55 * alfa * (1.0 - w * 0.3),
				maxf(1.0, caja * 0.016), 2)
	_salpicadura(p, Vector2(cos(ang), sin(ang)), col, alfa, w, caja, g, 9)


# HACHAZO BRUTAL. El golpe gordo del arma (x2.45) y el mas salvaje del juego: no hay tecnica, hay
# todo el cuerpo detras. Arco enorme, el trazo mas grueso, y la sangre saliendo por los dos lados.
#
# Es el UNICO del hacha que si cruza la tarjeta entera. No es una incoherencia con lo de "el hacha
# muerde": es la excepcion que hace que se note: cuatro de sus cinco se quedan dentro y esta se lleva
# por delante todo lo que habia. Si se parase como las demas seria un hachazo basico mas gordo.
func _pintar_hachazo_brutal(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_BRUTAL, 0.07)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = (PI * 0.26 + sin(g * 3.3) * 0.14) * sentido
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.32, 0.0, 1.0), 2.2)
	var dir := Vector2(cos(ang), sin(ang))
	_c.piezas_arma._tajo(b, ang, caja * 2.05, 0.06 * sentido, k, col, alfa, caja * 0.150,
		int(e.get("elem", 0)), g)
	if v <= 0.22:
		return
	var w: float = (v - 0.22) / 0.78
	# Por los DOS extremos del arco: ha entrado por un lado y ha salido por el otro.
	_salpicadura(b + dir * caja * 0.55, dir, col, alfa, w, caja, g, 9)
	_salpicadura(b - dir * caja * 0.55, -dir, col, alfa, w, caja, g + 2.1, 6)


# CARNICERIA. Tres hachazos y ninguno limpio: "dejas de buscar el golpe bueno y empiezas a repartir".
#
# UN HACHAZO POR GOLPE (mira e["golpe"]), que si no salen nueve. Y lo que dice que es un reparto y no
# una combinacion ensayada es que cada uno va POR SU LADO: el angulo y el sitio salen del INDICE del
# golpe y no de la semilla, asi que los tres caen desordenados a proposito y siempre distintos entre
# si. Sacandolos de la semilla los tres salian parecidos, o sea: ordenados.
func _pintar_carniceria(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_CARNICERIA, 0.04)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var i: int = clampi(int(e.get("golpe", 0)), 0, 2)
	# Tres angulos bien distintos y tres sitios distintos de la tarjeta.
	var angs := [PI * 0.32, -PI * 0.28, PI * 0.62]
	var sitios := [Vector2(-0.16, -0.14), Vector2(0.18, 0.06), Vector2(-0.06, 0.20)]
	var ang: float = float(angs[i]) + sin(g * 2.3 + float(i) * 1.7) * 0.12
	var b: Vector2 = Vector2(r0[2]) + Vector2(sitios[i]) * caja
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.30, 0.0, 1.0), 2.4)
	# Cortos: son hachazos atropellados, no arcos completos.
	# GRANDES. La primera version los hizo cortos "porque son atropellados" y quedaron en tres
	# rayitas: repartir a lo bestia con un hacha de dos manos no es dar hachazos pequeños, es dar
	# hachazos enteros sin apuntar. Lo que dice el atropello es que van desordenados (angulos y sitios
	# distintos, y el adelanto mas corto del juego), no que sean chicos.
	var p: Vector2 = _mordisco_de_filo(b + Vector2(cos(ang), sin(ang)) * caja * 0.26, ang,
		caja * 1.15, k, col, alfa, caja * 0.088, int(e.get("elem", 0)), g + float(i) * 3.1, 0.04)
	if v > 0.24:
		_salpicadura(p, Vector2(cos(ang), sin(ang)), col, alfa, (v - 0.24) / 0.76, caja,
			g + float(i) * 3.1, 5)


# DESGARRO. "Entra y tira hacia fuera." Dos tiempos y DOS TRAZOS: el filo entra (mordisco) y despues
# cambia de direccion y sale tirando. Los dos juntos hacen un GANCHO, y un gancho es lo unico que se
# lee como arrancar en vez de como cortar.
#
# ANTES ERA UNA BRECHA y estaba mal. El tiron se pintaba como un huso oscuro -- ancho en el medio y
# cerrado en los dos extremos, para que "se leyera como algo abierto" -- y lo que salia delante del
# tajo era un OJO. Un huso simetrico es una hoja o un ojo, nunca una herida, y encima incumplia lo de
# no pintar marcas de herida aparte del trazo.
#
# Lo que cuenta el gesto es el RECORRIDO, no una forma pegada al final: el filo va por un sitio, se
# para, y sale por otro. Eso se dice con dos trazos y ya esta.
func _pintar_desgarro(e: Dictionary) -> void:
	var r0: Array = _c.bestias._golpe_cuerpo(e, Mod.COLETA_DESGARRO, 0.07)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var lado: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = PI * 0.38 * lado
	# PRIMER TIEMPO: entra. Se para pronto (0.22) porque lo que cuenta viene despues.
	var k: float = 1.0 - pow(1.0 - clampf(v / 0.22, 0.0, 1.0), 2.6)
	var p: Vector2 = _mordisco_de_filo(b + Vector2(cos(ang), sin(ang)) * caja * 0.18, ang,
		caja * 0.80, k, col, alfa, caja * 0.075, int(e.get("elem", 0)), g, 0.04 * lado)
	if v <= 0.24:
		return
	# SEGUNDO TIEMPO: tira. Sale del punto donde se quedo clavado el filo y va hacia AFUERA de la
	# tarjeta y hacia arriba -- el gesto de arrancar, no el de cortar. Y va CASI PERPENDICULAR al de
	# entrada: si saliera por donde entro seria el mismo hachazo mas largo, y lo que hace que se lea
	# el tiron es justo el quiebro entre los dos.
	var w: float = clampf((v - 0.24) / 0.55, 0.0, 1.0)
	var tiron := Vector2(lado, -0.75).normalized()  # hacia fuera y hacia arriba
	var largo_t: float = caja * 0.95
	# El trazo del tiron ARRANCA en 'p' (donde se paro el filo), asi que su centro va medio largo por
	# delante. Crece con w, o sea que se ve salir en vez de aparecer entero.
	var centro_t: Vector2 = p + tiron * largo_t * 0.5
	# Acelera (w*w): un tiron empieza costando y acaba saliendo de golpe.
	_c.piezas_arma._tajo(centro_t, tiron.angle(), largo_t, 0.05 * lado, w * w, col, alfa, caja * 0.085,
		int(e.get("elem", 0)), g + 1.7)
	# Y lo que se lleva por delante, saliendo despedido por donde ha salido el filo.
	_salpicadura(p + tiron * largo_t * w * w, tiron, col, alfa, w, caja, g, 8)


# SED DE SANGRE. Se pinta sobre TI, no sobre el bicho (llega por fx_sobre_mi): el hachazo es un
# HACHA_TAJO normal contra el enemigo y esto es lo que se te suelta por dentro al notar que ha
# entrado.
#
# NI ARMA NI GOLPE NI UNA SOLA GOTA DE SANGRE. Lo primero que pide el nombre es salpicar tu tarjeta,
# y eso diria justo lo contrario: que el herido eres tu. Lo que se pinta es un LATIDO -- un
# resplandor que sube desde abajo y pulsa cada vez mas rapido.
func _pintar_sed_sangre(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sube: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_SED, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.66 else 1.0 - (v - 0.66) / 0.34
	if alfa <= 0.0:
		return
	# EL COLOR es el de la imbuicion si la hay y ROJO VIVO si no. No el _SANGRE del catalogo: ese es
	# un granate pensado para pintarse SOBRE algo, y aqui va sobre el fondo oscuro de la pelea (el
	# mismo motivo por el que la Puñalada no lo usa para su fogonazo).
	var c: Color = col if _c.piezas_arma._imbuido(col) else Color(0.90, 0.16, 0.14)
	# EL LATIDO, ACELERANDO. Un parpadeo a ritmo constante se lee como un aura cualquiera; uno que va
	# a mas se lee como algo que se te esta subiendo, que es lo que dice la ficha.
	var ritmo: float = t * (7.0 + 9.0 * v)
	var pulso: float = 0.55 + 0.45 * pow(absf(sin(ritmo)), 3.0)
	# ES LA TARJETA LA QUE LATE, no una forma puesta encima. Dos intentos fallidos antes de dar con
	# esto, los dos por el mismo motivo -- dibujar un OBJETO sobre el personaje:
	#   1. Tres poligonos macizos subiendo del suelo -> una CUPULA roja opaca tapando media tarjeta.
	#      Parecia una gelatina puesta encima de el, no algo que le pasa por dentro.
	#   2. Los mismos, huecos -> tres arcos concentricos, o sea un arcoiris. Peor: ya ni se sabia que
	#      era.
	# Lo que le pasa al personaje se dice encendiendo AL PERSONAJE. El borde de su recuadro se pone al
	# rojo y late: no tapa nada, se ve quien lo lleva, y a un vistazo en plena pelea se lee al
	# instante -- ese de ahi esta encendido.
	var w2: float = float(e["ancho"])
	var h2: float = w2 * 1.33          # la proporcion de las tarjetas de combate
	var media := Vector2(w2, h2) * 0.5
	# El resplandor va HACIA DENTRO desde el borde: tres marcos cada vez mas pequeños y mas flojos.
	# Crece con 'sube' (mientras se te sube) y respira con el pulso.
	for capa in 3:
		var dentro: float = float(capa) * w2 * 0.050 * (0.6 + 0.6 * pulso)
		var m: Vector2 = media - Vector2(dentro, dentro)
		if m.x <= 2.0 or m.y <= 2.0:
			continue
		var marco := PackedVector2Array([
			b + Vector2(-m.x, -m.y), b + Vector2(m.x, -m.y),
			b + Vector2(m.x, m.y), b + Vector2(-m.x, m.y), b + Vector2(-m.x, -m.y)])
		var op: float = (0.50 - 0.13 * float(capa)) * alfa * pulso * (0.35 + 0.65 * sube)
		_c.draw_polyline(marco, Color(c.r, c.g, c.b, op),
			maxf(1.5, w2 * 0.020 * (0.7 + 0.5 * pulso)), true)
	# Y las vetas que trepan con el y se apagan arriba.
	for i in 4:
		var kk: float = fposmod(v * 1.5 + float(i) * 0.26 + g * 0.1, 1.0)
		var x: float = sin(g + float(i) * 2.3) * caja * 0.26
		var y0: float = caja * (0.40 - 1.00 * kk)
		var hilo := PackedVector2Array()
		for j in 5:
			var s: float = float(j) / 4.0
			hilo.append(b + Vector2(x + sin(g * 1.7 + float(i) + s * 4.0) * caja * 0.05,
				y0 + s * caja * 0.16))
		_c.draw_polyline(hilo, Color(c.r, c.g, c.b, 0.45 * alfa * sin(PI * kk) * pulso),
			maxf(1.0, caja * 0.014), true)

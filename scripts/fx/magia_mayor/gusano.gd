# ============================================================
# LA BOCA Y EL GUSANO DEL ECLIPSE: boca, mandibula, el agujero, el espinazo, cuerpo y cabeza
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const NEGRO := Color(0.03, 0.02, 0.04)
const ECLIPSE_LUZ := Color(1.0, 0.95, 0.72)       # blanco-amarillo: la luz
const ECLIPSE_MORADO := Color(0.55, 0.22, 0.85)   # la oscuridad
# Cuanto de esa deformacion hay ahora (27/09: "que empiece menos deformada"): sale casi redonda y se deforma al abrirse.
var _deforma: float = 1.0
# Lo abierta que esta la boca respecto al agujero (27/09: "primero el agujero y luego que salga de dentro"): nace
# pequeña dentro del agujero y crece hasta su borde.
var _escala_boca: float = 1.0


# ------------------------------------------------------------
#  ECLIPSE, VERSION C: la BOCA (27/09, su referencia: un monstruo de sombra con dientes en zigzag y ojos de cristal,
#  entre remolinos magenta y cian). Se abre un agujero negro en el suelo del circulo, de el salen dos MANDIBULAS con la
#  boca abierta (la de atras y la de delante, desde el borde) y en el golpe de oscuridad CIERRAN mordiendo a todos los
#  de dentro; en el de luz se escapa luz por entre los dientes; y se hunden.
# ------------------------------------------------------------
# (27/09: "hay que hacer mas de nuestro estilo visual") los colores de la oscuridad y la luz de SIEMPRE, los de las
# rampas de ImbueVisual: el cuerpo y los bordes en violeta de oscuridad, las vetas y los cristales en oro de luz.
const BOCA_MAGENTA := Color(0.55, 0.30, 0.72)     # (el nombre se queda: es el BORDE) violeta claro de oscuridad
const BOCA_CIAN := Color(0.98, 0.92, 0.65)        # (idem: las VETAS y los cristales) oro de luz
const BOCA_CUERPO := Color(0.12, 0.04, 0.18)      # violeta hondo de oscuridad
const BOCA_VIOLETA := Color(0.32, 0.14, 0.45)
const T_SUBE_BOCA := 0.22
const DEFORMA_BOCA := 0.5         # cuanto se deforma la boca como mucho (1 = lo de antes)
const T_HOYO := 0.14             # primero se abre el agujero entero; despues sale la boca
const T_MUERDE := 0.09
const DIENTES := 9

# Un punto de una mandibula: 'u' a lo largo (0..1 de un extremo al otro de su medio circulo), 'v' de la base (0, en el
# borde del agujero) a la punta (1, donde van los dientes). 'lado' -1 la de atras (arriba), 1 la de delante.
func _punto_boca(lado: float, u: float, v: float, alto: float, cierre: float) -> Vector2:
	# La de atras recorre la mitad de arriba del borde (de PI a TAU); la de delante, la de abajo (de 0 a PI).
	var a: float = PI + PI * u if lado < 0.0 else PI * u
	# (27/09: "muy redondo, tiene que ser mas deforme, mas monstruoso") BULTOS: el borde y la altura van con ruido.
	var fb: Array = _mm._forma_boca
	var o: int = 0 if lado < 0.0 else 3
	# (27/09: "evita cosas como estas", el hueco del lado) en las ESQUINAS (u = 0 y 1) no hay deformacion: las dos
	# mandibulas se juntan siempre en el mismo punto y a la misma altura.
	var esquina: float = sin(u * PI)
	var ruido: float = (sin(u * 7.0 + float(fb[o])) * 0.08 + sin(u * 13.0 + float(fb[o + 1])) * 0.05 + sin(u * 3.0 + float(fb[o + 2])) * 0.07) * _deforma * esquina
	var base: Vector2 = _mm._c + Vector2(cos(a), sin(a)) * _mm._r * _escala_boca * (1.0 + ruido)
	var h: float = alto * (1.0 + _deforma * esquina * 0.4 * (0.5 * sin(u * 5.0 + float(fb[o] + fb[o + 2])) - 0.25))
	# Abierta: la punta se levanta sobre el borde. Cerrada: se dobla hasta la linea del centro (tapando su mitad).
	var sobre: Vector2 = base + Mod._alto(h)
	var centro_linea: Vector2 = Vector2(base.x, _mm._c.y) + Mod._alto(alto * 0.25)
	var punta: Vector2 = sobre.lerp(centro_linea, cierre)
	return base.lerp(punta, v)


# Hacia donde apunta un diente (de su mandibula a la de enfrente): la de atras hacia abajo, la de delante hacia arriba;
# abierta, hacia el centro del agujero, que es a donde mira la boca.
func _hacia_linea(lado: float, alto: float, cierre: float) -> Vector2:
	var cerrada: Vector2 = Vector2.DOWN if lado < 0.0 else Vector2.UP
	var abierta: Vector2 = Vector2(0.0, 0.35 if lado < 0.0 else -1.0).normalized()
	return abierta.lerp(cerrada, cierre).normalized()


# 'parte': 0 = el cuerpo, 1 = los dientes y los ojos. Van en dos pasadas (los dos cuerpos y luego los dientes de los dos)
# para que al cerrar se vean los de arriba y los de abajo encajados, y no tape el cuerpo de delante los de atras.
# (27/09, cuarta) SIN LINEAS: nada de vetas de lado a lado ni bordes rectos ("rayas de pelota"): el cuerpo va en
# degradado de hondo (la base) a violeta (la punta), con manchas difusas, pinchos por fuera y dientes color hueso.
func _mandibula(ci: CanvasItem, lado: float, alto: float, cierre: float, alfa: float, parte: int = -1) -> void:
	if alto <= 0.5 or alfa <= 0.0:
		return
	var n: int = DIENTES * 2
	var hondo := Color(BOCA_CUERPO, alfa)
	var claro := Color(BOCA_VIOLETA, alfa)
	if parte != 1:
		for k in n:
			var u0: float = float(k) / float(n)
			var u1: float = float(k + 1) / float(n)
			var b0: Vector2 = _punto_boca(lado, u0, 0.0, alto, cierre)
			var b1: Vector2 = _punto_boca(lado, u1, 0.0, alto, cierre)
			# Un pelo MAS ALLA de la linea: los dos cuerpos se solapan y no queda costura.
			var t0: Vector2 = _punto_boca(lado, u0, 1.04, alto, cierre)
			var t1: Vector2 = _punto_boca(lado, u1, 1.04, alto, cierre)
			ci.draw_primitive(PackedVector2Array([b0, b1, t1, t0]), PackedColorArray([hondo, hondo, claro, claro]), PackedVector2Array())
			# Los PINCHOS de fuera (en la base, hacia fuera del agujero), de tamaños distintos, uno si y otro no.
			if (k + int(_mm._forma_boca[6])) % 3 == 1:
				var fuera: Vector2 = (b0 - _mm._c).normalized()
				var largo: float = _mm._r * (0.1 + 0.12 * MagiaAire._ruido(float(k), lado + 3.0 + float(_mm._forma_boca[6])))
				var pm: Vector2 = b0.lerp(b1, 0.5) + fuera * largo + Mod._alto(largo * 0.4)
				ci.draw_primitive(PackedVector2Array([b0, pm, b1]), PackedColorArray([hondo, claro, hondo]), PackedVector2Array())
		# Las MANCHAS difusas del cuerpo (textura, no rayas).
		for i in 5:
			var pmn: Vector2 = _punto_boca(lado, 0.12 + 0.19 * float(i), 0.35 + 0.3 * MagiaAire._ruido(float(i), lado + float(_mm._forma_boca[6])), alto, cierre)
			BarridoAire.brillo(ci, pmn, _mm._r * (0.1 + 0.06 * MagiaAire._ruido(float(i), 7.0)), Color(BOCA_MAGENTA, 0.35 * alfa))
	if parte == 0:
		return
	# LOS DIENTES: color hueso, de tamaños distintos, los de delante desplazados medio diente; SIN borde.
	var hueso := Color(0.9, 0.84, 0.96, alfa)
	var hueso_sombra := Color(0.62, 0.52, 0.72, alfa)
	for k in n:
		if k % 2 != (0 if lado < 0.0 else 1) or k + 2 > n:
			continue
		var u0: float = float(k) / float(n)
		var u2: float = float(k + 2) / float(n)
		var d0: Vector2 = _punto_boca(lado, u0, 1.0, alto, cierre)
		var d1: Vector2 = _punto_boca(lado, u2, 1.0, alto, cierre)
		var largo_d: float = _mm._r * (0.14 + 0.1 * MagiaAire._ruido(float(k), lado + 9.0 + float(_mm._forma_boca[6])))
		var pt: Vector2 = _punto_boca(lado, (u0 + u2) * 0.5, 1.0, alto, cierre) + _hacia_linea(lado, alto, cierre) * largo_d
		ci.draw_primitive(PackedVector2Array([d0, d1, pt]), PackedColorArray([hueso_sombra, hueso_sombra, hueso]), PackedVector2Array())
	# Los OJOS DE CRISTAL, de tamaños distintos.
	for i in 3:
		var p: Vector2 = _punto_boca(lado, 0.22 + 0.27 * float(i), 0.5, alto, cierre)
		var w: float = (alto * 0.06 + 2.0) * (0.7 + 0.6 * MagiaAire._ruido(float(i), lado + 2.0 + float(_mm._forma_boca[6])))
		var h: float = w * 1.9
		var rombo := PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, 0), p + Vector2(0, h), p + Vector2(-w, 0)])
		var rombo2 := PackedVector2Array([p + Vector2(0, -h * 1.35), p + Vector2(w * 1.4, 0), p + Vector2(0, h * 1.35), p + Vector2(-w * 1.4, 0)])
		Poligono.relleno(ci, rombo2, Color(BOCA_CIAN, alfa))
		Poligono.relleno(ci, rombo, Color(0.02, 0.0, 0.05, alfa))
		ci.draw_circle(p + Vector2(-w * 0.2, -h * 0.55), w * 0.28, Color(1, 1, 1, alfa))


# EL AGUJERO NEGRO (27/09: "es muy cutre, hazlo mas epico"): el suelo se RAJA alrededor con luz violeta en las
# grietas, un DISCO DE ACRECION de bandas de luz violeta y oro que giran (mas encendidas por un lado), trozos y motas
# que CAEN en espiral hacia dentro, el HORIZONTE con su borde brillante y el negro puro.
func _agujero_epico(ci: CanvasItem, r_h: float, abre: float, alfa: float) -> void:
	if r_h <= 1.0 or alfa <= 0.0:
		return
	BarridoAire.brillo(ci, _mm._c, r_h * 1.7, Color(BOCA_CUERPO, 0.85 * alfa))
	# Las GRIETAS del suelo: cuñas de luz violeta que salen del borde hacia fuera (crecen al abrirse).
	for i in 11:
		var a: float = TAU * float(i) / 11.0 + 0.4 * sin(float(i) * 3.7 + float(_mm._forma_boca[6]))
		var largo: float = r_h * (0.5 + 0.45 * MagiaAire._ruido(float(i), float(_mm._forma_boca[6]))) * abre
		_mm.sol_mayor._cuna(ci, _mm._c + Vector2(cos(a), sin(a)) * r_h * 1.1, a, 0.0, largo, 0.14, Color(BOCA_MAGENTA, alfa))
		_mm.sol_mayor._cuna(ci, _mm._c + Vector2(cos(a), sin(a)) * r_h * 1.1, a, 0.0, largo * 0.65, 0.06, Color(BOCA_CIAN, 0.9 * alfa))
	# EL DISCO DE ACRECION: bandas en anillo que giran; cada banda se enciende a lo largo de su arco (el lado que
	# viene hacia ti brilla mas), en violeta y oro.
	var bandas: Array = [[1.42, 0.16, BOCA_VIOLETA, 0.9, 1.0], [1.3, 0.1, BOCA_MAGENTA, 1.0, 1.6], [1.18, 0.07, BOCA_CIAN, 1.0, 2.3],
		[1.08, 0.05, Color(1, 1, 1), 0.9, 3.1]]
	for bd in bandas:
		var rr: float = r_h * float(bd[0])
		var w: float = r_h * float(bd[1])
		var col: Color = bd[2]
		var n: int = 40
		var pv := PackedVector2Array()
		var pc := PackedColorArray()
		var pi := PackedInt32Array()
		for k in n + 1:
			var ang: float = TAU * float(k) / float(n)
			# ARCOS que giran (dos por banda, cada banda a su velocidad), con huecos: un remolino, no una diana.
			var brillo: float = 0.08 + 0.92 * pow(0.5 + 0.5 * sin(ang * 2.0 + _mm._t * float(bd[4]) * 1.8 + float(bd[4])), 3.0)
			var d := Vector2(cos(ang), sin(ang))
			var c_in := Color(col, 0.0)
			var c_mid := Color(col, float(bd[3]) * brillo * alfa)
			pv.append(_mm._c + d * (rr - w))
			pv.append(_mm._c + d * rr)
			pv.append(_mm._c + d * (rr + w))
			pc.append(c_in)
			pc.append(c_mid)
			pc.append(c_in)
		for k in n:
			var b: int = k * 3
			pi.append_array([b, b + 1, b + 3, b + 1, b + 4, b + 3, b + 1, b + 2, b + 4, b + 2, b + 5, b + 4])
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)
	# LO QUE CAE: motas y piedrecitas en espiral hacia el horizonte, con su estela.
	for i in 18:
		var ciclo: float = fmod(_mm._t * 0.9 + float(i) * 0.137, 1.0)
		var ang2: float = float(i) * 2.4 + ciclo * 4.0 - _mm._t * 1.2
		var d2: float = r_h * lerpf(1.8, 1.0, ciclo * ciclo)
		var p: Vector2 = _mm._c + Vector2(cos(ang2), sin(ang2)) * d2
		var p_ant: Vector2 = _mm._c + Vector2(cos(ang2 - 0.35), sin(ang2 - 0.35)) * (d2 + r_h * 0.08)
		var col2: Color = BOCA_CIAN if i % 3 == 0 else BOCA_MAGENTA
		BarridoAire.cometa(ci, p_ant, p, 2.2, Color(col2, 0.9 * alfa * sin(ciclo * PI)))
	# EL HORIZONTE: el borde brillante pegado al negro, y el negro puro.
	MagiaAire._TFormasAire._anillo(ci, _mm._c, r_h, r_h * 0.1, Color(1.0, 0.95, 1.0, 0.9 * alfa))
	_mm.sol_mayor._disco(ci, _mm._c, r_h, NEGRO, NEGRO)



func _eclipse_boca(capa: Node2D, tn: float, t_osc: float, t_luz: float, cierra: float) -> void:
	# (27/09: "menos distorsionado, quizas me pase") la mitad de la de antes: sale casi redonda y se queda en DEFORMA_BOCA.
	_deforma = lerpf(0.1, DEFORMA_BOCA, smoothstep(0.0, Mod.T_FORMA_ECLIPSE, tn))
	var abre_hoyo: float = 1.0 - pow(1.0 - clampf(tn / T_HOYO, 0.0, 1.0), 2.0)
	var sube: float = 1.0 - pow(1.0 - clampf((tn - T_HOYO) / T_SUBE_BOCA, 0.0, 1.0), 2.0)
	_escala_boca = lerpf(0.55, 1.0, sube)
	var hunde: float = cierra                            # al final se hunden en el agujero
	var alto: float = _mm._r * 0.85 * sube * (1.0 - hunde)
	# La boca se abre un pelo mas justo antes (el amago) y CIERRA de golpe en el golpe de oscuridad.
	var cierre: float = 0.0
	if t_osc > -T_MUERDE:
		cierre = clampf((t_osc + T_MUERDE) / T_MUERDE, 0.0, 1.0)
		cierre = cierre * cierre
	var amago: float = clampf((tn - T_SUBE_BOCA) / 0.12, 0.0, 1.0) * (1.0 - cierre)
	alto *= 1.0 + 0.12 * amago
	var alfa: float = 1.0 - smoothstep(0.6, 1.0, hunde)
	if capa == _mm._suelo:
		# EL AGUJERO y sus REMOLINOS (mechones de magenta, cian y morado que giran hacia dentro), y la sombra.
		var r_h: float = _mm._r * 1.03 * abre_hoyo * (1.0 - 0.6 * hunde)
		_agujero_epico(capa, r_h, abre_hoyo, alfa)
		return
	if capa == _mm._delante:
		# Primero la de ATRAS (arriba en pantalla) y luego la de DELANTE, que la tapa; abiertas, cada una entera; al
		# cerrar, los dos cuerpos y DESPUES los dientes de las dos (asi se ven encajados).
		if cierre < 0.5:
			_mandibula(capa, -1.0, alto, cierre, alfa)
			_mandibula(capa, 1.0, alto, cierre, alfa)
		else:
			_mandibula(capa, -1.0, alto, cierre, alfa, 0)
			_mandibula(capa, 1.0, alto, cierre, alfa, 0)
			_mandibula(capa, -1.0, alto, cierre, alfa, 1)
			_mandibula(capa, 1.0, alto, cierre, alfa, 1)
		return
	if capa == _mm._brillo:
		# EL MORDISCO: fogonazo magenta en la linea donde se juntan los dientes.
		if t_osc >= 0.0 and t_osc < 0.3:
			var km: float = t_osc / 0.3
			BarridoAire.brillo(capa, _mm._c + Mod._alto(alto * 0.25), _mm._r * 0.8 * (1.0 - km * 0.3), Color(BOCA_MAGENTA, 0.4 * (1.0 - km)))
		# LA LUZ que se escapa por entre los dientes (el golpe de luz): rayos blanco-amarillos por la costura.
		if t_luz >= 0.0 and t_luz < 0.55 and alfa > 0.0:
			var kl: float = t_luz / 0.55
			for k in DIENTES:
				var px2: float = lerpf(-_mm._r * 0.9, _mm._r * 0.9, (float(k) + 0.5) / float(DIENTES))
				var p: Vector2 = _mm._c + Vector2(px2, 0.0) + Mod._alto(alto * 0.25)
				for sgn in [-1.0, 1.0]:
					_mm.sol_mayor._cuna(capa, p, sgn * PI * 0.5 + 0.3 * sin(float(k) * 2.0), 0.0, 40.0 + 50.0 * kl, 0.18, Color(ECLIPSE_LUZ, (1.0 - kl)))
				BarridoAire.brillo(capa, p, 18.0, Color(1.0, 1.0, 1.0, (1.0 - kl)))


# ------------------------------------------------------------
#  ECLIPSE, VERSION D: el GUSANO (27/09: "el que te pase es como un gusano god y se le ve la forma"). Sale del agujero
#  un cuerpo largo en S con la cabeza arriba y la boca ABIERTA mirando al circulo; se echa atras, se LANZA en picado y
#  en el golpe de oscuridad la boca se cierra sobre el circulo (las mandibulas de la version C) con el cuerpo detras;
#  en el de luz se escapa luz entre los dientes; y se hunde.
# ------------------------------------------------------------
const T_ATRAS_GUSANO := 0.12     # se echa atras antes de lanzarse
const T_PICADO := 0.12           # lo que tarda en caer sobre el circulo

# El ESPINAZO del gusano: de la base (el agujero) a la cabeza, una curva con su punto de control; 'u' 0..1.
func _espinazo(base: Vector2, ctrl: Vector2, cabeza: Vector2, u: float, ondula: float) -> Vector2:
	var a: Vector2 = base.lerp(ctrl, u)
	var b: Vector2 = ctrl.lerp(cabeza, u)
	var p: Vector2 = a.lerp(b, u)
	return p + Vector2(sin(u * PI * 2.0 + _mm._t * 3.0) * ondula * sin(u * PI), 0.0)


func _cuerpo_gusano(ci: CanvasItem, base: Vector2, ctrl: Vector2, cabeza: Vector2, grosor: float, ondula: float, alfa: float) -> void:
	if alfa <= 0.0:
		return
	var n: int = 22
	var pts: Array = []
	var nors: Array = []
	var anchos: Array = []
	for k in n + 1:
		var u: float = float(k) / float(n)
		var p0: Vector2 = _espinazo(base, ctrl, cabeza, u, ondula)
		var p1: Vector2 = _espinazo(base, ctrl, cabeza, minf(u + 0.02, 1.0), ondula)
		var p_1: Vector2 = _espinazo(base, ctrl, cabeza, maxf(u - 0.02, 0.0), ondula)
		var tg: Vector2 = (p1 - p_1).normalized() if p1.distance_squared_to(p_1) > 0.0001 else Vector2.UP
		pts.append(p0)
		nors.append(Vector2(-tg.y, tg.x))
		anchos.append(grosor * (0.55 + 0.45 * u))
	var magenta := Color(BOCA_MAGENTA, alfa)
	var cuerpo := Color(BOCA_CUERPO, alfa)
	var cian := Color(BOCA_CIAN, 0.85 * alfa)
	for k in n:
		var a0: Vector2 = pts[k]
		var a1: Vector2 = pts[k + 1]
		var n0: Vector2 = nors[k]
		var n1: Vector2 = nors[k + 1]
		var w0: float = anchos[k]
		var w1: float = anchos[k + 1]
		# Los PINCHOS del lomo (en zigzag, del lado de fuera), con borde magenta.
		if k % 2 == 0:
			var pm: Vector2 = a0.lerp(a1, 0.5) + (n0 + n1).normalized() * (w0 + w1) * 0.5 * 1.7
			ci.draw_primitive(PackedVector2Array([a0 + n0 * w0 * 0.8, pm, a1 + n1 * w1 * 0.8]), PackedColorArray([magenta, magenta, magenta]), PackedVector2Array())
		# El borde magenta (un pelo mas ancho) y el cuerpo.
		ci.draw_primitive(PackedVector2Array([a0 + n0 * w0 * 1.14, a1 + n1 * w1 * 1.14, a1 - n1 * w1 * 1.14, a0 - n0 * w0 * 1.14]),
			PackedColorArray([magenta, magenta, magenta, magenta]), PackedVector2Array())
		ci.draw_primitive(PackedVector2Array([a0 + n0 * w0, a1 + n1 * w1, a1 - n1 * w1, a0 - n0 * w0]),
			PackedColorArray([cuerpo, cuerpo, cuerpo, cuerpo]), PackedVector2Array())
		# La VETA cian a lo largo, del lado de la barriga.
		ci.draw_primitive(PackedVector2Array([a0 - n0 * w0 * 0.55, a1 - n1 * w1 * 0.55, a1 - n1 * w1 * 0.75, a0 - n0 * w0 * 0.75]),
			PackedColorArray([cian, cian, cian, cian]), PackedVector2Array())
		# Las CRESTAS de los segmentos: una banda magenta de lado a lado cada pocos tramos.
		if k % 3 == 1:
			ci.draw_primitive(PackedVector2Array([a0 + n0 * w0 * 0.9, a0.lerp(a1, 0.35) + n0 * w0 * 0.9,
				a0.lerp(a1, 0.35) - n0 * w0 * 0.9, a0 - n0 * w0 * 0.9]), PackedColorArray([magenta, magenta, magenta, magenta]), PackedVector2Array())
	# Los OJOS DE CRISTAL a lo largo del cuerpo.
	for i in 4:
		var k2: int = 5 + i * 4
		if k2 >= n:
			break
		var p: Vector2 = pts[k2]
		var w: float = float(anchos[k2]) * 0.3 + 1.0
		var h: float = w * 1.9
		Poligono.relleno(ci, PackedVector2Array([p + Vector2(0, -h * 1.35), p + Vector2(w * 1.4, 0), p + Vector2(0, h * 1.35), p + Vector2(-w * 1.4, 0)]), Color(BOCA_CIAN, alfa))
		Poligono.relleno(ci, PackedVector2Array([p + Vector2(0, -h), p + Vector2(w, 0), p + Vector2(0, h), p + Vector2(-w, 0)]), Color(0.02, 0.0, 0.05, alfa))
		ci.draw_circle(p + Vector2(-w * 0.2, -h * 0.55), w * 0.3, Color(1, 1, 1, alfa))


# LA CABEZA con la boca ABIERTA hacia 'dir': dos mandibulas en cuña con dientes por dentro, borde magenta, la garganta
# negra entre ellas y dos ojos de cristal.
func _cabeza_gusano(ci: CanvasItem, p: Vector2, dir: Vector2, tam: float, abre: float, alfa: float) -> void:
	if alfa <= 0.0 or tam <= 0.5:
		return
	var nor := Vector2(-dir.y, dir.x)
	var ang: float = 0.35 + 0.55 * abre
	var magenta := Color(BOCA_MAGENTA, alfa)
	var cuerpo := Color(BOCA_CUERPO, alfa)
	# La garganta negra.
	Poligono.relleno(ci, PackedVector2Array([p - dir * tam * 0.2, p + dir.rotated(ang) * tam * 1.3, p + dir * tam * 1.1, p + dir.rotated(-ang) * tam * 1.3]),
		Color(0.0, 0.0, 0.0, alfa))
	for lado in [-1.0, 1.0]:
		var eje: Vector2 = dir.rotated(ang * float(lado))
		var fuera: Vector2 = Vector2(-eje.y, eje.x) * float(lado)
		var raiz: Vector2 = p - dir * tam * 0.35
		var punta: Vector2 = p + eje * tam * 1.6
		var lomo: Vector2 = p + eje * tam * 0.6 + fuera * tam * 0.55
		var dentro: Vector2 = p + eje * tam * 0.7 - fuera * tam * 0.05
		var cen: Vector2 = (raiz + punta + lomo) / 3.0
		Poligono.relleno(ci, PackedVector2Array([cen + (raiz - cen) * 1.15, cen + (lomo - cen) * 1.15, cen + (punta - cen) * 1.15, cen + (dentro - cen) * 1.15]), magenta)
		Poligono.relleno(ci, PackedVector2Array([raiz, lomo, punta, dentro]), cuerpo)
		# Los DIENTES por dentro de la mandibula (hacia la garganta).
		for k in 4:
			var u: float = 0.25 + 0.2 * float(k)
			var b0: Vector2 = raiz.lerp(punta, u) - fuera * tam * 0.05
			var b1: Vector2 = raiz.lerp(punta, u + 0.12) - fuera * tam * 0.05
			var pt: Vector2 = b0.lerp(b1, 0.5) - fuera * tam * 0.28
			Poligono.relleno(ci, PackedVector2Array([b0, pt, b1]), Color(0.96, 0.9, 1.0, alfa))
		# El ojo de cristal en el lomo.
		var po: Vector2 = raiz.lerp(lomo, 0.55)
		var w: float = tam * 0.12
		Poligono.relleno(ci, PackedVector2Array([po + eje * w * 2.4, po + fuera * w, po - eje * w * 2.4, po - fuera * w]), Color(BOCA_CIAN, alfa))
		Poligono.relleno(ci, PackedVector2Array([po + eje * w * 1.7, po + fuera * w * 0.6, po - eje * w * 1.7, po - fuera * w * 0.6]), Color(0.02, 0.0, 0.05, alfa))


func _eclipse_gusano(capa: Node2D, tn: float, t_osc: float, t_luz: float, cierra: float) -> void:
	var sube: float = 1.0 - pow(1.0 - clampf(tn / T_SUBE_BOCA, 0.0, 1.0), 2.0)
	var alfa: float = 1.0 - smoothstep(0.6, 1.0, cierra)
	var alto_max: float = _mm._r * 1.15
	# Donde esta la cabeza: sube, se echa atras (arriba y un poco hacia atras) y cae en picado sobre el centro.
	var t_pic: float = t_osc + T_PICADO                       # desde que empieza el picado
	var arriba: Vector2 = _mm._c + Mod._alto(alto_max * sube) + Vector2(-_mm._r * 0.25, 0.0)
	var atras: float = clampf((t_pic + T_ATRAS_GUSANO) / T_ATRAS_GUSANO, 0.0, 1.0) * (1.0 if t_pic < 0.0 else 0.0)
	arriba += Mod._alto(alto_max * 0.12 * atras) + Vector2(-_mm._r * 0.12 * atras, 0.0)
	var picado: float = clampf(t_pic / T_PICADO, 0.0, 1.0)
	picado = picado * picado
	var cabeza: Vector2 = arriba.lerp(_mm._c + Mod._alto(_mm._r * 0.3), picado)
	# La base: del centro del agujero; al morder, el cuerpo sale del borde de atras (la boca tapa el centro).
	var base: Vector2 = _mm._c.lerp(_mm._c + Vector2(0.0, -_mm._r * 0.95), picado)
	var ctrl: Vector2 = base + Mod._alto(alto_max * (0.9 + 0.4 * picado)) + Vector2(_mm._r * 0.55, 0.0)
	var hundido: float = cierra
	cabeza = cabeza.lerp(_mm._c, hundido)
	ctrl = ctrl.lerp(_mm._c, hundido)
	var grosor: float = _mm._r * 0.3 * sube
	var mordido: bool = picado >= 1.0
	if capa == _mm._suelo:
		# El agujero y sus remolinos (los de la version C).
		var r_h: float = _mm._r * (0.3 + 0.7 * sube) * (1.0 - 0.6 * cierra)
		BarridoAire.brillo(capa, _mm._c, _mm._r * 1.2, Color(BOCA_CUERPO, 0.7 * alfa))
		for i in 14:
			var a0: float = TAU * float(i) / 14.0 - _mm._t * 1.6
			var col: Color = [BOCA_MAGENTA, BOCA_CIAN, ECLIPSE_MORADO][i % 3]
			_mm.voragine._mechon(capa, _mm._c, a0, r_h * 0.8, r_h * 1.25, -1.4, _mm._r * 0.05, Color(col, 0.8 * alfa), float(i), false)
		_mm.sol_mayor._disco(capa, _mm._c, r_h, NEGRO, NEGRO)
		return
	if capa == _mm._delante:
		if not mordido:
			var dir: Vector2 = (_mm._c - cabeza).normalized() if cabeza.distance_squared_to(_mm._c) > 1.0 else Vector2.DOWN
			dir = dir.lerp(Vector2.DOWN, 0.3).normalized()
			_cuerpo_gusano(capa, base, ctrl, cabeza, grosor, _mm._r * 0.25 * (1.0 - picado), alfa)
			_cabeza_gusano(capa, cabeza, dir, grosor * 1.25 * (1.0 + 0.9 * picado), 0.7 + 0.3 * atras, alfa)
		else:
			# EL MORDISCO: el cuerpo detras, subiendo del borde de atras, y la boca cerrada sobre todo el circulo.
			_cuerpo_gusano(capa, base + Vector2(_mm._r * 0.35, 0.0), base + Mod._alto(_mm._r * 0.85) + Vector2(_mm._r * 0.5, 0.0), base + Mod._alto(_mm._r * 0.35) + Vector2(-_mm._r * 0.1, 0.0), grosor * (1.0 - hundido), _mm._r * 0.1, alfa)
			var alto_b: float = _mm._r * 0.85 * (1.0 - hundido)
			_mandibula(capa, -1.0, alto_b, 1.0, alfa)
			_mandibula(capa, 1.0, alto_b, 1.0, alfa)
		return
	if capa == _mm._brillo:
		var alto_c: float = _mm._r * 0.85 * (1.0 - hundido) * 0.25
		if t_osc >= 0.0 and t_osc < 0.3:
			var km: float = t_osc / 0.3
			BarridoAire.brillo(capa, _mm._c + Mod._alto(alto_c), _mm._r * 0.9 * (1.0 - km * 0.4), Color(BOCA_MAGENTA, 0.5 * (1.0 - km)))
		if t_luz >= 0.0 and t_luz < 0.55 and alfa > 0.0:
			var kl: float = t_luz / 0.55
			for k in DIENTES:
				var px: float = lerpf(-_mm._r * 0.9, _mm._r * 0.9, (float(k) + 0.5) / float(DIENTES))
				var p: Vector2 = _mm._c + Vector2(px, 0.0) + Mod._alto(alto_c)
				for sgn in [-1.0, 1.0]:
					_mm.sol_mayor._cuna(capa, p, sgn * PI * 0.5 + 0.3 * sin(float(k) * 2.0), 0.0, 40.0 + 50.0 * kl, 0.18, Color(ECLIPSE_LUZ, (1.0 - kl)))
				BarridoAire.brillo(capa, p, 18.0, Color(1.0, 1.0, 1.0, (1.0 - kl)))

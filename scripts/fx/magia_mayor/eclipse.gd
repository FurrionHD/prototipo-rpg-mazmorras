# ============================================================
# EL ECLIPSE: esquirlas glitch, el camino y la banda de llama, coronas y el eclipse
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const ALTO_MANO := 12.0
# EL ECLIPSE
const V_ORBE_ECLIPSE := 320.0
const T_ENTRE_ECLIPSE := 0.2     # de la oscuridad a la luz
# (27/09: "el efecto no esta centrado en el circulo de daño") el disco va EN el centro del circulo, sin subirlo.
const ALTO_ECLIPSE := 0.0
# LAS DOS VERSIONES que pidio para elegir (27/09: "yo pedia una u otra, damelas por separado"): 0 = CORONA de llamas
# (su segunda referencia), 1 = CORONA DE ESQUIRLAS negras con el filo de colores (su primera referencia),
# 2 = la BOCA del monstruo que sale del agujero y muerde (27/09, su tercera referencia), 3 = el GUSANO entero (la misma
# referencia, "que se le vea la forma": cuerpo en S, cabeza con la boca abierta, se lanza y muerde).
static var eclipse_variante: int = 2   # (27/09: se queda la C, la boca)
const LENGUAS_ECLIPSE := 30
# (27/09: "blanco, amarillo, morado, azul y negro: los colores de esas magias", no un arcoiris)
const CORONA_BLANCA := Color(0.92, 0.95, 1.0)
const ECLIPSE_AZUL := Color(0.45, 0.62, 1.0)
var _semilla: int = 1


# ------------------------------------------------------------
#  EL ECLIPSE (sus referencias: disco negro con corona de llamas blanco-azuladas de borde magenta; esquirlas negras con
#  los bordes partidos en cian, magenta y amarillo, tipo glitch)
# ------------------------------------------------------------
static func t_llega_eclipse(f: CombatFormas.Forma) -> float:
	return Mod.T_CARGA_SOL + maxf(f.ancho - 6.0, 0.0) / V_ORBE_ECLIPSE


# UNA ESQUIRLA de la oscuridad: cristal negro con el filo MORADO a un lado y BLANCO al otro (la oscuridad y la luz:
# 27/09, sin los colores de arcoiris de antes). Dos copias desplazadas y la negra encima.
static func _esquirla_glitch(ci: CanvasItem, pts: PackedVector2Array, off: float, alfa: float) -> void:
	if alfa <= 0.0 or pts.size() < 3:
		return
	var copias: Array = [[Vector2(-off, -off * 0.5), Mod._TGusano.ECLIPSE_MORADO], [Vector2(off, off * 0.5), CORONA_BLANCA]]
	for cp in copias:
		var q := PackedVector2Array()
		for p in pts:
			q.append(p + (cp[0] as Vector2))
		Poligono.relleno(ci, q, Color(cp[1] as Color, 0.9 * alfa))
	Poligono.relleno(ci, pts, Color(Mod._TGusano.NEGRO, alfa))


# EL CAMINO de una llama de la corona: sale del borde en 'a', sube 'largo' y hace una S (y la punta se riza). 'u' de 0
# (el borde) a 1 (la punta). Las capas de una misma llama siguen el MISMO camino y por eso encajan (su referencia).
func _camino_llama(c: Vector2, a: float, r0: float, largo: float, fase: float, u: float) -> Vector2:
	var d := Vector2(cos(a), sin(a))
	var t := Vector2(-d.y, d.x)
	var ola: float = sin(u * 3.2 + fase + _mm._t * 4.0) * largo * 0.17 * u
	var rizo: float = pow(u, 3.0) * largo * 0.22 * sin(fase * 1.7)
	return c + d * (r0 + largo * u) + t * (ola + rizo)


# Una capa de la llama: banda por el camino, de 'u0' a 'u1', con su ancho maximo 'w' (gorda abajo, punta fina).
func _banda_llama(ci: CanvasItem, c: Vector2, a: float, r0: float, largo: float, fase: float, u0: float, u1: float,
		w: float, desvio: float, col: Color) -> void:
	if w <= 0.2 or col.a <= 0.0 or u1 <= u0:
		return
	var n: int = 10
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for k in n + 1:
		var u: float = lerpf(u0, u1, float(k) / float(n))
		var p0: Vector2 = _camino_llama(c, a, r0, largo, fase, u)
		var p1: Vector2 = _camino_llama(c, a, r0, largo, fase, minf(u + 0.03, 1.0))
		var tg: Vector2 = (p1 - p0).normalized() if p1.distance_squared_to(p0) > 0.0001 else Vector2(cos(a), sin(a))
		var nor := Vector2(-tg.y, tg.x)
		var k2: float = float(k) / float(n)
		var ww: float = w * pow(1.0 - k2, 0.8) * (0.75 + 0.35 * sin(minf(k2 * 3.0, 1.0) * PI * 0.5))
		var centro: Vector2 = p0 + nor * desvio * w
		pv.append(centro + nor * ww)
		pv.append(centro - nor * ww)
		pc.append(col)
		pc.append(col)
	for k in n:
		var b: int = k * 2
		pi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# LA CORONA (27/09, tercera, su referencia): una MELENA de llamas en S muy juntas; cada llama es UNA forma con sus capas
# encajadas: el BORDE MORADO (la mas ancha y larga, con la punta en hebra), el CUERPO AZUL, y la VETA BLANCO-AMARILLA
# brillante por dentro. Entre llama y llama, HEBRAS finas que se rizan. Y el ARO BLANCO grueso pegado al disco.
func _corona_eclipse(ci: CanvasItem, c: Vector2, r: float, largo: float, alfa: float) -> void:
	if alfa <= 0.0 or largo <= 0.5:
		return
	var paso: float = floor(_mm._t * 8.0)
	var n: int = LENGUAS_ECLIPSE
	for i in n:
		var a: float = TAU * float(i) / float(n) + _mm._t * 0.2 + 0.08 * sin(float(i) * 2.3)
		var salto: float = MagiaAire._ruido(float(i) + paso * 0.7, float(_semilla % 29))
		var l: float = largo * (0.65 + 0.5 * MagiaAire._ruido(float(i), 4.0) + 0.12 * salto)
		var fase: float = float(i) * 2.1
		var w: float = r * 0.2
		_banda_llama(ci, c, a, r * 0.92, l, fase, 0.0, 1.0, w, 0.0, Color(Mod._TGusano.ECLIPSE_MORADO, alfa))
		_banda_llama(ci, c, a, r * 0.92, l, fase, 0.0, 0.8, w * 0.72, -0.15, Color(ECLIPSE_AZUL, alfa))
		_banda_llama(ci, c, a, r * 0.92, l, fase, 0.0, 0.62, w * 0.3, -0.35, Color(Mod._TGusano.ECLIPSE_LUZ, alfa))
		# La hebra que sale entre esta llama y la siguiente.
		var a2: float = a + PI / float(n)
		_banda_llama(ci, c, a2, r * 0.95, l * 0.8, fase + 1.3, 0.1, 1.0, r * 0.06, 0.0, Color(ECLIPSE_AZUL.lightened(0.3), 0.85 * alfa))
	MagiaAire._TFormasAire._anillo(ci, c, r * 1.04, r * 0.2, Color(ECLIPSE_AZUL.lightened(0.4), alfa))
	MagiaAire._TFormasAire._anillo(ci, c, r * 1.0, r * 0.1, Color(1.0, 1.0, 1.0, alfa))


# LA CORONA DE ESQUIRLAS (version B, su primera referencia): un estallido de pinchos negros alrededor del disco, de
# largos muy distintos, cada uno con el filo desdoblado en MORADO a un lado y BLANCO al otro; en el golpe de luz los
# pinchos se estiran y el filo se enciende en blanco-amarillo.
func _corona_esquirlas(ci: CanvasItem, c: Vector2, r: float, estalla: float, alfa: float) -> void:
	if alfa <= 0.0:
		return
	var n: int = 30
	for i in n:
		var a: float = TAU * (float(i) + 0.4 * (MagiaAire._ruido(float(i), 2.0) - 0.5)) / float(n) + _mm._t * 0.15
		var d := Vector2(cos(a), sin(a))
		var nor := Vector2(-d.y, d.x)
		var largo: float = r * (0.7 + 1.9 * pow(MagiaAire._ruido(float(i), 5.0), 1.5)) * (1.0 + 0.7 * estalla) * alfa
		var w: float = r * (0.16 + 0.14 * MagiaAire._ruido(float(i), 8.0))
		var tuerce: float = (MagiaAire._ruido(float(i), 11.0) - 0.5) * largo * 0.35
		var pts := PackedVector2Array([c + d * r * 0.9 + nor * w, c + d * (r + largo) + nor * tuerce, c + d * r * 0.9 - nor * w * 0.7])
		if estalla > 0.05:
			# Filo encendido de luz.
			var q := PackedVector2Array()
			for p in pts:
				q.append(p + (p - c).normalized() * 2.5)
			Poligono.relleno(ci, q, Color(Mod._TGusano.ECLIPSE_LUZ, 0.9 * estalla * alfa))
		_esquirla_glitch(ci, pts, 2.5, alfa)
	MagiaAire._TFormasAire._anillo(ci, c, r * 1.02, r * 0.12, Color(1.0, 1.0, 1.0, 0.8 * alfa))


func _eclipse(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var tl: float = t_llega_eclipse(_mm.forma)
	var tn: float = _mm._t - tl                                  # desde que nace el disco
	var t_osc: float = tn - Mod.T_FORMA_ECLIPSE                  # desde el golpe de oscuridad
	var t_luz: float = t_osc - T_ENTRE_ECLIPSE               # desde el de luz
	var nace: float = 1.0 - pow(1.0 - clampf(tn / Mod.T_FORMA_ECLIPSE, 0.0, 1.0), 3.0)
	var cierra: float = clampf((t_osc - Mod.T_VIVE_ECLIPSE) / Mod.T_CIERRA_ECLIPSE, 0.0, 1.0)
	var vivo: float = nace * (1.0 - cierra * cierra)
	var disco: Vector2 = _mm._c + Mod._alto(ALTO_ECLIPSE)
	var r_d: float = clampf(_mm._r * 0.24, 22.0, 36.0) * vivo
	var mano: Vector2 = _mm._o + Mod._alto(ALTO_MANO)
	# 1) LA CARGA y el ORBE (negro con el borde blanco) que sube de tu mano al cielo del circulo.
	if tn < 0.0:
		if capa != _mm._delante:
			return
		if _mm._t < Mod.T_CARGA_SOL:
			var kc: float = _mm._t / Mod.T_CARGA_SOL
			_mm.sol_mayor._disco(capa, mano, 2.0 + 5.0 * kc, Mod._TGusano.NEGRO, Mod._TGusano.NEGRO)
			MagiaAire._TFormasAire._anillo(capa, mano, 3.0 + 5.0 * kc, 2.0, Color(CORONA_BLANCA, kc))
			return
		var u: float = clampf((_mm._t - Mod.T_CARGA_SOL) / maxf(tl - Mod.T_CARGA_SOL, 0.01), 0.0, 1.0)
		var p: Vector2 = mano.lerp(disco, u) + Mod._alto(14.0 * sin(u * PI))
		for k in 5:
			var uk: float = u - 0.07 * float(k + 1)
			if uk < 0.0:
				break
			var pk: Vector2 = mano.lerp(disco, uk) + Mod._alto(14.0 * sin(uk * PI))
			MagiaAire._TFormasAire._anillo(capa, pk, 4.0 - 0.5 * float(k), 1.6, Color(Mod._TGusano.ECLIPSE_MORADO if k % 2 == 0 else Mod._TGusano.ECLIPSE_LUZ, 0.8 - 0.14 * float(k)))
		_mm.sol_mayor._disco(capa, p, 6.0, Mod._TGusano.NEGRO, Mod._TGusano.NEGRO)
		MagiaAire._TFormasAire._anillo(capa, p, 6.0, 2.0, Color(CORONA_BLANCA, 1.0))
		return
	if vivo <= 0.0 and cierra >= 1.0:
		return
	if eclipse_variante == 2:
		_mm.gusano._eclipse_boca(capa, tn, t_osc, t_luz, cierra)
		return
	if eclipse_variante == 3:
		_mm.gusano._eclipse_gusano(capa, tn, t_osc, t_luz, cierra)
		return
	if capa == _mm._suelo:
		# LA SOMBRA que se traga el circulo (mas negra en el golpe de oscuridad) y luego la LUZ que lo barre.
		var osc: float = clampf(tn / Mod.T_FORMA_ECLIPSE, 0.0, 1.0) * 0.45 + (0.35 * exp(-maxf(t_osc, 0.0) * 3.0) if t_osc >= 0.0 else 0.0)
		BarridoAire.brillo(capa, _mm._c, _mm._r * 1.1, Color(Mod._TGusano.NEGRO, osc * (1.0 - cierra)))
		if t_luz >= 0.0 and t_luz < 0.6:
			var kl: float = t_luz / 0.6
			var fr: float = _mm._r * (1.0 - pow(1.0 - kl, 2.0))
			MagiaAire._TFormasAire._anillo(capa, _mm._c, fr, 12.0, Color(CORONA_BLANCA, 0.7 * (1.0 - kl)))
			MagiaAire._TFormasAire._anillo(capa, _mm._c, fr, 5.0, Color(Mod._TGusano.ECLIPSE_LUZ, 0.8 * (1.0 - kl)))
		# El borde del circulo, una raya de luz fria mientras dura (que se sepa hasta donde llega).
		MagiaAire._TFormasAire._anillo(capa, _mm._c, _mm._r, 4.0, Color(CORONA_BLANCA, 0.25 * vivo))
		return
	if capa == _mm._delante:
		# LAS ESQUIRLAS del golpe de oscuridad (solo en la version B): cristales negros afilados que salen del disco
		# hacia fuera por todo el circulo y caen, con el filo de colores.
		if eclipse_variante == 1 and t_osc >= 0.0 and t_osc < 0.75:
			var ke: float = t_osc / 0.75
			for ez in _mm._esquirlas:
				var d: float = _mm._r * float(ez["d"]) * (1.0 - pow(1.0 - minf(1.0, ke * 1.5), 2.0))
				var dir: Vector2 = ez["dir"]
				var h: float = ALTO_ECLIPSE * (1.0 - minf(1.0, ke * 1.3)) * float(ez["alto"])
				var base: Vector2 = _mm._c + dir * d + Mod._alto(h)
				var largo: float = float(ez["largo"]) * (1.0 - ke * 0.4)
				var ancho: float = float(ez["ancho"])
				var eje: Vector2 = (dir + Vector2(0.0, -0.3 * (1.0 - ke))).normalized()
				var nor := Vector2(-eje.y, eje.x)
				var pts := PackedVector2Array([base - eje * largo * 0.3 + nor * ancho, base + eje * largo,
					base - eje * largo * 0.3 - nor * ancho * 0.6])
				_esquirla_glitch(capa, pts, 3.0, 1.0 - smoothstep(0.7, 1.0, ke))
		# EL DISCO y su CORONA: negro puro, con las llamas alrededor; en el golpe de luz la corona ESTALLA hacia fuera.
		var estalla: float = 0.0
		if t_luz >= 0.0:
			estalla = exp(-t_luz * 4.0) * minf(1.0, t_luz * 20.0)
		if eclipse_variante == 1:
			_corona_esquirlas(capa, disco, r_d, estalla, vivo)
		else:
			var largo_c: float = r_d * (2.2 + 1.8 * estalla) * (0.6 + 0.4 * vivo)
			_corona_eclipse(capa, disco, r_d, largo_c, vivo)
		_mm.sol_mayor._disco(capa, disco, r_d, Mod._TGusano.NEGRO, Mod._TGusano.NEGRO)
		MagiaAire._TFormasAire._anillo(capa, disco, r_d, 2.5, Color(CORONA_BLANCA, vivo))
		return
	if capa == _mm._brillo:
		# El resplandor frio del borde del disco; el FOGONAZO del golpe de luz y sus PETALOS de luz por todo el circulo;
		# y el destello al cerrarse.
		# (un aro, no un brillo encima: el disco tiene que seguir negro)
		MagiaAire._TFormasAire._anillo(capa, disco, r_d * 1.15, r_d * 0.5, Color(CORONA_BLANCA, 0.3 * vivo))
		if t_luz >= 0.0 and t_luz < 0.5:
			var kf: float = t_luz / 0.5
			# (un aro, no un brillo encima: el disco sigue negro tambien en la luz)
			MagiaAire._TFormasAire._anillo(capa, disco, r_d * (1.6 + 1.5 * kf), r_d * 1.2, Color(Mod._TGusano.ECLIPSE_LUZ, 0.5 * (1.0 - kf)))
			for i in 10:
				var a: float = TAU * float(i) / 10.0 + 0.3
				var l2: float = _mm._r * (0.5 + 0.6 * kf) * (0.8 + 0.2 * float(i % 2))
				# Desde el BORDE del disco (no desde el centro: cruzaban por encima del negro).
				_mm.sol_mayor._cuna(capa, disco, a, r_d * 1.1, r_d * 1.1 + l2, 0.16, Color(Mod._TGusano.ECLIPSE_LUZ, 0.6 * (1.0 - kf)))
				_mm.sol_mayor._cuna(capa, disco, a, r_d * 1.1, r_d * 1.1 + l2 * 0.8, 0.08, Color(1.0, 1.0, 1.0, 0.8 * (1.0 - kf)))
		if cierra > 0.0 and cierra < 1.0:
			BarridoAire.destello(capa, disco, 34.0 * (1.0 - cierra), Color(CORONA_BLANCA, 1.0 - cierra), 0.4)

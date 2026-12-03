# ============================================================
# LLAMAS, AGUA, LOSAS Y EL SHOCK: calor, llama, gotas, esquirlas, losas y el shock termico
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const T_AGUA_NACE := 0.08        # la esfera de agua empieza a juntarse
const T_AGUA_BAJA := 0.16        # lo que tarda en caer
const T_AGUA_CAE := 0.46         # cuando toca el suelo (el golpe de agua va detras del de fuego)
const ALTO_AGUA := 55.0
const OBSIDIANA := Color(0.07, 0.05, 0.1)
const OBSIDIANA_BRILLO := Color(0.42, 0.36, 0.62)
const OBSIDIANA_CARA := Color(0.66, 0.6, 0.92)     # la cara de los pinchos (que se lean sobre el suelo negro)
const VAPOR := Color(0.72, 0.74, 0.78)
const AGUA_MEDIA := Color(0.3, 0.55, 0.92)
const VAPOR_CLARO := Color(0.95, 0.96, 0.98)


# ------------------------------------------------------------
#  EL SHOCK TERMICO (todo en el sitio, 26/09: "que ocurra directo en el sitio, no lanzandolo desde el personaje")
# ------------------------------------------------------------
# Lo que va del suelo al rojo a 'u' (0 centro .. 1 borde): el frente sale del centro como 1 - (1 - k)^2.
static func _llega_calor(u: float) -> float:
	return Mod.T_CALIENTA * (1.0 - sqrt(1.0 - clampf(u, 0.0, 1.0)))


# UNA ESQUIRLA DE OBSIDIANA: cristal negro afilado (3-4 puntas) con una cara brillante violacea y una veta de lava.
# UNA LLAMA de las de sus referencias (fuego estilizado): silueta llena que nace redonda en 'base' y sube en una punta
# que se mece, con una segunda punta a un lado; cuatro capas de tono plano (roja, naranja, amarilla y el nucleo casi
# blanco), cada una mas pequeña y pegada a la base. Cambia de forma a saltos ('paso') como el fuego de pixel.
func _llama(ci: CanvasItem, base: Vector2, tam: float, sem: float, paso: float) -> void:
	if tam <= 0.5:
		return
	var capas: Array = [[1.0, MagiaAire._TLava.FUEGO_ROJO], [0.74, MagiaAire._TLava.FUEGO_NARANJA], [0.5, MagiaAire._TLava.FUEGO_AMARILLO],
		[0.26, MagiaAire._TLava.FUEGO_BLANCO]]
	var alto: float = tam * (3.2 + 1.2 * MagiaAire._ruido(paso, sem))
	var ancho: float = tam * 1.05
	var lado: float = -1.0 if MagiaAire._ruido(paso + 7.0, sem) < 0.5 else 1.0
	var mece: float = (MagiaAire._ruido(paso + 3.0, sem) - 0.5) * tam * 1.4
	for cp in capas:
		var e: float = float(cp[0])
		var h: float = alto * (0.35 + 0.65 * e)
		var w: float = ancho * e
		var b: Vector2 = base + Vector2(0.0, -w * 0.15)
		var pts := PackedVector2Array()
		var m: int = 8
		# Lado izquierdo de abajo arriba, la punta y el derecho de arriba abajo, y la panza redonda por debajo.
		for side in [-1.0, 1.0]:
			for k in m + 1:
				if side > 0.0 and k == 0:
					continue   # la punta ya la puso el lado izquierdo
				var kk: int = k if side < 0.0 else m - k
				var u: float = float(kk) / float(m)
				# Ancha abajo (la panza) y afilandose hasta la punta, sin tramos de ancho cero (Godot no rellena
				# un contorno con puntos repetidos en linea).
				var wu: float = w * pow(1.0 - u, 0.8) * (0.8 + 0.3 * sin(minf(u * 2.5, 1.0) * PI * 0.5))
				# La segunda punta: un lobulo que sale a un lado a media altura.
				if side == lado and u > 0.45 and u < 0.75:
					wu += w * 0.55 * sin((u - 0.45) / 0.3 * PI) * (1.0 - absf(u - 0.6) * 3.0)
				var x: float = side * wu + mece * u * u
				pts.append(b + Vector2(x, -h * u))
		for k in 5:
			var a: float = PI * float(k + 1) / 6.0
			pts.append(b + Vector2(cos(a) * w * 0.85, sin(a) * w * 0.45))
		if Geometry2D.triangulate_polygon(pts).size() > 0:
			Poligono.relleno(ci, pts, cp[1])


# UNA GOTA/ESFERA DE AGUA de contorno que tiembla, estirada en vertical 'estira' veces.
func _gota_agua(ci: CanvasItem, c: Vector2, r: float, estira: float, col: Color) -> void:
	if r <= 0.3:
		return
	var n: int = 18
	var pts := PackedVector2Array()
	for k in n:
		var a: float = TAU * float(k) / float(n)
		var rr: float = r * (1.0 + 0.07 * sin(a * 3.0 + _mm._t * 18.0) + 0.04 * sin(a * 5.0 - _mm._t * 11.0))
		pts.append(c + Vector2(cos(a) * rr / sqrt(estira), sin(a) * rr * estira))
	Poligono.relleno(ci, pts, col)


static func _esquirla(ci: CanvasItem, p: Vector2, tam: float, giro: float, lados: int, sem: float, alfa: float,
		brasa: float) -> void:
	if tam <= 0.4 or alfa <= 0.0:
		return
	var pts := PackedVector2Array()
	for k in lados:
		var a: float = giro + TAU * float(k) / float(lados) + 0.5 * (MagiaAire._ruido(float(k), sem) - 0.5)
		var rr: float = tam * (0.55 + 0.6 * MagiaAire._ruido(float(k) + 3.0, sem))
		if k == 0:
			rr = tam * 1.5   # una punta larga
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	Poligono.relleno(ci, pts, Color(OBSIDIANA, alfa))
	# La cara que brilla: el triangulo entre el centro y las dos primeras puntas.
	Poligono.relleno(ci, PackedVector2Array([p, pts[0], pts[1]]), Color(OBSIDIANA_BRILLO, 0.85 * alfa))
	# La veta de lava que aun queda dentro, apagandose.
	if brasa > 0.0:
		var m: Vector2 = p.lerp(pts[lados - 1], 0.5)
		Poligono.relleno(ci, PackedVector2Array([p, m + (pts[lados - 1] - p).orthogonal().normalized() * tam * 0.18,
			m.lerp(pts[lados - 1], 0.6)]), Color(MagiaAire._TLava.LAVA_CLARA, brasa * alfa))


# LAS LOSAS del circulo (como las del Mar de brasas, que le gustaron): anillos partidos en sectores con los vertices
# movidos, el borde de fuera quebrado (nada de cortes rectos) y cada losa encogida hacia su centro: el hueco es la
# grieta por la que se ve la lava. Puntos relativos al centro; 'u' = lo lejos del centro (0..1).
func _losas_circulo() -> Array:
	var out: Array = []
	var anillos: Array = [[0.0, 0.3, 3], [0.3, 0.64, 6], [0.64, 1.0, 9]]
	var jit: Dictionary = {}
	for an in anillos:
		var n: int = int(an[2])
		var giro: float = _mm._rng.randf_range(0.0, TAU)
		for k in n:
			var a0: float = giro + TAU * float(k) / float(n)
			var a1: float = giro + TAU * float(k + 1) / float(n)
			var r0: float = float(an[0]) * _mm._r
			var r1: float = float(an[1]) * _mm._r
			var pts: Array = []
			# Borde de fuera en 3 tramos (con ruido), y el de dentro igual pero al reves.
			for q in 4:
				var a: float = lerpf(a0, a1, float(q) / 3.0)
				var ruido: float = 0.0 if q == 0 or q == 3 else _mm._rng.randf_range(-0.06, 0.06) * _mm._r
				pts.append(Vector2(cos(a), sin(a)) * (r1 + ruido))
			if r0 > 0.5:
				for q in range(3, -1, -1):
					var a2: float = lerpf(a0, a1, float(q) / 3.0)
					var ruido2: float = 0.0 if q == 0 or q == 3 else _mm._rng.randf_range(-0.04, 0.04) * _mm._r
					pts.append(Vector2(cos(a2), sin(a2)) * (r0 + ruido2))
			else:
				pts.append(Vector2.ZERO)
			var cen := Vector2.ZERO
			for q2 in pts:
				cen += q2
			cen /= float(pts.size())
			var poly := PackedVector2Array()
			for q3 in pts:
				var d: Vector2 = (q3 as Vector2) - cen
				poly.append(cen + d * maxf(0.0, 1.0 - 2.2 / maxf(d.length(), 1.0)))
			out.append({"pts": poly, "cen": cen, "u": clampf(cen.length() / _mm._r, 0.0, 1.0)})
	return out


# La losa encogida hacia su centro a 'k' de su tamaño (al desmoronarse).
func _losa_encogida(ci: CanvasItem, lo: Dictionary, k: float, col: Color, brillo: Color) -> void:
	var cen: Vector2 = lo["cen"]
	var pts := PackedVector2Array()
	for q in (lo["pts"] as PackedVector2Array):
		pts.append(cen + (q - cen) * k + Vector2(0.0, (1.0 - k) * 2.0))
	_losa(ci, {"pts": pts, "cen": cen}, col, brillo)


func _losa(ci: CanvasItem, lo: Dictionary, col: Color, brillo: Color) -> void:
	var poly: PackedVector2Array = lo["pts"]
	var pv := PackedVector2Array()
	for q in poly:
		pv.append(_mm._c + q)
	if Geometry2D.triangulate_polygon(pv).size() == 0:
		return
	Poligono.relleno(ci, pv, col)
	# La cara que brilla (de obsidiana, o la parte mas caliente de la losa al rojo).
	if brillo.a > 0.0 and pv.size() >= 3:
		var cen: Vector2 = _mm._c + (lo["cen"] as Vector2)
		Poligono.relleno(ci, PackedVector2Array([cen, pv[0], pv[1]]), brillo)


# Lo que queda de lo que esta a 'u' del centro (1 entero .. 0 ya se ha ido).
func _queda_shock(u: float) -> float:
	var t0: float = Mod.T_ROMPE + Mod.T_VIVE_OBSIDIANA + clampf(u, 0.0, 1.0) * Mod.T_BARRE_SHOCK
	return 1.0 - clampf((_mm._t - t0) / Mod.T_DESHACE_SHOCK, 0.0, 1.0)


func _shock(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var t_cae: float = _mm._t - T_AGUA_CAE                        # desde que el agua toca el suelo
	var t_rompe: float = _mm._t - Mod.T_ROMPE                         # desde que revienta en obsidiana
	var enfria: float = clampf(t_cae / 0.18, 0.0, 1.0)        # rojo -> negro, desde el centro
	# (26/09, su regla: las areas se van en el mismo orden en que nacen) SE DESHACE DESDE EL CENTRO: 'fin' es lo que
	# queda de lo de en medio y _queda_shock(u) lo de cada sitio; el borde es lo ultimo en irse.
	var fin: float = _queda_shock(1.0)
	if capa == _mm._suelo:
		# LA LAVA de debajo, que asoma por las grietas entre losas: se enciende con el frente y se apaga tras el agua.
		var k_rojo: float = clampf(_mm._t / Mod.T_CALIENTA, 0.0, 1.0)
		var frente: float = _mm._r * (1.0 - pow(1.0 - k_rojo, 2.0))
		var brasa: float = (1.0 - clampf(t_cae / 1.0, 0.0, 1.0) * 0.8) * _queda_shock(0.0)
		BarridoAire.brillo(capa, _mm._c, frente * 1.2, Color(MagiaAire._TLava.FUEGO_ROJO, 0.5 * brasa))
		_mm.sol_mayor._disco(capa, _mm._c, frente, Color(MagiaAire._TLava.LAVA_CLARA, brasa), Color(MagiaAire.LAVA, brasa))
		if k_rojo < 1.0:
			MagiaAire._TFormasAire._anillo(capa, _mm._c, frente, 5.0, Color(MagiaAire._TLava.LAVA_CLARA, 0.9))
		# LAS LOSAS: al rojo cuando les llega el frente, NEGRAS (obsidiana) cuando les llega el frio del agua (tambien
		# desde el centro), y al reventar se levantan un pelo y se apagan.
		var frio: float = _mm._r * (1.0 - pow(1.0 - enfria, 2.0)) * 1.05
		for lo in _mm._rayos:
			var u: float = float(lo["u"])
			var t_l: float = _mm._t - _llega_calor(u)
			var queda: float = _queda_shock(u)
			if t_l < 0.0 or queda <= 0.0:
				continue
			var nace: float = clampf(t_l / 0.08, 0.0, 1.0)
			if (lo["cen"] as Vector2).length() <= frio and enfria > 0.0:
				if queda < 1.0:
					# Se DESMORONA: el polvo que suelta, y la losa encogiendose hacia su centro.
					var cen_l: Vector2 = _mm._c + (lo["cen"] as Vector2)
					BarridoAire.brillo(capa, cen_l, _mm._r * 0.12 * (1.6 - queda), Color(SueloRoto.POLVO, 0.55 * sin(queda * PI)))
					_losa_encogida(capa, lo, queda, Color(OBSIDIANA, queda), Color(OBSIDIANA_BRILLO, 0.7 * queda))
				else:
					_losa(capa, lo, Color(OBSIDIANA, 1.0), Color(OBSIDIANA_BRILLO, 0.7))
			else:
				var cal: Color = MagiaAire._TLava.FUEGO_ROJO.lerp(MagiaAire.LAVA, 0.35 + 0.3 * MagiaAire._ruido(u * 10.0, 2.0))
				_losa(capa, lo, Color(cal.darkened(0.25), nace), Color(MagiaAire._TLava.LAVA_CLARA, 0.55 * nace))
		# Los CHARCOS de la salpicadura, que se evaporan.
		if t_cae >= 0.0 and t_cae < 0.6:
			var ks: float = t_cae / 0.6
			MagiaAire._TFormasAire._anillo(capa, _mm._c, _mm._r * (0.3 + 0.8 * (1.0 - pow(1.0 - ks, 2.0))), 5.0,
				Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.85 * (1.0 - ks)))
		return
	if capa == _mm._delante:
		# (26/09: "el fuego se puede mejorar") LLAMAS GRANDES de las suyas: siluetas llenas en cuatro tonos que se mecen
		# y cambian a saltos; un MURO de llamas corre con el frente al rojo, y ASCUAS que suben. Se apagan con el agua
		# (desde el centro, como el frio). De atras hacia delante, para que las de delante tapen a las de atras.
		if enfria < 1.0:
			var paso: float = floor(_mm._t * 12.0)
			var k_fr: float = clampf(_mm._t / Mod.T_CALIENTA, 0.0, 1.0)
			var r_fr: float = _mm._r * (1.0 - pow(1.0 - k_fr, 2.0))
			var frio_l: float = _mm._r * (1.0 - pow(1.0 - enfria, 2.0)) * 1.05
			var orden: Array = []
			for ll in _mm._gotas:
				var u: float = float(ll["d"])
				var t_ll: float = _mm._t - _llega_calor(u)
				if t_ll < 0.0:
					continue
				var pl: Vector2 = _mm._c + Vector2(cos(float(ll["a"])), sin(float(ll["a"]))) * _mm._r * u
				if enfria > 0.0 and u * _mm._r <= frio_l:
					continue
				var viva: float = clampf(t_ll / 0.09, 0.0, 1.0)
				orden.append([pl, float(ll["tam"]) * viva, float(ll["sem"])])
			# El muro: llamas en el frente mientras avanza.
			if k_fr < 1.0:
				for j in 14:
					var a_m: float = TAU * float(j) / 14.0 + 0.2 * MagiaAire._ruido(float(j), 2.0)
					orden.append([_mm._c + Vector2(cos(a_m), sin(a_m)) * r_fr, 4.5 * (1.0 - k_fr * 0.4), float(j) * 3.7])
			orden.sort_custom(func(x, y): return (x[0] as Vector2).y < (y[0] as Vector2).y)
			for o in orden:
				_llama(capa, o[0], float(o[1]), float(o[2]), paso)
			# Las ascuas que suben del suelo al rojo.
			for m in _mm._motas:
				var tm: float = fmod(_mm._t * 0.9 + float(m["d"]) * 0.1, 0.6)
				var pa: Vector2 = _mm._c + Vector2(cos(float(m["a"])), sin(float(m["a"]))) * _mm._r * 0.6 * (float(m["d"]) / 14.0) \
					+ Mod._alto(tm * 70.0) + Vector2(sin(_mm._t * 6.0 + float(m["a"])) * 3.0, 0.0)
				_mm.sol_mayor._disco(capa, pa, float(m["tam"]) * (1.0 - tm / 0.6), Color(MagiaAire._TLava.FUEGO_AMARILLO, 1.0 - enfria),
					Color(MagiaAire._TLava.FUEGO_NARANJA, 1.0 - enfria))
		# LA ESFERA DE AGUA: se junta sobre el centro y cae de golpe.
		var t_esfera: float = _mm._t - T_AGUA_NACE
		if t_esfera >= 0.0 and t_cae < 0.0:
			var kf: float = clampf(t_esfera / 0.14, 0.0, 1.0)
			var kc: float = clampf((_mm._t - (T_AGUA_CAE - T_AGUA_BAJA)) / T_AGUA_BAJA, 0.0, 1.0)
			var h: float = ALTO_AGUA * (1.0 - kc * kc)
			var r_e: float = clampf(_mm._r * 0.45, 16.0, 28.0) * (0.3 + 0.7 * kf)
			var pe: Vector2 = _mm._c + Mod._alto(h)
			# Gotas que se juntan en la esfera mientras se forma.
			for m in _mm._motas:
				var km: float = clampf(t_esfera / 0.14, 0.0, 1.0)
				var desde: Vector2 = pe + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * float(m["d"]) * 2.0
				if km < 1.0:
					_mm.sol_mayor._disco(capa, desde.lerp(pe, km), float(m["tam"]) * 1.3, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.9), Color(MagiaAire._TAndanadaOla.AGUA, 0.8))
			# Estirada al caer (una gota gorda), en tonos planos: el borde hondo, el cuerpo, la cara clara y el reflejo;
			# el contorno tiembla (agua viva) y suelta gotas por arriba al bajar.
			var estira: float = 1.0 + 0.35 * kc
			# (26/09: "el agua tiene mucho borde") sin borde oscuro: un halo suave, el cuerpo, la parte de abajo algo
			# mas honda, un remolino de espuma que gira dentro y el reflejo.
			BarridoAire.brillo(capa, pe, r_e * 1.5, Color(MagiaAire._TAndanadaOla.AGUA, 0.35))
			_gota_agua(capa, pe, r_e, estira, Color(AGUA_MEDIA, 0.95))
			_gota_agua(capa, pe + Vector2(-r_e * 0.14, -r_e * 0.16 * estira), r_e * 0.7, estira, Color(MagiaAire._TAndanadaOla.AGUA, 0.9))
			# Dos medias lunas de ESPUMA que giran dentro (bandas rellenas, no puntos).
			for j in 2:
				var a_e: float = _mm._t * 7.0 + PI * float(j)
				var pts_e := PackedVector2Array()
				var n_e: int = 8
				for q in n_e + 1:
					var u0: float = float(q) / float(n_e)
					var ang: float = a_e + u0 * 2.0
					var rr0: float = r_e * 0.66
					var w0: float = r_e * 0.1 * sin(u0 * PI)
					pts_e.append(pe + Vector2(cos(ang) / sqrt(estira), sin(ang) * estira) * (rr0 + w0))
				for q in range(n_e, -1, -1):
					var u1: float = float(q) / float(n_e)
					var ang1: float = a_e + u1 * 2.0
					var w1: float = r_e * 0.1 * sin(u1 * PI)
					pts_e.append(pe + Vector2(cos(ang1) / sqrt(estira), sin(ang1) * estira) * (r_e * 0.66 - w1))
				if Geometry2D.triangulate_polygon(pts_e).size() > 0:
					Poligono.relleno(capa, pts_e, Color(MagiaAire._TAndanadaOla.ESPUMA, 0.85))
			_gota_agua(capa, pe + Vector2(-r_e * 0.32, -r_e * 0.34 * estira), r_e * 0.26, estira, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.9))
			_mm.sol_mayor._disco(capa, pe + Vector2(-r_e * 0.38, -r_e * 0.44 * estira), r_e * 0.1, Color.WHITE, Color.WHITE)
			if kc > 0.0:
				for j in 4:
					var pj: Vector2 = pe + Mod._alto(r_e * (1.2 + 0.5 * float(j)) * kc) + Vector2((float(j) - 1.5) * r_e * 0.35, 0.0)
					_gota_agua(capa, pj, r_e * (0.18 - 0.03 * float(j)), 1.4, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.9 * (1.0 - kc * 0.5)))
		# EL VAPOR: bocanadas grises blancas que suben y se abren al tocar el agua el suelo rojo.
		if t_cae >= 0.0:
			for v in _mm._trozos:
				var tv: float = t_cae - float(v["t0"]) * 0.25
				var kv: float = tv / float(v["vida"])
				if kv < 0.0 or kv >= 1.0:
					continue
				var pv: Vector2 = _mm._c + (v["dir"] as Vector2) * _mm._r * float(v["d"]) * (0.4 + 0.6 * kv) \
					+ Mod._alto(6.0 + float(v["sube"]) * kv)
				var rv: float = float(v["tam"]) * (0.6 + 1.2 * kv)
				_mm.sol_mayor._disco(capa, pv, rv, Color(VAPOR, 0.75 * sin(kv * PI)), Color(VAPOR, 0.0))
				_mm.sol_mayor._disco(capa, pv + Vector2(-rv * 0.2, -rv * 0.25), rv * 0.55, Color(VAPOR_CLARO, 0.6 * sin(kv * PI)),
					Color(VAPOR_CLARO, 0.0))
		# LOS PINCHOS DE OBSIDIANA que brotan del suelo al reventar, y las ESQUIRLAS que saltan.
		if t_rompe >= 0.0 and fin > 0.0:
			for pz in _mm._esquirlas:
				if bool(pz["pincho"]):
					var kp: float = clampf((t_rompe - float(pz["t0"])) / 0.08, 0.0, 1.0)
					var q_p: float = _queda_shock(float(pz["d"]))
					if kp <= 0.0 or q_p <= 0.0:
						continue
					var base: Vector2 = _mm._c + (pz["dir"] as Vector2) * _mm._r * float(pz["d"])
					# Al irse se HUNDE en el suelo (se acorta) y se oscurece.
					var alto_p: float = float(pz["tam"]) * 3.2 * (1.0 - pow(1.0 - kp, 3.0)) * q_p
					var w: float = float(pz["tam"]) * 0.7
					var incl: Vector2 = (pz["dir"] as Vector2) * alto_p * 0.35
					var punta: Vector2 = base + Mod._alto(alto_p) + incl
					Poligono.relleno(capa, PackedVector2Array([base + Vector2(-w, 0.0), punta, base + Vector2(w, 0.0),
						base + Vector2(0.0, w * 0.4)]), Color(OBSIDIANA, fin))
					Poligono.relleno(capa, PackedVector2Array([base + Vector2(-w, 0.0), punta, base + Vector2(-w * 0.1, 0.0)]),
						Color(OBSIDIANA_CARA, fin))
					var brasa_p: float = 1.0 - clampf(t_rompe / 0.7, 0.0, 1.0)
					if brasa_p > 0.0:
						Poligono.relleno(capa, PackedVector2Array([base + Vector2(w * 0.15, 0.0), base.lerp(punta, 0.55),
							base + Vector2(w * 0.45, 0.0)]), Color(MagiaAire._TLava.LAVA_CLARA, brasa_p * fin))
				else:
					var ke: float = (t_rompe - float(pz["t0"])) / 0.75
					if ke < 0.0 or ke >= 1.0:
						continue
					var te: float = ke * 0.75
					var p0: Vector2 = _mm._c + (pz["dir"] as Vector2) * _mm._r * float(pz["d"])
					var vel: Vector2 = pz["vel"]
					var h2: float = maxf(0.0, vel.y * te - 160.0 * te * te)
					var pe2: Vector2 = p0 + (pz["dir"] as Vector2) * vel.x * te + Mod._alto(h2)
					_esquirla(capa, pe2, float(pz["tam"]) * (1.0 - ke * 0.3), float(pz["giro"]) + te * float(pz["gira"]),
						int(pz["lados"]), float(pz["sem"]), 1.0 - smoothstep(0.75, 1.0, ke), 1.0 - ke)
		return
	if capa == _mm._brillo:
		# El resplandor del calor y el fogonazo del choque (agua contra roca al rojo) y el crujido al reventar.
		if enfria < 1.0:
			var k_r: float = clampf(_mm._t / Mod.T_CALIENTA, 0.0, 1.0)
			BarridoAire.brillo(capa, _mm._c + Mod._alto(6.0), _mm._r * (0.3 + 0.7 * k_r), Color(MagiaAire._TLava.FUEGO_NARANJA, 0.3 * (1.0 - enfria)))
		if t_cae >= 0.0 and t_cae < 0.22:
			var kf2: float = t_cae / 0.22
			BarridoAire.brillo(capa, _mm._c + Mod._alto(4.0), _mm._r * 0.8 * (1.0 - kf2 * 0.4), Color(VAPOR_CLARO, 0.5 * (1.0 - kf2)))
		# La base de cada pincho brilla a lava un rato (asi se leen sobre el suelo negro).
		if t_rompe >= 0.0 and fin > 0.0:
			var kb: float = 1.0 - clampf(t_rompe / 0.8, 0.0, 1.0)
			for pz in _mm._esquirlas:
				if bool(pz["pincho"]):
					var bp: Vector2 = _mm._c + (pz["dir"] as Vector2) * _mm._r * float(pz["d"])
					BarridoAire.brillo(capa, bp, float(pz["tam"]) * 2.2, Color(MagiaAire.LAVA, 0.55 * kb * fin))
		if t_rompe >= 0.0 and t_rompe < 0.3:
			var kr: float = t_rompe / 0.3
			BarridoAire.destello(capa, _mm._c + Mod._alto(6.0), _mm._r * 0.55 * (1.0 - kr * 0.5), Color(MagiaAire._TLava.LAVA_CLARA, 1.0 - kr), 0.35)

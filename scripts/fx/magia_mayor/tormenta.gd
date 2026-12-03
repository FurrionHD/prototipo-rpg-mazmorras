# ============================================================
# LA TORMENTA: la nube, sus bandas, la tormenta y los rayos
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const T_LLUEVE_TORMENTA := 1.75  # lo que llueve (los 20 golpes caen en ~1,3 s)
const T_GOTA_TORMENTA := 0.32
const ALTO_NUBE_TORMENTA := 62.0
const R_OJO_TORMENTA := 0.2      # el ojo, en fraccion del radio
const NUBE_HONDA := Color(0.1, 0.12, 0.19)
const NUBE_MEDIA := Color(0.33, 0.38, 0.5)
const BORLAS_NUBE := 16
const CIELO_OJO := Color(0.55, 0.75, 1.0)


func _t_se_va_tormenta() -> float:
	return t_llega_tormenta(_mm.forma) + Mod.T_FORMA_NUBE + T_LLUEVE_TORMENTA


static func t_llega_tormenta(_f: CombatFormas.Forma) -> float:
	return Mod.T_CARGA_SOL + Mod.T_SUBE_VIENTO


func _pos_nube(a: float, u: float) -> Vector2:
	# Un punto de la nube: angulo 'a' y fraccion 'u' del radio (el ojo en u ~ R_OJO), en el aire.
	return _mm._c + Vector2(cos(a), sin(a)) * _mm._r * u + Mod._alto(ALTO_NUBE_TORMENTA)


# UNA BANDA DE NUBE que se enrosca alrededor de 'c' de 'r0' (el ojo) a 'r1' en 'vuelta' radianes: gorda por el
# medio y redondeada en las puntas, con BULTOS en el borde de fuera (discos del mismo tono que se funden con ella).
func _banda_nube(ci: CanvasItem, c: Vector2, a0: float, r0: float, r1: float, vuelta: float, ancho: float, col: Color,
		sem: float) -> void:
	if ancho <= 0.5 or col.a <= 0.0:
		return
	var n: int = 16
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for k in n + 1:
		var u: float = float(k) / float(n)
		var ang: float = a0 - vuelta * u
		var rr: float = lerpf(r0, r1, u)
		var d := Vector2(cos(ang), sin(ang))
		var w: float = ancho * pow(sin(u * PI), 0.45)
		pv.append(c + d * (rr + w * 0.6))
		pv.append(c + d * maxf(rr - w * 0.6, r0 * 0.9))
		pc.append(col)
		pc.append(col)
		# Los bultos del borde de fuera.
		if k > 0 and k < n and k % 2 == 0 and ancho > _mm._r * 0.2:
			var rb: float = w * (0.45 + 0.25 * MagiaAire._ruido(float(k), sem))
			ci.draw_circle(c + d * (rr + w * 0.45), rb, col)
	for k in n:
		var b: int = k * 2
		pi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# LA NUBE (26/09, tercera: "cerrada, no acabada en puntas; que parezca una nube"): un bulto REDONDO con el borde en
# BORLAS de distintos tamaños (la sombra honda por debajo, el cuerpo y la luz arriba en cada borla), y POR DENTRO la
# espiral en un tono mas claro que se enrosca hacia el OJO, que es un hueco oscuro con el borde encendido. Se forma
# creciendo desde el ojo y al irse el ojo se abre.
func _nube_tormenta(ci: CanvasItem, forma_n: float, viva: float, giro: float, r_ojo: float) -> void:
	var c: Vector2 = _mm._c + Mod._alto(ALTO_NUBE_TORMENTA)
	var R: float = _mm._r * lerpf(0.5, 1.0, forma_n)
	var n_b: int = BORLAS_NUBE
	# 1) La SOMBRA de debajo: las borlas y el cuerpo, un pelo mas abajo y mas oscuros.
	for pasada in 2:
		var col: Color = NUBE_HONDA if pasada == 0 else MagiaAire._TLluviaOrbes.NUBE
		var off: Vector2 = Vector2(0.0, 6.0) if pasada == 0 else Vector2.ZERO
		_mm.sol_mayor._disco(ci, c + off, R * 0.84, col, col)
		for i in n_b:
			var a: float = TAU * float(i) / float(n_b) + giro * 0.25
			var rb: float = R * (0.2 + 0.08 * MagiaAire._ruido(float(i), 3.0))
			ci.draw_circle(c + off + Vector2(cos(a), sin(a)) * (R - rb * 0.55), rb, col)
	# 2) LA LUZ en TODAS las borlas (26/09: "¿por que solo hay circulos en el de arriba?"): un bulto claro hacia arriba
	# a la izquierda, mas fuerte en las de arriba y mas suave en las de abajo, para que el borde se lea entero. Y un
	# segundo anillo de borlas por DENTRO, que le da volumen a toda la nube.
	for i in n_b:
		var a2: float = TAU * float(i) / float(n_b) + giro * 0.25
		var rb2: float = R * (0.2 + 0.08 * MagiaAire._ruido(float(i), 3.0))
		var pb: Vector2 = c + Vector2(cos(a2), sin(a2)) * (R - rb2 * 0.55) + Vector2(-rb2 * 0.15, -rb2 * 0.25)
		var luz: float = 0.35 + 0.65 * (0.5 - 0.5 * sin(a2))
		ci.draw_circle(pb, rb2 * 0.62, MagiaAire._TLluviaOrbes.NUBE.lerp(NUBE_MEDIA, luz))
	var n_d: int = 10
	for i in n_d:
		var a3: float = TAU * (float(i) + 0.5) / float(n_d) - giro * 0.2
		var rb3: float = R * (0.17 + 0.06 * MagiaAire._ruido(float(i), 9.0))
		var pd: Vector2 = c + Vector2(cos(a3), sin(a3)) * R * 0.56
		ci.draw_circle(pd + Vector2(0.0, rb3 * 0.2), rb3, NUBE_HONDA.lerp(MagiaAire._TLluviaOrbes.NUBE, 0.55))
		ci.draw_circle(pd + Vector2(-rb3 * 0.15, -rb3 * 0.2), rb3 * 0.7, MagiaAire._TLluviaOrbes.NUBE.lerp(NUBE_MEDIA, 0.35 + 0.4 * (0.5 - 0.5 * sin(a3))))
	# 3) La ESPIRAL de dentro: bandas claras que se enroscan hacia el ojo y se afilan a los dos lados (dentro del bulto).
	for brazo in 4:
		var a_b: float = giro + TAU * float(brazo) / 4.0
		_banda_nube(ci, c, a_b, R * r_ojo * 1.1, R * 0.8, 2.6, R * 0.16, NUBE_MEDIA, float(brazo) * 5.0)
	for brazo2 in 4:
		var a_b2: float = giro + TAU * float(brazo2) / 4.0 - 0.15
		_banda_nube(ci, c + Vector2(-1.0, -2.0), a_b2, R * r_ojo * 1.2, R * 0.72, 2.4, R * 0.07, MagiaAire._TLluviaOrbes.NUBE_LUZ,
			float(brazo2) * 5.0 + 2.0)
	# 4) EL OJO: el hueco oscuro.
	_mm.sol_mayor._disco(ci, c, R * r_ojo, NUBE_HONDA, NUBE_HONDA.darkened(0.2))


func _tormenta(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var tl: float = t_llega_tormenta(_mm.forma)
	var tn: float = _mm._t - tl                                   # desde que empieza a formarse la nube
	var forma_n: float = 1.0 - pow(1.0 - clampf(tn / Mod.T_FORMA_NUBE, 0.0, 1.0), 2.0)
	var se_va: float = clampf((_mm._t - _t_se_va_tormenta()) / Mod.T_SE_VA_TORMENTA, 0.0, 1.0)
	var viva: float = forma_n * (1.0 - se_va)
	var giro: float = _mm._t * 1.3
	var mano: Vector2 = _mm._o + Mod._alto(Mod._TEclipse.ALTO_MANO)
	# 1) LA CARGA y EL REMOLINO DE VIENTO que sube de tu mano al cielo del sitio.
	if tn < 0.0:
		if capa != _mm._brillo:
			return
		if _mm._t < Mod.T_CARGA_SOL:
			var kc: float = _mm._t / Mod.T_CARGA_SOL
			for j in 3:
				var q: Vector2 = mano + Vector2(cos(_mm._t * 20.0 + float(j) * 2.1), sin(_mm._t * 20.0 + float(j) * 2.1) * Mod.K) * 9.0 * (1.0 - kc)
				MagiaAire._TFormasAire._quebrado(capa, mano, q, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, floor(_mm._t / 0.045) + float(j), 3, 2.0, 1.6, 0.9)
			BarridoAire.brillo(capa, mano, 5.0 + 8.0 * kc, Color(MagiaAire._TAndanadaOla.AGUA, 0.5 * kc))
			return
		var u: float = clampf((_mm._t - Mod.T_CARGA_SOL) / Mod.T_SUBE_VIENTO, 0.0, 1.0)
		var arriba: Vector2 = _mm._c + Mod._alto(ALTO_NUBE_TORMENTA)
		for j in 3:
			var fase: float = TAU * float(j) / 3.0
			for k in 6:
				var ua: float = clampf(u - 0.07 * float(k + 1), 0.0, 1.0)
				var ub: float = clampf(u - 0.07 * float(k), 0.0, 1.0)
				var pa: Vector2 = mano.lerp(arriba, ua) + Mod._alto(18.0 * sin(ua * PI)) + Vector2(cos(ua * 12.0 + fase), sin(ua * 12.0 + fase) * Mod.K) * 6.0
				var pb: Vector2 = mano.lerp(arriba, ub) + Mod._alto(18.0 * sin(ub * PI)) + Vector2(cos(ub * 12.0 + fase), sin(ub * 12.0 + fase) * Mod.K) * 6.0
				BarridoAire.cometa(capa, pa, pb, 4.0 - 0.5 * float(k), Color(MagiaAire._TLluviaOrbes.NUBE_LUZ, 0.8 * (1.0 - float(k) / 6.0)))
		BarridoAire.brillo(capa, mano.lerp(arriba, u) + Mod._alto(18.0 * sin(u * PI)), 8.0, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.6))
		return
	if viva <= 0.0:
		return
	var r_ojo: float = R_OJO_TORMENTA * (1.0 + 0.8 * se_va)          # al irse el ojo se abre
	if capa == _mm._suelo:
		# LA SOMBRA de la nube y el suelo MOJADO con sus charcos; las salpicaduras de la lluvia.
		BarridoAire.brillo(capa, _mm._c, _mm._r * 1.05, Color(0.05, 0.07, 0.12, 0.5 * viva))
		for ch in _mm._trozos:
			var cp: Vector2 = _mm._c + (ch["dir"] as Vector2) * _mm._r * float(ch["d"])
			var rch: float = float(ch["tam"]) * clampf(tn / 0.8, 0.0, 1.0)
			BarridoAire.brillo(capa, cp, rch * 1.3, Color(MagiaAire._TAndanadaOla.CHARCO, 0.45 * viva))
			MagiaAire._TFormasAire._anillo(capa, cp, rch * 0.85, 1.4, Color(MagiaAire._TAndanadaOla.AGUA, 0.3 * viva))
		for g in _mm._gotas:
			var tg: float = fmod(tn - float(g["t0"]), T_GOTA_TORMENTA)
			if tn - float(g["t0"]) < T_GOTA_TORMENTA * 0.9 or tg > 0.2:
				continue
			var a_g: float = float(g["a"]) + giro + 0.6
			var pg: Vector2 = _mm._c + Vector2(cos(a_g), sin(a_g)) * _mm._r * float(g["d"])
			MagiaAire._TFormasAire._anillo(capa, pg, 1.5 + 5.0 * tg / 0.2, 1.4, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.8 * (1.0 - tg / 0.2) * viva))
		return
	if capa == _mm._lluvia:
		# LA LLUVIA EN ESPIRAL: gotas que caen de la nube y se van girando con el remolino.
		for g in _mm._gotas:
			if tn < float(g["t0"]):
				continue
			var tg2: float = fmod(tn - float(g["t0"]), T_GOTA_TORMENTA)
			var kg: float = tg2 / T_GOTA_TORMENTA
			if kg > 0.95:
				continue
			var a_g2: float = float(g["a"]) + giro + 0.6 * kg
			var base: Vector2 = _mm._c + Vector2(cos(a_g2), sin(a_g2)) * _mm._r * float(g["d"])
			var h: float = ALTO_NUBE_TORMENTA * (1.0 - kg)
			var cab: Vector2 = base + Mod._alto(h)
			var cola: Vector2 = cab + Mod._alto(9.0) + Vector2(-sin(a_g2), cos(a_g2)) * 3.0
			BarridoAire.cometa(capa, cola, cab, 1.8, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.85 * viva))
		return
	if capa == _mm._delante:
		_nube_tormenta(capa, forma_n, viva, giro, r_ojo)
		return
	if capa == _mm._brillo:
		# EL OJO: su borde brilla frio y dentro se ve el cielo claro; y los RELAMPAGOS dentro de la nube (fogonazos
		# que encienden un trozo de nube y ramas quebradas que la cruzan).
		var ojo: Vector2 = _mm._c + Mod._alto(ALTO_NUBE_TORMENTA)
		MagiaAire._TFormasAire._anillo(capa, ojo, _mm._r * r_ojo, 5.0, Color(MagiaAire._TAndanadaOla.AGUA_CLARA, 0.45 * viva))
		BarridoAire.brillo(capa, ojo, _mm._r * r_ojo * 0.9, Color(CIELO_OJO, 0.35 * viva))
		var tic: float = floor(tn / 0.09)
		for j in 2:
			if MagiaAire._ruido(tic, float(j) + float(_mm.eclipse._semilla % 17)) < 0.55:
				continue
			var a_r: float = TAU * MagiaAire._ruido(tic + 3.0, float(j))
			var u_r: float = lerpf(r_ojo + 0.1, 0.9, MagiaAire._ruido(tic + 5.0, float(j)))
			var pr: Vector2 = _pos_nube(a_r, u_r)
			BarridoAire.brillo(capa, pr, _mm._r * 0.28, Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 0.45 * viva))
			var q2: Vector2 = _pos_nube(a_r + 0.5, u_r * 0.8)
			MagiaAire._TFormasAire._quebrado(capa, pr, q2, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, tic * 7.0 + float(j), 5, 4.0, 2.4, 0.9 * viva)


# EL RAYO DE UN GOLPE de la Tormenta sobre un cuerpo ('caja'): sale del borde del ojo de la tormenta (o del cielo, si
# aqui no hay ninguna) y cae en sus pies; fogonazo, onda, chispazos que saltan a los lados y la chamusquina.
static func rayo_tormenta(padre: Node, caja: Rect2, semilla: int, espera: float, ritmo: float) -> MagiaMayor:
	if padre == null:
		return null
	var e := MagiaMayor.new()
	e.modo = Mod.Modo.RAYO_TORMENTA
	e.set_meta("bajo_nube", true)
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	var pies := Vector2(caja.get_center().x, caja.end.y)
	e._c = pies
	if Mod._tormenta_hay:
		var d: Vector2 = pies - Mod._tormenta_c
		var dir: Vector2 = d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT
		e._o = Mod._tormenta_c + dir * Mod._tormenta_r * R_OJO_TORMENTA + Mod._alto(ALTO_NUBE_TORMENTA)
	else:
		e._o = pies + Mod._alto(ALTO_NUBE_TORMENTA) + Vector2(-10.0, 0.0)
	e.z_as_relative = false
	e.z_index = Mod.Z_RAYOS_TORMENTA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 6:
		var a: float = e._rng.randf_range(0.0, TAU)
		e._motas.append({"a": a, "largo": e._rng.randf_range(9.0, 16.0)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, false)
	e._brillo = e._capa(Mod.Z_RAYOS_TORMENTA, true)
	return e


func _rayo_tormenta(capa: Node2D) -> void:
	if _mm._t < -0.04:
		return
	var k: float = clampf((_mm._t + 0.04) / Mod.T_RAYO_TORMENTA, 0.0, 1.0)
	var tic: float = floor(_mm._t / 0.04)
	if capa == _mm._suelo:
		if _mm._t >= 0.0:
			var ks: float = clampf(_mm._t / 0.5, 0.0, 1.0)
			BarridoAire.brillo(capa, _mm._c, 10.0, Color(MagiaAire._TAndanadaOla.CHAMUSCADO, 0.5 * (1.0 - ks)))
			MagiaAire._TFormasAire._anillo(capa, _mm._c, 4.0 + 16.0 * (1.0 - pow(1.0 - minf(1.0, _mm._t / 0.25), 2.0)), 3.0,
				Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 0.8 * (1.0 - minf(1.0, _mm._t / 0.25))))
		return
	if capa != _mm._brillo or k >= 1.0:
		return
	var alfa: float = (1.0 - k) * (0.75 + 0.25 * MagiaAire._ruido(tic, 5.0))
	var largo: float = _mm._o.distance_to(_mm._c)
	var tramos: int = clampi(int(largo / 8.0), 5, 14)
	# El RAYO GORDO: el halo ancho y encima el nucleo, quebrado, que cambia de forma cada poco.
	MagiaAire._TFormasAire._quebrado(capa, _mm._o, _mm._c, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, tic * 13.0 + float(_mm.eclipse._semilla % 91), tramos,
		clampf(largo * 0.08, 3.0, 8.0), 7.0, alfa * 0.6)
	MagiaAire._TFormasAire._quebrado(capa, _mm._o, _mm._c, MagiaAire.RAYO, Color.WHITE, tic * 13.0 + float(_mm.eclipse._semilla % 91), tramos,
		clampf(largo * 0.08, 3.0, 8.0), 3.4, alfa)
	# Una rama que se suelta del medio.
	var medio: Vector2 = _mm._o.lerp(_mm._c, 0.5)
	MagiaAire._TFormasAire._quebrado(capa, medio, medio + (_mm._c - _mm._o).normalized().rotated(0.8) * 14.0, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO,
		tic * 3.0, 3, 2.4, 2.0, alfa * 0.7)
	if _mm._t >= 0.0:
		# EL IMPACTO: fogonazo, destello y CHISPAZOS que saltan a los lados (el rayo salpica).
		var ki: float = clampf(_mm._t / 0.2, 0.0, 1.0)
		BarridoAire.brillo(capa, _mm._c + Mod._alto(6.0), 22.0 * (1.0 - ki * 0.5), Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 0.6 * (1.0 - ki)))
		BarridoAire.destello(capa, _mm._c + Mod._alto(4.0), 18.0 * (1.0 - ki * 0.4), Color(MagiaAire._TJabalinaFilo.RAYO_CLARO, 1.0 - ki), 0.3)
		for m in _mm._motas:
			var a: float = float(m["a"])
			var q: Vector2 = _mm._c + Vector2(cos(a), sin(a) * 0.5) * float(m["largo"]) * (0.4 + 0.6 * ki)
			MagiaAire._TFormasAire._quebrado(capa, _mm._c, q, MagiaAire.RAYO, MagiaAire._TJabalinaFilo.RAYO_CLARO, tic + a, 3, 2.2, 1.8, 1.0 - ki)

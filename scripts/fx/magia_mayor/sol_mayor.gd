# ============================================================
# EL SOL: estrella, disco, cuna, lenguas, cuerpo, chispas y el sol entero
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const ALTO_SOL := 22.0
const SOL_BLANCO := Color(1.0, 0.99, 0.9)
const SOL_AMARILLO := Color(1.0, 0.86, 0.32)
const SOL_NARANJA := Color(1.0, 0.6, 0.14)
const SOL_ROJIZO := Color(0.88, 0.32, 0.07)


# UNA ESTRELLA RELLENA de 'n' puntas (la corona del sol): radio de dentro 'r_in', puntas hasta 'r_out' (las pares
# mas largas), color del centro al borde. 'achata' la aplasta en vertical (en el aire, 1; en el suelo, 1).
static func _estrella(ci: CanvasItem, c: Vector2, r_in: float, r_out: float, n: int, giro: float, col_c: Color,
		col_b: Color, alterna: float = 0.6) -> void:
	if r_out <= 0.3 or col_c.a <= 0.0:
		return
	var pv := PackedVector2Array([c])
	var pc := PackedColorArray([col_c])
	var pi := PackedInt32Array()
	var m: int = n * 2
	for i in m:
		var a: float = giro + TAU * float(i) / float(m)
		var rr: float = r_in
		if i % 2 == 0:
			rr = r_out if (i >> 1) & 1 == 0 else lerpf(r_in, r_out, alterna)
		pv.append(c + Vector2(cos(a), sin(a)) * rr)
		pc.append(col_b)
	for i in m:
		pi.append_array([0, 1 + i, 1 + (i + 1) % m])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# UN DISCO relleno de un color con el borde de otro (sin rayas: el borde es un degradado).
static func _disco(ci: CanvasItem, c: Vector2, r: float, col_c: Color, col_b: Color, achata: float = 1.0) -> void:
	if r <= 0.3:
		return
	var pv := PackedVector2Array([c])
	var pc := PackedColorArray([col_c])
	var pi := PackedInt32Array()
	var n: int = 24
	for i in n:
		var a: float = TAU * float(i) / float(n)
		pv.append(c + Vector2(cos(a), sin(a) * achata) * r)
		pc.append(col_b)
	for i in n:
		pi.append_array([0, 1 + i, 1 + (i + 1) % n])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# UNA CUÑA de luz rellena desde 'c' hacia 'a' radianes (un petalo ancho), que se apaga en la punta.
static func _cuna(ci: CanvasItem, c: Vector2, a: float, r0: float, r1: float, abre: float, col: Color, achata: float = 1.0) -> void:
	if r1 <= r0 or col.a <= 0.0:
		return
	var d := Vector2(cos(a), sin(a) * achata)
	var n := Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5) * achata)
	# Un PETALO: nace en r0, es mas ancho a un tercio del largo y se afila hasta la punta.
	var medio: float = lerpf(r0, r1, 0.35)
	var w: float = r1 * tan(abre) * 0.5 + 1.5
	var p0: Vector2 = c + d * r0
	var pm: Vector2 = c + d * medio
	var punta: Vector2 = c + d * r1
	ci.draw_primitive(PackedVector2Array([p0, pm + n * w, pm - n * w]), PackedColorArray([col, col, col]), PackedVector2Array())
	ci.draw_primitive(PackedVector2Array([pm + n * w, punta, pm - n * w]),
		PackedColorArray([col, Color(col, 0.0), col]), PackedVector2Array())


# ------------------------------------------------------------
#  EL SOL (Estallido solar)
# ------------------------------------------------------------
const LENGUAS_SOL := 11

# UNA LENGUA DE LLAMA que sale del borde del sol y se curva al girar (tono plano, sin degradado: silueta de las de sus
# referencias). Nace en el angulo 'a' a 'r0' del centro, mide 'largo', se tuerce 'curva' radianes y afila hasta la punta.
static func _lengua_sol(ci: CanvasItem, c: Vector2, a: float, r0: float, largo: float, curva: float, ancho: float,
		col: Color) -> void:
	if largo <= 0.5 or col.a <= 0.0:
		return
	var n: int = 7
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for k in n + 1:
		var u: float = float(k) / float(n)
		var ang: float = a + curva * u * u
		var d := Vector2(cos(ang), sin(ang))
		var eje: Vector2 = c + d * (r0 + largo * u)
		var w: float = ancho * pow(1.0 - u, 0.75) * (0.75 + 0.5 * sin(minf(u * 2.2, 1.0) * PI * 0.5))
		var t := Vector2(-d.y, d.x)
		pv.append(eje + t * w)
		pv.append(eje - t * w)
		pc.append(col)
		pc.append(col)
	for k in n:
		var b: int = k * 2
		pi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# EL CUERPO DEL SOL (26/09, "mejoralo, sobre todo el sol"): corona de LENGUAS de llama curvas que giran, en capas de
# tonos planos (rojiza fuera, naranja, amarilla), un aro naranja, el disco amarillo con MANCHAS (huecos de negativo),
# un anillo claro que gira en espiral por dentro, el nucleo blanco y GOTITAS de llama sueltas que orbitan. 'corona'
# (1 -> 0) recoge las lenguas al apretarse y 'blanco' (0 -> 1) lo quema todo a blanco.
func _cuerpo_sol(ci: CanvasItem, sol: Vector2, rr: float, corona: float, blanco: float) -> void:
	var paso: float = floor(_mm._t * 14.0)                     # las llamas cambian a saltos, como el fuego de pixel
	var giro: float = _mm._t * 2.2
	var capas: Array = [
		[SOL_ROJIZO, 1.0, 0.55, 0.0],
		[SOL_NARANJA, 0.72, 0.42, 0.33],
		[SOL_AMARILLO, 0.45, 0.3, 0.66]]
	for cp in capas:
		var col: Color = (cp[0] as Color).lerp(SOL_BLANCO, blanco * 0.8)
		for i in LENGUAS_SOL:
			var a: float = giro + TAU * (float(i) + float(cp[3])) / float(LENGUAS_SOL)
			var salto: float = MagiaAire._ruido(float(i) + paso * 1.7, float(cp[3]) * 9.0 + float(_mm.eclipse._semilla % 31))
			var largo: float = rr * (0.7 + 0.9 * salto) * float(cp[1]) * corona
			_lengua_sol(ci, sol, a, rr * 0.8, largo, 0.85, rr * float(cp[2]), col)
	# GOTITAS de llama sueltas que orbitan y se escapan de las puntas.
	for i in 7:
		var ag: float = -giro * 0.7 + TAU * float(i) / 7.0
		var dg: float = rr * (1.75 + 0.35 * sin(_mm._t * 5.0 + float(i) * 2.0)) * (0.4 + 0.6 * corona)
		var pg: Vector2 = sol + Vector2(cos(ag), sin(ag)) * dg
		_lengua_sol(ci, pg + Vector2(cos(ag - 1.2), sin(ag - 1.2)) * rr * 0.12, ag + PI * 0.5 + PI, 0.0, rr * 0.35, 0.6,
			rr * 0.1, Color(SOL_NARANJA.lerp(SOL_BLANCO, blanco), 0.95 * corona))
	# EL DISCO: aro naranja, disco amarillo, manchas, espiral y nucleo.
	_disco(ci, sol, rr * 1.04, SOL_NARANJA.lerp(SOL_BLANCO, blanco), SOL_NARANJA.lerp(SOL_BLANCO, blanco))
	_disco(ci, sol, rr * 0.9, SOL_AMARILLO.lerp(SOL_BLANCO, blanco), SOL_AMARILLO.lerp(SOL_BLANCO, blanco))
	if blanco < 0.9:
		for i in 4:
			var am: float = giro * 0.6 + TAU * float(i) / 4.0 + 0.4 * MagiaAire._ruido(float(i), 5.0)
			var pm: Vector2 = sol + Vector2(cos(am), sin(am)) * rr * (0.55 + 0.15 * MagiaAire._ruido(float(i), 7.0))
			_disco(ci, pm, rr * (0.1 + 0.05 * MagiaAire._ruido(float(i), 3.0)), Color(SOL_NARANJA, 1.0 - blanco),
				Color(SOL_NARANJA, 1.0 - blanco), 0.8)
	# El anillo claro en espiral: tres arcos rellenos que giran por dentro.
	for i in 3:
		var a0: float = -giro * 1.4 + TAU * float(i) / 3.0
		for k in 5:
			var u0: float = float(k) / 5.0
			var u1: float = float(k + 1) / 5.0
			var q0 := Vector2(cos(a0 + u0 * 1.4), sin(a0 + u0 * 1.4)) * rr * lerpf(0.42, 0.72, u0)
			var q1 := Vector2(cos(a0 + u1 * 1.4), sin(a0 + u1 * 1.4)) * rr * lerpf(0.42, 0.72, u1)
			var w0: float = rr * 0.09 * (1.0 - u0 * 0.7)
			var w1: float = rr * 0.09 * (1.0 - u1 * 0.7)
			var n0: Vector2 = q0.normalized() * w0
			var n1: Vector2 = q1.normalized() * w1
			ci.draw_primitive(PackedVector2Array([sol + q0 - n0, sol + q0 + n0, sol + q1 + n1]),
				PackedColorArray([SOL_BLANCO, SOL_BLANCO, SOL_BLANCO]), PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([sol + q0 - n0, sol + q1 + n1, sol + q1 - n1]),
				PackedColorArray([SOL_BLANCO, SOL_BLANCO, SOL_BLANCO]), PackedVector2Array())
	_disco(ci, sol + Vector2(-rr * 0.08, -rr * 0.1), rr * (0.38 + 0.3 * blanco), SOL_BLANCO, SOL_BLANCO)


func _pos_chispa(u: float) -> Vector2:
	# De tu mano al sitio del sol, en un arco suave hacia arriba.
	var a: Vector2 = _mm._o + Mod._alto(Mod._TEclipse.ALTO_MANO)
	var b: Vector2 = _mm._c + Mod._alto(ALTO_SOL)
	return a.lerp(b, u) + Mod._alto(12.0 * sin(u * PI))


func _sol(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var tl: float = Mod.t_llega(_mm.forma)
	var t_nace: float = _mm._t - tl                              # desde que la chispa llega al sitio
	var t_rev: float = t_nace - Mod.T_CRECE - Mod.T_APRIETA          # desde que revienta
	var sol: Vector2 = _mm._c + Mod._alto(ALTO_SOL)
	var r_sol: float = clampf(_mm._r * 0.22, 12.0, 26.0)
	var giro: float = _mm._t * 1.6
	# 1) LA CARGA en tu mano y 2) EL VUELO de la chispa.
	if t_nace < 0.0:
		if capa != _mm._brillo:
			return
		var mano: Vector2 = _mm._o + Mod._alto(Mod._TEclipse.ALTO_MANO)
		if _mm._t < Mod.T_CARGA_SOL:
			var kc: float = _mm._t / Mod.T_CARGA_SOL
			for m in _mm._motas:
				var km: float = clampf((_mm._t - float(m["t0"])) / (Mod.T_CARGA_SOL - float(m["t0"])), 0.0, 1.0)
				var desde: Vector2 = mano + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * float(m["d"])
				BarridoAire.cometa(capa, desde.lerp(mano, maxf(0.0, km * km - 0.2)), desde.lerp(mano, km * km),
					float(m["tam"]) * 1.4, Color(SOL_AMARILLO, 0.85))
			BarridoAire.brillo(capa, mano, 5.0 + 9.0 * kc, Color(SOL_NARANJA, 0.5 * kc))
			BarridoAire.destello(capa, mano, 5.0 + 7.0 * kc, Color(SOL_BLANCO, kc), _mm._t * 6.0)
			return
		var u: float = clampf((_mm._t - Mod.T_CARGA_SOL) / maxf(tl - Mod.T_CARGA_SOL, 0.01), 0.0, 1.0)
		var p: Vector2 = _pos_chispa(u)
		# La ESTELA: cometas doradas que se afinan y destellos pequeños que se quedan atras parpadeando.
		for k in 6:
			var ua: float = clampf(u - 0.045 * float(k + 1), 0.0, 1.0)
			var ub: float = clampf(u - 0.045 * float(k), 0.0, 1.0)
			BarridoAire.cometa(capa, _pos_chispa(ua), _pos_chispa(ub), 6.0 - 0.8 * float(k),
				Color(SOL_NARANJA.lerp(SOL_AMARILLO, 1.0 - float(k) / 6.0), 0.75 * (1.0 - float(k) / 6.0)))
		for k2 in 5:
			var ut: float = u - 0.08 * float(k2 + 1)
			if ut < 0.0:
				break
			var q: Vector2 = _pos_chispa(ut) + Vector2(sin(float(k2) * 2.1 + _mm._t * 9.0) * 3.0, 6.0 * float(k2 + 1) * 0.08)
			BarridoAire.destello(capa, q, 5.0 - 0.6 * float(k2), Color(SOL_AMARILLO, 0.8 - 0.14 * float(k2)), float(k2) + _mm._t * 5.0)
		BarridoAire.brillo(capa, p, 13.0, Color(SOL_NARANJA, 0.5))
		BarridoAire.brillo(capa, p, 5.0, Color(SOL_BLANCO, 1.0))
		BarridoAire.destello(capa, p, 11.0, Color(SOL_BLANCO, 0.85), _mm._t * 8.0)
		return
	# 3) EL SOL que nace, crece y se aprieta.
	if t_rev < 0.0:
		var kn: float = clampf(t_nace / Mod.T_CRECE, 0.0, 1.0)
		var crece: float = 1.0 - pow(1.0 - kn, 3.0)
		var aprieta: float = clampf((t_nace - Mod.T_CRECE) / Mod.T_APRIETA, 0.0, 1.0)
		var rr: float = r_sol * (0.25 + 0.75 * crece) * (1.0 - 0.3 * aprieta * aprieta)
		var corona: float = (1.0 - 0.6 * aprieta)
		# El latido: un pelo mas grande y mas chico, cada vez mas rapido.
		rr *= 1.0 + 0.05 * sin(t_nace * (18.0 + 30.0 * kn))
		if capa == _mm._suelo:
			# La LUZ en el suelo bajo el sol, que crece con el; y su sombra calida justo debajo.
			BarridoAire.brillo(capa, _mm._c, _mm._r * (0.25 + 0.5 * crece), Color(SOL_NARANJA, 0.22 + 0.2 * aprieta))
			BarridoAire.brillo(capa, _mm._c, rr * 1.2, Color(SOL_AMARILLO, 0.35 + 0.3 * aprieta))
			return
		if capa == _mm._delante:
			_cuerpo_sol(capa, sol, rr, corona, aprieta)
			return
		if capa == _mm._brillo:
			BarridoAire.brillo(capa, sol, rr * 3.2, Color(SOL_NARANJA, 0.35 + 0.25 * aprieta))
			BarridoAire.brillo(capa, sol, rr * 1.6, Color(SOL_AMARILLO, 0.35 + 0.4 * aprieta))
			# Motas que se traga al apretarse.
			if aprieta > 0.0:
				for m in _mm._motas:
					var da: float = float(m["d"]) * 1.8 * (1.0 - aprieta)
					var pm: Vector2 = sol + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * (rr + da)
					BarridoAire.brillo(capa, pm, float(m["tam"]) * 1.5, Color(SOL_BLANCO, aprieta))
			return
		return
	# 4) EL ESTALLIDO: la onda que llena el circulo, los rayos anchos, los trozos y el resplandor que se apaga desde el
	#    centro.
	var ko: float = clampf(t_rev / Mod.T_ONDA_SOL, 0.0, 1.0)
	var frente: float = _mm._r * (1.0 - pow(1.0 - ko, 2.0))
	var t_apaga: float = t_rev - Mod.T_ONDA_SOL
	var ka: float = clampf(t_apaga / Mod.T_RESPLANDOR, 0.0, 1.0)
	if capa == _mm._suelo:
		# El SUELO ENCENDIDO: un disco dorado hasta el frente; al acabar la onda se vacia desde el centro (el hueco crece
		# hasta el borde) y lo que queda se enfria a naranja.
		var hueco: float = _mm._r * (1.0 - pow(1.0 - ka, 2.0))
		if ka <= 0.0:
			BarridoAire.brillo(capa, _mm._c, frente * 1.05, Color(SOL_AMARILLO, 0.5))
			_disco(capa, _mm._c, frente, Color(SOL_BLANCO, 0.35), Color(SOL_NARANJA, 0.3))
		elif ka < 1.0:
			MagiaAire._TFormasAire._anillo(capa, _mm._c, lerpf(hueco, _mm._r, 0.5), maxf((_mm._r - hueco) * 0.6, 2.0),
				Color(SOL_NARANJA.lerp(SOL_ROJIZO, ka), 0.5 * (1.0 - ka)))
		# El frente de la onda por el suelo: anillo grueso y dorado con el borde blanco.
		if ko < 1.0:
			MagiaAire._TFormasAire._anillo(capa, _mm._c, frente, 9.0, Color(SOL_AMARILLO, 0.9 * (1.0 - ko * 0.4)))
			MagiaAire._TFormasAire._anillo(capa, _mm._c, frente, 3.5, Color(SOL_BLANCO, 1.0 - ko * 0.5))
		return
	if capa == _mm._delante:
		# Los RAYOS ANCHOS que salen del centro por el suelo (cuñas rellenas de dos tonos), hasta mas alla del frente.
		if ko < 1.0 or ka < 0.4:
			var alfa_r: float = (1.0 - ko * 0.3) * (1.0 - clampf(ka / 0.4, 0.0, 1.0))
			for ry in _mm._rayos:
				var largo_r: float = minf(frente * 1.15, _mm._r * float(ry["largo"]) * 1.15)
				var a_r: float = float(ry["a"]) + giro * 0.2
				_cuna(capa, _mm._c, a_r, 6.0, largo_r, float(ry["ancho"]), Color(SOL_NARANJA, 0.7 * alfa_r))
				_cuna(capa, _mm._c, a_r, 5.0, largo_r * 0.85, float(ry["ancho"]) * 0.65, Color(SOL_AMARILLO, 0.85 * alfa_r))
				_cuna(capa, _mm._c, a_r, 4.0, largo_r * 0.6, float(ry["ancho"]) * 0.35, Color(SOL_BLANCO, 0.95 * alfa_r))
		# Los TROZOS DE LUZ que saltan del centro y caen: estrellitas rellenas que giran.
		if t_rev < 0.7:
			var kt: float = t_rev / 0.7
			for tz in _mm._trozos:
				var d: float = _mm._r * float(tz["v"]) * (1.0 - pow(1.0 - minf(1.0, kt * 1.4), 2.0))
				var h: float = float(tz["sube"]) * sin(minf(1.0, kt * 1.2) * PI) + ALTO_SOL * (1.0 - minf(1.0, kt * 2.0))
				var pt: Vector2 = _mm._c + (tz["d"] as Vector2) * d + Mod._alto(h)
				var tam: float = float(tz["tam"]) * (1.0 - kt * 0.7)
				_estrella(capa, pt, tam * 0.3, tam, 4, float(tz["giro"]) + t_rev * 7.0, Color(SOL_BLANCO, 1.0 - kt),
					Color(SOL_AMARILLO, 0.8 * (1.0 - kt)), 0.45)
		return
	if capa == _mm._brillo:
		# EL FOGONAZO en el sitio del sol, el destello grande y la onda de luz en el aire (un velo que se abre).
		if t_rev < 0.18:
			var kf: float = t_rev / 0.18
			BarridoAire.brillo(capa, sol, r_sol * 5.0 * (1.0 - kf * 0.5), Color(SOL_BLANCO, 0.75 * (1.0 - kf)))
		if t_rev < 0.45:
			var kd: float = t_rev / 0.45
			BarridoAire.destello(capa, sol, r_sol * 3.4 * (1.0 - kd * 0.5), Color(SOL_BLANCO, 1.0 - kd), 0.3 + kd * 0.4)
		if ko < 1.0:
			BarridoAire.brillo(capa, _mm._c + Mod._alto(6.0), frente * 1.1, Color(SOL_NARANJA, 0.22 * (1.0 - ko)))

# ============================================================
#  tajo_brecha.gd -- EL CORTE CON VACIO: UNA BRECHA DE VERDAD (26/12, el jefe: "tiene que verse como si se rompiese un cristal,
#  como la del hechizo del gusano"; la copia de scripts/fx/magia_mayor/eclipse_brecha.gd, pero a lo largo del camino de la punta).
#  La grieta esta QUIETA en el sitio (sus puntos van por el camino, no tiemblan): tramos RECTOS con quiebros secos.
#   - delante de la punta: la grieta aun cerrada, fina, que se apaga hacia delante (la que se abrira)
#   - justo detras: la BOCA, un huso que se abre segun te alejas de la punta y se cierra al final (por distancia, no por tiempo:
#     si la hoja va despacio no hace bultos; si va rapida no se hace eterna)
#   - mas atras: otra vez la grieta cerrada, que se apaga y desaparece
#  Labios negro / violeta / azul, dentro el vacio con estrellas, grietitas de cristal que salen de los labios (con horquilla).
#  Sin class_name: por preload (desde tajo_elemento.gd).
# ============================================================
extends RefCounted

const Rota = preload("res://scripts/fx/vacio/realidad_rota.gd")
const NEGRO := Color(0.03, 0.01, 0.06)
const NOCHE := Color(0.09, 0.03, 0.17)
const LILA := Color(0.74, 0.56, 1.0)
const AZUL_VIVO := Color(0.42, 0.52, 1.0)
const AZUL := Color(0.3, 0.3, 0.95)
const VIOLETA := Color(0.5, 0.22, 0.88)

const PASO := 0.008          # s de camino entre punto y punto de la grieta
const FUERA := -0.08         # un poco mas alla de la punta (llega al alcance)
const BOCA := 64.0           # px de camino que ocupa la boca abierta, detras de la punta
const COLA := 46.0           # px de grieta cerrada que quedan detras de la boca, apagandose
const ADELANTE := 0.07       # s de camino por delante de la punta (la grieta que se abrira)
const ANCHO := 10.0           # medio ancho de la boca en su parte mas abierta
const CIERRA := 0.22         # al acabar el corte, lo que tarda todo en cerrarse e irse


static func _azar(i: int, s: int) -> float:
	return float(absi(hash(Vector2i(i, s))) % 1000) / 1000.0


static func _pant(v: Vector3) -> Vector2:
	return Vector2(v.x, v.y - v.z)


# el quiebro: cada 3 puntos un salto a un lado o al otro, y RECTO entre medias (una grieta, no una linea que ondula)
static func _salto(j: int, s: int) -> float:
	var a: int = int(floor(float(j) / 3.0))
	var f: float = float(j) / 3.0 - float(a)
	var y0: float = (1.0 if a % 2 == 0 else -1.0) * (2.0 + 4.0 * _azar(a, s))
	var y1: float = (1.0 if (a + 1) % 2 == 0 else -1.0) * (2.0 + 4.0 * _azar(a + 1, s))
	return lerpf(y0, y1, f)


static func pintar(capa: Node2D, th: Node2D, c: Dictionary, t: float, atras: bool) -> void:
	var t0: float = c["t"][0]
	var t1: float = c["t"][-1]
	var semilla: int = int(t0 * 1000.0) + int(float(c["golpes"].size()) * 77.0)
	var cierre: float = 1.0 - smoothstep(0.0, CIERRA, t - t1)   # al acabar el corte se cierra todo
	if cierre <= 0.0:
		return
	var jp: int = int((minf(t, t1) - t0) / PASO)   # el punto de la punta
	if jp < 1:
		return
	var jf: int = mini(jp + int(ADELANTE / PASO), int((t1 - t0) / PASO)) if t < t1 else jp
	# los puntos, de delante (jf) hacia atras, con su distancia a la punta (d < 0 = por delante)
	var pts: Array = []    # {q, lado, d, j, y}
	for j in range(jf, -1, -1):
		var tau: float = t0 + float(j) * PASO
		var v: Vector3 = th._en(c, tau, FUERA)
		var q: Vector2 = _pant(v)
		var tan: Vector2 = (_pant(th._en(c, tau + 0.004, FUERA)) - _pant(th._en(c, tau - 0.004, FUERA))).normalized()
		pts.append({"q": q + tan.orthogonal() * _salto(j, semilla), "c": q, "lado": tan.orthogonal(), "d": 0.0, "j": j, "y": v.y})
		if j < jp and j % 4 == 0:   # cortar cuando ya pasa de la cola (contado sobre el camino de la punta)
			var dd: float = 0.0
			for k in range(pts.size() - 1, 0, -1):
				if int(pts[k - 1]["j"]) <= jp:
					dd += (pts[k]["c"] as Vector2).distance_to(pts[k - 1]["c"])
				if int(pts[k - 1]["j"]) == jp:
					break
			if dd > BOCA + COLA:
				break
	var ip: int = 0
	for k in pts.size():
		if int(pts[k]["j"]) == jp:
			ip = k
	var acum: float = 0.0
	for k in range(ip + 1, pts.size()):
		acum += (pts[k]["c"] as Vector2).distance_to(pts[k - 1]["c"])
		pts[k]["d"] = acum
	acum = 0.0
	for k in range(ip - 1, -1, -1):
		acum -= (pts[k]["c"] as Vector2).distance_to(pts[k + 1]["c"])
		pts[k]["d"] = acum
	var n: int = pts.size()
	if n < 2:
		return
	# lo abierta que esta en cada punto (el huso) y lo que se ve la grieta cerrada
	for p in pts:
		var dk: float = float(p["d"])
		var ap: float = 0.0
		if dk > 0.0 and dk < BOCA:
			ap = pow(sin(PI * dk / BOCA), 0.8) * (0.7 + 0.5 * _azar(int(p["j"]), semilla + 3))
		var vis: float = 1.0
		if dk < 0.0:
			vis = 1.0 + dk / 40.0                      # por delante se apaga
		elif dk > BOCA:
			vis = 1.0 - (dk - BOCA) / COLA             # por detras se apaga y desaparece
		p["ap"] = ap * cierre
		p["vis"] = clampf(vis, 0.0, 1.0) * cierre
		p["w"] = ANCHO * float(p["ap"])
	var mio := func(i: int) -> bool: return (float(pts[i]["y"]) < 0.0) == atras
	# 1 LAS GRIETITAS DE CRISTAL que salen de los labios (con horquilla), quietas en su sitio
	for i in range(1, n - 1):
		var p: Dictionary = pts[i]
		var j: int = p["j"]
		if _azar(j, semilla + 9) > 0.5 or not mio.call(i) or float(p["vis"]) <= 0.05:
			continue
		var ld: float = 1.0 if _azar(j, semilla + 11) < 0.5 else -1.0
		var lado: Vector2 = p["lado"]
		var o: Vector2 = (p["q"] as Vector2) + lado * ld * float(p["w"])
		var dr: Vector2 = (lado * ld).rotated((_azar(j, semilla + 13) - 0.5) * 1.3)
		var esc: float = (0.45 + float(p["ap"]) * 1.2) * float(p["vis"])
		var prev: Vector2 = o
		var primero: Vector2 = o
		for k in 3:
			var q2: Vector2 = prev + dr.rotated((_azar(j * 5 + k, semilla + 15) - 0.5) * 1.4) * (4.0 + 5.0 * _azar(j * 5 + k, semilla + 17)) * esc
			capa.draw_line(prev, q2, Color(VIOLETA, float(p["vis"])), 1.0)
			if k == 0:
				primero = q2
			prev = q2
		if _azar(j, semilla + 19) < 0.6:   # la horquilla
			var d2: Vector2 = dr.rotated((0.6 + 0.5 * _azar(j, semilla + 21)) * (1.0 if _azar(j, semilla + 23) < 0.5 else -1.0))
			var q3: Vector2 = primero + d2 * (4.0 + 4.0 * _azar(j, semilla + 25)) * esc
			capa.draw_line(primero, q3, Color(VIOLETA, float(p["vis"])), 1.0)
			capa.draw_line(q3, q3 + d2.rotated(0.4) * 3.0 * esc, Color(VIOLETA, float(p["vis"])), 1.0)
	# 2 LA GRIETA CERRADA (por delante, por debajo de la boca y la cola): canto negro, violeta y el alma azul
	for pasada in 3:
		for i in n - 1:
			if not mio.call(i):
				continue
			var a: Dictionary = pts[i]
			var b: Dictionary = pts[i + 1]
			var vis: float = minf(float(a["vis"]), float(b["vis"]))
			if vis <= 0.0:
				continue
			var col: Color = [NEGRO, VIOLETA, AZUL_VIVO if sin(t * 9.0) > -0.2 else AZUL][pasada]
			var gr: float = [4.0, 2.0, 1.0][pasada]
			capa.draw_line(a["q"], b["q"], Color(col, vis), gr)
	# 3 LA BOCA: el vacio dentro (negro, el alma mas clara) y los labios encendidos
	for pasada in 3:
		for i in n - 1:
			if not mio.call(i):
				continue
			var a: Dictionary = pts[i]
			var b: Dictionary = pts[i + 1]
			var w0: float = a["w"]
			var w1: float = b["w"]
			if w0 + w1 < 0.8:
				continue
			var la: Vector2 = a["lado"]
			var lb: Vector2 = b["lado"]
			var qa: Vector2 = a["q"]
			var qb: Vector2 = b["q"]
			if pasada == 0:
				Poligono.relleno(capa, PackedVector2Array([qa + la * w0, qb + lb * w1, qb - lb * w1, qa - la * w0]), NEGRO)
				if w0 > 2.5 and w1 > 2.5:
					Poligono.relleno(capa, PackedVector2Array([qa + la * w0 * 0.4, qb + lb * w1 * 0.4, qb - lb * w1 * 0.55, qa - la * w0 * 0.55]), NOCHE)
			elif pasada == 1:
				for sg in [1.0, -1.0]:
					capa.draw_line(qa + la * w0 * sg, qb + lb * w1 * sg, NEGRO, 4.0)
			else:
				for sg in [1.0, -1.0]:
					capa.draw_line(qa + la * w0 * sg, qb + lb * w1 * sg, VIOLETA, 2.0)
					capa.draw_line(qa + la * w0 * sg, qb + lb * w1 * sg, AZUL_VIVO if sin(t * 30.0 + float(a["j"]) * 0.7) > -0.3 else AZUL, 1.0)
				var j: int = a["j"]
				if j % 3 == 1 and w0 > 2.0 and sin(t * 5.0 + float(j)) > -0.3:   # las estrellas de dentro
					var x: float = (_azar(j, semilla + 41) - 0.5) * 1.2
					capa.draw_rect(Rect2((qa + la * w0 * x).round(), Vector2(1, 1)), LILA if j % 2 == 0 else AZUL_VIVO)
	# 4 los rayitos que saltan de los labios (cambian cada poco) y las esquirlas al abrirse
	var paso: int = int(t * 14.0)
	for i in range(1, n - 1):
		var p: Dictionary = pts[i]
		if float(p["w"]) < 3.0 or not mio.call(i) or _azar(int(p["j"]) + paso * 31, semilla + 51) > 0.18:
			continue
		var ld: float = 1.0 if _azar(int(p["j"]), paso) < 0.5 else -1.0
		var lado: Vector2 = p["lado"]
		var prev: Vector2 = (p["q"] as Vector2) + lado * ld * float(p["w"])
		var dr: Vector2 = lado * ld
		for k in 3:
			var q2: Vector2 = prev + dr.rotated((_azar(k, paso + int(p["j"])) - 0.5) * 1.8) * (2.0 + 4.0 * _azar(k + 3, paso + int(p["j"])))
			capa.draw_line(prev, q2, AZUL_VIVO if k == 0 else VIOLETA, 1.0)
			prev = q2
	for i in n:
		var p: Dictionary = pts[i]
		var j: int = p["j"]
		if j % 5 != 2 or not mio.call(i):
			continue
		var e: float = t - (t0 + float(j) * PASO) - 0.03
		if e < 0.0 or e > 0.4:
			continue
		var k: float = e / 0.4
		var lado: Vector2 = p["lado"]
		var ang: float = (lado * (1.0 if _azar(j, semilla + 21) < 0.5 else -1.0)).angle() + (_azar(j, semilla + 23) - 0.5) * 1.2
		var pe: Vector2 = (p["q"] as Vector2) + Vector2.from_angle(ang) * (3.0 + (10.0 + 16.0 * _azar(j, semilla + 25)) * (1.0 - pow(1.0 - k, 2.0))) + Vector2(0, 6.0 * k * k)
		Rota.esquirla(capa, pe, _azar(j, semilla + 27) * TAU + (_azar(j, semilla + 29) - 0.5) * 16.0 * e, (1.6 + 1.4 * _azar(j, semilla + 31)) * (1.0 - 0.6 * k * k), k)

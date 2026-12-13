# ============================================================
#  eclipse_gusano.gd -- UN GUSANO DEL ABISMO (13/12): el grande o un engendro (el mismo dibujo, a escala 'rr'). Sale de su
#  brecha (p0), sube y cae sobre su blanco (p3) por una curva, cierra la boca al llegar (el golpe), y se mete en la grieta
#  del suelo. Se calcula UNA vez por fotograma (calcular) y se pinta en TROZOS (pintar_trozo), cada uno en su nodo: asi cada
#  trozo se ordena por su profundidad, contra los enemigos y contra los otros gusanos (el jefe: "que mantengan bien las
#  distancias, los de delante delante y los de atras atras; un gusano puede estar por delante de unos y por detras de otros").
#  El dibujo es el que aprobo el jefe (bandas en bulto, crestas, escamas, cabeza con dos mandibulas en hoz).
# ============================================================
extends RefCounted

const Ab = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const NEGRO := Ab.NEGRO
const NOCHE := Ab.NOCHE
const CARNE := Ab.CARNE
const SOMBRA := Ab.SOMBRA
const LILA := Ab.LILA
const AZUL_VIVO := Ab.AZUL_VIVO
const AZUL := Ab.AZUL
const VIOLETA := Ab.VIOLETA
const BLANCO := Ab.BLANCO
const ORO := Ab.ORO
const CLARO := Ab.CLARO
const N := 48
const TROZOS := 4
const LARGO := 0.7    # lo que ocupa su cuerpo en el camino (0..1)

var w: Dictionary     # p0..p3, t0, vuelo, muerde, hunde, rr; 'hondo0' = la profundidad (y en el suelo) de su brecha
var r_ref: float = 140.0
var vivo: bool = false
var lomo: Array = []  # [p, normal, ancho, dir, f, u]
var izq := PackedVector2Array()
var der := PackedVector2Array()
var _kv: float = 0.0
var _u_cab: float = 0.0
var _traga: float = 0.0
var _t: float = 0.0
var _esc_cab: float = 1.0
var _destello: float = 0.0


func _init(w_: Dictionary, r_: float) -> void:
	w = w_
	r_ref = r_


func camino(u: float) -> Vector2:
	var v: float = 1.0 - u
	return (w["p0"] as Vector2) * v * v * v + (w["p1"] as Vector2) * 3.0 * v * v * u + (w["p2"] as Vector2) * 3.0 * v * u * u + (w["p3"] as Vector2) * u * u * u


func t_mordisco() -> float:
	return float(w["t0"]) + float(w["vuelo"])


# LA PROFUNDIDAD de un punto del cuerpo (la 'y' de donde estaria en el suelo): junto a su brecha, la de la brecha (al fondo);
# bajando hacia su blanco, la del blanco; la cabeza que muerde, un pelo por DELANTE del blanco (la boca lo envuelve)
func hondura(i: int) -> float:
	var u: float = float(lomo[i][5])
	var y3: float = (w["p3"] as Vector2).y
	if i == 0 and u >= 0.95:
		return y3 + 4.0
	return lerpf(float(w["hondo0"]), y3, smoothstep(0.2, 0.95, u))


# los tramos de 'lomo' de cada trozo (se solapan un punto para que no quede raja entre ellos)
func trozo(k: int) -> Vector2i:
	var n: int = lomo.size()
	var a: int = int(float(n - 1) * float(k) / float(TROZOS))
	var b: int = int(float(n - 1) * float(k + 1) / float(TROZOS))
	return Vector2i(a, maxi(b, a + 1))


func calcular(t: float) -> void:
	_t = t
	var t0: float = w["t0"]
	var tv: float = w["vuelo"]
	var tm: float = w["muerde"]
	var th: float = w["hunde"]
	var rr: float = w["rr"]
	var k: float = (t - t0) / (tv + tm + th)
	vivo = k > 0.0 and k < 1.0
	lomo.clear()
	izq.clear()
	der.clear()
	if not vivo:
		return
	# la cabeza: llega encima en 'vuelo' (acelerando, en picado), se para 'muerde' cerrando la boca y se hunde
	_kv = clampf((t - t0) / tv, 0.0, 1.0)
	var hunde: float = maxf(t - t0 - tv - tm, 0.0) / th
	_u_cab = pow(_kv, 1.35) if _kv < 1.0 else 1.0 + hunde * LARGO
	# (13/12, el jefe: "muy brusco el cambio") la cabeza no desaparece de golpe: se TRAGA, encogiendo
	_traga = smoothstep(0.0, 1.0, clampf(hunde / 0.22, 0.0, 1.0))
	for i in N + 1:
		var f: float = float(i) / float(N)            # 0 = cabeza, 1 = cola
		var u: float = _u_cab - f * LARGO
		if u > 1.0 or u < 0.0:
			continue
		var p: Vector2 = camino(u) + Vector2(0.0, sin(f * 10.0 - t * 12.0) * 5.0 * f * rr / r_ref)
		var q: Vector2 = camino(clampf(u + 0.01, 0.0, 1.0))
		var d: Vector2 = (q - p).normalized() if q.distance_to(p) > 0.01 else Vector2.DOWN
		var nn := Vector2(-d.y, d.x)
		var g: float = rr * 0.5 * pow(1.0 - f, 0.45) + 3.0   # (13/12, el jefe: "muy flaco, no cubre todo el agujero")
		# (13/12, el jefe: "esos cortes rectos van duros") el CUELLO se estrecha hasta el craneo, y lo que entra se afila
		g *= lerpf(0.4, 1.0, smoothstep(0.0, 0.12, u))   # lo que aun sale de la brecha viene de lejos: mas estrecho
		g *= lerpf(lerpf(0.55, 1.0, smoothstep(0.0, 0.14, f)), lerpf(0.08, 1.0, smoothstep(0.0, 0.12, 1.0 - u)), _traga)
		izq.append(p + nn * g)
		der.append(p - nn * g)
		lomo.append([p, nn, g, d, f, u])
	vivo = lomo.size() >= 2


# la caja de un trozo en pantalla (para ver a quien pisa)
func caja(k: int) -> Rect2:
	var tr: Vector2i = trozo(k)
	var rc := Rect2(lomo[tr.x][0], Vector2.ZERO)
	for i in range(tr.x, tr.y + 1):
		rc = rc.expand(izq[i]).expand(der[i])
	if k == 0:
		rc = rc.grow(float(w["rr"]) * 0.6)   # la cabeza y sus mandibulas
	return rc


func pintar_trozo(ci: CanvasItem, k: int) -> void:
	if not vivo:
		return
	var tr: Vector2i = trozo(k)
	var a: int = tr.x
	var b: int = tr.y
	# las crestas del lomo (del lado de la sombra), detras del cuerpo: negras con el filo lila
	for j in range(a - a % 3, b + 1, 3):
		if j < a:
			continue
		var s: Array = lomo[j]
		var alto: float = float(s[2]) * 0.55 * (1.0 - float(s[4]) * 0.5)
		var b0: Vector2 = s[0] - s[1] * s[2] * 0.85
		var punta: Vector2 = b0 - s[1] * alto - s[3] * alto * 0.9
		var cresta := PackedVector2Array([b0 - s[3] * alto * 0.45, punta, b0 + s[3] * alto * 0.45])
		Ab._poli(ci, cresta, NEGRO)
		ci.draw_polyline(cresta, LILA, 2.0)
	# EL CUERPO EN BULTO (13/12, el jefe: "que parezca mas 3D pero en pixel"): el canto lila por los dos lados (no en los cortes
	# entre trozos) y el relleno; luego las bandas de tono en TRAZOS
	var l1: PackedVector2Array = izq.slice(a, b + 1)
	var l2: PackedVector2Array = der.slice(a, b + 1)
	ci.draw_polyline(l1, LILA, 4.0)
	ci.draw_polyline(l2, LILA, 4.0)
	if a == 0 or b == lomo.size() - 1:   # las puntas (cola o cuello) si llevan canto
		ci.draw_line(izq[a if a == 0 else b], der[a if a == 0 else b], LILA, 4.0)
	var borde := PackedVector2Array(l1)
	l2.reverse()
	borde.append_array(l2)
	Ab._poli(ci, borde, NEGRO)
	for banda in [[1.0, 0.84, LILA], [0.84, 0.52, VIOLETA], [0.52, 0.1, CARNE], [0.1, -0.4, NOCHE], [-0.4, -0.84, SOMBRA],
			[-0.84, -1.0, AZUL]]:
		var m: float = (float(banda[0]) + float(banda[1])) * 0.5
		var wb: float = float(banda[0]) - float(banda[1])
		for j2 in range(a, b):
			var a0: Array = lomo[j2]
			var a1: Array = lomo[j2 + 1]
			ci.draw_line(a0[0] + a0[1] * a0[2] * m, a1[0] + a1[1] * a1[2] * m, banda[2], maxf((float(a0[2]) + float(a1[2])) * 0.5 * wb + 1.0, 1.0))
	# las escamas: uves que apuntan hacia atras, y una fila de ojitos azules por el lomo
	for j in range(maxi(a, 2), mini(b + 1, lomo.size() - 1)):
		if j % 2 != 0:
			continue
		var s2: Array = lomo[j]
		var ws: float = float(s2[2])
		var p2: Vector2 = s2[0]
		var atras: Vector2 = -s2[3] * ws * 0.35
		ci.draw_polyline(PackedVector2Array([p2 + s2[1] * ws * 0.9 + atras, p2, p2 - s2[1] * ws * 0.9 + atras]), NEGRO, 3.0)
		ci.draw_line(p2 + s2[1] * ws * 0.85 + atras + s2[3] * 2.5, p2 + s2[3] * 2.5, Color(LILA, 0.95), 1.5)
		ci.draw_line(p2 + s2[3] * 2.5, p2 - s2[1] * ws * 0.4 + atras * 0.45 + s2[3] * 2.5, Color(VIOLETA, 0.8), 1.5)
		if j % 6 == 2:
			var o: Vector2 = p2 - s2[1] * ws * 0.3
			Ab._poli(ci, PackedVector2Array([o - s2[3] * 4.0, o + s2[1] * 2.5, o + s2[3] * 4.0, o - s2[1] * 2.5]), AZUL_VIVO)
	if k == 0 and _traga < 1.0:
		# EL MORDISCO MIENTRAS CAE (13/12, el jefe: "se frena muy feo"): sube abriendo la boca, arriba la abre del todo temblando,
		# en la bajada la cierra; al llegar, el golpe: se queda clavado un instante apretando, con el canto en blanco
		var rr: float = w["rr"]
		var abre: float = lerpf(0.35, 1.2, clampf(_kv / 0.55, 0.0, 1.0)) + 0.03 * sin(_t * 60.0) * clampf((_kv - 0.4) / 0.2, 0.0, 1.0)
		var baja: float = clampf((_kv - 0.62) / 0.38, 0.0, 1.0)
		abre = lerpf(abre, 0.04, pow(baja, 2.2)) if _kv < 1.0 else -0.03
		var clavado: float = clampf((_t - t_mordisco()) / float(w["muerde"]), 0.0, 1.0) if _kv >= 1.0 else 0.0
		_destello = 1.0 - clavado if _kv >= 1.0 else 0.0
		var tiembla := Vector2(sin(_t * 90.0), cos(_t * 77.0)) * 3.0 * _destello * rr / r_ref
		var pc: Vector2 = lomo[0][0] if _u_cab <= 1.0 else camino(1.0)
		var dc: Vector2 = lomo[0][3] if _u_cab <= 1.0 else (camino(1.0) - camino(0.99)).normalized()
		_esc_cab = lerpf(1.0, 0.2, _traga)
		_cabeza(ci, pc + tiembla + dc * rr * 0.25 * _traga, dc, abre)
		_esc_cab = 1.0


# LA CABEZA del gusano, en su marco: 'x' hacia delante (d), 'y' al lado. Craneo con placas, cuernos hacia atras, ojos dorados en
# rombo y DOS MANDIBULAS curvas que se abren a los lados (asi tapa el circulo entero) y se cierran de golpe.
func _cabeza(ci: CanvasItem, p: Vector2, d: Vector2, abre: float) -> void:
	var lat := Vector2(-d.y, d.x)
	var h: float = float(w["rr"]) * 0.62 * _esc_cab   # la boca abierta tapa el circulo entero
	var L := func(x: float, y: float) -> Vector2: return p + d * x * h + lat * y * h
	# los cuernos
	for s in [-1.0, 1.0]:
		var cu := PackedVector2Array([L.call(-0.45, 0.32 * s), L.call(-0.25, 0.5 * s), L.call(-1.35, 0.95 * s), L.call(-0.95, 0.55 * s)])
		Ab._poli(ci, cu, NEGRO)
		ci.draw_polyline(cu + PackedVector2Array([cu[0]]), LILA, 3.0)
		ci.draw_line(L.call(-0.4, 0.42 * s), L.call(-1.2, 0.85 * s), Color(VIOLETA, 0.9), 2.0)
	# el craneo: placas
	var craneo := PackedVector2Array([L.call(-0.95, 0.0), L.call(-0.6, 0.52), L.call(0.1, 0.46), L.call(0.25, 0.0), L.call(0.1, -0.46), L.call(-0.6, -0.52)])
	Ab._poli(ci, craneo, NEGRO)
	Ab._poli(ci, PackedVector2Array([L.call(-0.9, 0.06), L.call(-0.6, 0.5), L.call(0.1, 0.44), L.call(0.23, 0.06)]), CARNE)
	Ab._poli(ci, PackedVector2Array([L.call(-0.82, 0.3), L.call(-0.6, 0.48), L.call(0.08, 0.42), L.call(0.0, 0.3)]), VIOLETA)
	Ab._poli(ci, PackedVector2Array([L.call(-0.9, -0.06), L.call(0.23, -0.06), L.call(0.1, -0.2), L.call(-0.6, -0.24)]), NOCHE)
	ci.draw_polyline(craneo + PackedVector2Array([craneo[0]]), LILA.lerp(BLANCO, _destello), 4.0)
	var placa := PackedVector2Array([L.call(-0.8, 0.0), L.call(-0.5, 0.3), L.call(0.0, 0.26), L.call(0.1, 0.0), L.call(0.0, -0.26), L.call(-0.5, -0.3)])
	Ab._poli(ci, placa, NOCHE)
	ci.draw_polyline(placa + PackedVector2Array([placa[0]]), Color(VIOLETA, 0.9), 2.0)
	ci.draw_line(L.call(-0.8, 0.0), L.call(0.1, 0.0), Color(VIOLETA, 0.9), 2.0)
	# los ojos dorados en rombo, tres por lado
	for s in [-1.0, 1.0]:
		for k in 3:
			var o: Vector2 = L.call(-0.05 - 0.2 * float(k), 0.36 * s)
			var t2: float = h * (0.09 - 0.015 * float(k))
			Ab._poli(ci, PackedVector2Array([o - d * t2, o + lat * t2 * 0.6, o + d * t2, o - lat * t2 * 0.6]), ORO)
			Ab._poli(ci, PackedVector2Array([o - d * t2 * 0.4, o + lat * t2 * 0.25, o + d * t2 * 0.4, o - lat * t2 * 0.25]), CLARO)
	# las mandibulas: curvas como hoces, con la encia morada y los dientes blancos hacia dentro
	for s in [-1.0, 1.0]:
		var eje: Vector2 = d.rotated(float(s) * abre)
		var la: Vector2 = Vector2(-eje.y, eje.x) * float(s)          # hacia fuera de la boca
		var raiz: Vector2 = L.call(0.0, 0.3 * s)
		var punta: Vector2 = raiz + eje * h * 1.75 - la * h * 0.12
		var lomo_m: Vector2 = raiz + eje * h * 0.8 + la * h * 0.42
		var mand := PackedVector2Array([raiz - la * h * 0.06, raiz + la * h * 0.34, lomo_m, raiz + eje * h * 1.35 + la * h * 0.2, punta,
			raiz + eje * h * 0.9 - la * h * 0.05])
		Ab._poli(ci, mand, CARNE if s > 0.0 else NOCHE)   # la de la luz, mas clara
		Ab._poli(ci, PackedVector2Array([raiz + la * h * 0.05, lomo_m - la * h * 0.12, punta - eje * h * 0.2, raiz + eje * h * 0.9]), NEGRO if s < 0.0 else VIOLETA)
		ci.draw_polyline(mand + PackedVector2Array([mand[0]]), LILA.lerp(BLANCO, _destello), 4.0 + 2.0 * _destello)
		ci.draw_polyline(PackedVector2Array([raiz + la * h * 0.22, lomo_m - la * h * 0.12, punta - eje * h * 0.15]), Color(VIOLETA, 0.9), 3.0)
		var encia_a: Vector2 = raiz - la * h * 0.04
		var encia_b: Vector2 = punta - eje * h * 0.05
		ci.draw_line(encia_a, encia_b, Color(VIOLETA, 0.95), 5.0)
		for k in 9:   # los dientes, hacia dentro; el de la punta, un colmillo
			var b: Vector2 = encia_a.lerp(encia_b, 0.06 + 0.105 * float(k))
			var largo: float = h * (0.26 if k % 2 == 0 else 0.15) * (1.4 if k == 8 else 1.0)
			Ab._poli(ci, PackedVector2Array([b - eje * h * 0.055, b + eje * h * 0.055, b - la * largo + eje * h * 0.03]), BLANCO)


# EL GOLPE DE UN MORDISCO (las bocas de los engendros y el gusano): las dos filas de dientes que se cierran, el fogonazo, la onda
# negra con su filo, las esquirlas de oscuridad que salen disparadas y las chispas doradas. 'k' 0..1 desde que muerde; 'esc' su tamaño.

extends RefCounted
# ============================================================
#  flecha_remolino.gd -- SIGUE LLOVIENDO (Lluvia de flechas), 24/12. El jefe: "que se quede un vortice de flechas en
#  el aire que haga que siga lloviendo para el siguiente turno". Tras la lluvia, encima del circulo se queda un remolino
#  de flechas dando vueltas; de el se descuelga una y cae en picado sobre la zona (en el juego: la que le cae al que
#  empieza su turno dentro). Lo pinta flecha_sdf.gd (sus _flecha, _p, _mia, _golpe y _polvo), solo si el tiro lleva
#  "sigue".
# ============================================================

const T_EMPIEZA := 0.06 + 0.95 * 0.8   # cuando la lluvia ya va cayendo
const T_FORMA := 0.45                 # lo que tarda en cerrarse el remolino
const DURA := 2.4                     # lo que se ve en la lamina (en el juego sigue hasta que acaba la zona)
const N := 8                          # flechas dando vueltas
const ALTO := 105.0                   # a que altura gira
const GIRA := 3.2                     # rad/s
const T_PICADO := 0.32
const PICADOS := [[0.95, 0.35, 0.6], [1.6, -0.5, -0.2]]   # [cuando, x, y] del sitio, en radios del circulo
const AIRE := Color(0.92, 0.95, 1.0)


static func dura() -> float:
	return T_EMPIEZA + DURA


static func pintar(fx: Node2D, capa: Node2D, e: Dictionary, u: float) -> void:
	var q: float = u - T_EMPIEZA
	if q < 0.0 or q > DURA:
		return
	var c: Vector3 = e["centro"]
	var radio: float = float(e["radio"])
	var forma: float = clampf(q / T_FORMA, 0.0, 1.0)
	var apaga: float = clampf((DURA - q) / 0.35, 0.0, 1.0)
	var al: float = forma * apaga
	var r: float = radio * 0.6 * (0.3 + 0.7 * forma)
	var alto: float = ALTO + 25.0 * (1.0 - forma)
	var eje: Vector3 = c + Vector3(0, 0, alto)
	# el aire que gira: dos aros finos a trozos
	if fx._mia(capa, eje):
		for k in 2:
			var rr: float = r * (1.0 + 0.25 * float(k))
			var a0: float = q * GIRA * (1.2 - 0.3 * float(k))
			for s in 6:
				var a1: float = a0 + TAU * float(s) / 6.0
				var p1: Vector3 = eje + Vector3(cos(a1) * rr, sin(a1) * rr, -6.0 * float(k))
				var p2: Vector3 = eje + Vector3(cos(a1 + 0.6) * rr, sin(a1 + 0.6) * rr, -6.0 * float(k))
				BarridoAire.cometa(capa, fx._p(p1), fx._p(p2), 1.4, Color(AIRE, 0.45 * al))
	# las flechas del remolino (la que esta cayendo ya no gira)
	for i in N:
		var cae: int = -1
		for k in PICADOS.size():
			if i == k * 4 and q >= float(PICADOS[k][0]):
				cae = k
		if cae >= 0:
			continue
		var a: float = q * GIRA + TAU * float(i) / float(N)
		var pos: Vector3 = eje + Vector3(cos(a) * r, sin(a) * r, 4.0 * sin(a * 2.0))
		var tg: Vector3 = Vector3(-sin(a), cos(a), -0.35).normalized()
		if fx._mia(capa, pos):
			BarridoAire.cometa(capa, fx._p(pos - tg * 30.0), fx._p(pos - tg * 12.0), 1.4, Color(AIRE, 0.5 * al))
			fx._flecha(capa, pos, tg, al)
	# las que se descuelgan y caen en picado
	for k in PICADOS.size():
		var pk: Array = PICADOS[k]
		var q2: float = q - float(pk[0])
		if q2 < 0.0:
			continue
		var a: float = float(pk[0]) * GIRA + TAU * float(k * 4) / float(N)
		var desde: Vector3 = eje + Vector3(cos(a) * r, sin(a) * r, 0.0)
		var sitio: Vector3 = c + Vector3(float(pk[1]) * radio, float(pk[2]) * radio, 0.0)
		var d: Vector3 = (sitio - desde).normalized()
		if q2 < T_PICADO:
			var s0: float = q2 / T_PICADO
			var pos: Vector3 = desde.lerp(sitio, s0 * s0)
			if fx._mia(capa, pos):
				BarridoAire.cometa(capa, fx._p(desde.lerp(sitio, maxf(s0 * s0 - 0.35, 0.0))), fx._p(pos - d * 14.0), 2.0, Color(AIRE, 0.7))
				fx._flecha(capa, pos, d)
		elif fx._mia(capa, sitio):
			var q3: float = q2 - T_PICADO
			fx._golpe(capa, sitio, q3, 0.9)
			fx._polvo(capa, sitio, q3, 0.6 * apaga)
			fx._flecha(capa, sitio + d * 6.0, d, apaga)

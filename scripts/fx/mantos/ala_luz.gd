# ============================================================
#  ala_luz.gd -- UN ALA DE LUZ CON PLUMAS DE VERDAD (26/12, el jefe: "mas guapos visualmente"; antes eran 5 rayos sueltos)
#  Dos filas: las REMERAS (largas, en abanico) y las COBERTERAS (cortas, tapando la raiz). Cada pluma: borde dorado, el
#  cuerpo blanco que se aclara hacia la punta y el canon claro en medio. Encima, el brillo de dentro que late, y chispas
#  que caen de las puntas. Respira (se abre y se cierra un poco) y las puntas se quedan atras al moverse (sujecion.gd).
#  Lo llama escudo_luz.gd (_ala). Sin class_name: por preload.
# ============================================================
extends RefCounted

const LUZ := Color(1.0, 0.97, 0.86)
const DORADA := Color(1.0, 0.82, 0.40)
const BORDE := Color(0.55, 0.32, 0.08)
# las remeras: [angulo (grados, 0 = hacia fuera, negativo = hacia arriba), largo (de 1)]
const REMERAS := [[-56.0, 0.86], [-42.0, 0.98], [-28.0, 1.0], [-14.0, 0.95], [0.0, 0.86], [14.0, 0.74], [28.0, 0.6]]   # (sin pasar por encima de la cabeza)
const COBERTERAS := [[-50.0, 0.42], [-32.0, 0.46], [-14.0, 0.44], [4.0, 0.38], [22.0, 0.30]]


static func _pluma(capa: Node2D, suj, base: Vector2, dv: Vector2, largo: float, ancho: float, vida: float, luz: float, suelto: float) -> void:
	var lado: Vector2 = dv.orthogonal() * ancho
	var p := func(q: Vector2, s: float) -> Vector2: return suj.espalda(q, s * suelto)
	var punta: Vector2 = base + dv * largo
	# la silueta: estrecha en la base, ancha a dos tercios y la punta redondeada
	var pts := PackedVector2Array([p.call(base, 0.0), p.call(base + dv * largo * 0.35 + lado * 0.8, 0.35), p.call(base + dv * largo * 0.72 + lado, 0.7),
		p.call(punta - dv * 1.2 + lado * 0.55, 0.95), p.call(punta, 1.0), p.call(punta - dv * 1.2 - lado * 0.55, 0.95),
		p.call(base + dv * largo * 0.72 - lado, 0.7), p.call(base + dv * largo * 0.35 - lado * 0.8, 0.35)])
	Poligono.relleno(capa, pts, Color(BORDE, vida))
	var dentro := PackedVector2Array()
	var c: Vector2 = p.call(base + dv * largo * 0.55, 0.55)
	for q in pts:
		dentro.append(c + (q - c) * 0.72)
	Poligono.relleno(capa, dentro, Color(DORADA.lerp(LUZ, 0.15), vida))
	var punta_luz := PackedVector2Array([p.call(base + dv * largo * 0.6, 0.6), p.call(base + dv * largo * 0.8 + lado * 0.5, 0.8), p.call(punta - dv * 0.6, 1.0),
		p.call(base + dv * largo * 0.8 - lado * 0.5, 0.8)])
	Poligono.relleno(capa, punta_luz, Color(LUZ, (0.55 + 0.3 * luz) * vida))
	capa.draw_line(p.call(base, 0.0), p.call(punta - dv * 1.0, 0.95), Color(1.0, 1.0, 0.95, 0.7 * vida), 1.0)   # el canon


# d = escudo_luz._ala_de(lado): {h hombro, s lado, esc, ang}
static func pintar(capa: Node2D, suj, d: Dictionary, cuerpo: Rect2, fuerza: float, vida: float, t: float) -> void:
	var hombro: Vector2 = d["h"]
	var lado: float = d["s"]
	var abre: float = 0.09 * sin(t * 1.8)                 # respira: se abre y se cierra
	var largo0: float = cuerpo.size.y * 0.78 * (0.55 + 0.45 * fuerza) * vida * float(d["esc"])
	var late: float = 0.5 + 0.5 * sin(t * 3.0)
	var puntas: Array = []
	for i in REMERAS.size():
		var r: Array = REMERAS[i]
		var ang: float = deg_to_rad(float(r[0])) - abre * (1.0 - float(i) / REMERAS.size()) + float(d["ang"])
		var dv := Vector2(cos(ang) * lado, sin(ang) + 0.25).normalized()
		var base: Vector2 = hombro + Vector2(lado * 2.5, float(i) * 0.9)
		var largo: float = largo0 * float(r[1])
		_pluma(capa, suj, base, dv, largo, 4.6 - 0.25 * i, vida, late, 1.0)
		puntas.append(base + dv * largo)
	# el brillo de dentro que late, sobre la raiz
	var c: Vector2 = suj.espalda(hombro + Vector2(lado * largo0 * 0.28, -largo0 * 0.12), 0.4)
	BarridoAire.brillo(capa, c, largo0 * (0.3 + 0.08 * late), Color(LUZ, 0.1 * vida))
	for i in COBERTERAS.size():
		var r: Array = COBERTERAS[i]
		var ang: float = deg_to_rad(float(r[0])) - abre * 0.5 + float(d["ang"])
		var dv := Vector2(cos(ang) * lado, sin(ang) + 0.25).normalized()
		_pluma(capa, suj, hombro + Vector2(lado * 2.0, float(i) * 0.7), dv, largo0 * float(r[1]), 4.2, vida, late, 0.5)
	# chispas que caen de las puntas (salen del reloj: sin guardar nada)
	for i in puntas.size():
		for k in 2:
			var fase: float = fposmod(t * 0.7 + i * 0.37 + k * 0.5, 1.0)
			var q: Vector2 = suj.espalda(puntas[i], 1.0) + Vector2(sin(t * 2.0 + i + k) * 1.5, fase * 14.0)
			var a: float = (1.0 - fase) * vida * (0.6 + 0.4 * sin(t * 9.0 + i * 3.0 + k))
			capa.draw_rect(Rect2(q.round(), Vector2.ONE), Color(LUZ, a))

# ============================================================
# ESCUDOS: voto de guardia, escudazo, voz de mando y estocada marcial
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


const LARGO_LARGA := 0.78          # de caja: la hoja mas larga hasta ahora
# 0.105 y no 0.155: con aquel, la hoja salia tan ancha respecto a su largo que parecia un cono
# cayendo, no una espada. Una espada larga es larga, no gorda.
const ANCHO_LARGA := 0.105


# VOTO DE GUARDIA. Clavas los pies y cierras: no es un ataque. Un escudo grande delante de tu propia
# tarjeta, las marcas de los pies clavados y la espada apoyada detras.
func _pintar_voto_guardia(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var monta: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_VOTO, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.78 else 1.0 - (v - 0.78) / 0.22
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LA ESPADA, apoyada en vertical por detras del escudo.
	_c.piezas_arma._hoja(b + Vector2(caja * 0.30, -caja * 0.10), Vector2.UP, caja * LARGO_LARGA, caja * ANCHO_LARGA,
		col, alfa * 0.85, 0.0, int(e.get("elem", 0)), t)
	# EL ESCUDO: sube desde abajo hasta cubrirte. Es la forma de _escudo_cara, comun con el ESCUDAZO.
	var c: Vector2 = b + Vector2(0.0, caja * (0.50 - 0.50 * monta))
	_escudo_cara(c, caja * 0.46, col, alfa, 0.0, int(e.get("escudo", -1)),
		int(e.get("elem", 0)), t)
	# LOS PIES CLAVADOS: dos marcas gordas debajo, y unas rayas de que no se mueve de ahi.
	for i in 2:
		var lado: float = 1.0 if i == 0 else -1.0
		var p: Vector2 = b + Vector2(lado * caja * 0.30, caja * 0.66)
		_c.draw_line(p - Vector2(caja * 0.10, 0.0), p + Vector2(caja * 0.10, 0.0),
			Color(f.r, f.g, f.b, 0.7 * alfa * monta), maxf(2.0, caja * 0.030), true)
		for j in 2:
			var d: float = caja * (0.05 + 0.05 * float(j))
			_c.draw_line(p + Vector2(lado * (caja * 0.12 + d), -caja * 0.03),
				p + Vector2(lado * (caja * 0.12 + d), caja * 0.03),
				Color(f.r, f.g, f.b, 0.35 * alfa * monta), maxf(1.0, caja * 0.016), true)
	# Y un aro de "por aqui no pasa nadie" que respira.
	var rr: float = caja * 0.62 * (1.0 + 0.03 * sin(t * 4.0 + g))
	_c.piezas_arma._anillo(b, rr, rr * 0.52, Color(f.r, f.g, f.b, 0.30 * alfa * monta), maxf(1.5, caja * 0.022))


# EL PERFIL DE CADA ESCUDO, en fracciones de su radio. Los tres del juego se distinguen por el
# TAMAÑO -- es su eje de balance: el bloqueo va por ahi y ni el tier ni la rareza lo tocan --, asi
# que tienen que distinguirse tambien de un vistazo, y durante mucho tiempo los tres pintaron la
# misma chapa.
#
# No basta con hacerlos mas grandes o mas pequeños: a tamaño de tarjeta esa diferencia no se lee, y
# ademas cada gesto ya escala el suyo por su cuenta. Lo que se lee es la SILUETA:
#   PEQUENO  RODELA: redondo. Es el de esquivar y responder, no el de taparse
#   NORMAL   HEATER: recto arriba y en punta abajo, el escudo de caballero de toda la vida
#   GRANDE   TORRE: un rectangulo alto, casi una puerta. El del que se planta y no se mueve
# DOCE vertices y no ocho: con ocho sale un OCTOGONO, y un octogono no es un escudo redondo -- se
# lee como una señal de trafico. A partir de doce el ojo ya lo da por circular.
const _PERFIL_RODELA := [Vector2(0.0, -1.0), Vector2(0.50, -0.87), Vector2(0.87, -0.50),
	Vector2(1.0, 0.0), Vector2(0.87, 0.50), Vector2(0.50, 0.87), Vector2(0.0, 1.0),
	Vector2(-0.50, 0.87), Vector2(-0.87, 0.50), Vector2(-1.0, 0.0), Vector2(-0.87, -0.50),
	Vector2(-0.50, -0.87)]
const _PERFIL_HEATER := [Vector2(-1.0, -0.85), Vector2(1.0, -0.85), Vector2(1.0, 0.05),
	Vector2(0.72, 0.62), Vector2(0.0, 1.0), Vector2(-0.72, 0.62), Vector2(-1.0, 0.05)]
# La TORRE va mas estrecha (0.82) y mucho mas alta (1.30) que las otras dos: lo que la hace enorme
# no es ocupar mas a lo ancho -- eso se sale de la tarjeta -- sino tapar de arriba abajo.
const _PERFIL_TORRE := [Vector2(-0.82, -1.30), Vector2(-0.62, -1.42), Vector2(0.62, -1.42),
	Vector2(0.82, -1.30), Vector2(0.82, 1.22), Vector2(0.62, 1.34), Vector2(-0.62, 1.34),
	Vector2(-0.82, 1.22)]


# LA CARA DE UN ESCUDO, con su reborde y su blason. La comparten el Voto de guardia, el ESCUDAZO, la
# Provocacion, la Guardia de carne, la Cobertura y la Embestida.
#
# 'tam' es un ShieldData.Tamano y viene del que pega (Combatant.fx_escudo). -1 = no se sabe o no
# lleva escudo: se queda con el heater, que es el de en medio y el que menos chirria.
func _escudo_cara(c: Vector2, r: float, col: Color, alfa: float, giro: float = 0.0,
		tam: int = -1, elem: int = 0, t: float = 0.0) -> void:
	var perfil: Array = _PERFIL_HEATER
	if tam == 0:
		perfil = _PERFIL_RODELA
	elif tam == 2:
		perfil = _PERFIL_TORRE
	var pts := PackedVector2Array()
	for q in perfil:
		var p: Vector2 = (q as Vector2) * r
		pts.append(c + p.rotated(giro))
	# VOLUMEN, que antes no habia: la cara era UN poligono gris plano y con el reborde teñido se
	# quedaba en "un borde de color y ya". Ahora son dos tonos -- clara arriba, oscura abajo -- mas un
	# bisel por dentro, que es lo que la hace leerse como una chapa con forma y no como una pegatina.
	Poligono.relleno(_c, pts, Color(0.30, 0.33, 0.39, 0.95 * alfa))
	var media_y: float = 0.0
	for q2 in pts:
		media_y += q2.y
	media_y /= float(pts.size())
	var arriba := PackedVector2Array()
	for q3 in pts:
		# La mitad de arriba, aplastada contra la linea media: es el trozo que da la luz.
		arriba.append(Vector2(q3.x, minf(q3.y, media_y)))
	Poligono.relleno(_c, arriba, Color(0.52, 0.56, 0.63, 0.9 * alfa))
	var cerrado := PackedVector2Array(pts)
	cerrado.append(pts[0])
	# El CONTORNO va oscuro y grueso: es lo que despega la chapa del fondo.
	_c.draw_polyline(cerrado, Color(Mod._TMartillo._ENCIA.r, Mod._TMartillo._ENCIA.g, Mod._TMartillo._ENCIA.b, 0.85 * alfa), maxf(2.5, r * 0.14), true)
	# EL REBORDE, FINO Y FRIO. Antes iba grueso y del color de la imbuicion, y era literalmente lo que
	# el usuario llamo "un borde guarro": el escudo entero se resolvia repintandole el canto de
	# naranja. Ahora es solo el brillo del metal; el color lo mete el ELEMENTO por encima, y si no hay
	# imbuicion no hay color y punto.
	var f: Color = _c.piezas_arma._filo_col(col)
	_c.draw_polyline(cerrado, Color(0.86, 0.90, 0.96, 0.75 * alfa), maxf(1.5, r * 0.055), true)
	# EL BISEL: el mismo contorno encogido hacia dentro, claro. Da el grosor de la plancha.
	var bisel := PackedVector2Array()
	var cen := Vector2.ZERO
	for q4 in pts:
		cen += q4
	cen /= float(pts.size())
	for q5 in pts:
		bisel.append(cen + (q5 - cen) * 0.80)
	bisel.append(bisel[0])
	_c.draw_polyline(bisel, Color(0.72, 0.76, 0.83, 0.35 * alfa), maxf(1.0, r * 0.045), true)
	# EL BLASON, distinto por escudo: es lo que remata la lectura cuando la silueta se ve pequeña.
	if tam == 0:
		# La rodela lleva BOLLON (el chichon central) y un aro: es lo que la hace redonda de verdad
		# y no un circulo pelado.
		_c.piezas_arma._anillo(c, r * 0.62, r * 0.62, Color(f.r, f.g, f.b, 0.40 * alfa), maxf(1.5, r * 0.08))
		_c.draw_circle(c, maxf(2.0, r * 0.26), Color(f.r, f.g, f.b, 0.55 * alfa))
	elif tam == 2:
		# La torre lleva REFUERZOS verticales, como los tablones de una puerta.
		for i in 2:
			var x: float = (float(i) * 2.0 - 1.0) * r * 0.34
			_c.draw_line(c + Vector2(x, -r * 1.30).rotated(giro),
				c + Vector2(x, r * 1.22).rotated(giro),
				Color(f.r, f.g, f.b, 0.35 * alfa), maxf(1.5, r * 0.09), true)
	else:
		# Y el heater, la banda cruzada de siempre.
		_c.draw_line(c + Vector2(-r * 0.75, -r * 0.30).rotated(giro),
			c + Vector2(r * 0.75, r * 0.10).rotated(giro),
			Color(f.r, f.g, f.b, 0.45 * alfa), maxf(1.5, r * 0.11), true)
	# EL ESCUDO TAMBIEN VA IMBUIDO, y no con el borde de otro color: con el elemento haciendo lo suyo
	# encima de la chapa (arder, chorrear, chisporrotear). Es lo mismo que ya hacen los golpes del
	# martillo contra el suelo, que es de donde salio la idea.
	_c.piezas_arma._elemento_en_metal(pts, elem, col, alfa, t, c.x * 0.05 + giro, r * 0.28)


# ESCUDAZO. El golpe con el escudo: el canto entra de frente, sin filo ni estela -- es una plancha
# que se estampa. Y suelta el anillo de impacto de un golpe romo.
#
# NO ES DE NINGUN ARMA: lo pide cualquier golpe que la habilidad marque como de escudo (la Guardia
# rota de la espada larga, el Aplastamiento de la maza, los Golpes de escudo...). Ver combat.gd.
func _pintar_escudazo(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	if t < dur:
		return
	var v: float = clampf((t - dur) / Mod.COLETA_ESCUDAZO, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.55 else 1.0 - (v - 0.55) / 0.45
	if alfa <= 0.0:
		return
	var b: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.08
	# EL ESCUDO ENTRA POR EL OTRO LADO. Un golpe de escudo nunca es el primero de su habilidad (lo
	# pide escudo_desde_golpe, siempre despues del golpe de arma), y las dos manos no pegan en el
	# mismo sitio: la del arma por un lado y la del escudo por el otro.
	#
	# Sin esto se SOLAPABAN. En el Aplastamiento el mazazo y el escudazo caian los dos en el centro de
	# la tarjeta con dos decimas de diferencia, asi que el escudo entraba encima de la mancha del
	# mazazo y no se leia que fueran dos golpes distintos -- que es justo lo que cuenta esa habilidad.
	# Vale igual para la Guardia rota de la espada larga.
	if int(e.get("golpe", 0)) > 0:
		b.x += caja * Mod._TMaza.DESVIO_MANO
	# Entra de golpe desde abajo y rebota un poco: es un empujon, no un corte.
	var k: float = clampf(v / 0.26, 0.0, 1.0)
	var entra: float = 1.0 - pow(1.0 - k, 3.0)
	var retro: float = 0.0 if v < 0.30 else minf((v - 0.30) / 0.40, 1.0) * 0.22
	var p: Vector2 = b + Vector2(0.0, caja * (0.70 * (1.0 - entra) + retro))
	# 0.36 y no 0.42: la plancha se comia su propio impacto -- el anillo y las rayas quedaban DEBAJO
	# del escudo y solo asomaban por el borde.
	_escudo_cara(p, caja * 0.36, col, alfa, sin(g) * 0.12, int(e.get("escudo", -1)),
		int(e.get("elem", 0)), t)
	# EL PORRAZO: anillo romo y corto, nada de filos. Y unas rayas de impacto.
	if k <= 0.55:
		return
	var w: float = (k - 0.55) / 0.45
	var f: Color = _c.piezas_arma._filo_col(col)
	# El anillo arranca ya POR FUERA del escudo (0.38) y se abre desde ahi: asi el porrazo se ve
	# alrededor de la plancha en vez de por debajo.
	var rr: float = caja * (0.38 + 0.55 * w)
	_c.piezas_arma._anillo(b, rr, rr * 0.62, Color(f.r, f.g, f.b, 0.75 * alfa * (1.0 - w)),
		maxf(1.5, caja * 0.034 * (1.0 - w * 0.5)))
	for i in 5:
		var a: float = -PI * 0.5 + (float(i) - 2.0) * 0.42 + sin(g + float(i)) * 0.10
		var u := Vector2(cos(a), sin(a))
		_c.draw_line(b + u * rr * 0.80, b + u * rr * (1.15 + 0.25 * w),
			Color(f.r, f.g, f.b, 0.6 * alfa * (1.0 - w)), maxf(1.5, caja * 0.024), true)


# VOZ DE MANDO. No es un golpe ni va contra nadie: es una orden, y se pinta sobre LOS TUYOS (llega
# por _fx_adorno con la lista de aliados). Dos arcos que salen hacia arriba y una flecha corta que
# los empuja: los pies se mueven antes de pensarla.
func _pintar_voz_mando(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var b: Vector2 = e["b"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sale: float = clampf(t / dur, 0.0, 1.0)
	var v: float = clampf((t - dur) / Mod.COLETA_VOZ, 0.0, 1.0) if t > dur else 0.0
	var alfa: float = 1.0 if v < 0.55 else 1.0 - (v - 0.55) / 0.45
	if alfa <= 0.0:
		return
	var f: Color = _c.piezas_arma._filo_col(col)
	# LOS ARCOS de la voz: tres, saliendo de abajo y abriendose hacia arriba, escalonados.
	for i in 3:
		var k: float = clampf((sale + v * 1.4 - float(i) * 0.22) / 0.6, 0.0, 1.0)
		if k <= 0.0:
			continue
		var rr: float = caja * (0.20 + 0.42 * k)
		var arco := PackedVector2Array()
		for j in 9:
			var a: float = PI * 1.18 + PI * 0.64 * float(j) / 8.0
			arco.append(b + Vector2(0.0, caja * 0.34) + Vector2(cos(a) * rr, sin(a) * rr * 0.75))
		_c.draw_polyline(arco, Color(f.r, f.g, f.b, 0.55 * alfa * (1.0 - k * 0.55)),
			maxf(1.5, caja * 0.026 * (1.0 - k * 0.4)), true)
	# LA FLECHA que empuja: corta, hacia arriba, con la punta bien marcada.
	if v <= 0.15:
		return
	var w: float = clampf((v - 0.15) / 0.45, 0.0, 1.0)
	var subida: float = caja * (0.30 - 0.55 * w) + sin(g) * caja * 0.03
	var punta: Vector2 = b + Vector2(0.0, subida)
	_c.draw_line(punta + Vector2(0.0, caja * 0.34), punta,
		Color(f.r, f.g, f.b, 0.9 * alfa), maxf(2.0, caja * 0.032), true)
	var tri := PackedVector2Array([punta + Vector2(0.0, -caja * 0.12),
		punta + Vector2(caja * 0.11, caja * 0.06), punta + Vector2(-caja * 0.11, caja * 0.06)])
	Poligono.relleno(_c, tri, Color(f.r, f.g, f.b, 0.95 * alfa))


# ESTOCADA MARCIAL. Una punta limpia POR ENCIMA del escudo: es la unica de la espada larga que no
# cae, sino que entra recta. Reusa la maquinaria del estoque -- la jugada es la misma-- pero con la
# hoja gorda de esta arma, que es lo que la separa de un estoquazo.
func _pintar_estocada_marcial(e: Dictionary) -> void:
	var col: Color = e["col"]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var r0: Array = _c.estoque._estocada_base(e, Mod.COLETA_MARCIAL, 0.26, 0.80, 0.35)
	var v: float = r0[0]
	if v < 0.0:
		return
	var alfa: float = r0[1]
	var punta: Vector2 = r0[2]
	var dir: Vector2 = r0[3]
	# La hoja del estoque que ha pintado _estocada_base es fina; encima va la de espada larga, mas
	# ancha, para que se lea el arma que de verdad esta entrando.
	_c.piezas_arma._hoja(punta, dir, caja * LARGO_LARGA * 0.80, caja * ANCHO_LARGA * 0.80, col, alfa, 0.06,
		int(e.get("elem", 0)), float(e["t"]))
	var k: float = clampf(v / 0.25, 0.0, 1.0)
	if k > 0.5:
		_c.estoque._pinchazo(punta, dir, caja * 0.062 * ((k - 0.5) / 0.5), col, alfa)

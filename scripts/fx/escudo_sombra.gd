# ============================================================
# EL ESCUDO DE SOMBRA sobre un cuerpo (12/12, Manto umbrio; el jefe: "justo lo contrario que el de luz: alas de demonio en
# plan murcielago y unos cuernos bien insanos"). El mismo montaje que el escudo de luz (escudo_luz.gd: seguir, golpe,
# romper, 'fuerza'), con su dibujo:
#   - DOS ALAS DE MURCIELAGO DE SOMBRA (no de hueso): nucleo negro, halo morado, venas de energia y humo; la forma entre
#     ellos, recortada en festones; baten despacio.
#   - DOS CUERNOS DE SOMBRA sobre la cabeza: nucleo negro con halo morado, la punta encendida tiembla y echa humo.
#   - AL PARAR UN GOLPE: un latido morado y jirones de membrana que caen; AL ACABARSE: las alas se deshacen en jirones.
# Sin class_name: se usa por preload.
# ============================================================
extends "res://scripts/fx/escudo_luz.gd"

const MEMBRANA := Color(0.15, 0.06, 0.21)
const HUESO := Color(0.46, 0.26, 0.55)
const CUERNO := Color(0.2, 0.11, 0.16)
const PUNTA := Color(1.0, 0.25, 0.38)
const NEGRO := Color(0.03, 0.0, 0.05)
const AURA := Color(0.5, 0.18, 0.78)
const VENA := Color(0.72, 0.38, 1.0)


static func seguir(cuerpo: Node2D, c: Combatant, caja: Rect2, z_detras: int = -1, z_delante: int = -1) -> Node2D:
	var ya = de(cuerpo)
	if ya != null and ya._rompe_t < 0.0:
		ya._c = c
		return ya
	if ya != null:
		ya.name = "EscudoSombraRoto"
	var e = load("res://scripts/fx/escudo_sombra.gd").new()
	e.name = "EscudoSombra"
	e._c = c
	e.cuerpo = Rect2(caja.position - cuerpo.global_position, caja.size)
	e._rng.seed = hash(c.nombre)
	if z_detras >= 0:
		e._z = [z_detras, z_delante]
	cuerpo.add_child(e)
	CapaPixel.meter(e)   # (26/12, el jefe) el pixel de los personajes, no el doble de las magias
	return e


static func poner(padre: Node, caja: Rect2, semilla: int = 1) -> Node2D:
	if padre == null:
		return null
	var e = load("res://scripts/fx/escudo_sombra.gd").new()
	e.cuerpo = caja
	e._rng.seed = hash(semilla)
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e)   # (26/12, el jefe) el pixel de los personajes, no el doble de las magias
	return e


static func de(cuerpo: Node2D) -> Node2D:
	return CapaPixel.hijo_de(cuerpo, "EscudoSombra") as Node2D if is_instance_valid(cuerpo) else null


static func quitar(cuerpo: Node2D) -> void:
	var e = de(cuerpo)
	if e != null:
		e.queue_free()


# (26/12) partes / lado_solo / por_delante: los hereda de escudo_luz.gd (con partes = 1, solo los cuernos)


func _init() -> void:
	aditiva = false   # lo oscuro no suma luz: se pinta normal


func _sigue_siendo() -> bool:
	return preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(_c) == Elementos.Elemento.OSCURIDAD


func _dibujar(capa: Node2D) -> void:
	var vida: float = 1.0 - clampf(_rompe_t / 0.25, 0.0, 1.0) if _rompe_t >= 0.0 else 1.0
	# (26/12) partes / lado_solo / por_delante: el muñeco nuevo pinta cada ala en el plano de SU lado de la espalda
	var delante_ala: bool = _suj.de_espaldas() if por_delante == 0 else por_delante > 0
	if (capa == _delante) == delante_ala and vida > 0.0 and partes != 1:
		if lado_solo == 0.0 or lado_solo == 1.0:
			_ala_murcielago(capa, 1.0, vida)
		if lado_solo == 0.0 or lado_solo == -1.0:
			_ala_murcielago(capa, -1.0, vida)
	# los CUERNOS: delante como siempre; con partes = 1 (el muñeco nuevo) cada uno en su plano de la cabeza, y detras de
	# ella si es el lejano (por_delante = -1)
	if partes != 2 and vida > 0.0 and capa == (_detras if partes == 1 and por_delante < 0 else _delante):
		if lado_solo == 0.0 or lado_solo == -1.0:
			_cuerno(capa, -1.0, vida)
		if lado_solo == 0.0 or lado_solo == 1.0:
			_cuerno(capa, 1.0, vida)
	if capa == _detras or partes == 2:
		return
	for p in _plumas:
		var tt: float = float(p["t"])
		_pluma(capa, p["p"], float(p["giro"]), clampf((VIDA_PLUMA - tt) / 0.6, 0.0, 1.0) * clampf(tt / 0.12, 0.0, 1.0), 3.5)
	if _destello > 0.0:
		BarridoAire.brillo(capa, cuerpo.get_center(), cuerpo.size.y * 0.7, Color(0.45, 0.18, 0.6, 0.45 * _destello))


# UN ALA DE MURCIELAGO: el brazo sube del hombro a la muñeca; de la muñeca salen 4 dedos abiertos hacia arriba y afuera, y
# la membrana va de dedo a dedo con el borde metido hacia dentro (los festones). Bate despacio.
func _ala_murcielago(capa: Node2D, lado: float, vida: float) -> void:
	# (12/12, el jefe: "tienen que ser de oscuridad, no fisicos") La forma de ala de murcielago, pero HECHA DE SOMBRA:
	# un halo morado por fuera, el nucleo negro que respira, venas de energia en vez de huesos y humo que se le escapa.
	var d: Dictionary = _ala_de(lado)
	var hombro: Vector2 = d["h"]
	var de_lado: float = lado
	lado = d["s"]
	var bate: float = 0.22 * sin(_t * 2.6) - float(d["ang"])   # (26/12) batido mas marcado
	var largo: float = cuerpo.size.y * 0.78 * (0.55 + 0.45 * fuerza) * vida * float(d["esc"])
	var dir_brazo := Vector2(cos(deg_to_rad(-18.0) - bate) * lado, sin(deg_to_rad(-18.0) - bate))
	var muneca: Vector2 = hombro + dir_brazo * largo * 0.38
	var puntas: Array = []
	var angs := [-58.0, -30.0, -2.0, 26.0]   # (12/12) abiertas a los lados, como las de angel (no hacia arriba)
	var largos := [0.95, 1.0, 0.86, 0.66]
	for i in 4:
		var a: float = deg_to_rad(angs[i]) - bate * (1.0 - i * 0.2) + 0.05 * sin(_t * 5.0 + i * 1.7)
		puntas.append(muneca + Vector2(cos(a) * lado, sin(a)) * largo * float(largos[i]))
	# (26/12, el jefe) el enganche FINO, solo arriba de la espalda: bajaba hasta la cadera y de espaldas parecia cogida a la pierna
	var cadera := hombro + Vector2(lado * 1.0, cuerpo.size.y * 0.11)
	# (13/12) a donde esta la espalda en este gesto; las puntas se quedan atras
	hombro = _suj.espalda(hombro)
	cadera = _suj.espalda(cadera)
	muneca = _suj.espalda(muneca, 0.35)
	for i in 4:
		puntas[i] = _suj.espalda(puntas[i], 1.0)
	var pts := PackedVector2Array([hombro, muneca, puntas[0]])
	for i in 3:   # festones que se mueven como humo
		var medio: Vector2 = (puntas[i] + puntas[i + 1]) * 0.5
		pts.append(medio.lerp(muneca, 0.32 + 0.06 * sin(_t * 3.3 + i * 2.1)))
		pts.append(puntas[i + 1])
	pts.append(puntas[3].lerp(cadera, 0.5) + Vector2(-lado * 2.0, -1.0))
	pts.append(cadera)
	var centro: Vector2 = muneca
	var respira: float = 0.75 + 0.25 * sin(_t * 2.0)
	# 1) el halo morado: la misma silueta un poco mas grande y muy transparente (dos capas)
	for k in [1.22, 1.1]:
		var g := PackedVector2Array()
		for q in pts:
			g.append(centro + (q - centro) * k)
		Poligono.relleno(capa, g, Color(AURA, (0.16 if k > 1.15 else 0.3) * vida * respira))
	# 2) el nucleo negro de sombra
	Poligono.relleno(capa, pts, Color(NEGRO, 0.9 * vida))
	_TBri.festones(capa, pts, _t, vida)   # (26/12) canto magenta
	# 3) venas de energia (en lugar de huesos): finas, moradas, con un pulso que corre hacia la punta
	for i in 4:
		var pt: Vector2 = puntas[i]
		var n: int = 6
		for j in n:
			var k0: float = float(j) / n
			var k1: float = float(j + 1) / n
			var pulso: float = clampf(1.0 - absf(fposmod(_t * 0.9 + i * 0.23, 1.0) - k0) * 4.0, 0.0, 1.0)
			capa.draw_line(muneca.lerp(pt, k0), muneca.lerp(pt, k1), Color(VENA.lerp(PUNTA, pulso), (0.45 + 0.55 * pulso) * vida), 2.0 if pulso > 0.5 else 1.0)
	capa.draw_line(hombro, muneca, Color(VENA, 0.6 * vida), 1.0)
	# 4) humo que se le escapa por las puntas y sube
	for i in 4:
		_humo(capa, puntas[i], 5, 14.0, vida, i * 7 + (0 if de_lado < 0 else 31))
		if i < 3:   # (26/12) mas humo: tambien de los festones
			_humo(capa, pts[3 + i * 2], 3, 10.0, vida, i * 13 + (5 if de_lado < 0 else 40))


# Humo de sombra: bocanadas de pixel que nacen en 'o', suben ondulando y se apagan. Sin particulas guardadas (sale del reloj).
func _humo(capa: Node2D, o: Vector2, n: int, alto: float, vida: float, semilla: int) -> void:
	for i in n:
		var f: float = fposmod(_t * 0.7 + float(i) / n + semilla * 0.137, 1.0)
		var q: Vector2 = o + Vector2(sin(f * 6.0 + semilla) * 2.5, -f * alto)
		var tam: float = 2.0 if f < 0.5 else 1.0
		var col: Color = NEGRO.lerp(AURA, f) if (i + semilla) % 2 == 0 else AURA
		capa.draw_rect(Rect2(q.round() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), Color(col, (1.0 - f) * 0.85 * vida))


# UN CUERNO DE SOMBRA: nace del pelo, se abre y sube, y la punta se cierra hacia dentro. No es hueso: un nucleo negro
# con el halo morado por fuera, la punta encendida que tiembla como una llama y humo que sube de ella.
func _cuerno(capa: Node2D, lado: float, vida: float) -> void:
	var e: float = clampf(cuerpo.size.x / 22.0, 0.7, 1.6) * vida
	var b := Vector2(cuerpo.get_center().x + lado * cuerpo.size.x * 0.26, cuerpo.position.y + 8.0)
	var tiembla: float = sin(_t * 7.0 + lado) * 0.8
	var p1: Vector2 = b + Vector2(lado * 8.0, -2.0) * e
	var p2: Vector2 = b + Vector2(lado * 9.0 + tiembla * 0.5, -13.0) * e
	var p3: Vector2 = b + Vector2(lado * 3.0 + tiembla, -18.0 - absf(tiembla)) * e
	var n: int = 12
	var late: float = 0.6 + 0.4 * sin(_t * 4.0)
	var pts: Array = []
	for i in n + 1:
		var k: float = float(i) / n
		pts.append(_suj.cabeza(b * pow(1.0 - k, 3) + p1 * 3.0 * pow(1.0 - k, 2) * k + p2 * 3.0 * (1.0 - k) * k * k + p3 * k * k * k))
	for pasada in 3:   # 0 = halo ancho, 1 = halo, 2 = nucleo negro
		for i in range(1, n + 1):
			var k: float = float(i) / n
			var ancho: float = maxf(lerpf(5.5, 1.2, k) * e, 1.0)
			var col: Color
			match pasada:
				0: col = Color(AURA.lightened(0.2), 0.3 * vida * late)
				1: col = Color(VENA.lightened(0.25).lerp(PUNTA, clampf((k - 0.5) / 0.5, 0.0, 1.0)), 0.95 * vida)
				_: col = Color(NEGRO.lerp(PUNTA.darkened(0.2), clampf((k - 0.7) / 0.3, 0.0, 1.0) * late), 0.95 * vida)
			capa.draw_line(pts[i - 1], pts[i], col, ancho + [4.0, 2.0, 0.0][pasada])
	capa.draw_rect(Rect2((pts[n] as Vector2).round() - Vector2(1, 1), Vector2(2, 2)), Color(PUNTA.lightened(0.3), late * vida))
	_TBri.grietas(capa, pts, _t, vida, PUNTA)   # (26/12) grietas que laten
	_humo(capa, pts[n], 5, 13.0, vida, 50 + (0 if lado < 0 else 9))


# un jiron de membrana que cae (en vez de la pluma de luz)
func _pluma(capa: Node2D, p: Vector2, giro: float, a: float, largo: float) -> void:
	var dv := Vector2(cos(giro), sin(giro)) * largo
	var lado := dv.orthogonal().normalized() * 1.4
	Poligono.relleno(capa, PackedVector2Array([p - dv, p + lado, p + dv * 0.6, p - lado * 0.5]), Color(MEMBRANA.lightened(0.15), 0.95 * a))
	capa.draw_line(p - dv, p + dv * 0.6, Color(HUESO, 0.6 * a), 1.0)

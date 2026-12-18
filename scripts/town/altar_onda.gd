# ============================================================
#  altar_onda.gd -- LA ONDA DEL ALTAR, LO QUE SE VE (18/12). La decide y la cura la sala (net/red/altar_onda_sala.gd);
#  aqui llega por Net.ficha._onda_altar a todos los del pueblo y solo se dibuja y suena.
#  En PIXEL: un anillo de luz por cuadraditos que sale del altar hasta el radio de la cura, motas que suben y, si cerro
#  la HERIDA DEL VACIO, humo morado que sale de los cuerpos y la luz deshace. Colores por escalones, sin degradados.
#  Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Sala = preload("res://scripts/net/red/altar_onda_sala.gd")

const P := 4.0            # el pixel de la onda (a 2 era una raya fina: 18/12, fotos en el pueblo)
const DUR := 1.6          # lo que dura todo (el sonido pedido dura 1,8 s)
const T_ANILLO := 0.9     # lo que tarda el anillo en llegar al borde
const MOTAS := 46
const HUMO_POR_CUERPO := 16

const C_LUZ := [Color(1.0, 0.90, 0.58), Color(1.0, 0.78, 0.40), Color(0.86, 0.58, 0.24)]   # de fuera a dentro (18/12: dorado, no blanco)
const ALFA := [0.55, 0.32, 0.16]   # (18/12, el jefe: "muy gruesa, poco transparente, muy blanco plano")
const C_HUMO := [Color(0.36, 0.16, 0.52), Color(0.56, 0.30, 0.74), Color(0.80, 0.62, 0.94)]


# 'mia' = la onda me ha curado a mi (y a los mios); 'herida' = se ha cerrado la herida del Vacio.
static func ver(arbol: SceneTree, mia: bool, herida: bool) -> void:
	if mia:
		# La sala ya me ha puesto la vida y los estados (llega como diferencia); las esperas de habilidades las lleva mi
		# juego, asi que las limpio yo cuando ella lo dice.
		Game.en_pelea.ability_cooldowns_persist.clear()
		for pj in Game.party:
			if pj.has_meta("cds"):
				pj.remove_meta("cds")
		Sonido.menus.pedir("altar_onda")
	var altar: Node2D = arbol.get_first_node_in_group("altar") as Node2D
	if altar == null or altar.get_parent() == null:
		return
	var nodo := Node2D.new()
	nodo.name = "OndaAltar"
	nodo.z_index = 2
	altar.get_parent().add_child(nodo)
	nodo.position = _Sala.centro()   # donde mide la sala: el centro de la columna (el altar.gd es la casilla de debajo)
	var radio: float = _Sala.RADIO * PuebloPlano.CELDA
	var rng := RandomNumberGenerator.new()
	var motas: Array = []
	for i in MOTAS:
		var a: float = rng.randf() * TAU
		motas.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.2, 1.0) * radio, rng.randf_range(0.0, 0.5),
			rng.randf_range(18.0, 40.0), rng.randi() % 3])
	# El humo de la herida: de MIS cuerpos (el mio y los que me siguen) que esten cerca.
	var humo: Array = []
	if mia and herida:
		for a in arbol.get_nodes_in_group("aliado"):
			var sc: Script = (a as Node).get_script() as Script
			if a is Node2D and not (sc != null and sc.resource_path.ends_with("remote_player.gd")) \
					and (a as Node2D).global_position.distance_to(nodo.global_position) < radio * 1.6:
				for i in HUMO_POR_CUERPO:
					humo.append([(a as Node2D).global_position - nodo.global_position + Vector2(rng.randf_range(-10, 10),
						rng.randf_range(-22, 4)), rng.randf_range(0.0, 0.4), rng.randf_range(20.0, 34.0), rng.randi() % 3])
	var st := {"t": 0.0}
	nodo.draw.connect(func() -> void:
		_pintar(nodo, float(st["t"]), radio, motas, humo, herida))
	var tw := nodo.create_tween()
	tw.tween_method(func(t: float) -> void:
		st["t"] = t
		nodo.queue_redraw(), 0.0, DUR, DUR)
	tw.tween_callback(nodo.queue_free)


static func _q(v: Vector2) -> Vector2:
	return (v / P).floor() * P


# Un escalon de 3 (1, 2/3, 1/3) en vez de un fundido suave.
static func _paso(x: float) -> float:
	return ceilf(clampf(x, 0.0, 1.0) * 3.0) / 3.0


static func _pintar(n: Node2D, t: float, radio: float, motas: Array, humo: Array, herida: bool) -> void:
	# EL ANILLO: sale rapido y frena al llegar; en su ultimo tercio se apaga por escalones.
	var k: float = clampf(t / T_ANILLO, 0.0, 1.0)
	var r: float = lerpf(6.0, radio, 1.0 - pow(1.0 - k, 3.0))
	var vivo: float = _paso(1.0 - clampf((t - T_ANILLO * 0.6) / (DUR - T_ANILLO * 0.6), 0.0, 1.0))
	if vivo > 0.0:
		var pasos: int = maxi(16, int(TAU * r / P))
		for capa in 3:
			var rc: float = r - float(capa) * P * 2.0
			if rc <= 0.0:
				continue
			var col: Color = C_LUZ[capa]
			col.a = vivo * float(ALFA[capa])
			var ya := {}
			for i in pasos:
				var a: float = TAU * float(i) / float(pasos)
				var q: Vector2 = _q(Vector2(cos(a), sin(a)) * rc)
				if ya.has(q):
					continue
				ya[q] = true
				n.draw_rect(Rect2(q, Vector2(P, P)), col)
	# LAS MOTAS: nacen donde ya ha pasado el anillo, suben y parpadean al apagarse.
	for m in motas:
		var t0: float = float(m[1])
		var vida: float = (t - t0) / (DUR - t0)
		if vida <= 0.0 or vida >= 1.0 or (m[0] as Vector2).length() > r:
			continue
		if vida > 0.7 and int(t * 20.0) % 2 == 0:
			continue
		var c: Color = C_LUZ[int(m[3])]
		n.draw_rect(Rect2(_q(m[0] + Vector2(0, -float(m[2]) * vida)), Vector2(P, P)), c)
	# EL HUMO DE LA HERIDA: sube morado y, al tocarle la luz, se vuelve luz y se deshace.
	if herida:
		for h in humo:
			var t0: float = float(h[1])
			var vida: float = (t - t0) / (DUR - t0)
			if vida <= 0.0 or vida >= 1.0:
				continue
			var lado: float = P * (3.0 if vida < 0.4 else (2.0 if vida < 0.75 else 1.0))
			var c: Color = C_HUMO[int(h[3])] if vida < 0.55 else C_LUZ[mini(2, int(h[3]))]
			var deriva := Vector2(sin((t0 + vida) * 9.0) * 3.0, -float(h[2]) * vida)
			n.draw_rect(Rect2(_q(h[0] + deriva), Vector2(lado, lado)), c)

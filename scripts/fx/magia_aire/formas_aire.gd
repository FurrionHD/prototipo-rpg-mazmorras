# ============================================================
# LAS FORMAS QUE SE ARRASTRAN: lengua, bocanada, anillo, quebrado y el aliento en cono
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const T_VIAJE_BOCANADA := 0.34   # lo que tarda una bocanada en llegar a su sitio (la primera, al fondo: T_ALIENTO)


# UNA LENGUA: banda rellena a lo largo de 'pts', con su ancho y sus dos colores en cada punto (borde y nucleo). A lo
# ancho: transparente, borde, nucleo, borde, transparente. Va en un solo triangle_array.
static func _lengua(ci: CanvasItem, pts: PackedVector2Array, anchos: PackedFloat32Array, bordes: PackedColorArray,
		nucleos: PackedColorArray) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for i in n:
		var d: Vector2 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		var nor: Vector2 = d.normalized().orthogonal() if d.length_squared() > 0.0001 else Vector2.UP
		var w: float = anchos[i]
		var cb: Color = bordes[i]
		var offs: Array = [-w, -w * 0.45, 0.0, w * 0.45, w]
		var cols: Array = [Color(cb, 0.0), cb, nucleos[i], cb, Color(cb, 0.0)]
		for j in 5:
			pv.append(pts[i] + nor * offs[j])
			pc.append(cols[j])
	for i in n - 1:
		var b: int = i * 5
		for j in 4:
			pi.append_array([b + j, b + j + 1, b + 5 + j, b + j + 1, b + 6 + j, b + 5 + j])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# UNA BOCANADA DE FUEGO en 'c' de radio 'r' y edad 'k' (0 nace, 1 se apaga). Silueta irregular que cambia a saltos
# (como el fuego de pixel-art: pocas formas, no un borron) y se estira hacia ARRIBA en puntas; tres capas de dentro
# a fuera: blanca, amarilla/naranja y roja. Al envejecer se oscurece hasta hacerse humo.
func _bocanada(ci: CanvasItem, c: Vector2, r: float, k: float, fase: float) -> void:
	var paso: float = floor(_ma._t * 14.0) + fase
	var n: int = 14
	var contorno := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var d := Vector2(cos(a), sin(a))
		var rr: float = r * (0.8 + 0.3 * Mod._ruido(float(i) + paso * 3.1, fase))
		if d.y < -0.2:
			# Arriba: la llama sube, y una de cada tres es una punta.
			rr *= 1.0 + 0.35 * (-d.y) + (0.45 * (-d.y) if (i + int(paso)) % 3 == 0 else 0.0)
		contorno.append(Vector2(d.x * rr, d.y * rr * (1.15 if d.y < 0.0 else 0.8)))
	var vida: float = 1.0 - smoothstep(0.7, 1.0, k)
	var viejo: float = smoothstep(0.35, 0.85, k)
	var capas: Array = [
		[1.0, Mod._TLava.FUEGO_NARANJA.lerp(Mod._TReventones.FUEGO_OSCURO, viejo), Mod._TLava.FUEGO_ROJO.lerp(Mod._TReventones.HUMO, viejo), 0.72],
		[0.62, Mod._TLava.FUEGO_AMARILLO.lerp(Mod._TLava.FUEGO_ROJO, viejo), Mod._TLava.FUEGO_NARANJA.lerp(Mod._TReventones.FUEGO_OSCURO, viejo), 0.95],
		[0.32, Mod._TLava.FUEGO_BLANCO, Mod._TLava.FUEGO_AMARILLO, 1.0 - smoothstep(0.15, 0.45, k)]]
	for cp in capas:
		var esc: float = float(cp[0])
		var alfa: float = float(cp[3]) * vida
		if alfa <= 0.01:
			continue
		var pv := PackedVector2Array([c + Vector2(0.0, r * 0.12 * (1.0 - esc))])
		var pc := PackedColorArray([Color(cp[1] as Color, alfa)])
		var pi := PackedInt32Array()
		for i in n:
			pv.append(c + contorno[i] * esc + Vector2(0.0, r * 0.12 * (1.0 - esc)))
			pc.append(Color(cp[2] as Color, alfa))
		for i in n:
			pi.append_array([0, 1 + i, 1 + (i + 1) % n])
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# Un anillo RELLENO que se difumina hacia dentro y hacia fuera (la onda de un impacto). En el suelo: sin achatar.
static func _anillo(ci: CanvasItem, c: Vector2, r: float, grueso: float, col: Color, achata: float = 1.0) -> void:
	if r <= 0.3 or col.a <= 0.0:
		return
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	var n: int = 28
	var radios: Array = [maxf(0.0, r - grueso), r, r + grueso * 0.6]
	var cols: Array = [Color(col, 0.0), col, Color(col, 0.0)]
	for i in n:
		var a: float = TAU * float(i) / float(n)
		var d := Vector2(cos(a), sin(a) * achata)
		for j in 3:
			pv.append(c + d * radios[j])
			pc.append(cols[j])
	for i in n:
		var b0: int = i * 3
		var b1: int = ((i + 1) % n) * 3
		for j in 2:
			pi.append_array([b0 + j, b0 + j + 1, b1 + j, b0 + j + 1, b1 + j + 1, b1 + j])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)


# Un rayo QUEBRADO relleno de 'a' a 'b' (halo ancho del color y nucleo blanco fino). 'sem' cambia el quiebro.
static func _quebrado(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, claro: Color, sem: float, tramos: int,
		desvio: float, grueso: float, alfa: float) -> void:
	var pts := PackedVector2Array()
	var d: Vector2 = b - a
	var nor: Vector2 = d.normalized().orthogonal() if d.length_squared() > 0.01 else Vector2.UP
	for i in tramos + 1:
		var u: float = float(i) / float(tramos)
		var j: float = 0.0 if i == 0 or i == tramos else (Mod._ruido(sem + float(i), 3.1) - 0.5) * 2.0 * desvio
		pts.append(a + d * u + nor * j)
	var anchos := PackedFloat32Array()
	var bordes := PackedColorArray()
	var nucleos := PackedColorArray()
	for i in pts.size():
		var u2: float = float(i) / float(tramos)
		var afila: float = 0.55 + 0.45 * sin(u2 * PI)
		anchos.append(grueso * afila)
		bordes.append(Color(col, 0.55 * alfa))
		nucleos.append(Color(claro, alfa))
	_lengua(ci, pts, anchos, bordes, nucleos)


# ------------------------------------------------------------
#  EL DIBUJO
# ------------------------------------------------------------
func _dibujar_capa(capa: Node2D) -> void:
	match _ma.modo:
		Mod.Modo.ALIENTO: _aliento(capa)
		Mod.Modo.LLUVIA: _ma.lluvia_orbes._lluvia(capa)
		Mod.Modo.ORBE, Mod.Modo.ORBE_FALLA: _ma.lluvia_orbes._orbe(capa)
		Mod.Modo.BOLA, Mod.Modo.BOLA_FALLA: _ma.lluvia_orbes._bola(capa)
		Mod.Modo.ANDANADA: _ma.andanada_ola._andanada(capa)
		Mod.Modo.OLA: _ma.andanada_ola._ola(capa)
		Mod.Modo.RAYO_CIELO: _ma.andanada_ola._rayo_cielo(capa)
		Mod.Modo.HELICE, Mod.Modo.HELICE_FALLA: _ma.andanada_ola._helice(capa)
		Mod.Modo.LAVA: _ma.lava._lava(capa)
		Mod.Modo.MIASMA: _ma.manto_miasma._miasma(capa)
		Mod.Modo.ONDA_FUERZA: _ma.manto_miasma._onda_fuerza(capa)
		Mod.Modo.JABALINA, Mod.Modo.JABALINA_FALLA: _ma.jabalina_filo._jabalina(capa)
		Mod.Modo.ARCO: _ma.lluvia_orbes._arco(capa)
		Mod.Modo.CURA: _ma.andanada_ola._cura(capa)
		Mod.Modo.MALDICION, Mod.Modo.FORTALECER: _ma.jabalina_filo._sobre(capa)
		Mod.Modo.FILO: _ma.jabalina_filo._filo(capa)
		Mod.Modo.VIENTO_HIELO: _ma.viento_hielo.dibujar(capa)


# Un punto del cono en el suelo: a la fraccion 'u' del radio y 'a' radianes del eje.
func _en_cono(u: float, a: float) -> Vector2:
	return _ma._o + _ma._dir.rotated(a) * _ma._r * u


func _aliento(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var mitad: float = deg_to_rad(_ma.forma.apertura * 0.5)
	var frente: float = 1.0 - pow(1.0 - clampf(_ma._t / Mod.T_ALIENTO, 0.0, 1.0), 2.0)
	var t_fin: float = Mod.T_ALIENTO + Mod.T_SOSTIENE
	var cola: float = clampf((_ma._t - t_fin) / Mod.T_RECOGE, 0.0, 1.0)
	cola = cola * cola
	var vivo: bool = cola < 1.0
	if capa == _ma._suelo:
		# EL SUELO ENNEGRECIDO: manchas por donde ya ha pasado el frente, que se apagan despacio.
		var apaga: float = 1.0 - clampf((_ma._t - t_fin - 0.4) / 1.2, 0.0, 1.0)
		for m in _ma._manchas:
			var u: float = float(m["u"])
			if u > frente:
				continue
			var p: Vector2 = _en_cono(u, float(m["a"]))
			BarridoAire.brillo(capa, p, float(m["r"]), Color(Mod._TAndanadaOla.CHAMUSCADO, 0.42 * apaga))
		# Y las ASCUAS: puntitos que laten y se apagan.
		for a2 in _ma._ascuas:
			var u2: float = float(a2["u"])
			var t_a: float = _ma._t - u2 * Mod.T_ALIENTO
			if t_a < 0.0:
				continue
			var vida: float = 1.0 - clampf((t_a - 0.3) / float(a2["vida"]), 0.0, 1.0)
			if vida <= 0.0:
				continue
			var late: float = 0.6 + 0.4 * sin(_ma._t * 11.0 + float(a2["fase"]))
			var p2: Vector2 = _en_cono(u2, float(a2["a"]))
			BarridoAire.brillo(capa, p2, float(a2["tam"]) * 2.4, Color(Mod._TLava.FUEGO_NARANJA, 0.55 * vida * late))
			BarridoAire.brillo(capa, p2, float(a2["tam"]), Color(Mod._TLava.FUEGO_AMARILLO, vida * late))
		return
	if capa == _ma._delante:
		# EL HUMO, detras del fuego: bocanadas oscuras que suben y se abren.
		for h in _ma._humos:
			var th: float = _ma._t - float(h["t0"])
			if th < 0.0:
				continue
			var k: float = th / float(h["vida"])
			if k >= 1.0:
				continue
			var p: Vector2 = _en_cono(float(h["u"]), float(h["a"])) + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO + float(h["sube"]) * k)
			BarridoAire.brillo(capa, p, float(h["r"]) * (1.3 + 1.5 * k), Color(Mod._TReventones.HUMO, 0.62 * sin(k * PI)))
		if not vivo:
			return
		# LAS BOCANADAS DE FUEGO (26/09: las lenguas "parecen lineas hacia delante"): bolas de llama irregulares
		# que salen de la mano, crecen y se frenan al avanzar, con puntas que suben; al envejecer se oscurecen y
		# se hacen humo. Primero las viejas (las de lejos): las nuevas, junto a la mano, van encima.
		for b in _ma._bocanadas:
			var tb: float = _ma._t - float(b["t0"])
			if tb < 0.0:
				continue
			var k: float = tb / float(b["vida"])
			if k >= 1.0:
				continue
			var viaje: float = 1.0 - pow(1.0 - clampf(tb / T_VIAJE_BOCANADA, 0.0, 1.0), 2.0)
			var u: float = float(b["u"]) * viaje
			var c: Vector2 = _en_cono(u, float(b["a"])) + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO * (1.0 - 0.35 * u) + 10.0 * k * k)
			var r: float = (2.0 + u * _ma._r * tan(mitad) * 0.36) * float(b["tam"]) * (0.7 + 0.5 * minf(1.0, tb / 0.12))
			_bocanada(capa, c, r, k, float(b["fase"]))
		return
	if capa == _ma._brillo:
		if vivo:
			# El resplandor del fuego, suave, a lo largo del eje.
			for j in 5:
				var u: float = (float(j) + 0.5) / 5.0 * frente
				if u < cola * frente:
					continue
				BarridoAire.brillo(capa, _en_cono(u, 0.0) + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO * 0.8), _ma._r * 0.28, Color(Mod._TLava.FUEGO_NARANJA, 0.22))
			BarridoAire.brillo(capa, _ma._o + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO), 7.0, Color(Mod._TLava.FUEGO_AMARILLO, 0.5 * (1.0 - cola)))
		# CHISPAS que saltan hacia arriba.
		for c in _ma._chispas:
			var tc: float = _ma._t - float(c["t0"])
			if tc < 0.0 or tc > 0.55:
				continue
			var p0: Vector2 = _en_cono(float(c["u"]), float(c["a"])) + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO)
			var v: Vector2 = c["v"]
			var p1: Vector2 = p0 + v * tc + Vector2(0.0, 60.0 * tc * tc)
			var p_ant: Vector2 = p0 + v * maxf(0.0, tc - 0.06)
			BarridoAire.cometa(capa, p_ant, p1, 1.3, Color(Mod._TLava.FUEGO_AMARILLO, 1.0 - tc / 0.55))

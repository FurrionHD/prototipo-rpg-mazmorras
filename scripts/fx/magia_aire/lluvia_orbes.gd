# ============================================================
# LLUVIA, ORBES, BOLAS Y ARCOS
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")
const _TViento = preload("res://scripts/fx/magia_aire/viento_hielo.gd")   # (06/12) la nube que se lleva el viento

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const ALTO_NUBE := 46.0
const NUBE := Color(0.2, 0.24, 0.34)
const NUBE_LUZ := Color(0.46, 0.53, 0.66)


func _lluvia(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var sale: float = clampf(_ma._t / 0.2, 0.0, 1.0)
	var fin: float = 1.0 - clampf((_ma._t - Mod.T_LLUEVE) / 0.5, 0.0, 1.0)
	if capa == _ma._suelo:
		# EL SUELO MOJADO: una sombra fria por donde ha pasado la lluvia, y los charcos que crecen y se secan.
		var frente: float = clampf(_ma._t / Mod.T_FRENTE, 0.0, 1.0)
		var seca: float = 1.0 - clampf((_ma._t - Mod.T_LLUEVE) / 1.6, 0.0, 1.0)
		for ch in _ma._charcos:
			var u: float = float(ch["u"])
			if u > frente:
				continue
			var crece: float = clampf((_ma._t - u * Mod.T_FRENTE) / 0.6, 0.0, 1.0)
			var c: Vector2 = _ma._o + _ma._dir * _ma._largo * u + _ma._lat * _ma._ancho * float(ch["v"])
			var r: float = float(ch["r"]) * (0.4 + 0.6 * crece)
			BarridoAire.brillo(capa, c, r * 1.35, Color(Mod._TAndanadaOla.CHARCO, 0.5 * seca))
			_ma.formas_aire._anillo(capa, c, r * 0.9, 1.4, Color(Mod._TAndanadaOla.AGUA, 0.35 * seca))
			BarridoAire.brillo(capa, c + Vector2(-r * 0.3, -r * 0.25), r * 0.4, Color(Mod._TAndanadaOla.AGUA_CLARA, 0.4 * seca))
		# Las SALPICADURAS de cada gota al llegar al suelo: un anillito que se abre.
		for g in _ma._gotas:
			var tg: float = _ma._t - float(g["t0"]) - Mod.T_CAIDA
			if tg < 0.0 or tg > 0.22:
				continue
			var p: Vector2 = _ma._o + _ma._dir * _ma._largo * float(g["u"]) + _ma._lat * _ma._ancho * float(g["v"])
			_ma.formas_aire._anillo(capa, p, 1.5 + 5.0 * (tg / 0.22), 1.5, Color(Mod._TAndanadaOla.AGUA_CLARA, 0.85 * (1.0 - tg / 0.22)))
			# y dos gotitas que saltan
			for sj in 2:
				var ds: float = -1.0 if sj == 0 else 1.0
				var ps: Vector2 = p + _ma._lat * ds * 4.0 * (tg / 0.22) + Mod._alto(10.0 * sin(tg / 0.22 * PI))
				BarridoAire.brillo(capa, ps, 1.1, Color(Mod._TAndanadaOla.AGUA_CLARA, 0.8 * (1.0 - tg / 0.22)))
		return
	if capa == _ma._delante:
		# LA NUBE, baja, sobre la franja: bultos oscuros y blandos que se forman desde ti y se deshacen al final.
		for nu in _ma._nubes:
			var u: float = float(nu["u"])
			var llega: float = clampf((_ma._t - u * Mod.T_FRENTE * 0.8) / 0.25, 0.0, 1.0)
			if llega <= 0.0:
				continue
			var c: Vector2 = _ma._o + _ma._dir * _ma._largo * u + _ma._lat * _ma._ancho * float(nu["v"]) + Mod._alto(ALTO_NUBE) \
				+ Vector2(sin(_ma._t * 1.3 + float(nu["fase"])) * 1.5, 0.0)
			var r: float = float(nu["r"]) * (0.7 + 0.3 * llega)
			var queda: float = fin
			var col_n: Color = NUBE
			var col_l: Color = NUBE_LUZ
			if _ma.sopla_en >= 0.0:   # (06/12) se la lleva el viento de la Barrida, desde ti hacia delante (viento_hielo.soplo_nube)
				var sp: Array = _TViento.soplo_nube(_ma.sopla_en, u, _ma._t)
				queda = float(sp[0])
				c += _ma._dir * float(sp[1])
				col_n = NUBE.lerp(_TViento.ESCARCHA, float(sp[2]))
				col_l = NUBE_LUZ.lerp(_TViento.BLANCO, float(sp[2]))
			BarridoAire.brillo(capa, c, r * 1.1, Color(col_n, 0.8 * llega * queda))
			BarridoAire.brillo(capa, c + Vector2(r * 0.15, -r * 0.35), r * 0.62, Color(col_l, 0.55 * llega * queda))
		# LAS GOTAS cayendo: cometas finas de la nube al suelo.
		for g in _ma._gotas:
			var tg: float = _ma._t - float(g["t0"])
			if tg < 0.0 or tg > Mod.T_CAIDA:
				continue
			var p: Vector2 = _ma._o + _ma._dir * _ma._largo * float(g["u"]) + _ma._lat * _ma._ancho * float(g["v"])
			var h: float = ALTO_NUBE * (1.0 - tg / Mod.T_CAIDA)
			var cabeza: Vector2 = p + Mod._alto(h)
			BarridoAire.cometa(capa, cabeza + Vector2(0.0, -float(g["largo"])), cabeza, 1.7, Color(Mod._TAndanadaOla.AGUA_CLARA, 0.95 * sale))
		return
	if capa == _ma._brillo:
		# Un velo de agua fresca sobre la franja mientras llueve.
		var n: int = int(clampf(_ma._largo / 22.0, 3.0, 9.0))
		for j in n:
			var u: float = (float(j) + 0.5) / float(n)
			if u > clampf(_ma._t / Mod.T_FRENTE, 0.0, 1.0):
				continue
			BarridoAire.brillo(capa, _ma._o + _ma._dir * _ma._largo * u + Mod._alto(ALTO_NUBE * 0.4), _ma._ancho * 0.55, Color(Mod._TAndanadaOla.AGUA, 0.07 * fin))


# Donde va el proyectil a los 't' segundos (en el aire, a la altura de la mano).
func _pos_proyectil(t: float, v: float) -> Vector2:
	var d: float = clampf(t * v, 0.0, _ma._largo)
	return _ma._o + _ma._dir * (6.0 + d) + Mod._alto(Mod._TJabalinaFilo.ALTO_MANO)


func _orbe(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var t_llega: float = _ma._largo / Mod.V_ORBE
	var falla: bool = _ma.modo == Mod.Modo.ORBE_FALLA
	if _ma._t < t_llega:
		if capa == _ma._brillo:
			var p: Vector2 = _pos_proyectil(_ma._t, Mod.V_ORBE)
			# La ESTELA: tres cometas que se difuminan, un pelo separadas, y motas que se quedan atras.
			for j in 3:
				var off: Vector2 = _ma._lat * (float(j) - 1.0) * 1.6
				BarridoAire.cometa(capa, p - _ma._dir * (38.0 - 9.0 * absf(float(j) - 1.0)) + off * 1.6, p + off, 5.0 - 1.5 * absf(float(j) - 1.0),
					Color(Mod._TAndanadaOla.ARCANO, 0.6))
			BarridoAire.brillo(capa, p, 14.0, Color(Mod._TAndanadaOla.ARCANO, 0.5))
			BarridoAire.brillo(capa, p, 5.5, Color(Mod._TAndanadaOla.ARCANO_CLARO, 1.0))
			BarridoAire.destello(capa, p, 10.0, Color(Mod._TAndanadaOla.ARCANO_CLARO, 0.65), _ma._t * 8.0)
			for k in 4:
				var tk: float = _ma._t - float(k) * 0.05
				if tk < 0.0:
					continue
				var pk: Vector2 = _pos_proyectil(tk, Mod.V_ORBE) + _ma._lat * sin(float(k) * 2.3 + _ma._t * 20.0) * 3.0
				BarridoAire.brillo(capa, pk, 1.6, Color(Mod._TAndanadaOla.ARCANO_CLARO, 0.5 - 0.1 * float(k)))
		return
	var tr: float = _ma._t - t_llega
	var fin: Vector2 = _pos_proyectil(t_llega, Mod.V_ORBE)
	var k2: float = clampf(tr / Mod.T_REVIENTA, 0.0, 1.0)
	if falla:
		# NO HABIA NADIE: el orbe se encoge y se apaga en una bocanada.
		if capa == _ma._brillo and k2 < 1.0:
			BarridoAire.brillo(capa, fin, 8.0 * (1.0 - k2), Color(Mod._TAndanadaOla.ARCANO, 0.4 * (1.0 - k2)))
			BarridoAire.brillo(capa, fin, 3.5 * (1.0 - k2), Color(Mod._TAndanadaOla.ARCANO_CLARO, 1.0 - k2))
		return
	if capa == _ma._brillo:
		# EL CHOQUE: anillo relleno que se abre, destello en estrella y motas que salen y caen.
		if tr < 0.1:
			BarridoAire.brillo(capa, fin, 22.0 * (1.0 - tr / 0.1), Color(Mod._TAndanadaOla.ARCANO_CLARO, 0.5 * (1.0 - tr / 0.1)))
		_ma.formas_aire._anillo(capa, fin, 4.0 + 22.0 * (1.0 - pow(1.0 - k2, 2.0)), 4.5, Color(Mod._TAndanadaOla.ARCANO, 0.85 * (1.0 - k2)), Mod.K)
		BarridoAire.destello(capa, fin, 22.0 * (1.0 - k2 * 0.6), Color(Mod._TAndanadaOla.ARCANO_CLARO, 1.0 - k2), 0.4)
		for m in _ma._motas:
			var tm: float = tr
			if tm > 0.45:
				continue
			var pm: Vector2 = fin + (m["d"] as Vector2) * float(m["v"]) * tm + Vector2(0.0, 40.0 * tm * tm)
			BarridoAire.brillo(capa, pm, float(m["tam"]), Color(Mod._TAndanadaOla.ARCANO_CLARO, 1.0 - tm / 0.45))
	elif capa == _ma._suelo:
		var suelo_p: Vector2 = fin - Mod._alto(Mod._TJabalinaFilo.ALTO_MANO)
		BarridoAire.brillo(capa, suelo_p, 10.0, Color(Mod._TAndanadaOla.ARCANO, 0.25 * (1.0 - clampf(tr / 0.6, 0.0, 1.0))))


func _bola(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var t_llega: float = _ma._largo / Mod.V_BOLA
	var falla: bool = _ma.modo == Mod.Modo.BOLA_FALLA
	var chispa: float = floor(_ma._t / Mod._TJabalinaFilo.T_REJITTER)
	if _ma._t < t_llega:
		if capa == _ma._brillo:
			var p: Vector2 = _pos_proyectil(_ma._t, Mod.V_BOLA)
			BarridoAire.cometa(capa, p - _ma._dir * 26.0, p, 5.0, Color(Mod.RAYO, 0.4))
			BarridoAire.brillo(capa, p, 16.0, Color(Mod.RAYO, 0.45 + 0.2 * Mod._ruido(chispa, 1.0)))
			BarridoAire.brillo(capa, p, 6.0, Color(Mod._TJabalinaFilo.RAYO_CLARO, 1.0))
			# El chisporroteo: rayitos quebrados que salen de la bola y cambian cada poco.
			for j in 6:
				var a: float = TAU * Mod._ruido(chispa + float(j) * 7.0, 2.0)
				var q: Vector2 = p + Vector2(cos(a), sin(a) * Mod.K) * (10.0 + 8.0 * Mod._ruido(chispa, float(j)))
				_ma.formas_aire._quebrado(capa, p, q, Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO, chispa * 13.0 + float(j), 3, 2.8, 2.2, 0.95)
		return
	var tr: float = _ma._t - t_llega
	var fin: Vector2 = _pos_proyectil(t_llega, Mod.V_BOLA)
	var k2: float = clampf(tr / Mod.T_REVIENTA, 0.0, 1.0)
	if falla:
		if capa == _ma._brillo and k2 < 1.0:
			BarridoAire.brillo(capa, fin, 9.0 * (1.0 - k2), Color(Mod.RAYO, 0.35 * (1.0 - k2)))
			for j in 3:
				var a2: float = TAU * Mod._ruido(chispa + float(j) * 5.0, 4.0)
				_ma.formas_aire._quebrado(capa, fin, fin + Vector2(cos(a2), sin(a2) * Mod.K) * 8.0 * (1.0 - k2), Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO,
					chispa * 11.0 + float(j), 3, 2.0, 1.4, 1.0 - k2)
		return
	if capa == _ma._brillo:
		# EL REVENTON: fogonazo, onda y chispas quebradas hacia fuera.
		if tr < 0.12:
			BarridoAire.brillo(capa, fin, 26.0 * (1.0 - tr / 0.12), Color(Mod._TJabalinaFilo.RAYO_CLARO, 0.55 * (1.0 - tr / 0.12)))
		_ma.formas_aire._anillo(capa, fin, 4.0 + 16.0 * (1.0 - pow(1.0 - k2, 2.0)), 3.0, Color(Mod.RAYO, 0.75 * (1.0 - k2)), Mod.K)
		BarridoAire.destello(capa, fin, 20.0 * (1.0 - k2 * 0.5), Color(Mod._TJabalinaFilo.RAYO_CLARO, 1.0 - k2), 0.3)
		if tr < 0.22:
			for j in 6:
				var a3: float = TAU * float(j) / 6.0 + Mod._ruido(float(_ma._semilla), float(j)) * 0.8
				var largo_c: float = 10.0 + 8.0 * Mod._ruido(float(j), 9.0)
				_ma.formas_aire._quebrado(capa, fin, fin + Vector2(cos(a3), sin(a3) * Mod.K) * largo_c * (0.5 + tr / 0.22 * 0.5), Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO,
					chispa * 17.0 + float(j), 4, 2.6, 1.8, 1.0 - tr / 0.22)
	elif capa == _ma._suelo:
		var suelo_p: Vector2 = fin - Mod._alto(Mod._TJabalinaFilo.ALTO_MANO)
		var apaga: float = 1.0 - clampf(tr / 0.9, 0.0, 1.0)
		BarridoAire.brillo(capa, suelo_p, 11.0, Color(Mod._TAndanadaOla.CHAMUSCADO, 0.4 * apaga))
		BarridoAire.brillo(capa, suelo_p, 6.0, Color(Mod.RAYO, 0.3 * apaga * apaga))


func _arco(capa: Node2D) -> void:
	# El salto aparece un pelo antes del impacto y chisporrotea un rato: cambia de quiebro cada T_REJITTER.
	if _ma._t < -0.04 or capa != _ma._brillo:
		return
	var k: float = clampf((_ma._t + 0.04) / Mod.T_ARCO, 0.0, 1.0)
	var alfa: float = (1.0 - k) * (0.7 + 0.3 * Mod._ruido(floor(_ma._t / Mod._TJabalinaFilo.T_REJITTER), 5.0))
	var claro: Color = _ma.color.lerp(Color.WHITE, 0.75)
	var sem: float = floor(_ma._t / Mod._TJabalinaFilo.T_REJITTER) * 29.0 + float(_ma._semilla % 97)
	var largo: float = _ma._desde.distance_to(_ma._hasta)
	var tramos: int = clampi(int(largo / 9.0), 4, 12)
	_ma.formas_aire._quebrado(capa, _ma._desde, _ma._hasta, _ma.color, claro, sem, tramos, clampf(largo * 0.09, 2.5, 7.0), 3.4, alfa)
	# Una rama suelta que sale del medio.
	var medio: Vector2 = _ma._desde.lerp(_ma._hasta, 0.45 + 0.2 * Mod._ruido(sem, 1.0))
	var rama: Vector2 = medio + (_ma._hasta - _ma._desde).normalized().rotated(0.9 * (1.0 if Mod._ruido(sem, 2.0) < 0.5 else -1.0)) * 9.0
	_ma.formas_aire._quebrado(capa, medio, rama, _ma.color, claro, sem + 5.0, 3, 2.0, 1.8, alfa * 0.7)
	if _ma._t >= 0.0:
		var k2: float = clampf(_ma._t / 0.18, 0.0, 1.0)
		BarridoAire.destello(capa, _ma._hasta, 11.0 * (1.0 - k2 * 0.5), Color(claro, 1.0 - k2), sem)

# Un numero 0..1 fijo por bola y por pieza (cada reventon distinto, pero sin temblar).
static func _fijo(i: int, j: int, k: int = 0) -> float:
	return fposmod(sin(float(i * 127 + j * 311 + k * 74)) * 43758.5453, 1.0)

# ============================================================
# JABALINA, GALON, SOBRE Y EL FILO ELEMENTAL
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const ALTO_MANO := 12.0          # a que altura sale lo que lanzas (la mano)
const RAYO_CLARO := Color(1.0, 1.0, 0.86)
const T_REJITTER := 0.045
var _elem_filo: int = 0
# El arco.
var _desde: Vector2 = Vector2.ZERO


# ------------------------------------------------------------
#  LA JABALINA: dos lanzas de rayo, rectas
# ------------------------------------------------------------
func _pos_lanza(t: float) -> Vector2:
	return _ma._o + _ma._dir * (6.0 + clampf(t * Mod.V_JABALINA, 0.0, _ma._largo)) + Mod._alto(ALTO_MANO)


func _jabalina(capa: Node2D) -> void:
	if _ma._t < 0.0 or capa != _ma._brillo:
		return
	var t_llega: float = _ma._largo / Mod.V_JABALINA
	var falla: bool = _ma.modo == Mod.Modo.JABALINA_FALLA
	var chispa: float = floor(_ma._t / T_REJITTER)
	for lanza in 2:
		var tl: float = _ma._t - Mod.T_ENTRE_LANZAS * float(lanza)
		if tl < 0.0:
			continue
		if tl < t_llega:
			var p: Vector2 = _pos_lanza(tl)
			var cola: Vector2 = p - _ma._dir * 46.0 * minf(1.0, tl * Mod.V_JABALINA / 46.0)
			# EL ASTA: una lengua larga y afilada, nucleo blanco y halo amarillo.
			var asta := PackedVector2Array([cola, cola.lerp(p, 0.55), p + _ma._dir * 6.0])
			_ma.formas_aire._lengua(capa, asta, PackedFloat32Array([0.8, 5.2, 0.8]),
				PackedColorArray([Color(Mod.RAYO, 0.0), Color(Mod.RAYO, 0.75), Color(Mod.RAYO, 0.9)]),
				PackedColorArray([Color(RAYO_CLARO, 0.2), Color(RAYO_CLARO, 1.0), Color(RAYO_CLARO, 1.0)]))
			BarridoAire.brillo(capa, p, 15.0, Color(Mod.RAYO, 0.45))
			BarridoAire.brillo(capa, p + _ma._dir * 3.0, 5.0, Color(RAYO_CLARO, 0.9))
			# Chisporroteo a lo largo del asta.
			for j in 3:
				var q0: Vector2 = cola.lerp(p, 0.2 + 0.3 * float(j))
				var ang: float = TAU * Mod._ruido(chispa + float(j) * 5.0 + float(lanza) * 17.0, 2.0)
				_ma.formas_aire._quebrado(capa, q0, q0 + Vector2(cos(ang), sin(ang) * Mod.K) * 11.0, Mod.RAYO, RAYO_CLARO,
					chispa * 9.0 + float(j), 3, 2.6, 2.0, 0.9)
			continue
		var tr: float = tl - t_llega
		var fin: Vector2 = _pos_lanza(t_llega)
		var k2: float = clampf(tr / Mod.T_REVIENTA, 0.0, 1.0)
		if k2 >= 1.0:
			continue
		if falla:
			BarridoAire.brillo(capa, fin, 8.0 * (1.0 - k2), Color(Mod.RAYO, 0.4 * (1.0 - k2)))
			continue
		# EL CHISPAZO: fogonazo, onda y chispas quebradas.
		if tr < 0.1:
			BarridoAire.brillo(capa, fin, 24.0 * (1.0 - tr / 0.1), Color(RAYO_CLARO, 0.5 * (1.0 - tr / 0.1)))
		_ma.formas_aire._anillo(capa, fin, 4.0 + 16.0 * (1.0 - pow(1.0 - k2, 2.0)), 3.0, Color(Mod.RAYO, 0.75 * (1.0 - k2)), Mod.K)
		BarridoAire.destello(capa, fin, 18.0 * (1.0 - k2 * 0.5), Color(RAYO_CLARO, 1.0 - k2), 0.3 + float(lanza))
		if tr < 0.2:
			for j in 5:
				var a3: float = TAU * float(j) / 5.0 + Mod._ruido(float(lanza), float(j)) * 0.9
				_ma.formas_aire._quebrado(capa, fin, fin + Vector2(cos(a3), sin(a3) * Mod.K) * 12.0 * (0.5 + tr / 0.2 * 0.5), Mod.RAYO, RAYO_CLARO,
					chispa * 13.0 + float(j), 3, 2.2, 1.6, 1.0 - tr / 0.2)


# ------------------------------------------------------------
#  LA MALDICION y LA FORTALEZA, sobre un cuerpo
# ------------------------------------------------------------
# Un galon (una "V" rellena) en 'c', de ancho 'w', apuntando hacia abajo (dir 1) o hacia arriba (dir -1).
func _galon(ci: CanvasItem, c: Vector2, w: float, dir: float, col: Color) -> void:
	var g: float = w * 0.28
	var pts := PackedVector2Array([c + Vector2(-w * 0.5, -dir * w * 0.35), c + Vector2(0.0, dir * w * 0.15),
		c + Vector2(w * 0.5, -dir * w * 0.35), c + Vector2(w * 0.5, -dir * w * 0.35 + -dir * g),
		c + Vector2(0.0, dir * w * 0.15 - dir * g), c + Vector2(-w * 0.5, -dir * w * 0.35 - dir * g)])
	Poligono.relleno(ci, pts, col)


func _sobre(capa: Node2D) -> void:
	if _ma._t < -0.05:
		return
	var k: float = clampf((_ma._t + 0.05) / Mod.T_SOBRE, 0.0, 1.0)
	var vida: float = sin(k * PI)
	var pies: Vector2 = _desde
	var maldito: bool = _ma.modo == Mod.Modo.MALDICION
	var col: Color = Mod._TMantoMiasma.MALDITO if maldito else Mod._TMantoMiasma.FUERZA
	var claro: Color = Mod._TMantoMiasma.MALDITO_OSCURO if maldito else Mod._TMantoMiasma.FUERZA_CLARA
	if capa == _ma._suelo:
		# Un anillo a sus pies: se CIERRA sobre el maldito, se ABRE en el fortalecido.
		var r: float = _ma._ancho * (1.3 - 0.7 * k) if maldito else _ma._ancho * (0.5 + 0.9 * k)
		_ma.formas_aire._anillo(capa, pies, r, 2.2, Color(col, 0.75 * vida))
		BarridoAire.brillo(capa, pies, _ma._ancho * 0.9, Color(claro if maldito else col, (0.45 if maldito else 0.25) * vida))
		return
	if capa == _ma._delante:
		if maldito:
			# LA NIEBLA que cae y lo envuelve: bultos oscuros que bajan por el cuerpo.
			for j in 4:
				var q: float = fmod(k * 1.4 + float(j) * 0.25, 1.0)
				var p: Vector2 = pies + Vector2(sin(float(j) * 2.1) * _ma._ancho * 0.3, -_ma._largo * (1.3 - q * 1.2))
				BarridoAire.brillo(capa, p, _ma._ancho * 0.45, Color(Mod._TMantoMiasma.MALDITO_OSCURO, 0.5 * vida * sin(q * PI)))
		# LOS GALONES: hacia abajo aplastando (maldicion) o hacia arriba subiendo (fortaleza), en fila.
		for j in 3:
			var q2: float = fmod(k * 1.8 + float(j) / 3.0, 1.0)
			var y: float = _ma._largo * (1.2 - q2 * 1.1) if maldito else _ma._largo * (0.1 + q2 * 1.1)
			_galon(capa, pies + Vector2(0.0, -y), _ma._ancho * 0.8, 1.0 if maldito else -1.0,
				Color(col if maldito else Mod._TMantoMiasma.FUERZA_CLARA, 0.8 * vida * sin(q2 * PI)))
		return
	if capa == _ma._brillo:
		if maldito:
			# Gotas oscuras que caen de el.
			for m in _ma._motas:
				var tm: float = _ma._t - float(m["t0"])
				if tm < 0.0 or tm > 0.4:
					continue
				var q3: Vector2 = pies + Vector2(float(m["x"]) * _ma._ancho, -_ma._largo * 0.6 + _ma._largo * 0.6 * tm / 0.4)
				BarridoAire.cometa(capa, q3 + Vector2(0.0, -5.0), q3, 1.6, Color(Mod._TMantoMiasma.MALDITO, 0.8 * (1.0 - tm / 0.4)))
		else:
			# Llamitas de aura que suben por los lados y un destello en el pecho.
			for m in _ma._motas:
				var tm2: float = _ma._t - float(m["t0"])
				if tm2 < 0.0 or tm2 > 0.45:
					continue
				var q4: Vector2 = pies + Vector2(float(m["x"]) * _ma._ancho, -_ma._largo * 0.9 * tm2 / 0.45)
				BarridoAire.cometa(capa, q4 + Vector2(0.0, 7.0), q4, 2.0, Color(Mod._TMantoMiasma.FUERZA, 0.8 * (1.0 - tm2 / 0.45)))
			if _ma._t >= 0.0 and _ma._t < 0.2:
				BarridoAire.destello(capa, _ma.manto_miasma._hasta, 14.0 * (1.0 - _ma._t / 0.2), Color(Mod._TMantoMiasma.FUERZA_CLARA, 1.0 - _ma._t / 0.2), 0.3)


# ------------------------------------------------------------
#  EL FILO: el elemento viaja en arco de tu mano a su arma
# ------------------------------------------------------------
func _pos_filo(u: float) -> Vector2:
	var alto: float = 18.0 + _desde.distance_to(_ma.manto_miasma._hasta) * 0.15
	return _desde.lerp(_ma.manto_miasma._hasta, u) + Vector2(0.0, -alto * sin(u * PI))


const T_CARGA_FILO := 0.2      # lo que se concentra en tu mano antes de salir (del vuelo: el resto es el viaje)

# UN TROZO del elemento (lo que deja la estela y lo que salta al reventar): brasa, gota, chispa, estrella o humo.
func _trozo_elem(ci: CanvasItem, p: Vector2, tam: float, alfa: float, sem: float) -> void:
	var claro: Color = _ma.color.lerp(Color.WHITE, 0.65)
	match _elem_filo:
		Elementos.Elemento.FUEGO:
			_ma.formas_aire._bocanada(ci, p, tam * 1.6, clampf(1.0 - alfa, 0.0, 0.9), sem)
		Elementos.Elemento.AGUA:
			BarridoAire.brillo(ci, p, tam * 1.3, Color(_ma.color, 0.6 * alfa))
			ci.draw_circle(p, tam * 0.7, Color(claro, alfa))
		Elementos.Elemento.RAYO:
			var a: float = TAU * Mod._ruido(sem, 3.0)
			_ma.formas_aire._quebrado(ci, p, p + Vector2(cos(a), sin(a) * Mod.K) * tam * 3.0, _ma.color, claro, sem, 3, tam * 0.9, tam * 0.8, alfa)
		Elementos.Elemento.LUZ:
			BarridoAire.destello(ci, p, tam * 2.6, Color(claro, alfa), sem)
		Elementos.Elemento.OSCURIDAD:
			BarridoAire.brillo(ci, p, tam * 2.0, Color(Mod._TMantoMiasma.MALDITO_OSCURO, 0.7 * alfa))
			BarridoAire.brillo(ci, p, tam * 0.8, Color(_ma.color.lightened(0.3), alfa))
		_:
			BarridoAire.brillo(ci, p, tam * 1.4, Color(_ma.color, alfa))


# EL FILO (26/09: "algo mas epico que te alcanza, que digas: dios, se nota que me has imbuido"): CARGA en tu mano,
# VIAJE en dos cintas trenzadas con estela de trozos de su elemento e IMPACTO: una esfera del elemento revienta
# alrededor de el, una espiral le sube por el cuerpo hasta el arma y el arma estalla.
func _filo(capa: Node2D) -> void:
	var total: float = _ma._largo                       # el vuelo entero (carga + viaje)
	var viaje: float = maxf(total - T_CARGA_FILO, 0.05)
	var claro: Color = _ma.color.lerp(Color.WHITE, 0.7)
	var t0: float = _ma._t + total                      # desde que empieza
	if capa == _ma._suelo:
		if _ma._t >= 0.0 and _ma._t < Mod.T_FILO_IMPACTO:
			var k: float = _ma._t / Mod.T_FILO_IMPACTO
			_ma.formas_aire._anillo(capa, _ma.manto_miasma._pies_filo, _ma._ancho * (0.6 + 1.6 * (1.0 - pow(1.0 - minf(1.0, k * 2.0), 2.0))), 3.0,
				Color(_ma.color, 0.7 * (1.0 - k)))
			BarridoAire.brillo(capa, _ma.manto_miasma._pies_filo, _ma._ancho * 1.4, Color(_ma.color, 0.3 * sin(k * PI)))
		return
	if capa != _ma._brillo:
		return
	# 1) LA CARGA: motas del elemento que giran y se meten en tu mano; la mano se enciende.
	if t0 < T_CARGA_FILO:
		var kc: float = clampf(t0 / T_CARGA_FILO, 0.0, 1.0)
		for j in 8:
			var a: float = TAU * float(j) / 8.0 + t0 * 9.0
			var r: float = 16.0 * (1.0 - kc)
			var p: Vector2 = _desde + Vector2(cos(a), sin(a) * Mod.K) * r
			BarridoAire.cometa(capa, _desde + Vector2(cos(a - 0.5), sin(a - 0.5) * Mod.K) * (r + 4.0), p, 1.8, Color(_ma.color, 0.85))
		BarridoAire.brillo(capa, _desde, 5.0 + 9.0 * kc, Color(_ma.color, 0.55 * kc))
		BarridoAire.brillo(capa, _desde, 2.5 + 2.5 * kc, Color(claro, kc))
		return
	# 2) EL VIAJE: dos cintas que se trenzan siguiendo el arco, cabezas brillantes y estela de trozos.
	if _ma._t < 0.0:
		var u: float = clampf((t0 - T_CARGA_FILO) / viaje, 0.0, 1.0)
		var dir: Vector2 = (_pos_filo(minf(u + 0.02, 1.0)) - _pos_filo(maxf(u - 0.02, 0.0))).normalized()
		var lat: Vector2 = dir.orthogonal()
		for cinta in 2:
			var fase: float = PI * float(cinta)
			for k in 9:
				var ua: float = clampf(u - 0.05 * float(k + 1), 0.0, 1.0)
				var ub: float = clampf(u - 0.05 * float(k), 0.0, 1.0)
				var oa: Vector2 = lat * sin(ua * 16.0 + fase) * 5.0
				var ob: Vector2 = lat * sin(ub * 16.0 + fase) * 5.0
				BarridoAire.cometa(capa, _pos_filo(ua) + oa, _pos_filo(ub) + ob, 4.6 - 0.45 * float(k),
					Color(_ma.color, 0.8 * (1.0 - float(k) / 9.0)))
			var cab: Vector2 = _pos_filo(u) + lat * sin(u * 16.0 + fase) * 5.0
			BarridoAire.brillo(capa, cab, 9.0, Color(_ma.color, 0.55))
			BarridoAire.brillo(capa, cab, 3.6, Color(claro, 1.0))
		# Trozos que se quedan atras y caen.
		for k2 in 6:
			var ut: float = u - 0.07 * float(k2 + 1)
			if ut < 0.0:
				break
			var caida: float = 0.07 * float(k2 + 1) * viaje
			_trozo_elem(capa, _pos_filo(ut) + Vector2(sin(float(k2) * 2.3) * 4.0, 50.0 * caida * caida + 8.0 * caida),
				2.0, 1.0 - float(k2) / 6.0, float(k2) + floor(t0 * 20.0))
		BarridoAire.destello(capa, _pos_filo(u), 10.0, Color(claro, 0.8), t0 * 7.0)
		return
	# 3) EL IMPACTO.
	if _ma._cuerpo_filo:
		_ma.manto_miasma._manto_llega()
		return
	var ki: float = clampf(_ma._t / Mod.T_FILO_IMPACTO, 0.0, 1.0)
	if ki >= 1.0:
		return
	var pecho: Vector2 = _ma.manto_miasma._pies_filo + Mod._alto(Mod._TMantoMiasma.ALTO_PECHO)
	# La ESFERA del elemento que revienta a su alrededor (con su borde brillante), y el fogonazo.
	if _ma._t < 0.4:
		var ke: float = _ma._t / 0.4
		var re: float = _ma._ancho * (0.8 + 1.3 * (1.0 - pow(1.0 - ke, 2.0)))
		BarridoAire.brillo(capa, pecho, re, Color(_ma.color, 0.3 * (1.0 - ke)))
		_ma.formas_aire._anillo(capa, pecho, re, 4.0, Color(claro, 0.9 * (1.0 - ke)))
		if _ma._t < 0.12:
			BarridoAire.brillo(capa, pecho, 30.0 * (1.0 - _ma._t / 0.12), Color(claro, 0.6 * (1.0 - _ma._t / 0.12)))
	# Fragmentos del elemento que salen despedidos.
	if _ma._t < 0.5:
		for m in _ma._motas:
			var pm: Vector2 = pecho + (m["d"] as Vector2) * float(m["v"]) * _ma._t + Vector2(0.0, 55.0 * _ma._t * _ma._t)
			_trozo_elem(capa, pm, float(m["tam"]), 1.0 - _ma._t / 0.5, float(m["giro"]) + floor(_ma._t * 18.0))
	# LA ESPIRAL que le sube por el cuerpo hasta el arma.
	var ks: float = clampf((_ma._t - 0.08) / 0.45, 0.0, 1.0)
	if ks > 0.0 and ks < 1.0:
		for k3 in 10:
			var q: float = ks - 0.06 * float(k3)
			if q < 0.0:
				break
			var a3: float = q * TAU * 2.2
			var p3: Vector2 = _ma.manto_miasma._pies_filo + Vector2(cos(a3) * _ma._ancho * 0.75, sin(a3) * _ma._ancho * 0.75 * Mod.K) + Mod._alto(q * _ma.manto_miasma._largo_cuerpo())
			BarridoAire.brillo(capa, p3, 3.2 - 0.2 * float(k3), Color(_ma.color, 0.8 * (1.0 - float(k3) / 10.0)))
		BarridoAire.brillo(capa, _ma.manto_miasma._pies_filo + Mod._alto(ks * _ma.manto_miasma._largo_cuerpo()), 4.0, Color(claro, 1.0))
	# EL ARMA ESTALLA: destello grande en la mano del arma cuando llega la espiral, y queda latiendo.
	if _ma._t > 0.4:
		var ka: float = clampf((_ma._t - 0.4) / 0.55, 0.0, 1.0)
		BarridoAire.destello(capa, _ma.manto_miasma._hasta, 26.0 * (1.0 - ka * 0.7), Color(claro, 1.0 - ka), 0.6 + ka)
		BarridoAire.brillo(capa, _ma.manto_miasma._hasta, 14.0 * (1.0 - ka * 0.5), Color(_ma.color, 0.55 * (1.0 - ka)))

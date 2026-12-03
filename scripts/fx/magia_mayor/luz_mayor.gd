# ============================================================
# LA LUZ: plumas, la luz y las columnas
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


const ALTO_PILAR_LUZ := 70.0
const LUZ_DORADA := Color(1.0, 0.84, 0.42)
const LUZ_BLANCA := Color(1.0, 0.98, 0.9)


# ------------------------------------------------------------
#  LA LUZ RESTAURADORA (pilar y onda dorada)
# ------------------------------------------------------------
# Una PLUMA de luz: hoja alargada rellena en dos tonos (el borde calido y el raquis claro por el medio), ladeada 'giro'.
static func _pluma(ci: CanvasItem, p: Vector2, largo: float, giro: float, alfa: float) -> void:
	if largo <= 0.5 or alfa <= 0.0:
		return
	var eje := Vector2(cos(giro), sin(giro))
	var nor := Vector2(-eje.y, eje.x)
	var pts := PackedVector2Array()
	var n: int = 8
	for k in n + 1:
		var u: float = float(k) / float(n)
		pts.append(p + eje * (u - 0.5) * largo + nor * largo * 0.2 * sin(u * PI) * (1.0 - 0.3 * u))
	for k in range(n - 1, 0, -1):
		var u2: float = float(k) / float(n)
		pts.append(p + eje * (u2 - 0.5) * largo - nor * largo * 0.16 * sin(u2 * PI) * (1.0 - 0.3 * u2))
	Poligono.relleno(ci, pts, Color(LUZ_DORADA, alfa))
	Poligono.relleno(ci, PackedVector2Array([p - eje * largo * 0.5, p + eje * largo * 0.45 + nor * largo * 0.03,
		p + eje * largo * 0.45 - nor * largo * 0.03]), Color(LUZ_BLANCA, alfa))


func _luz(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var alto_p: float = ALTO_PILAR_LUZ
	var sube: float = 1.0 - pow(1.0 - clampf(_mm._t / Mod.T_PILAR_LUZ, 0.0, 1.0), 2.0)
	var t_o: float = _mm._t - Mod.T_PILAR_LUZ                       # desde que sale la onda
	var ko: float = clampf(t_o / Mod.T_ONDA_LUZ, 0.0, 1.0)
	var frente: float = _mm._r * (1.0 - pow(1.0 - ko, 2.0))
	var t_fin: float = t_o - Mod.T_ONDA_LUZ
	var apaga: float = 1.0 - clampf(t_fin / Mod.T_APAGA_LUZ, 0.0, 1.0)
	var flor: float = clampf((_mm._t - Mod.T_PILAR_LUZ * 0.7) / 0.18, 0.0, 1.0)
	var top: Vector2 = _mm._c + Mod._alto(alto_p * sube)
	if capa == _mm._suelo:
		# El suelo encendido bajo el pilar y la ONDA DORADA que sale hacia fuera; lo que deja se apaga desde el centro.
		BarridoAire.brillo(capa, _mm._c, 18.0 + 10.0 * sube, Color(LUZ_DORADA, 0.5 * apaga))
		if t_o >= 0.0:
			if ko < 1.0:
				MagiaAire._TFormasAire._anillo(capa, _mm._c, frente, 14.0, Color(LUZ_DORADA, 0.55))
				MagiaAire._TFormasAire._anillo(capa, _mm._c, frente, 4.0, Color(LUZ_BLANCA, 0.9))
				BarridoAire.brillo(capa, _mm._c, frente, Color(LUZ_DORADA, 0.12))
			else:
				var hueco: float = _mm._r * (1.0 - pow(1.0 - clampf(t_fin / Mod.T_APAGA_LUZ, 0.0, 1.0), 2.0))
				MagiaAire._TFormasAire._anillo(capa, _mm._c, lerpf(hueco, _mm._r, 0.5), maxf((_mm._r - hueco) * 0.5, 2.0), Color(LUZ_DORADA, 0.18 * apaga))
		return
	if capa == _mm._delante:
		# Los PETALOS de la flor que se abre arriba del pilar (siluetas llenas), y luego caen deshaciendose en motas.
		if flor > 0.0 and apaga > 0.0:
			var abre_f: float = 1.0 - pow(1.0 - flor, 3.0)
			for i in 8:
				var a: float = TAU * float(i) / 8.0 + _mm._t * 0.8
				var largo_f: float = 30.0 * abre_f * (0.8 + 0.2 * float(i % 2))
				var dir := Vector2(cos(a), sin(a) * Mod.K)
				_pluma(capa, top + dir * largo_f * 0.5, largo_f, dir.angle(), apaga)
		# Las MOTAS que levanta la onda al pasar, subiendo.
		if t_o >= 0.0:
			for m in _mm._motas:
				var u_m: float = float(m["d"])
				var tm: float = t_o - Mod.T_ONDA_LUZ * (1.0 - sqrt(1.0 - u_m))
				if tm < 0.0 or tm > 0.8:
					continue
				var pm: Vector2 = _mm._c + Vector2(cos(float(m["a"])), sin(float(m["a"]))) * _mm._r * u_m + Mod._alto(tm * 40.0)
				_mm.sol_mayor._estrella(capa, pm, float(m["tam"]) * 0.35, float(m["tam"]), 4, _mm._t * 3.0, Color(LUZ_BLANCA, 1.0 - tm / 0.8),
					Color(LUZ_DORADA, 0.8 * (1.0 - tm / 0.8)), 0.4)
		return
	if capa == _mm._brillo:
		# EL PILAR: una columna calida con el nucleo blanco que sube de tus pies, y su resplandor.
		if apaga > 0.0:
			var ancho_p: float = 17.0 * (1.0 - 0.4 * clampf(t_fin / Mod.T_APAGA_LUZ, 0.0, 1.0))
			# Relleno en tres bandas verticales: bordes transparentes, centro opaco (sin rayas).
			for j in 2:
				var s: float = -1.0 if j == 0 else 1.0
				capa.draw_primitive(PackedVector2Array([_mm._c + Vector2(s * ancho_p, 0.0), _mm._c, top, top + Vector2(s * ancho_p * 0.6, 0.0)]),
					PackedColorArray([Color(LUZ_DORADA, 0.0), Color(LUZ_DORADA, 0.85 * apaga), Color(LUZ_DORADA, 0.6 * apaga),
						Color(LUZ_DORADA, 0.0)]), PackedVector2Array())
				capa.draw_primitive(PackedVector2Array([_mm._c + Vector2(s * ancho_p * 0.35, 0.0), _mm._c, top, top + Vector2(s * ancho_p * 0.2, 0.0)]),
					PackedColorArray([Color(LUZ_BLANCA, 0.0), Color(LUZ_BLANCA, 0.9 * apaga), Color(LUZ_BLANCA, 0.7 * apaga),
						Color(LUZ_BLANCA, 0.0)]), PackedVector2Array())
			BarridoAire.brillo(capa, top, 14.0 + 8.0 * flor, Color(LUZ_DORADA, 0.35 * apaga))
			BarridoAire.destello(capa, top, 10.0 + 4.0 * flor, Color(LUZ_BLANCA, 0.8 * apaga), _mm._t * 0.8)


# LA COLUMNA DE LUZ sobre uno de los tuyos al curarlo ('caja' = su cuerpo): la luz le cae encima, bajan PLUMAS
# meciendose, suben MOTAS doradas y se le queda un HALO sobre la cabeza un momento.
static func columna_luz(padre: Node, caja: Rect2, semilla: int, espera: float, ritmo: float) -> MagiaMayor:
	if padre == null:
		return null
	var e := MagiaMayor.new()
	e.modo = Mod.Modo.COLUMNA_LUZ
	e._semilla = semilla
	e._rng.seed = hash(semilla)
	e._ritmo = maxf(ritmo, 0.05)
	e._t = -maxf(espera, 0.0)
	e._c = Vector2(caja.get_center().x, caja.end.y)       # sus pies
	e._r = maxf(caja.size.y, 20.0)                         # su alto
	e.z_as_relative = false
	e.z_index = Mod.Z_ENCIMA
	e.process_mode = Node.PROCESS_MODE_ALWAYS
	padre.add_child(e)
	CapaPixel.meter(e, true)   # en pixel art, en los lienzos GRUESOS de las magias (memoria magias-pixel-mas-grueso)
	for i in 5:
		e._trozos.append({"x": e._rng.randf_range(-12.0, 12.0), "t0": e._rng.randf_range(0.0, 0.25),
			"largo": e._rng.randf_range(5.0, 8.0), "fase": e._rng.randf_range(0.0, TAU)})
	for i in 10:
		e._motas.append({"x": e._rng.randf_range(-10.0, 10.0), "t0": e._rng.randf_range(0.05, 0.5),
			"tam": e._rng.randf_range(1.6, 2.8)})
	e._suelo = e._capa(SueloRoto.Z_SUELO, true)
	e._delante = e._capa(Mod.Z_ENCIMA, false)
	e._brillo = e._capa(Mod.Z_ENCIMA + 1, true)
	return e


func _columna_luz(capa: Node2D) -> void:
	if _mm._t < -0.08:
		return
	var alto_c: float = _mm._r * 1.6
	var baja: float = clampf((_mm._t + 0.08) / 0.12, 0.0, 1.0)
	var vive: float = 1.0 - clampf((_mm._t - 0.35) / 0.45, 0.0, 1.0)
	var cabeza: Vector2 = _mm._c + Vector2(0.0, -_mm._r - 6.0)
	if capa == _mm._suelo:
		if _mm._t >= 0.0:
			var ks: float = clampf(_mm._t / 0.4, 0.0, 1.0)
			MagiaAire._TFormasAire._anillo(capa, _mm._c, 5.0 + 16.0 * (1.0 - pow(1.0 - ks, 2.0)), 3.0, Color(LUZ_DORADA, 0.8 * (1.0 - ks)))
			BarridoAire.brillo(capa, _mm._c, 14.0, Color(LUZ_DORADA, 0.45 * vive))
		return
	if capa == _mm._delante:
		# Las PLUMAS que bajan meciendose alrededor del cuerpo.
		for pl in _mm._trozos:
			var tp: float = _mm._t - float(pl["t0"])
			if tp < 0.0 or tp > 0.9:
				continue
			var kp: float = tp / 0.9
			var p: Vector2 = _mm._c + Vector2(float(pl["x"]) + sin(tp * 6.0 + float(pl["fase"])) * 5.0, -alto_c * (1.0 - kp) * 0.9)
			_pluma(capa, p, float(pl["largo"]), 0.6 * sin(tp * 6.0 + float(pl["fase"])) + PI * 0.5 * 0.3, sin(kp * PI))
		# El HALO sobre la cabeza.
		if _mm._t >= 0.05:
			var kh: float = clampf((_mm._t - 0.05) / 0.15, 0.0, 1.0)
			var al_h: float = kh * (1.0 - clampf((_mm._t - 0.6) / 0.35, 0.0, 1.0))
			MagiaAire._TFormasAire._anillo(capa, cabeza, 6.5, 2.4, Color(LUZ_DORADA, al_h), 0.4)
			MagiaAire._TFormasAire._anillo(capa, cabeza, 6.5, 1.0, Color(LUZ_BLANCA, al_h), 0.4)
		return
	if capa == _mm._brillo:
		# LA COLUMNA que le cae encima (banda calida con nucleo blanco) y las MOTAS que suben.
		if vive > 0.0:
			var arriba: Vector2 = _mm._c + Vector2(0.0, -alto_c)
			var bajo: Vector2 = arriba.lerp(_mm._c, baja)
			var w: float = 9.0
			for j in 2:
				var s: float = -1.0 if j == 0 else 1.0
				capa.draw_primitive(PackedVector2Array([arriba + Vector2(s * w, 0.0), arriba, bajo, bajo + Vector2(s * w, 0.0)]),
					PackedColorArray([Color(LUZ_DORADA, 0.0), Color(LUZ_DORADA, 0.55 * vive), Color(LUZ_DORADA, 0.8 * vive),
						Color(LUZ_DORADA, 0.0)]), PackedVector2Array())
				capa.draw_primitive(PackedVector2Array([arriba + Vector2(s * w * 0.3, 0.0), arriba, bajo, bajo + Vector2(s * w * 0.3, 0.0)]),
					PackedColorArray([Color(LUZ_BLANCA, 0.0), Color(LUZ_BLANCA, 0.6 * vive), Color(LUZ_BLANCA, 0.9 * vive),
						Color(LUZ_BLANCA, 0.0)]), PackedVector2Array())
		for m in _mm._motas:
			var tm: float = _mm._t - float(m["t0"])
			if tm < 0.0 or tm > 0.6:
				continue
			var pm: Vector2 = _mm._c + Vector2(float(m["x"]), -tm * 60.0)
			BarridoAire.destello(capa, pm, float(m["tam"]) * 2.2, Color(LUZ_BLANCA, 1.0 - tm / 0.6), tm * 4.0)
		if _mm._t >= 0.0 and _mm._t < 0.2:
			BarridoAire.brillo(capa, _mm._c + Vector2(0.0, -_mm._r * 0.5), 20.0 * (1.0 - _mm._t / 0.2), Color(LUZ_BLANCA, 0.5 * (1.0 - _mm._t / 0.2)))

# ============================================================
# LA VORAGINE: apretones, brazos, mechones y la voragine
# (tema de magia_mayor.gd; llega a la capa por _mm)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_mayor.gd")

var _mm   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_mm = capa


# (26/09: "en vez de rojo usa blanco") negro y blanco, como su dibujo.
const SOMBRA_CLARA := Color(0.95, 0.94, 0.97)
const SOMBRA_GRIS := Color(0.26, 0.24, 0.3)
# El remolino de tinta y el ojo de eclipse (su referencia; el eclipse en BLANCO FRIO, 26/09: el dorado se leia como luz).
const TINTA := Color(0.05, 0.04, 0.03)
const TINTA_MEDIA := Color(0.2, 0.17, 0.13)
const TINTA_CLARA := Color(0.58, 0.54, 0.47)
const ECLIPSE_CLARO := Color(0.95, 0.97, 1.0)
const ALTO_OJO_ECLIPSE := 8.0
const PINCEL := Color(0.8, 0.78, 0.84)
const VIOLETA_HONDO := Color(0.24, 0.07, 0.3)


# ------------------------------------------------------------
#  LA VORAGINE (Voragine de sombra)
# ------------------------------------------------------------
# Lo apretado que esta el remolino a los 'tp' segundos desde que se abre el pozo: un golpe seco en cada tiron que se
# suelta despacio (0 suelto, 1 en el pico).
static func _aprieton(tp: float) -> float:
	var v: float = 0.0
	for k in Mod.TIRONES:
		var dt: float = tp - Mod.T_ABRE_POZO - Mod.T_PULSO * float(k)
		if dt >= 0.0 and dt < Mod.T_PULSO * 1.4:
			v = maxf(v, exp(-dt * 14.0) * minf(1.0, dt * 40.0))
	return v


# Lo que se ha ENROSCADO de mas el remolino con los tirones: cada uno suma una vuelta que entra rapida y se asienta,
# sin bajar nunca (el giro solo va hacia delante).
static func _enrosca(tp: float) -> float:
	var v: float = 0.0
	for k in Mod.TIRONES:
		var dt: float = tp - Mod.T_ABRE_POZO - Mod.T_PULSO * float(k)
		if dt > 0.0:
			v += 1.0 - exp(-dt * 9.0)
	return v


# UN BRAZO DEL REMOLINO: media luna negra que se enrosca de 'r_out' a 'r_in' (en el SUELO, sin achatar), mas gorda
# por el medio, con su PINCELADA clara rota por el borde de fuera (las pinceladas blancas de su referencia).
func _brazo(ci: CanvasItem, c: Vector2, a0: float, r_in: float, r_out: float, vuelta: float, grueso: float, alfa: float,
		sem: float) -> void:
	var n: int = 14
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	var bordes: Array = []
	for k in n + 1:
		var u: float = float(k) / float(n)
		var ang: float = a0 + vuelta * u
		var rr: float = lerpf(r_out, r_in, u)
		var d := Vector2(cos(ang), sin(ang))
		var w: float = grueso * sin(u * PI) * (0.85 + 0.3 * MagiaAire._ruido(float(k), sem))
		pv.append(c + d * (rr + w))
		pv.append(c + d * maxf(rr - w * 0.4, 0.0))
		pc.append(Color(Mod._TGusano.NEGRO, alfa))
		pc.append(Color(Mod._TGusano.NEGRO, alfa))
		bordes.append([c + d * (rr + w), d, w, u])
	for k in n:
		var b: int = k * 2
		pi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)
	# La pincelada: trozos cortos y afilados por fuera del brazo, con huecos (no una raya seguida).
	for k in n:
		if MagiaAire._ruido(float(k) * 1.7, sem + 3.0) < 0.35:
			continue
		var e0: Array = bordes[k]
		var e1: Array = bordes[k + 1]
		var off0: Vector2 = (e0[1] as Vector2) * (1.5 + float(e0[2]) * 0.25)
		var off1: Vector2 = (e1[1] as Vector2) * (1.5 + float(e1[2]) * 0.25)
		var g0: float = 0.4 + 1.3 * sin(float(e0[3]) * PI)
		var g1: float = 0.4 + 1.3 * sin(float(e1[3]) * PI)
		var p0: Vector2 = (e0[0] as Vector2) + off0
		var p1: Vector2 = (e1[0] as Vector2) + off1
		var t: Vector2 = (p1 - p0).normalized().orthogonal()
		ci.draw_primitive(PackedVector2Array([p0 - t * g0, p1 - t * g1 * 0.2, p1 + t * g1 * 0.2, p0 + t * g0]),
			PackedColorArray([Color(PINCEL, alfa), Color(PINCEL, 0.0), Color(PINCEL, 0.0), Color(PINCEL, alfa)]),
			PackedVector2Array())




# UN MECHON DE TINTA: una llama oscura que se enrosca alrededor de 'c' (en el SUELO, sin achatar) de 'r0' a 'r1' en
# 'vuelta' radianes; gorda a un tercio, con la cola afilada hacia fuera y la cabeza redonda hacia dentro, y un par
# de PUNTAS que le salen por fuera (las llamas con pinchos de su referencia).
func _mechon(ci: CanvasItem, c: Vector2, a0: float, r0: float, r1: float, vuelta: float, ancho: float, col: Color,
		sem: float, puntas: bool) -> void:
	if ancho <= 0.3 or col.a <= 0.0:
		return
	var n: int = 12
	var pv := PackedVector2Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for k in n + 1:
		var u: float = float(k) / float(n)
		var ang: float = a0 + vuelta * u
		var rr: float = lerpf(r0, r1, u)
		var d := Vector2(cos(ang), sin(ang))
		# De dentro (u = 0, redondeada) a fuera (u = 1, afilada).
		var w: float = ancho * pow(sin(minf(u * 1.5, 1.0) * PI * 0.5), 0.6) * pow(1.0 - u, 0.9)
		w = maxf(w, ancho * 0.25 * (1.0 - u))
		pv.append(c + d * (rr + w))
		pv.append(c + d * maxf(rr - w, 0.0))
		pc.append(col)
		pc.append(col)
	for k in n:
		var b: int = k * 2
		pi.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)
	if not puntas:
		return
	for j in 2:
		var u2: float = 0.35 + 0.3 * float(j) + 0.1 * MagiaAire._ruido(sem, float(j))
		var ang2: float = a0 + vuelta * u2
		var rr2: float = lerpf(r0, r1, u2)
		var d2 := Vector2(cos(ang2), sin(ang2))
		var t2 := Vector2(-d2.y, d2.x) * signf(vuelta)
		var w2: float = ancho * 0.55
		var base: Vector2 = c + d2 * (rr2 + w2 * 0.6)
		var punta: Vector2 = base + (d2 * 0.9 + t2 * 0.8).normalized() * ancho * (1.6 + MagiaAire._ruido(sem, 4.0 + float(j)))
		ci.draw_primitive(PackedVector2Array([base - t2 * w2, punta, base + t2 * w2]), PackedColorArray([col, col, col]),
			PackedVector2Array())


func _voragine(capa: Node2D) -> void:
	if _mm._t < 0.0:
		return
	var tl: float = Mod.t_llega_orbe(_mm.forma)
	var t_hunde: float = _mm._t - tl
	var tp: float = t_hunde - Mod.T_HUNDE                         # desde que se abre el pozo
	var abre: float = 1.0 - pow(1.0 - clampf(tp / Mod.T_ABRE_POZO, 0.0, 1.0), 3.0)
	var cierra: float = clampf((_mm._t - _mm._t_cierra()) / Mod.T_CIERRA, 0.0, 1.0)
	var vivo: float = abre * (1.0 - cierra * cierra)
	var ap: float = _aprieton(tp)
	# El giro acelera en cada tiron (se enrosca de golpe) y el pozo se encoge un poco.
	# (11/12, el jefe: "por golpe se reinicia el bucle y eso hace que se vea raro") Antes el tiron sumaba un salto Y el
	# aprieton, que al soltarse lo DESENROSCABA hacia atras. Ahora cada tiron solo lo acelera y nunca vuelve atras.
	var giro: float = -_mm._t * 2.4 - _enrosca(tp) * 1.3
	var r_pozo: float = _mm._r * 0.34 * vivo * (1.0 - 0.18 * ap)
	# 1) CARGA y ORBE hasta el sitio.
	if t_hunde < 0.0:
		if capa != _mm._brillo and capa != _mm._delante:
			return
		var mano: Vector2 = _mm._o + Mod._alto(Mod._TEclipse.ALTO_MANO)
		if _mm._t < Mod.T_CARGA_SOL:
			if capa != _mm._delante:
				return
			var kc: float = _mm._t / Mod.T_CARGA_SOL
			for m in _mm._motas:
				var km: float = clampf((_mm._t - float(m["t0"])) / (Mod.T_CARGA_SOL - float(m["t0"])), 0.0, 1.0)
				var desde: Vector2 = mano + Vector2(cos(float(m["a"])), sin(float(m["a"])) * Mod.K) * float(m["d"])
				BarridoAire.cometa(capa, desde.lerp(mano, maxf(0.0, km * km - 0.2)), desde.lerp(mano, km * km),
					float(m["tam"]) * 1.4, Color(Mod._TGusano.NEGRO, 0.85))
			_mm.sol_mayor._disco(capa, mano, 2.0 + 4.0 * kc, Mod._TGusano.NEGRO, Color(SOMBRA_GRIS, 0.9))
			return
		var u: float = clampf((_mm._t - Mod.T_CARGA_SOL) / maxf(tl - Mod.T_CARGA_SOL, 0.01), 0.0, 1.0)
		var a: Vector2 = mano
		var b: Vector2 = _mm._c + Mod._alto(8.0)
		var p: Vector2 = a.lerp(b, u) + Mod._alto(10.0 * sin(u * PI))
		if capa == _mm._delante:
			# La ESTELA de humo negro: bocanadas que se quedan atras y se deshacen.
			for k in 7:
				var uk: float = u - 0.06 * float(k + 1)
				if uk < 0.0:
					break
				var pk: Vector2 = a.lerp(b, uk) + Mod._alto(10.0 * sin(uk * PI) + 3.0 * float(k)) \
					+ Vector2(sin(float(k) * 2.3 + _mm._t * 8.0) * 2.5, 0.0)
				_mm.sol_mayor._disco(capa, pk, 5.5 - 0.5 * float(k), Color(Mod._TGusano.NEGRO, 0.75 - 0.09 * float(k)), Color(VIOLETA_HONDO, 0.0))
			_mm.sol_mayor._disco(capa, p, 7.0, TINTA, Color(TINTA, 0.9))
			_mm.sol_mayor._disco(capa, p, 3.2, ECLIPSE_CLARO, Mod.ECLIPSE)
			_mm.sol_mayor._disco(capa, p, 1.6, TINTA, TINTA)
			return
		BarridoAire.brillo(capa, p, 13.0, Color(Mod.ECLIPSE, 0.4))
		return
	# 2) EL POZO.
	if capa == _mm._suelo:
		# La SOMBRA que se extiende por todo el circulo (mas negra hacia el centro).
		BarridoAire.brillo(capa, _mm._c, _mm._r * (0.5 + 0.6 * vivo), Color(Mod._TGusano.NEGRO, 0.55 * vivo))
		BarridoAire.brillo(capa, _mm._c, _mm._r * 0.7 * vivo, Color(VIOLETA_HONDO, 0.35 * vivo))
		if tp < 0.0:
			# El orbe se hunde: un charco negro que se abre bajo el.
			var kh: float = clampf(t_hunde / Mod.T_HUNDE, 0.0, 1.0)
			_mm.sol_mayor._disco(capa, _mm._c, 5.0 + 8.0 * kh, Mod._TGusano.NEGRO, Color(Mod._TGusano.NEGRO, 0.6))
			return
		# EL REMOLINO DE TINTA: una masa negra en medio, y los mechones por capas (el halo marron, la tinta negra y
		# las vetas grises encima), enroscandose hacia dentro; en cada tiron se cierran hacia el centro.
		var cierre: float = 1.0 - 0.22 * ap
		BarridoAire.brillo(capa, _mm._c, _mm._r * 0.85 * vivo, Color(TINTA, 0.9 * vivo))
		_mm.sol_mayor._disco(capa, _mm._c, _mm._r * 0.42 * vivo * cierre, TINTA, Color(TINTA, 0.95 * vivo))
		for pasada in 3:
			for mc in _mm._rayos:
				var km: float = clampf((tp - float(mc["t0"])) / 0.25, 0.0, 1.0)
				if km <= 0.0:
					continue
				var crece: float = (1.0 - pow(1.0 - km, 2.0)) * vivo
				var r_fuera: float = _mm._r * float(mc["d"]) * cierre
				var r_dentro: float = maxf(r_fuera - _mm._r * float(mc["cae"]), _mm._r * 0.08)
				var a_m: float = float(mc["a"]) + giro * (1.3 - 0.6 * float(mc["d"]))
				var w_m: float = _mm._r * float(mc["ancho"]) * crece
				match pasada:
					0:
						_mechon(capa, _mm._c, a_m, r_dentro * crece, r_fuera * crece, -float(mc["vuelta"]), w_m * 1.5,
							Color(TINTA_MEDIA, 0.75 * vivo), float(mc["sem"]), false)
					1:
						_mechon(capa, _mm._c, a_m, r_dentro * crece, r_fuera * crece, -float(mc["vuelta"]), w_m,
							Color(TINTA, vivo), float(mc["sem"]), true)
					2:
						if bool(mc["claro"]):
							_mechon(capa, _mm._c, a_m - 0.1, r_dentro * crece * 1.05, r_fuera * crece * 0.92,
								-float(mc["vuelta"]) * 0.8, w_m * 0.32, Color(TINTA_CLARA, 0.8 * vivo), float(mc["sem"]), false)
		# Las gotas de tinta que salpican alrededor.
		for gt in _mm._gotas:
			var kg: float = clampf((tp - float(gt["t0"])) / 0.3, 0.0, 1.0)
			if kg <= 0.0:
				continue
			var pg: Vector2 = _mm._c + Vector2(cos(float(gt["a"]) + giro * 0.3), sin(float(gt["a"]) + giro * 0.3)) * _mm._r * float(gt["d"]) * vivo
			_mm.sol_mayor._disco(capa, pg, float(gt["tam"]) * vivo, Color(TINTA, 0.9), Color(TINTA, 0.9))
		return
	if capa == _mm._delante:
		if tp < 0.0:
			return
		# EL OJO DE ECLIPSE, flotando un pelo sobre el centro (encima de quien este ahi): halo de oro, aro claro y la
		# pupila negra.
		var r_ojo: float = _mm._r * 0.11 * vivo * (1.0 + 0.25 * ap)
		var ojo: Vector2 = _mm._c + Mod._alto(ALTO_OJO_ECLIPSE)
		_mm.sol_mayor._disco(capa, ojo, r_ojo * 1.6, Color(Mod.ECLIPSE, 0.9 * vivo), Color(Mod.ECLIPSE, 0.0))
		_mm.sol_mayor._disco(capa, ojo, r_ojo, Color(ECLIPSE_CLARO, vivo), Color(Mod.ECLIPSE, vivo))
		_mm.sol_mayor._disco(capa, ojo, r_ojo * 0.52, Color(TINTA, vivo), Color(TINTA, vivo))
		# El HUMO y los TROZOS que el pozo se traga: salen del borde y van en espiral al centro.
		for tz in _mm._trozos:
			var tk: float = (tp - float(tz["t0"])) / 0.55
			if tk < 0.0 or tk >= 1.0 or vivo <= 0.0:
				continue
			var d: float = _mm._r * float(tz["d"]) * (1.0 - tk * tk)
			var ang: float = float(tz["a"]) - tk * 2.2
			var pz: Vector2 = _mm._c + Vector2(cos(ang), sin(ang)) * d + Mod._alto(3.0 * (1.0 - tk))
			var tam: float = float(tz["tam"]) * (1.0 - tk * 0.6)
			if bool(tz["piedra"]):
				_mm.sol_mayor._estrella(capa, pz, tam * 0.5, tam, 3, float(tz["giro"]) + tk * 6.0, Color(0.2, 0.16, 0.18, vivo),
					Color(0.12, 0.09, 0.1, vivo), 0.8)
			else:
				_mm.sol_mayor._disco(capa, pz, tam * 1.2, Color(Mod._TGusano.NEGRO, 0.7 * vivo * sin(tk * PI)), Color(VIOLETA_HONDO, 0.0))
		return
	if capa == _mm._brillo:
		if tp < 0.0:
			var kh2: float = clampf(t_hunde / Mod.T_HUNDE, 0.0, 1.0)
			BarridoAire.brillo(capa, _mm._c, 18.0 * kh2, Color(SOMBRA_CLARA, 0.5 * kh2))
			return
		# El resplandor rojo del ojo, que late con los tirones, y el destello rojo al cerrarse.
		# El HALO DORADO del eclipse y su destello en cruz, que se encienden en cada tiron.
		# (sin nucleo blanco: la pupila negra tiene que seguir viendose)
		var r_o: float = _mm._r * 0.11 * vivo
		var ojo_b: Vector2 = _mm._c + Mod._alto(ALTO_OJO_ECLIPSE)
		MagiaAire._TFormasAire._anillo(capa, ojo_b, r_o * 1.25, r_o * (0.9 + 0.6 * ap), Color(Mod.ECLIPSE, (0.3 + 0.35 * ap) * vivo))
		for k in 4:
			var a_c: float = PI * 0.5 * float(k)
			_mm.sol_mayor._cuna(capa, ojo_b, a_c, r_o * 1.05, r_o * (3.2 + 2.0 * ap), 0.05, Color(ECLIPSE_CLARO, (0.75 + 0.25 * ap) * vivo))
		if cierra > 0.0 and cierra < 1.0:
			BarridoAire.destello(capa, ojo_b, 24.0 * (1.0 - cierra), Color(ECLIPSE_CLARO, 1.0 - cierra), 0.0)

# ============================================================
# LA ANDANADA, LA OLA, EL RAYO DEL CIELO, LA HELICE Y LA CURA
# (tema de magia_aire.gd; llega a la capa por _ma)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/magia_aire.gd")
const _TOnda = preload("res://scripts/fx/lanza_onda.gd")

var _ma   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ma = capa


const CHAMUSCADO := Color(0.05, 0.03, 0.02)
const AGUA := Color(0.55, 0.78, 1.0)
const AGUA_CLARA := Color(0.88, 0.95, 1.0)
const CHARCO := Color(0.22, 0.42, 0.78)
const ARCANO := Color(0.66, 0.46, 1.0)
const ARCANO_CLARO := Color(0.92, 0.86, 1.0)
const ALTO_CAIDA := 95.0
const ALTO_OLA := 30.0
const AGUA_HONDA := Color(0.12, 0.3, 0.7)
const ESPUMA := Color(0.93, 0.97, 1.0)
const ALTO_RAYO := 120.0
const AMPLITUD_HELICE := 11.0
const PASO_HELICE := 46.0        # px que avanza en una vuelta entera
const LUZ_CALIDA := Color(1.0, 0.9, 0.55)
const LUZ_BLANCA := Color(1.0, 0.99, 0.92)


func _andanada(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	for i in _ma._puntos.size():
		var p: Vector2 = _ma._puntos[i]
		var t0: float = Mod.T_ENTRE_BOLAS * float(i)
		var tb: float = _ma._t - t0
		if tb < 0.0:
			continue
		var cae: float = clampf(tb / Mod.T_CAE_BOLA, 0.0, 1.0)
		var tr: float = tb - Mod.T_CAE_BOLA   # desde que revienta
		if capa == _ma._suelo:
			if tr < 0.0:
				# LA SOMBRA de la bola, que crece y se oscurece segun baja.
				BarridoAire.brillo(capa, p, 4.0 + 8.0 * cae, Color(CHAMUSCADO, 0.45 * cae))
			elif Mod.REVENTON_VIEJO:
				var apaga: float = 1.0 - clampf((tr - 0.3) / 1.0, 0.0, 1.0)
				BarridoAire.brillo(capa, p, Mod.R_REVIENTA * 0.75, Color(CHAMUSCADO, 0.5 * apaga))
				if tr < 0.35:
					_ma.formas_aire._anillo(capa, p, 3.0 + (Mod.R_REVIENTA - 3.0) * (1.0 - pow(1.0 - tr / 0.35, 2.0)), 3.0, Color(Mod._TLava.FUEGO_NARANJA, 0.7 * (1.0 - tr / 0.35)))
			else:
				_ma.reventones._reventon_suelo(capa, p, tr, i)
			continue
		if capa == _ma._delante:
			if tr < 0.0:
				# LA BOLA cayendo: cola de fuego hacia arriba y humo detras.
				var alto: float = ALTO_CAIDA * (1.0 - cae * cae)
				var c: Vector2 = p + Mod._alto(alto)
				# (10/11) "una bola en llamas cayendo del cielo": mas gorda y con la cola mas larga (el de antes, 5 px)
				var g: float = 1.0 if Mod.REVENTON_VIEJO else 1.6
				BarridoAire.cometa(capa, c + Mod._alto(26.0 * g), c, 5.0 * g, Color(Mod._TLava.FUEGO_ROJO, 0.55))
				BarridoAire.cometa(capa, c + Mod._alto(16.0 * g), c, 3.2 * g, Color(Mod._TLava.FUEGO_AMARILLO, 0.8))
				_ma.formas_aire._bocanada(capa, c, 5.0 * g, 0.1, float(i) * 7.0)
			elif Mod.REVENTON_VIEJO:
				if tr < 0.5:
					var k: float = tr / 0.5
					_ma.formas_aire._bocanada(capa, p + Mod._alto(4.0 + 10.0 * k), 5.0 + Mod.R_REVIENTA * 0.55 * (1.0 - pow(1.0 - k, 2.0)), k, float(i) * 13.0)
			continue
		if capa == _ma._brillo:
			if tr < 0.0:
				BarridoAire.brillo(capa, p + Mod._alto(ALTO_CAIDA * (1.0 - cae * cae)), 10.0, Color(Mod._TLava.FUEGO_NARANJA, 0.4))
			elif Mod.REVENTON_VIEJO:
				if tr < 0.2:
					BarridoAire.brillo(capa, p + Mod._alto(5.0), Mod.R_REVIENTA * 1.0 * (1.0 - tr / 0.2), Color(Mod._TLava.FUEGO_AMARILLO, 0.5 * (1.0 - tr / 0.2)))
					BarridoAire.destello(capa, p + Mod._alto(6.0), 14.0 * (1.0 - tr / 0.2), Color(Mod._TLava.FUEGO_BLANCO, 1.0 - tr / 0.2), float(i))
			else:
				_ma.reventones._reventon_brillo(capa, p, tr, i)
	# LAS NUBES DE TODAS LAS BOLAS, CAPA A CAPA (10/11): primero el rojo de todas, luego el naranja de todas... asi dos
	# reventones juntos se funden en UNA masa de fuego y el rojo de uno no tapa el amarillo del de al lado.
	if capa == _ma._delante and not Mod.REVENTON_VIEJO:
		for k in 4:
			for i in _ma._puntos.size():
				var tr_k: float = _ma._t - Mod.T_ENTRE_BOLAS * float(i) - Mod.T_CAE_BOLA
				if tr_k >= 0.0:
					_ma.reventones._reventon_cupula(capa, _ma._puntos[i], tr_k, i, k)
	# LAS ASCUAS de cada reventon.
	if capa == _ma._suelo:
		for a in _ma._ascuas:
			var b: int = int(a["b"])
			if b >= _ma._puntos.size():
				continue
			var tr2: float = _ma._t - Mod.T_ENTRE_BOLAS * float(b) - Mod.T_CAE_BOLA
			if tr2 < 0.0:
				continue
			var vida: float = 1.0 - clampf((tr2 - 0.2) / float(a["vida"]), 0.0, 1.0)
			if vida <= 0.0:
				continue
			var late: float = 0.6 + 0.4 * sin(_ma._t * 11.0 + float(a["fase"]))
			var q: Vector2 = (_ma._puntos[b] as Vector2) + Vector2(cos(float(a["a"])), sin(float(a["a"]))) * float(a["d"])
			BarridoAire.brillo(capa, q, float(a["tam"]) * 2.4, Color(Mod._TLava.FUEGO_NARANJA, 0.5 * vida * late))
			BarridoAire.brillo(capa, q, float(a["tam"]), Color(Mod._TLava.FUEGO_AMARILLO, vida * late))


# ------------------------------------------------------------
#  LA OLA: agua que se levanta y recorre la franja
# ------------------------------------------------------------
func _ola(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	var k: float = clampf(_ma._t / Mod.T_OLA, 0.0, 1.0)
	var frente: float = _ma._largo * k
	var rompe: float = clampf((_ma._t - Mod.T_OLA) / 0.3, 0.0, 1.0)   # al llegar al fondo se desploma
	var n: int = 14
	if capa == _ma._suelo:
		# EL SUELO MOJADO detras de la ola, y charcos que se secan.
		var seca: float = 1.0 - clampf((_ma._t - Mod.T_OLA) / 1.5, 0.0, 1.0)
		for ch in _ma._charcos:
			var u: float = float(ch["u"])
			if u * _ma._largo > frente:
				continue
			var c: Vector2 = _ma._o + _ma._dir * _ma._largo * u + _ma._lat * _ma._ancho * float(ch["v"])
			BarridoAire.brillo(capa, c, float(ch["r"]) * 1.4, Color(CHARCO, 0.45 * seca))
			BarridoAire.brillo(capa, c + Vector2(-2.0, -2.0), float(ch["r"]) * 0.4, Color(AGUA_CLARA, 0.35 * seca))
		return
	if capa == _ma._delante:
		if rompe >= 1.0:
			return
		# LA OLA SIN CORTES (26/09: "no es muy cortado directamente?"): a lo ancho se redondea (alta y opaca en el
		# centro, baja y transparente en los lados), el frente se curva (el centro va delante) y ondula, la base se
		# funde con el agua de detras y la lamina se deshace por los bordes.
		var alto: float = ALTO_OLA * (0.55 + 0.45 * sin(minf(k * 3.0, 1.0) * PI * 0.5)) * (1.0 - rompe)
		var fondo: float = 44.0
		var apaga: float = 1.0 - rompe
		var pv := PackedVector2Array()
		var pc := PackedColorArray()
		var pi := PackedInt32Array()
		# LA LAMINA DE AGUA que arrastra detras, de ti a la ola: una rejilla que se difumina a los lados y hacia ti.
		var cols: int = 10
		var filas_l: int = 6
		var hasta: float = maxf(0.0, frente - fondo * 0.6)
		for j in cols + 1:
			var v: float = lerpf(-0.5, 0.5, float(j) / float(cols))
			for f in filas_l + 1:
				var q: float = float(f) / float(filas_l)
				var ancho_q: float = 0.85 + 0.15 * sin(q * 7.0 + _ma._t * 6.0 + v * 3.0)
				pv.append(_ma._o + _ma._dir * hasta * q + _ma._lat * _ma._ancho * 1.15 * v * ancho_q)
				pc.append(Color(AGUA, 0.4 * pow(cos(v * PI), 0.8) * q * apaga))
		for j in cols:
			for f in filas_l:
				var a0: int = j * (filas_l + 1) + f
				var b0: int = (j + 1) * (filas_l + 1) + f
				pi.append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
		RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi, pv, pc)
		# EL CUERPO: de la base (atras, en el suelo, transparente) a la cresta (delante, en alto).
		pv = PackedVector2Array()
		pc = PackedColorArray()
		pi = PackedInt32Array()
		var filas: int = 5
		for j in n + 1:
			var v: float = lerpf(-0.5, 0.5, float(j) / float(n))
			var perfil: float = pow(cos(v * PI), 0.35)
			var curva: float = -10.0 * pow(v * 2.0, 2.0)   # el centro por delante
			var ondula: float = sin(v * 9.0 + _ma._t * 10.0) * 2.5 + sin(v * 17.0 - _ma._t * 7.0) * 1.2
			for f in filas + 1:
				var q: float = float(f) / float(filas)   # 0 atras (suelo) .. 1 cresta
				var d: float = maxf(0.0, frente - fondo * (1.0 - q) + (curva + ondula) * q)
				var h: float = alto * perfil * sin(q * PI * 0.5)
				pv.append(_ma._o + _ma._dir * d + _ma._lat * _ma._ancho * 1.2 * v * (0.9 + 0.1 * q) + Mod._alto(h))
				pc.append(Color(AGUA_HONDA.lerp(AGUA, q), (0.25 + 0.7 * q) * q * perfil * apaga))
		for j in n:
			for f in filas:
				var a: int = j * (filas + 1) + f
				var b: int = (j + 1) * (filas + 1) + f
				pi.append_array([a, a + 1, b, a + 1, b + 1, b])
		RenderingServer.canvas_item_add_triangle_array(capa.get_canvas_item(), pi, pv, pc)
		# LA CRESTA DE ESPUMA: gorda en el centro y afilada hacia los lados, siguiendo la curva del frente.
		var cresta := PackedVector2Array()
		var anchos := PackedFloat32Array()
		var bordes := PackedColorArray()
		var nucleos := PackedColorArray()
		for j in n + 1:
			var v2: float = lerpf(-0.5, 0.5, float(j) / float(n))
			var perfil2: float = pow(cos(v2 * PI), 0.35)
			var curva2: float = -10.0 * pow(v2 * 2.0, 2.0)
			var ondula2: float = sin(v2 * 9.0 + _ma._t * 10.0) * 2.5 + sin(v2 * 17.0 - _ma._t * 7.0) * 1.2
			cresta.append(_ma._o + _ma._dir * maxf(0.0, frente + curva2 + ondula2) + _ma._lat * _ma._ancho * 1.2 * v2 + Mod._alto(alto * perfil2 + 1.5))
			anchos.append(0.5 + 4.2 * perfil2)
			bordes.append(Color(AGUA_CLARA, 0.8 * perfil2 * apaga))
			nucleos.append(Color(ESPUMA, perfil2 * apaga))
		_ma.formas_aire._lengua(capa, cresta, anchos, bordes, nucleos)
		# Motas de espuma que se desprenden por la cara de la ola.
		for j in 7:
			var v3: float = lerpf(-0.36, 0.36, float(j) / 6.0) + sin(_ma._t * 5.0 + float(j)) * 0.03
			var perfil3: float = pow(cos(v3 * PI), 0.6)
			var q3: float = 0.55 + 0.35 * (0.5 + 0.5 * sin(_ma._t * 13.0 + float(j) * 2.1))
			var p3: Vector2 = _ma._o + _ma._dir * maxf(0.0, frente - fondo * (1.0 - q3) - 10.0 * pow(v3 * 2.0, 2.0) * q3) + _ma._lat * _ma._ancho * v3 \
				+ Mod._alto(alto * perfil3 * sin(q3 * PI * 0.5))
			BarridoAire.brillo(capa, p3, 2.4, Color(ESPUMA, 0.55 * perfil3 * apaga))
		return
	if capa == _ma._brillo:
		# LA ROCIADA que salta por delante de la cresta.
		for g in _ma._gotas:
			var tg: float = _ma._t - float(g["t0"])
			if tg < 0.0 or tg > 0.35:
				continue
			var base: Vector2 = _ma._o + _ma._dir * (_ma._largo * clampf(float(g["t0"]) / Mod.T_OLA, 0.0, 1.0)) + _ma._lat * _ma._ancho * float(g["v"]) \
				+ Mod._alto(ALTO_OLA * 0.9)
			var vel: Vector2 = g["vel"]
			var pos: Vector2 = base + _ma._dir * vel.x * tg + Vector2(0.0, vel.y * tg + 90.0 * tg * tg)
			var ant: Vector2 = base + _ma._dir * vel.x * maxf(0.0, tg - 0.05) + Vector2(0.0, vel.y * maxf(0.0, tg - 0.05))
			BarridoAire.cometa(capa, ant, pos, 1.6, Color(ESPUMA, 0.9 * (1.0 - tg / 0.35)))
		# Y el desplome al fondo: una salpicadura grande.
		if rompe > 0.0 and rompe < 1.0:
			var fin: Vector2 = _ma._o + _ma._dir * _ma._largo
			for j in 5:
				var v3: float = lerpf(-0.4, 0.4, float(j) / 4.0)
				BarridoAire.brillo(capa, fin + _ma._lat * _ma._ancho * v3 + Mod._alto(8.0 * (1.0 - rompe)), 9.0 * (1.0 + rompe), Color(AGUA_CLARA, 0.3 * (1.0 - rompe)))


# ------------------------------------------------------------
#  EL RAYO DEL CIELO
# ------------------------------------------------------------
func _rayo_cielo(capa: Node2D) -> void:
	if _ma._t < 0.0:
		return
	if es_lanza_cielo(_ma.forma):
		_lanza_cielo(capa)
		return
	var p: Vector2 = _ma.forma.centro
	var tr: float = _ma._t - Mod.T_RAYO_CAE
	var chispa: float = floor(_ma._t / Mod._TJabalinaFilo.T_REJITTER)
	if capa == _ma._suelo:
		if tr >= 0.0:
			var apaga: float = 1.0 - clampf(tr / 0.9, 0.0, 1.0)
			BarridoAire.brillo(capa, p, 14.0, Color(CHAMUSCADO, 0.5 * apaga))
			if tr < 0.3:
				_ma.formas_aire._anillo(capa, p, 4.0 + 22.0 * (1.0 - pow(1.0 - tr / 0.3, 2.0)), 3.0, Color(Mod.RAYO, 0.75 * (1.0 - tr / 0.3)))
		return
	if capa != _ma._brillo:
		return
	if tr < 0.0:
		# EL AVISO: un hilo tenue que tantea desde arriba antes del golpe.
		var baja: float = clampf(_ma._t / Mod.T_RAYO_CAE, 0.0, 1.0)
		_ma.formas_aire._quebrado(capa, p + Mod._alto(ALTO_RAYO), p + Mod._alto(ALTO_RAYO * (1.0 - baja)), Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO, chispa * 7.0, 8, 5.0, 1.4, 0.45)
		return
	if tr < 0.3:
		# EL RELAMPAGO: grueso, chisporroteando, y se apaga a tirones.
		var alfa: float = (1.0 - tr / 0.3) * (0.65 + 0.35 * Mod._ruido(chispa, 3.0))
		_ma.formas_aire._quebrado(capa, p + Mod._alto(ALTO_RAYO), p, Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO, chispa * 11.0, 12, 7.0, 6.5, alfa)
		# Una rama suelta.
		var medio: Vector2 = p + Mod._alto(ALTO_RAYO * (0.45 + 0.2 * Mod._ruido(chispa, 4.0)))
		_ma.formas_aire._quebrado(capa, medio, medio + Vector2((12.0 if Mod._ruido(chispa, 5.0) < 0.5 else -12.0), 14.0), Mod.RAYO, Mod._TJabalinaFilo.RAYO_CLARO,
			chispa * 5.0, 4, 3.0, 2.4, alfa * 0.7)
	if tr < 0.14:
		BarridoAire.brillo(capa, p + Mod._alto(8.0), 34.0 * (1.0 - tr / 0.14), Color(Mod._TJabalinaFilo.RAYO_CLARO, 0.55 * (1.0 - tr / 0.14)))
	if tr < 0.3:
		BarridoAire.destello(capa, p + Mod._alto(4.0), 24.0 * (1.0 - tr / 0.3 * 0.6), Color(Mod._TJabalinaFilo.RAYO_CLARO, 1.0 - tr / 0.3), 0.3)
	# Chispas que saltan del sitio.
	if tr < 0.4:
		for m in _ma._motas:
			var pm: Vector2 = p + (m["d"] as Vector2) * float(m["v"]) * tr + Vector2(0.0, -30.0 * tr + 60.0 * tr * tr)
			BarridoAire.brillo(capa, pm, float(m["tam"]), Color(Mod._TJabalinaFilo.RAYO_CLARO, 1.0 - tr / 0.4))


# ------------------------------------------------------------
#  LA HELICE: dos orbes que giran uno alrededor del otro
# ------------------------------------------------------------
# Donde va el orbe 'cual' (0/1) a los 't' segundos: avanza por la linea y gira alrededor del eje (a lo ancho en el
# suelo y en altura), el otro medio giro por detras. Al llegar se juntan (la amplitud se cierra al final).
# (10/12, arbol del Pulso arcano) CUANTOS ORBES y si van ABIERTOS, en la 'apertura' de la forma (la linea no la usa y viaja
# con ella al espejo): 0 = los dos de siempre; 1 = Helice cerrada (uno, mas gordo, sin girar); 3 = Tercer orbe; negativo =
# Helice abierta (se separan en V, cada uno a su lado).
const CARRIL_ABIERTA := 24.0


func _orbes() -> int:
	var ap: float = float(_ma.forma.apertura) if _ma.forma != null else 0.0
	return 2 if absf(ap) < 0.5 else clampi(absi(roundi(ap)), 1, 3)


func _abierta() -> bool:
	return _ma.forma != null and float(_ma.forma.apertura) < -0.5


func _pos_helice(t: float, cual: int) -> Vector2:
	var d: float = clampf(t * Mod.V_HELICE, 0.0, _ma._largo)
	var n: int = _orbes()
	var fase: float = d / PASO_HELICE * TAU + TAU * float(cual) / float(n)
	var cierra: float = clampf((_ma._largo - d) / 20.0, 0.0, 1.0) * clampf(d / 10.0, 0.0, 1.0)
	var a: float = AMPLITUD_HELICE * cierra * (0.0 if n == 1 or _abierta() else 1.0)
	var aparte := Vector2.ZERO
	if _abierta():   # se separan poco a poco, cada uno hacia su lado
		aparte = _ma._lat * (1.0 if cual % 2 == 0 else -1.0) * CARRIL_ABIERTA * clampf(d / maxf(_ma._largo, 1.0), 0.0, 1.0)
	return _ma._o + _ma._dir * (6.0 + d) + _ma._lat * sin(fase) * a + aparte \
		+ Mod._alto(Mod._TJabalinaFilo.ALTO_MANO + cos(fase) * a * 0.8)


func _helice(capa: Node2D) -> void:
	if _ma._t < 0.0 or capa != _ma._brillo:
		return
	var t_llega: float = _ma._largo / Mod.V_HELICE
	var falla: bool = _ma.modo == Mod.Modo.HELICE_FALLA
	var n_orbes: int = _orbes()
	var gordo: float = 1.45 if n_orbes == 1 else (0.85 if n_orbes == 3 else 1.0)   # el unico, mas grande; tres, algo menores
	if _ma._t < t_llega:
		for cual in n_orbes:
			var p: Vector2 = _pos_helice(_ma._t, cual)
			var fase: float = clampf(_ma._t * Mod.V_HELICE, 0.0, _ma._largo) / PASO_HELICE * TAU + PI * float(cual)
			var delante: float = 0.75 + 0.25 * cos(fase)   # el de detras, un pelo mas apagado
			# La ESTELA: sigue la espiral, a trocitos de cometa.
			for k in 8:
				var ta: float = _ma._t - float(k + 1) * 0.02
				var tb: float = _ma._t - float(k) * 0.02
				if ta < 0.0:
					break
				BarridoAire.cometa(capa, _pos_helice(ta, cual), _pos_helice(tb, cual), 5.0 - 0.6 * float(k),
					Color(ARCANO, 0.55 * delante * (1.0 - float(k) / 6.0)))
			BarridoAire.brillo(capa, p, 13.0 * gordo, Color(ARCANO, 0.5 * delante))
			BarridoAire.brillo(capa, p, 5.2 * gordo, Color(ARCANO_CLARO, delante))
			BarridoAire.destello(capa, p, 9.0 * gordo, Color(ARCANO_CLARO, 0.55 * delante), _ma._t * 9.0 + float(cual))
		return
	var tr: float = _ma._t - t_llega
	var fin: Vector2 = _pos_helice(t_llega, 0)
	if falla:
		var kf: float = clampf(tr / Mod.T_REVIENTA, 0.0, 1.0)
		if kf < 1.0:
			BarridoAire.brillo(capa, fin, 10.0 * (1.0 - kf), Color(ARCANO, 0.4 * (1.0 - kf)))
			BarridoAire.brillo(capa, fin, 4.0 * (1.0 - kf), Color(ARCANO_CLARO, 1.0 - kf))
		return
	# UN REVENTON POR ORBE, seguidos (los impactos): anillo, destello y motas. Abiertos, cada uno donde acaba el suyo.
	for golpe in n_orbes:
		if _abierta():
			fin = _pos_helice(t_llega, golpe)
		var tg: float = tr - 0.08 * float(golpe)
		if tg < 0.0:
			continue
		var k2: float = clampf(tg / Mod.T_REVIENTA, 0.0, 1.0)
		if k2 >= 1.0:
			continue
		if tg < 0.1:
			BarridoAire.brillo(capa, fin, 20.0 * (1.0 - tg / 0.1), Color(ARCANO_CLARO, 0.45 * (1.0 - tg / 0.1)))
		_ma.formas_aire._anillo(capa, fin, 4.0 + (18.0 + 6.0 * float(golpe)) * (1.0 - pow(1.0 - k2, 2.0)), 4.0, Color(ARCANO, 0.8 * (1.0 - k2)), Mod.K)
		BarridoAire.destello(capa, fin, 18.0 * (1.0 - k2 * 0.6), Color(ARCANO_CLARO, 1.0 - k2), 0.4 + 0.8 * float(golpe))
	if tr < 0.45:
		for m in _ma._motas:
			var pm: Vector2 = fin + (m["d"] as Vector2) * float(m["v"]) * tr + Vector2(0.0, 40.0 * tr * tr)
			BarridoAire.brillo(capa, pm, float(m["tam"]), Color(ARCANO_CLARO, 1.0 - tr / 0.45))


# ------------------------------------------------------------
#  EL VENDAJE DE LUZ, sobre el aliado
# ------------------------------------------------------------
func _cura(capa: Node2D) -> void:
	if _ma._t < -0.1:
		return
	var k: float = clampf((_ma._t + 0.1) / Mod.T_CURA, 0.0, 1.0)
	var vida: float = sin(k * PI)
	var pies: Vector2 = _ma._desde
	var pecho: Vector2 = _ma._hasta
	if capa == _ma._suelo:
		# Un circulo de luz calida a sus pies.
		BarridoAire.brillo(capa, pies, _ma._ancho * 1.3, Color(LUZ_CALIDA, 0.35 * vida))
		return
	if capa != _ma._brillo:
		return
	# LA COLUMNA que baja: mas ancha arriba, se mete en el cuerpo.
	var baja: float = clampf((_ma._t + 0.1) / 0.2, 0.0, 1.0)
	var arriba: Vector2 = pies + Mod._alto(70.0)
	var abajo: Vector2 = arriba.lerp(pies, baja)
	var col := PackedVector2Array([arriba, arriba.lerp(abajo, 0.5), abajo])
	_ma.formas_aire._lengua(capa, col, PackedFloat32Array([_ma._ancho * 0.9, _ma._ancho * 0.75, _ma._ancho * 0.55]),
		PackedColorArray([Color(LUZ_CALIDA, 0.0), Color(LUZ_CALIDA, 0.35 * vida), Color(LUZ_CALIDA, 0.45 * vida)]),
		PackedColorArray([Color(LUZ_BLANCA, 0.0), Color(LUZ_BLANCA, 0.55 * vida), Color(LUZ_BLANCA, 0.7 * vida)]))
	# LA VENDA: un anillo de luz que se ciñe al pecho y sube un poco.
	if _ma._t > 0.0:
		var kv: float = clampf(_ma._t / 0.5, 0.0, 1.0)
		_ma.formas_aire._anillo(capa, pecho + Vector2(0.0, 4.0 - 8.0 * kv), _ma._ancho * (0.95 - 0.25 * kv), 2.2, Color(LUZ_CALIDA, 0.85 * (1.0 - kv * kv)), Mod.K * 0.55)
		if _ma._t < 0.18:
			BarridoAire.destello(capa, pecho, 14.0 * (1.0 - _ma._t / 0.18), Color(LUZ_BLANCA, 1.0 - _ma._t / 0.18), 0.2)
	# DESTELLOS que suben.
	for m in _ma._motas:
		var tm: float = _ma._t - float(m["t0"])
		if tm < 0.0 or tm > 0.45:
			continue
		var q: Vector2 = pies + Vector2(float(m["x"]) * _ma._ancho, -_ma._largo * 0.3) + Mod._alto(float(m["sube"]) * tm / 0.45)
		BarridoAire.destello(capa, q, float(m["tam"]) * sin(tm / 0.45 * PI), Color(LUZ_BLANCA, 0.9), tm * 4.0)


# (11/12) LA LANZA DEL CIELO del Venablo: el mismo modo que el rayo del cielo (sus tiempos), pero su forma lleva la marca
# (radio RADIO_CIELO) y cae la lanza con ondas (scripts/fx/lanza_onda.gd) desde arriba, clavandose en T_CIELO.
static func es_lanza_cielo(f) -> bool:
	return f != null and f.tipo == CombatFormas.Tipo.CIRCULO and is_equal_approx(f.radio, _TOnda.RADIO_CIELO)


func _lanza_cielo(capa: Node2D) -> void:
	if capa != _ma._brillo:
		return
	var clavo: Vector2 = _ma.forma.centro + Mod._alto(10.0)
	var t: float = _ma._t
	if t < _TOnda.T_CIELO:
		_TOnda.pintar(capa, clavo + Vector2(0, -_TOnda.ALTO_CIELO * (1.0 - t / _TOnda.T_CIELO)), Vector2.DOWN, t, 3, -1.0)
	elif t < _TOnda.T_CIELO + _TOnda.T_REVIENTA:
		_TOnda.pintar(capa, clavo, Vector2.DOWN, t, 3, (t - _TOnda.T_CIELO) / _TOnda.T_REVIENTA)

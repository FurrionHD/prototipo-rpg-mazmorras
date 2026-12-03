# ============================================================
# AGUJEROS, PEGOTES Y CHARCOS: agujeros, elipses, pegotes, charcos, atados, media luna y bola
# (tema de bestia_aire.gd; llega a la capa por _ba)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/bestia_aire.gd")

var _ba   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_ba = capa


const TIERRA := Color(0.36, 0.28, 0.2)
const SAVIA_CLARA := Color(0.96, 0.87, 0.42)
const SAVIA_OSCURA := Color(0.36, 0.3, 0.06)
var _col_charco_osc: Color = SAVIA_OSCURA
var _col_charco_cla: Color = SAVIA_CLARA
var _es_baba: bool = false
var _col_vaho: Color = Color(0.75, 0.8, 0.45)   # (03/11) el de la Savia negra del Espantajo, violeta (vestir_savia_negra)
var _pinchos: Array = []              # {x, y, a, l}: las puas de cristal del rastro de pinchos
var _raices: Array = []               # RAICES / ATADO: cada raiz {x, d, h, curva, g, fase}
var _puffs: Array = []
var _piedras: Array = []


# EL AGUJERO de donde sale una raiz: la boca oscura (detras de la raiz) y el LABIO de tierra de delante, que va
# ENCIMA de la raiz y le tapa la base (sin el se veia el corte recto).
func _agujero_atras(ci: CanvasItem, c: Vector2, r: float, alfa: float) -> void:
	if alfa <= 0.01:
		return
	_ba.mordiscos_ba._poligono(ci, _elipse(c, r * 1.3, r * 0.6), Color(0.08, 0.06, 0.04, 0.9 * alfa))


func _agujero_labio(ci: CanvasItem, c: Vector2, r: float, alfa: float) -> void:
	if alfa <= 0.01:
		return
	# La media luna de tierra del borde de delante (la de abajo en pantalla), y unos terrones sobre ella.
	var fuera := PackedVector2Array()
	var dentro := PackedVector2Array()
	for i in 11:
		var a: float = lerpf(0.05, PI - 0.05, float(i) / 10.0)
		fuera.append(c + Vector2(cos(a) * r * 1.6, sin(a) * r * 0.85))
		dentro.append(c + Vector2(cos(a) * r * 1.25, sin(a) * r * 0.35))
	_ba.mordiscos_ba._tira(ci, fuera, dentro, Color(TIERRA, alfa))
	for k in 3:
		var p: Vector2 = c + Vector2((float(k) - 1.0) * r * 0.9, r * 0.55)
		ci.draw_rect(Rect2(p - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(TIERRA.darkened(0.3), alfa))


static func _elipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 14:
		var a: float = TAU * float(i) / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


# LOS PEGOTES DE SAVIA sobre el que se come el Ramazo (el Pegajoso): se estampan y escurren hacia abajo.
func _pegote(capa: Node2D) -> void:
	if _ba._t < 0.0 or capa != _ba._delante:
		return
	var apaga: float = 1.0 - smoothstep(0.9, 1.3, _ba._t)
	for p in _puffs:
		var tp: float = _ba._t - float(p["t0"])
		if tp < 0.0:
			continue
		var crece: float = clampf(tp / 0.08, 0.0, 1.0)
		var c: Vector2 = _ba._hasta + Vector2(float(p["x"]) * _ba._ancho, float(p["y"]) * _ba._largo)
		var r: float = maxf(1.5, float(p["r"]) * _ba._ancho) * crece
		capa.draw_circle(c, r + 0.8, Color(SAVIA_OSCURA, apaga))
		capa.draw_circle(c, r, Color(Mod.SAVIA, apaga))
		capa.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.35, Color(SAVIA_CLARA, apaga))
		# Lo que escurre.
		var escurre: float = clampf((tp - 0.1) / 0.8, 0.0, 1.0)
		if escurre > 0.0:
			BarridoAire.cometa(capa, c, c + Vector2(0.0, r + 6.0 * escurre), maxf(1.0, r * 0.5), Color(Mod.SAVIA, apaga * 0.9))


# EL CHARCO DE SAVIA: una mancha espesa con el borde irregular (filo oscuro, cuerpo ambar, brillo), burbujas que
# suben y revientan, y un vaho tenue. Se encoge segun le queda (CombatTactico.radio_charco) y al secarse se apaga.
func _charco(capa: Node2D) -> void:
	if _ba._t < 0.0:
		return
	var entra: float = clampf(_ba._t / 0.12, 0.0, 1.0)
	var sale: float = 1.0 if _ba._secando < 0.0 else 1.0 - clampf((_ba._t - _ba._secando) / Mod.T_SECA, 0.0, 1.0)
	var alfa: float = entra * sale
	if alfa <= 0.0:
		return
	var r: float = Mod.radio_charco(_ba.forma, _ba.queda) * lerpf(0.4, 1.0, entra) * lerpf(0.8, 1.0, sale)
	if capa == _ba._suelo:
		var n: int = _piedras.size()
		var borde := PackedVector2Array()
		var cuerpo := PackedVector2Array()
		for i in n:
			var a: float = TAU * float(i) / float(n)
			var lob: float = float(_piedras[i])
			borde.append(_ba._o + Vector2(cos(a), sin(a)) * r * lob * 1.06)
			cuerpo.append(_ba._o + Vector2(cos(a), sin(a)) * r * lob)
		_ba.mordiscos_ba._poligono(capa, borde, Color(_col_charco_osc, 0.85 * alfa))
		_ba.mordiscos_ba._poligono(capa, cuerpo, Color(_ba._col_charco, (0.62 if _es_baba else 0.8) * alfa))
		# El brillo arriba a la izquierda: es lo que lo hace liquido y espeso, no una mancha.
		_bola(capa, _ba._o + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(_col_charco_cla, 0.55 * alfa))
		return
	if capa != _ba._delante:
		return
	# LAS PUAS de cristal del rastro de pinchos: triangulos cian clavados en la baba, con su sombrita.
	for pu in _pinchos:
		var base: Vector2 = _ba._o + Vector2(float(pu["x"]), float(pu["y"])) * r
		var ang: float = float(pu["a"])
		var largo: float = float(pu["l"]) * lerpf(0.5, 1.0, clampf(_ba.queda, 0.0, 1.0))
		var lado := Vector2(cos(ang), sin(ang)) * 2.2
		var punta: Vector2 = base + Vector2(sin(ang) * 1.5, -largo)
		Poligono.relleno(capa, PackedVector2Array([base - lado, base + lado, punta]), Color(0.25, 0.55, 0.65, alfa))
		Poligono.relleno(capa, PackedVector2Array([base - lado * 0.4, base + lado, punta]), Color(0.6, 0.95, 1.0, alfa))
	if _es_baba:
		# La baba no echa vaho: solo un par de burbujas lentas.
		for b in _puffs.slice(0, 2):
			var ciclo_b: float = fposmod(_ba._t / (float(b["per"]) * 1.6) + float(b["fase"]), 1.0)
			if ciclo_b < 0.8:
				capa.draw_circle(_ba._o + Vector2(float(b["x"]), float(b["y"])) * r, float(b["r"]) * ciclo_b / 0.8,
					Color(_col_charco_cla, 0.6 * alfa))
		return
	# LAS BURBUJAS: cada una crece y revienta (un anillo que se abre), a su ritmo.
	for b in _puffs:
		var ciclo: float = fposmod(_ba._t / float(b["per"]) + float(b["fase"]), 1.0)
		var c: Vector2 = _ba._o + Vector2(float(b["x"]), float(b["y"])) * r
		if ciclo < 0.8:
			var rb: float = float(b["r"]) * (ciclo / 0.8)
			capa.draw_circle(c, rb + 0.5, Color(_col_charco_osc, 0.7 * alfa))
			capa.draw_circle(c, rb, Color(_col_charco_cla, 0.8 * alfa))
		else:
			var kr: float = (ciclo - 0.8) / 0.2
			_bola(capa, c, float(b["r"]) * (1.0 + 1.5 * kr), Color(_col_charco_cla, 0.5 * alfa * (1.0 - kr)))
	# EL VAHO: dos hilos tenues que suben del charco (corrosiva).
	for i in 2:
		var kv: float = fposmod(_ba._t * 0.6 + float(i) * 0.5, 1.0)
		var base: Vector2 = _ba._o + Vector2((float(i) - 0.5) * r * 0.6, 0.0)
		_bola(capa, base + Vector2(sin(kv * 6.0 + float(i)) * 2.0, -kv * 16.0), 3.0 + 3.0 * kv,
			Color(_col_vaho, 0.18 * alfa * (1.0 - kv)))


# LAS RAICES QUE ATAN: cuatro raices enroscadas en sus piernas, que suben de sus pies cruzandole el cuerpo, se
# mecen un poco y al soltarle se hunden.
func _atado(capa: Node2D) -> void:
	if _ba._t < 0.0 or capa != _ba._delante:
		return
	var sube: float = clampf(_ba._t / 0.25, 0.0, 1.0)
	var baja: float = 1.0 if _ba._secando < 0.0 else 1.0 - clampf((_ba._t - _ba._secando) / Mod.T_SECA, 0.0, 1.0)
	var alto: float = sube * baja
	if alto <= 0.0:
		return
	for rz in _raices:
		var base: Vector2 = _ba._hasta + Vector2(float(rz["x"]) * _ba._ancho, 1.0)
		var mece: float = 0.15 * sin(_ba._t * 2.4 + float(rz["fase"]))
		_ba.golpes_ba._raiz(capa, base, _ba._largo * float(rz["h"]) * alto, float(rz["g"]), float(rz["curva"]) * (1.0 + mece), 1.0)


# UNA MEDIA LUNA sobre un arco alrededor de 'c', de 'a_cola' a 'a_cabeza' (BarridoAire._tajo): el filo, a 'r_filo',
# duro y del color 'filo', y hacia dentro se difumina a nada. Gruesa cerca de la cabeza y afilada en las puntas; con
# 'simetrica', gruesa en medio (el frente del choque).
static func _media_luna(ci: CanvasItem, c: Vector2, a_cola: float, a_cabeza: float, r_filo: float, grueso: float,
		filo: Color, dentro: Color, alfa: float, simetrica: bool) -> void:
	if alfa <= 0.0 or absf(a_cabeza - a_cola) < 0.01:
		return
	var n: int = maxi(8, int(absf(a_cabeza - a_cola) / 0.08))
	var fr: Array = [0.0, 0.12, 0.4, 1.0]
	var al: Array = [1.0, 0.85, 0.3, 0.0]
	for i in n:
		var s0: float = float(i) / float(n)
		var s1: float = float(i + 1) / float(n)
		var d0 := Vector2(cos(lerpf(a_cola, a_cabeza, s0)), sin(lerpf(a_cola, a_cabeza, s0)))
		var d1 := Vector2(cos(lerpf(a_cola, a_cabeza, s1)), sin(lerpf(a_cola, a_cabeza, s1)))
		var g0: float = grueso * (sin(PI * s0) if simetrica else sin(PI * pow(s0, 2.2)))
		var g1: float = grueso * (sin(PI * s1) if simetrica else sin(PI * pow(s1, 2.2)))
		var l0: float = alfa * (1.0 if simetrica else 0.2 + 0.8 * s0)
		var l1: float = alfa * (1.0 if simetrica else 0.2 + 0.8 * s1)
		for k in fr.size() - 1:
			var p00: Vector2 = c + d0 * (r_filo - g0 * float(fr[k]))
			var p10: Vector2 = c + d1 * (r_filo - g1 * float(fr[k]))
			var p01: Vector2 = c + d0 * (r_filo - g0 * float(fr[k + 1]))
			var p11: Vector2 = c + d1 * (r_filo - g1 * float(fr[k + 1]))
			var col: Color = dentro.lerp(filo, 1.0 - float(fr[k]))
			var c00 := Color(col, l0 * float(al[k]))
			var c10 := Color(col, l1 * float(al[k]))
			var c01 := Color(dentro, l0 * float(al[k + 1]))
			var c11 := Color(dentro, l1 * float(al[k + 1]))
			ci.draw_primitive(PackedVector2Array([p00, p10, p11]), PackedColorArray([c00, c10, c11]), PackedVector2Array())
			ci.draw_primitive(PackedVector2Array([p00, p11, p01]), PackedColorArray([c00, c11, c01]), PackedVector2Array())


# Una bola blanda: el centro lleno y el borde que se difumina a nada.
static func _bola(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r <= 0.3 or col.a <= 0.01:
		return
	var n: int = 16
	var pv := PackedVector2Array([c])
	var pc := PackedColorArray([col])
	var pi := PackedInt32Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		pv.append(c + Vector2(cos(a), sin(a)) * r)
		pc.append(Color(col, 0.0))
		pi.append_array([0, 1 + i, 1 + (i + 1) % n])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), pi, pv, pc)

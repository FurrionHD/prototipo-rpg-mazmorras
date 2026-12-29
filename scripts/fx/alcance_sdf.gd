# ============================================================
#  alcance_sdf.gd -- EL EFECTO QUE LLEGA AL BORDE DEL ALCANCE (23/12/2026). El golpe llega mas lejos que el arma: hay
#  que verlo llegar (el jefe, con el rompepiernas: "me gusta como queda"). Tres formas, con la medida de la ficha:
#    cono    (tajos en abanico) de cada punto por donde pasa la punta sale aire HACIA FUERA, a su altura, hasta el borde del
#            cono: un frente en arco que se abre siguiendo el barrido, con dos ecos; al llegar se rompe a trozos y chasca
#    corte   (tajos verticales en linea) lo mismo, pero el arco de la punta vuela RECTO hacia delante hasta el final de la linea
#    anillo  (estocadas) al clavar, tres medias lunas de aire que corren por delante de la punta hasta el final de la linea
#  Cada una: {modo, t: tiempos, f: la punta (Vector3, px), d: el puño, r1: alcance, med: apertura en grados (cono),
#  golpe: cuando clava (anillo)}. Mismos ejes que estocada_sdf.gd: el cuerpo mirando al SUR, x = derecha de la pantalla,
#  y = hacia la camara (delante), z = alto en px.
# ============================================================
extends Node2D

const K := 0.7071
const T_VUELA := 0.17      # lo que tarda cada trozo del frente en llegar al borde
const T_ROMPE := 0.12      # y lo que tarda en romperse alli
const PASO := 0.012        # cada cuanto sale un trozo del frente
const T_ANILLO := 0.2      # lo que tarda un anillo en llegar al final de la linea
const BLANCO := BarridoAire.BLANCO
const AIRE := BarridoAire.AIRE

var ondas: Array = []
var giro: float = 0.0
var mover_solo: bool = true
var _t: float = 0.0
var _atras: Node2D = null
var _delante: Node2D = null


static func poner(padre: Node, dir: Vector2, las_ondas: Array, espera: float = 0.0) -> Node2D:
	var n: Node2D = new()
	n.ondas = las_ondas
	n.giro = dir.angle() - PI * 0.5
	n._t = -espera
	n.z_as_relative = false
	n.z_index = SueloRoto.Z_SUELO
	padre.add_child(n)
	CapaPixel.meter(n, true)
	return n


func _ready() -> void:
	_atras = _capa(Game.Z_PERSONAJES - 1)
	_delante = _capa(Game.Z_ENCIMA_PERSONAJES + 80)


func _capa(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_as_relative = false
	n.z_index = z
	add_child(n)
	n.draw.connect(_pintar.bind(n))
	return n


func duracion() -> float:
	var fin: float = 0.0
	for o in ondas:
		if o["modo"] == "anillo":
			fin = maxf(fin, float(o["golpe"]) + 0.07 + T_ANILLO + T_ROMPE + 0.02)
		else:
			fin = maxf(fin, float(o["t"][-1]) + T_VUELA + T_ROMPE + 0.02)
	return fin


func _process(delta: float) -> void:
	if not mover_solo:
		return
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if _t > duracion():
		queue_free()
		return
	_atras.queue_redraw()
	_delante.queue_redraw()


# Un punto del camino ('f' o 'd') en el instante t (sin girar).
func _en(o: Dictionary, k: String, t: float) -> Vector3:
	var ts: Array = o["t"]
	var i: int = clampi(ts.bsearch(t) - 1, 0, ts.size() - 2)
	var u: float = clampf((t - float(ts[i])) / maxf(float(ts[i + 1]) - float(ts[i]), 0.0001), 0.0, 1.0)
	return (o[k][i] as Vector3).lerp(o[k][i + 1], u)


# A la pantalla: girado hacia donde mira y achatado.
func _p(v: Vector3) -> Vector2:
	var q: Vector2 = Vector2(v.x, v.y).rotated(giro)
	return Vector2(q.x, q.y * K - v.z)


# Delante del muñeco lo que queda hacia la camara; detras, lo de atras.
func _mia(capa: Node2D, v: Vector3) -> bool:
	return (Vector2(v.x, v.y).rotated(giro).y < 0.0) == (capa == _atras)


func _pintar(capa: Node2D) -> void:
	for o in ondas:
		if o["modo"] == "anillo":
			_anillos(capa, o)
		else:
			_frente(capa, o)


# CONO y CORTE: los trozos del frente, uno cada PASO mientras corta, cada uno de donde salio hacia fuera (o hacia delante).
func _frente(capa: Node2D, o: Dictionary) -> void:
	var t0: float = float(o["t"][0])
	var t1: float = float(o["t"][-1])
	var r1: float = float(o["r1"])
	var cono: bool = o["modo"] == "cono"
	var media: float = deg_to_rad(float(o.get("med", 180.0))) * 0.5
	var trozos: Array = []
	var n: int = int((t1 - t0) / PASO) + 1
	var centro: Vector3 = Vector3.ZERO   # el centro del arco de la punta (para que el corte crezca desde ahi)
	for j in n + 1:
		centro += _en(o, "f", minf(t0 + PASO * float(j), t1)) / float(n + 1)
	for j in n + 1:
		var tn: float = minf(t0 + PASO * float(j), t1)
		var edad: float = _t - tn
		if edad < 0.0:
			continue
		var c: Vector3 = _en(o, "f", tn)
		var h: Vector2 = Vector2(c.x, c.y)
		if cono and absf(atan2(c.x, c.y)) > media:
			continue
		var vuela: float = clampf(edad / T_VUELA, 0.0, 1.0)
		var rompe: float = clampf((edad - T_VUELA) / T_ROMPE, 0.0, 1.0)
		if rompe >= 1.0:
			continue
		var ease: float = 1.0 - pow(1.0 - vuela, 2.2)
		var hasta: Vector2 = h.normalized() * r1 if cono else Vector2(h.x, maxf(r1, h.y))
		var q: Vector2 = h.lerp(hasta, ease)
		var z: float = c.z * (1.0 - 0.35 * ease)
		if not cono:   # (23/12, el jefe) el corte que vuela, MAS GRANDE: se abre desde el centro del arco mientras va
			var crece: float = 1.0 + 0.7 * ease
			q.x = centro.x + (q.x - centro.x) * crece
			z = centro.z + (c.z - centro.z) * crece
		trozos.append({"p": Vector3(q.x, q.y, z), "atras": (hasta - h).normalized(), "v": vuela, "rompe": rompe, "j": j})
	for k in trozos.size() - 1:
		var a: Dictionary = trozos[k]
		var b: Dictionary = trozos[k + 1]
		var pa3: Vector3 = a["p"]
		if not _mia(capa, (pa3 + (b["p"] as Vector3)) * 0.5):
			continue
		var rompe: float = maxf(a["rompe"], b["rompe"])
		if rompe > (0.0 if cono else 0.45) and (int(a["j"]) / 2) % 2 == 1:   # al romperse: a trozos (el corte, mas tarde)
			continue
		var vida: float = 1.0 - rompe
		var vv: float = minf(a["v"], b["v"])
		var fuerza: float = 1.0 - (0.45 if cono else 0.1) * vv
		var gordo: float = 1.0 if cono else 1.6   # el corte que vuela, mas gordo
		var pa: Vector2 = _p(pa3)
		var pb: Vector2 = _p(b["p"])
		BarridoAire.cometa(capa, pa, pb, 4.0 * fuerza * gordo, Color(AIRE, 0.45 * vida))
		BarridoAire.cometa(capa, pa, pb, 1.6 * gordo, Color(BLANCO, 0.95 * vida))
		for e in [1, 2]:   # dos ecos detras del frente
			var atras: float = 5.0 * float(e) * (0.4 + 0.6 * vv)
			var da: Vector2 = (a["atras"] as Vector2) * atras
			var db: Vector2 = (b["atras"] as Vector2) * atras
			BarridoAire.cometa(capa, _p(pa3 - Vector3(da.x, da.y, 0.0)), _p((b["p"] as Vector3) - Vector3(db.x, db.y, 0.0)),
					1.4, Color(AIRE, (0.5 - 0.18 * float(e)) * vida * fuerza))
		if a["v"] >= 1.0 and rompe < 0.5 and int(a["j"]) % 4 == 0:   # al llegar: el chasquido
			var pulso: float = 1.0 - rompe * 2.0
			BarridoAire.destello(capa, pa, 3.0 + 4.0 * pulso, Color(BLANCO, 0.8 * pulso), 0.785)


# ANILLO: al clavar, tres medias lunas de aire que salen de la punta y corren por delante hasta el final de la linea.
func _anillos(capa: Node2D, o: Dictionary) -> void:
	var tg: float = float(o["golpe"])
	var r1: float = float(o["r1"])
	var punta: Vector3 = _en(o, "f", tg)
	var eje2: Vector2 = Vector2(punta.x, punta.y) - Vector2(_en(o, "d", tg).x, _en(o, "d", tg).y)
	if eje2.length() < 0.3:
		eje2 = Vector2(punta.x, punta.y)
	eje2 = eje2.normalized()
	var eje: Vector3 = Vector3(eje2.x, eje2.y, 0.0)
	var falta: float = -r1 if r1 < 0.0 else maxf(r1 - Vector2(punta.x, punta.y).dot(eje2), 4.0)   # (negativo: corto y fijo, la danza)
	var dir_s: Vector2 = (_p(punta + eje) - _p(punta)).normalized()
	for k in 3:
		var edad: float = _t - (tg + 0.035 * float(k))
		if edad < 0.0:
			continue
		var vuela: float = clampf(edad / T_ANILLO, 0.0, 1.0)
		var rompe: float = clampf((edad - T_ANILLO) / T_ROMPE, 0.0, 1.0)
		if rompe >= 1.0:
			continue
		var ease: float = 1.0 - pow(1.0 - vuela, 2.0)
		var c: Vector3 = punta + eje * falta * ease
		if not _mia(capa, c):
			continue
		var tam: float = (5.0 + 4.0 * ease) * (1.0 - 0.2 * float(k))
		_media_luna(capa, dir_s, _p(c), tam, rompe, k, 1.0 - rompe)
		if vuela >= 1.0 and k == 0 and rompe < 0.5:   # al llegar: el chasquido
			BarridoAire.destello(capa, _p(c), 3.0 + 5.0 * (1.0 - rompe * 2.0), Color(BLANCO, 0.8 * (1.0 - rompe * 2.0)), 0.785)


# Una media luna abombada hacia delante y abierta hacia atras (como las del Venablo); al romperse, a trozos.
func _media_luna(capa: Node2D, dir: Vector2, c: Vector2, tam: float, rompe: float, sal: int, vida: float) -> void:
	var nor: Vector2 = dir.orthogonal()
	var r := RandomNumberGenerator.new()
	r.seed = 4321 + sal * 131
	var hondo: float = tam * 0.45
	var trozos: int = 12
	for i in trozos:
		if r.randf() < rompe * 0.9:
			continue
		var a0: float = lerpf(-1.3, 1.3, float(i) / trozos)
		var a1: float = lerpf(-1.3, 1.3, float(i + 1) / trozos)
		var p0: Vector2 = c + dir * hondo * cos(a0) + nor * tam * sin(a0)
		var p1: Vector2 = c + dir * hondo * cos(a1) + nor * tam * sin(a1)
		capa.draw_line(p0, p1, Color(AIRE, 0.45 * vida), 3.0)
		capa.draw_line(p0, p1, Color(BLANCO, 0.95 * vida), 1.2)

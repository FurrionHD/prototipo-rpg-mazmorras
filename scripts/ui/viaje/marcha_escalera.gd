# ============================================================
#  marcha_escalera.gd  (sin class_name: por preload)  --  POR DONDE ANDA Y COMO SE VE UN GRUPO QUE SE METE POR UNA ESCALERA,
#  contado por el reloj. Solo cuentas: quien mueve los muñecos es anim_entrar.gd (los tuyos, sobre una foto) y
#  meterse_ajeno.gd (los del compañero, en el sitio de verdad).
# ============================================================
extends RefCounted

const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")
const CERCA := 170.0       # mas lejos que esto de la boca, no te has ido por ella
const HONDO := 46.0        # como salir_escalera.gd: hasta donde se meten
const RECTO := 10.0        # delante de la boca; desde aqui entran rectos
const PASO := 105.0        # px de mundo por segundo
const PASO_PLAZA := 130.0
const PRISA := 190.0       # como mucho, si desde donde estais hay que rodear
const ANDANDO := 1.1       # segundos que se quiere tardar, como mucho, hasta la boca
const CADA := 0.3          # entre uno y el siguiente al cruzar la boca
const HASTA := 0.85        # hasta donde bajan por la caracol antes de perderse en lo negro

var sitio: Dictionary
var paso: float = PASO
var quienes: Array = []    # {i (cual de los que se dieron), ruta, uno, largo, sale}: uno = px hasta cruzar la boca, largo = hasta perderse
var acaba: float = 0.0     # cuando ha entrado el ultimo


# La escalera que hay al lado de ese punto: {plaza, pozo} o {plaza, boca, normal, subiendo}; {} si no hay ninguna.
static func sitio_cerca(arbol: SceneTree, pos: Vector2, cerca: float = CERCA) -> Dictionary:
	if arbol.get_first_node_in_group("luz_pueblo") != null:
		var pozo: Vector2 = _Caracol.centro_px()
		return {"plaza": true, "pozo": pozo} if pos.distance_to(pozo) < cerca else {}
	var piso: Node = arbol.get_first_node_in_group("dungeon_floor")
	if piso == null or piso.get("actores") == null:
		return {}
	var act = piso.actores
	var out: Dictionary = {}
	var lejos: float = cerca
	for p in [act._pared_boca, act._pared_bajada, act._pared_salida]:
		if not p.is_empty() and pos.distance_to(p["boca"]) < lejos:
			lejos = pos.distance_to(p["boca"])
			out = {"plaza": false, "boca": Vector2(p["boca"]), "normal": Vector2(p["normal"]).normalized(), "subiendo": not is_same(p, act._pared_bajada)}
	return out


# 'desde': donde esta cada uno, el que va en cabeza primero.
# Andando se va en FILA, y en fila entran: cada uno pasa por donde estaban los de delante. Solo si el primero no es el mas
# cercano a la boca (acabais de llegar, en formacion) va cada uno por su cuenta, el mas cercano antes.
func preparar(p_sitio: Dictionary, desde: Array) -> void:
	sitio = p_sitio
	var lejos: Array = desde.map(func(p: Vector2) -> float: return _largo([p] + _hasta_la_boca(p)))
	var orden: Array = range(desde.size())
	var fila: bool = true
	for i in range(1, desde.size()):
		fila = fila and lejos[i] > lejos[i - 1] and desde[i].distance_to(desde[i - 1]) < 60.0
	if not fila:
		orden.sort_custom(func(x: int, y: int) -> bool: return lejos[x] < lejos[y])
	var base: float = PASO_PLAZA if sitio["plaza"] else PASO
	paso = clampf(lejos[orden[0]] / ANDANDO, base, PRISA)
	var cruza: float = -CADA
	for i in orden:
		var ruta: Array = [desde[i]]
		if fila:
			for j in range(i - 1, -1, -1):
				ruta.append(desde[j])
		ruta.append_array(_hasta_la_boca(ruta[-1]))
		var uno: float = _largo(ruta)
		ruta.append_array(_por_dentro())
		var largo: float = _largo(ruta)
		cruza = maxf(uno / paso, cruza + CADA)
		quienes.append({"i": i, "ruta": ruta, "uno": uno, "largo": largo, "sale": cruza - uno / paso})
		acaba = cruza + (largo - uno) / paso * (0.7 if sitio["plaza"] else 1.0)


# Cuando cruza la boca el primero (para el sonido).
func cruza_el_primero() -> float:
	return quienes[0]["sale"] + quienes[0]["uno"] / paso


# Como va el k-esimo en entrar: {pos, visto, luz, anim, dentro (ha cruzado la boca), bajando (por debajo del pretil)}.
func como_va(k: int, t: float) -> Dictionary:
	var q: Dictionary = quienes[k]
	var anda: float = maxf(t - q["sale"], 0.0) * paso
	var dentro: float = anda - q["uno"]
	var r: Array = q["ruta"]
	var i: int = 1
	var queda: float = anda
	while i < r.size() - 1 and queda > r[i - 1].distance_to(r[i]):
		queda -= r[i - 1].distance_to(r[i])
		i += 1
	return {"pos": r[i - 1].move_toward(r[i], queda), "visto": anda < q["largo"], "luz": _luz(dentro, q["largo"] - q["uno"]),
		"anim": ("walk_%d" if t >= q["sale"] else "idle_%d") % SpriteLienzo.dir8(r[i] - r[i - 1]),
		"dentro": dentro > 0.0, "bajando": sitio["plaza"] and dentro > 55.0}


# La ruta va por la posicion del CUERPO; en la caracol todo se mide por los pies.
func _hasta_la_boca(desde: Vector2) -> Array:
	if not sitio["plaza"]:
		return [sitio["boca"] + sitio["normal"] * RECTO]
	var pies := Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	return _Caracol.rodeo(desde + pies, sitio["pozo"]).map(func(p: Vector2) -> Vector2: return p - pies)


func _por_dentro() -> Array:
	if not sitio["plaza"]:
		return [sitio["boca"] - sitio["normal"] * HONDO]
	var out: Array = []
	for k in 35:
		out.append(sitio["pozo"] + _Caracol.pisada(HASTA * k / 34.0) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	return out


static func _largo(r: Array) -> float:
	var n := 0.0
	for i in range(1, r.size()):
		n += r[i - 1].distance_to(r[i])
	return n


# Se pierden en la sombra a saltos, nunca transparentes (se les veria por dentro).
func _luz(dentro: float, total: float) -> float:
	var u: float = clampf(dentro / total, 0.0, 1.0)
	if sitio["plaza"]:
		return _Caracol.luz(maxf(0.0, u - 0.2)) * ceilf(clampf((1.0 - u) / 0.2, 0.0, 1.0) * 4.0) / 4.0
	var desde: float = 0.55 if sitio["subiendo"] else 0.18   # subiendo, mas tarde: arriba hay luz
	return ceilf((1.0 - clampf((u - desde) / (0.93 - desde), 0.0, 1.0)) * 6.0) / 6.0

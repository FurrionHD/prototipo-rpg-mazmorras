# ============================================================
#  muros_vista.gd -- COMO SE VEN LOS MUROS DE LA PELEA (14/12/2026, el Señor del laberinto; memoria minotauro-mutante)
# ============================================================
#  Pinta lo que hay en muros.gd con las piezas horneadas (tools/sprites_sdf/muros_sdf.py, de la lamina APROBADA): cada
#  muro de sillares en TRAMOS de tramo_px, cada losa en losas de losa_px, el Muro que para en una pieza que mira a quien le
#  tira. Cada pieza es una PiezaPueblo: entra en el orden por altura de Game._ordenar_munecos como un muñeco mas (quien pasa
#  por detras queda tapado, quien pasa por delante la tapa).
#  SALE DE LA LISTA DE MUROS, que el jugador recibe por red (muros.aplicar_red): se ve igual en su pantalla que en la sala.
#  Se identifica cada muro por SU SITIO (no por el id, que en el jugador se rehace con cada paquete).
#  Al salir CRECE desde el suelo (oscuro, como el jefe del agujero); un trozo con menos de media vida se ve AGRIETADO; al
#  irse se ve ROTO y se desvanece.
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TMuros = preload("res://scripts/ui/tactico/muros.gd")

const ATLAS := "res://assets/sprites/muros/muros.png"
const DATOS := "res://assets/sprites/muros/muros.json"
const CELDA: float = SpriteLienzo.UNIDADES_POR_CELDA   # 1 px de la textura = esto en el mapa, como los bichos
# (14/12, el jefe: "que dure min 1 segundo, con el x2 ya tardara menos") y van con el reloj de la pelea (_vel_pelea)
const T_SUBE := 1.0
const T_CAE := 1.0
const REBOTE := 1.2        # al llegar arriba se pasa un pelo (un 5 %) y se asienta
const TIEMBLA := 0.8       # mientras sube tiembla de lado (lo estan forzando a salir)
const _Gesto = preload("res://scripts/ui/tactico/muros_gesto.gd")
const _Polvo = preload("res://scripts/ui/tactico/muros_polvo.gd")
const FUERZA_POLVO := {0: 0.45, 1: 1.0, 2: 0.8, 3: 0.6}   # por Tipo: LOSA, MURO, PARA, PINCHOS
const APLASTADO := 0.15
const OSCURO := Color(0.35, 0.33, 0.33)
const AGRIETADO_BAJO := 0.5   # por debajo de esta parte de su vida, el trozo se ve agrietado

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa

static var _tex: Texture2D = null
static var _info: Dictionary = {}

# clave -> {"piezas": [{nodo, nombre_de: Callable-args}], "t": float, "tipo": int, "estado": int, "ent": Combatant}
var _vivos: Dictionary = {}
var _cayendo: Array = []   # {"piezas": [...], "t": float}


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


static func _cargar() -> bool:
	if _tex != null:
		return true
	if not ResourceLoader.exists(ATLAS) or not FileAccess.file_exists(DATOS):
		return false
	_tex = load(ATLAS)
	_info = JSON.parse_string(FileAccess.get_file_as_string(DATOS))
	return _tex != null and _info is Dictionary


static func _clave(m: Dictionary) -> String:
	return "%d_%d_%d_%d_%d" % [roundi(m["a"].x), roundi(m["a"].y), roundi(m["b"].x), roundi(m["b"].y), int(m["tipo"])]


# Cada fotograma (combat_tactico.tick, tambien en el jugador).
func tick(delta: float) -> void:
	delta *= _pantalla._vel_pelea
	var mu = _tm.muros
	if mu.lista.is_empty() and _vivos.is_empty() and _cayendo.is_empty():
		return
	if not _cargar():
		return
	var vistos: Dictionary = {}
	for id in mu.lista:
		var m: Dictionary = mu.lista[id]
		var k: String = _clave(m)
		vistos[k] = true
		if not _vivos.has(k):
			var v: Dictionary = _montar(m, k)
			if v.is_empty():
				continue
			# (14/12) los muros que ALZA esperan al puño (muros_gesto.gd): el polvo sale al brotar, no al ponerlos
			v["espera"] = 0.0 if int(v["tipo"]) == _TMuros.Tipo.MURO else -1.0
			_ver(v, int(v["tipo"]) != _TMuros.Tipo.MURO)
			_vivos[k] = v
			if float(v["espera"]) < 0.0:
				_polvo(v, false)
		_al_dia(_vivos[k], m, delta)
	for k in _vivos.keys():
		if not vistos.has(k):
			_romper(_vivos[k])
			_vivos.erase(k)
	_tick_cayendo(delta)


# Al acabar la pelea: fuera todo, sin esperar.
func olvidar() -> void:
	for k in _vivos:
		_soltar(_vivos[k]["piezas"])
	_vivos.clear()
	for c in _cayendo:
		_soltar(c["piezas"])
	_cayendo.clear()


# ------------------------------------------------------------------ MONTAR
func _montar(m: Dictionary, k: String) -> Dictionary:
	var arena: Node = _tm._arena()
	if arena == null:
		return {}
	var a: Vector2 = m["a"]
	var b: Vector2 = m["b"]
	var largo: float = maxf(a.distance_to(b), 1.0)
	var dir: Vector2 = (b - a) / largo
	var tipo: int = int(m["tipo"])
	var giro8: int = posmod(roundi(dir.angle() / (PI / 8.0)), 8)
	var giro16: int = posmod(roundi(dir.angle() / (PI / 8.0)), 16)
	var semilla: int = absi(hash(k))
	var piezas: Array = []
	match tipo:
		_TMuros.Tipo.MURO:
			var n: int = maxi(1, ceili(largo / float(_info.get("tramo_px", 32.0))))
			for i in n:
				var v: int = (semilla + i) % int(_info.get("variantes", 3))
				piezas.append(_pieza(arena, ["alto_%d_" % 0, "_%d_%d" % [v, giro8]], a + dir * largo * (i + 0.5) / n))
		_TMuros.Tipo.LOSA:
			var n2: int = maxi(1, ceili(largo / float(_info.get("losa_px", 14.0))))
			for i in n2:
				piezas.append(_pieza(arena, ["losa", "_%d" % giro16], a + dir * largo * (i + 0.5) / n2))
		_TMuros.Tipo.PARA:
			piezas.append(_pieza(arena, ["para_%d" % 0, "_%d" % giro16], (a + b) * 0.5))
		_TMuros.Tipo.PINCHOS:
			piezas.append(_pieza(arena, ["pinchos", ""], a))
	piezas = piezas.filter(func(p): return not p.is_empty())
	if piezas.is_empty():
		return {}
	return {"piezas": piezas, "t": 0.0, "tipo": tipo, "estado": 0, "ent": m.get("entidad")}


# Una pieza: su nombre es prefijo + estado + sufijo (el estado se cambia luego sin rehacerla).
func _pieza(arena: Node, nombre: Array, centro: Vector2) -> Dictionary:
	var completo: String = _nombre(nombre, 0)
	var d: Array = (_info["piezas"] as Dictionary).get(completo, [])
	if d.is_empty():
		return {}
	var at := AtlasTexture.new()
	at.atlas = _tex
	at.region = Rect2(d[0], d[1], d[2], d[3])
	var tam := Vector2i(roundi(float(d[2]) * CELDA), roundi(float(d[3]) * CELDA))
	var p: PiezaPueblo = PiezaPueblo.crear_textura("muro", at, tam, 0, 0.0)
	var spr: Sprite2D = p.get_child(0)
	spr.scale = Vector2(CELDA, CELDA)
	var ancla := Vector2(float(d[4]), float(d[5])) * CELDA
	p.margen_suelo = float(tam.y) - ancla.y   # entra en el orden por su suelo (el centro de lo que pisa)
	p.position = centro - ancla
	arena.add_child(p)
	return {"nodo": p, "spr": spr, "at": at, "nombre": nombre, "alto": float(tam.y), "suelo": centro}


# Los nombres del atlas: "alto_<estado>_<v>_<giro>", "losa_<giro>", "para_<fase>_<giro>".
static func _nombre(nombre: Array, estado: int) -> String:
	var pre: String = nombre[0]
	if pre.begins_with("alto_"):
		return "alto_%d%s" % [estado, nombre[1]]
	if pre.begins_with("para_"):
		return "para_%d%s" % [estado, nombre[1]]
	return pre + String(nombre[1])


func _poner_estado(v: Dictionary, estado: int) -> void:
	if int(v["estado"]) == estado:
		return
	v["estado"] = estado
	for pz in v["piezas"]:
		var d: Array = (_info["piezas"] as Dictionary).get(_nombre(pz["nombre"], estado), [])
		if d.is_empty():
			continue
		(pz["at"] as AtlasTexture).region = Rect2(d[0], d[1], d[2], d[3])
		# el ancla puede cambiar de un estado a otro (el roto es mas bajo): se recoloca por el suelo
		var p: PiezaPueblo = pz["nodo"]
		var suelo: Vector2 = p.position + Vector2(0.0, float(pz["alto"]) - p.margen_suelo)
		var dd: Array = (_info["piezas"] as Dictionary).get(_nombre(pz["nombre"], 0), d)
		var x_ancla: float = float(dd[4]) * CELDA
		var ancla := Vector2(float(d[4]), float(d[5])) * CELDA
		p.position = Vector2(p.position.x + x_ancla - ancla.x, suelo.y - ancla.y)
		pz["alto"] = float(d[3]) * CELDA
		p.margen_suelo = float(d[3]) * CELDA - ancla.y


# ------------------------------------------------------------------ CADA FOTOGRAMA
func _al_dia(v: Dictionary, m: Dictionary, delta: float) -> void:
	if float(v["espera"]) >= 0.0:
		v["espera"] = float(v["espera"]) + delta
		if _Gesto.espera(_pantalla, _tm, float(v["espera"])):
			return
		v["espera"] = -1.0
		_ver(v, true)
		_polvo(v, false)
	v["t"] = float(v["t"]) + delta
	var k: float = clampf(float(v["t"]) / T_SUBE, 0.0, 1.0)
	# sale rapido, se pasa un pelo de su alto y se asienta (back-out)
	var e: float = 1.0 + (REBOTE + 1.0) * pow(k - 1.0, 3.0) + REBOTE * pow(k - 1.0, 2.0)
	var tiembla: float = sin(float(v["t"]) * 55.0) * TIEMBLA * (1.0 - k)
	# CRECE DESDE LOS PIES y oscuro (sale del suelo): se aplasta el dibujo contra su base
	for pz in v["piezas"]:
		var spr: Sprite2D = pz["spr"]
		var alto: float = float(pz["alto"])
		var ky: float = lerpf(APLASTADO, 1.0, e)
		spr.scale = Vector2(CELDA, CELDA * ky)
		spr.position = Vector2(tiembla, alto * (1.0 - ky))
		spr.modulate = OSCURO.lerp(Color.WHITE, clampf(e, 0.0, 1.0))
	# EL ESTADO: el Muro que para brota y luego esta entero; el trozo con poca vida, agrietado
	if int(v["tipo"]) == _TMuros.Tipo.PARA:
		_poner_estado(v, 0 if k < 1.0 else 1)
	elif int(v["tipo"]) == _TMuros.Tipo.MURO:
		var ent: Combatant = m.get("entidad")
		var est: int = 0
		if ent != null and ent.max_hp > 0.0 and ent.current_hp / ent.max_hp < AGRIETADO_BAJO:
			est = 1
		_poner_estado(v, est)


func _ver(v: Dictionary, si: bool) -> void:
	for pz in v["piezas"]:
		(pz["spr"] as Sprite2D).visible = si


# Se va: ROTO (el muro y el Muro que para tienen su dibujo roto) y se desvanece.
func _romper(v: Dictionary) -> void:
	_ver(v, true)
	if int(v["tipo"]) == _TMuros.Tipo.MURO or int(v["tipo"]) == _TMuros.Tipo.PARA:
		_poner_estado(v, 2)
	for pz in v["piezas"]:
		(pz["spr"] as Sprite2D).scale = Vector2(CELDA, CELDA)
		(pz["spr"] as Sprite2D).position = Vector2.ZERO
	_cayendo.append({"piezas": v["piezas"], "t": 0.0})
	_polvo(v, true)


# El polvo y las piedras (muros_polvo.gd) en la base de cada pieza: al brotar y al romperse.
func _polvo(v: Dictionary, rompe: bool) -> void:
	var puntos: Array = []
	for pz in v["piezas"]:
		puntos.append(pz["suelo"])
	_Polvo.lanzar(_tm._arena(), puntos, float(FUERZA_POLVO.get(int(v["tipo"]), 0.6)), rompe, _pantalla._vel_pelea)


func _tick_cayendo(delta: float) -> void:
	for i in range(_cayendo.size() - 1, -1, -1):
		var c: Dictionary = _cayendo[i]
		c["t"] = float(c["t"]) + delta
		var k: float = clampf(float(c["t"]) / T_CAE, 0.0, 1.0)
		for pz in c["piezas"]:
			if is_instance_valid(pz["nodo"]):
				(pz["spr"] as Sprite2D).modulate.a = 1.0 - k * k
		if k >= 1.0:
			_soltar(c["piezas"])
			_cayendo.remove_at(i)


static func _soltar(piezas: Array) -> void:
	for pz in piezas:
		if is_instance_valid(pz["nodo"]):
			(pz["nodo"] as Node).queue_free()

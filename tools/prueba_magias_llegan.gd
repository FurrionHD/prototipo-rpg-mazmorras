# PRUEBA (13/12, el jefe: "mira con las otras si ya funcionan bien de base" para los jugadores): TODAS LAS MAGIAS CON TODOS SUS
# NODOS, ¿LO QUE SE VE LLEGA AL JUGADOR? La pelea la lleva la sala, que no pinta; el jugador ve lo que le llega por la red.
# Por cada magia, sin nodos y con cada nodo (y los que le hacen falta), se suelta en una pelea de verdad y se mira:
#   1) cada golpe o dibujo que se apunta en la cola de la sala va tambien en el paquete, y el paquete, leido como lo lee el
#      jugador, vuelve a sacar los mismos (mismo numero, mismo estilo, mismo elemento);
#   2) cada zona del suelo lleva su huella en la lista que se reparte;
#   3) no nace ningun dibujo a pelo en la arena al resolver (antes de que corra la cola: solo lo veria la sala);
#   4) lo que pasa al empezar el turno del jugador o del enemigo, igual, y la cola no se queda parada.
#   SOLO=tormenta -> solo esa
#   godot --headless --path . res://tools/prueba_magias_llegan.tscn
extends "res://tools/arbol_magia_comun.gd"

const CARPETA := "res://resources/spells/"
var _ir
var _visto: Dictionary = {}   # fallos ya dichos


func _mal_de(que: String) -> void:
	if not _visto.has(que):
		_visto[que] = true
		_ver(false, que)


# El nodo y los que hay que tener antes (por el primero de sus padres).
func _camino(sp: SpellData, id: String) -> Array:
	var por_id: Dictionary = {}
	for n in sp.arbol:
		por_id[String(n.id)] = n
	var out: Array = []
	var cur: String = id
	while cur != "" and por_id.has(cur) and not out.has(cur):
		out.push_front(cur)
		var padres: Array = Array(por_id[cur].padres) if "padres" in por_id[cur] else []
		cur = String(padres[0]) if not padres.is_empty() else ""
	return out


func _firma(ev: Dictionary) -> Array:
	return [int(ev.get("estilo", -1)), int(ev.get("elem", -1)), bool(ev.get("solo_dibujo", false))]


func _hijos() -> Array:
	return t._arena().get_children()


# Lo apuntado en la cola y el paquete, cotejados. 'que' = de quien se habla.
func _cotejar(que: String, hijos: Array) -> void:
	for n in _hijos():
		if not hijos.has(n) and not String(n.name).begins_with("Zona") and not _es_zona(n):
			var s: Script = n.get_script()
			_mal_de("%s: nace un dibujo a pelo en la sala (%s %s)" % [que, n.get_class(), s.resource_path.get_file() if s != null else ""])
	for clave in t._charcos:
		var f = t._charcos[clave]["f"]
		var c_f: Vector2 = f.centro if f.tipo != CombatFormas.Tipo.LINEA else f.origen
		var cod: int = t.huellas_red._cod(t._charcos[clave]["dueno"]) * t.charcos.CLASES_HUELLA + int(t._charcos[clave]["clase"])
		var h = t.huellas_red._huellas_red.get(cod)
		if h == null or (Vector2(h[3], h[4]).distance_to(c_f) > 3.0 and Vector2(h[5], h[6]).distance_to(c_f) > 3.0):
			_mal_de("%s: la zona %s no viaja" % [que, str(clave)])
	var sala_ev: Array = combat._fx._cola.map(_firma)
	var pak: PackedInt32Array = _ir._impactos_red.duplicate()
	_ir._impactos_red = PackedInt32Array()
	_ir._ult_anim_red.clear()
	_ir._ult_tanda_red = -1
	if sala_ev.size() >= combat._fx.MAX_EVENTOS:
		print("  OJO %s: llena la cola (%d)" % [que, sala_ev.size()])
	var salio: bool = combat._fx.ocupada() and pak.is_empty()
	combat._fx.cancelar()
	# Como lo lee el jugador.
	combat._espejo = true
	_lee(pak)
	combat._espejo = false
	var jug_ev: Array = _leidos
	if salio:
		return   # la accion ya solto la cola (y su paquete) ella misma
	if sala_ev != jug_ev:
		_mal_de("%s: la sala apunta %d y al jugador le llegan %d" % [que, sala_ev.size(), jug_ev.size()])
	combat._fx.cancelar()


var _leidos: Array = []

func _lee(pak: PackedInt32Array) -> void:
	_leidos = []
	if pak.is_empty():
		return
	# (_aplicar_impactos_ya arranca la cola al final: los eventos siguen en ella)
	_ir._aplicar_impactos_ya(pak)
	_leidos = combat._fx._cola.map(_firma)


func _es_zona(n: Node) -> bool:
	for v in t.charcos_vista._charco_vis.values():   # (lo pinta cada pantalla al llegarle su huella)
		if is_same(v, n) or (v is Array and n in v):
			return true
	return n is PiezaPixel and n.get("_seca_t") != null   # una zona de antes, secandose


func _quieto() -> void:
	combat._fx.cancelar()
	for clave in t._charcos.keys():
		t._charcos.erase(clave)
		t.charcos_vista._secar_charco_vis(clave)
	t.huellas_red._huellas_red.clear()
	_ir._impactos_red = PackedInt32Array()
	for c in enes + [quien]:
		c.statuses.clear()
		c.ctrl_cargas.clear()
		c.max_hp = 999999.0
		c.current_hp = c.max_hp
		c.imbue_usos = 0


func _correr() -> void:
	if not await _abrir("prueba_magias_llegan", 4):
		_fin()
		return
	_ir = combat.espejo.impactos_red
	var desde: Vector2 = centro + Vector2(-140, 0)
	var punto: Vector2 = desde + Vector2(120, 0)
	_colocar(quien, desde)
	_colocar(enes[0], punto)
	_colocar(enes[1], punto + Vector2(34, 0))
	_colocar(enes[2], punto + Vector2(-10, 34))
	_colocar(enes[3], punto + Vector2(60, 30))
	await _esperar(3)
	var solo: String = OS.get_environment("SOLO")
	var red_antes: bool = Net.activo
	for arch in DirAccess.get_files_at(CARPETA):
		var nombre: String = arch.trim_suffix(".remap")
		if not nombre.ends_with(".tres") or (solo != "" and not nombre.begins_with(solo)):
			continue
		var base: SpellData = load(CARPETA + nombre)
		var casos: Array = [[]]
		for n in base.arbol:
			if not String(n.id).begins_with("linea_"):
				casos.append(_camino(base, String(n.id)))
		for ids in casos:
			var sp: SpellData = _montar(CARPETA + nombre, ids)
			var que: String = "%s [%s]" % [nombre.trim_suffix(".tres"), ids.back() if not ids.is_empty() else "base"]
			_quieto()
			combat._player = quien
			combat._cast_aliado = quien
			combat._casteos[quien] = {"spell": sp, "idx": sp.longitud(), "punto": punto}
			Net.activo = true
			var hijos: Array = _hijos()
			combat.magia._resolver_hechizo(sp, enes[0] if sp.tipo in [SpellData.TipoEfecto.ATAQUE] else enes[0])
			combat._casteos.erase(quien)
			Net.activo = false
			_cotejar(que, hijos)
			for turno in 2:
				hijos = _hijos()
				Net.activo = true
				var nm = combat.magia.nodos_magia
				nm.luz.zona_empezar_turno(quien)
				nm.fortaleza.empieza_turno(quien)
				for mod in [nm.poco, nm.mar, nm.estallido, nm.voragine]:
					mod.empieza_turno(quien)
				Net.activo = false
				if not combat._fx._cola.is_empty() and not combat._fx.ocupada():
					_mal_de("%s: en tu turno, la cola se queda parada" % que)
				# lo que arranco solo, ya se solto: el paquete se fue por la red. Aqui solo lo de los enemigos.
				combat._fx.cancelar()
				_ir._impactos_red = PackedInt32Array()
				Net.activo = true
				for e in enes:
					t.charcos.charcos_turno_enemigo(e)
				Net.activo = false
				_cotejar(que + " en su turno", _hijos())
		await _esperar(1)
		print("  hecha %s (%d casos)" % [nombre, casos.size()])
	Net.activo = red_antes
	_ver(true, "todas las magias miradas")
	_fin()

# ============================================================
# CORRER LA TANDA: correr, roles, errores, seguidas, marcas, apagar scripts, tamaños, lo que crece y auditar
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/simulador_peleas.gd")

var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


const CABECERA := "R|tanda|reglas|piso|grupo|escenario|arma|enemigo|mutacion|jefe|n_enem|t|gana|turnos_yo|turnos_el|vida_perdida|caidos|mp_gastado|dano_por_turno|dano_recibido_por_turno_suyo|segundos|acciones|fotogramas|ms_por_fotograma|pelea|ciclos|dano_por_ciclo|estados_en_enemigos|estados_en_los_tuyos|n_seguida|repetir|vel_ref_piso|vel_ciclo|emboscada"
# Una linea POR PERSONAJE de los tuyos en cada pelea (lo pidio: "daños de cada uno, cuanto tanquean con cada armadura, el
# dps medio, cuanto hace cada arma en su turno, si alguno se queda sin energia demasiado rapido"):
const CABECERA_P := "P|tanda|reglas|pelea|piso|grupo|escenario|n_enem|gana|rol|arma|armadura|vida_max|defensa|def_magica|mitig_fisica|mitig_magica|dano_hecho|dano_recibido|turnos|dano_por_turno|recibido_por_turno_enemigo|cayo|energia_media_al_empezar_turno|turnos_sin_energia|primer_turno_sin_energia|mp_gastado|turnos_sin_mana|primer_turno_sin_mana|pociones|acciones|nivel|tier|mejoras|fue/res/agi/des/mag/vol|ataque|velocidad|max_mp|max_energia|red_armadura|red_armadura_magica|ciclos|dano_por_ciclo|turnos_por_ciclo|recibido_por_ciclo|dano_por_elemento|habilidades_puestas|equipo|objetivos_por_accion|principal_resto_por_accion|elemento_por_accion|medio_por_pillado|mejor_golpe_por_accion|enemigo_por_accion"
# Y una POR ENEMIGO (crias y refuerzos incluidos):
const CABECERA_E := "E|tanda|reglas|pelea|piso|grupo|escenario|n_enem|gana|enemigo|mutacion|jefe|vida_max|ataque|defensa|def_magica|velocidad|dano_hecho|dano_recibido|turnos|dano_por_turno|muere|t|fue/res/agi/des/mag/vol|ataque_magico|red_armadura|ciclos|dano_por_ciclo|turnos_por_ciclo"
const GRUPOS := {
	"solo_guerrero": ["guerrero"],
	"solo_mago": ["mago"],
	"duo": ["tanque", "mago"],
	# (24/11, el jefe) PARA EL OPORTUNISTA: su seguimiento solo entra cuando OTRO de los tuyos golpea; el tanque va pegando
	# y el guerrero (el del arma de la tanda) entra detras. Su daño se lee en <tanda>_personajes.csv, rol guerrero.
	"pareja": ["guerrero", "tanque"],
	"trio": ["tanque", "guerrero", "mago"],
	"cuatro": ["tanque", "guerrero", "arquero", "mago"],
}
# LA MAZMORRA SEGUIDA (19/11): peleas del piso una tras otra sin volver al pueblo: la vida, el mana y las pociones se
# arrastran (el aguante no: se repone andando entre una y otra); el que cae se levanta con 1 si el grupo gana, como en el
# juego. Se para al caer el grupo o a las SEGUIDA_MAX. La bolsa de la bajada: dos de vida por cabeza y dos de mana por mago.
const SEGUIDA_MAX := 12
var _veces := 1
var _desde := 0        # 'desde=K': empieza en su caso K (lo relanza simulador.py tras un tope de memoria o una caida)
var _tope_mb := 0.0
var _caer_en := 0      # 'caer_en=N' (PRUEBA del relevo): el Godot se estrella a proposito tras N peleas, solo en su primera vida    # 'tope_mb=N': pasada esa memoria (estatica, MB) se sale al acabar el caso
var _trozos := 1
var _vel_enemigos := "relativa"


func _correr() -> void:
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if ref is SaveData:
		Game.partidas.importar_partida(ref)
	Game.party = [Game.grupo.lider()]
	Game.lider_idx = 0
	_sim.sala = preload("res://tools/prueba_sala_propia.gd").new()
	_sim.add_child(_sim.sala)
	var casos: Array = _sim.casos_sim._casos()
	var mios: Array = []
	for i in casos.size():
		if i % _trozos == _sim.pelea_sim._trozo:
			mios.append(casos[i])
	_sim.pelea_sim._n_pelea = _desde * 10000   # al relanzar desde un caso, ids de pelea que no repiten los de antes (las P y E van por el)
	print("[sim] %d casos (de %d) x %d veces" % [mios.size(), casos.size(), _veces])
	if OS.get_cmdline_user_args().has("contar"):
		# simulador.py --contar: solo cuantas peleas saldrian (para calcular cuanto tarda una tanda), sin jugar ninguna
		print("[sim] CONTAR %d" % (casos.size() * _veces))
		return
	print(CABECERA)
	print(CABECERA_P)
	print(CABECERA_E)
	print("S|tanda|reglas|piso|grupo|arma|peleas_ganadas|como_acaba|pociones_que_quedan|vida_al_acabar")
	var montado: String = ""
	var arrancada := false
	for j in mios.size():
		if j < _desde:
			continue
		if j > _desde and _tope_mb > 0 and OS.get_static_memory_usage() / 1048576.0 > _tope_mb:
			# TOPE DE MEMORIA (19/11): la memoria se va calentando (poses, hojas de cada color...) y en tandas de horas un
			# Godot pasaba del GB. Se sale limpio y simulador.py lo relanza desde aqui.
			print("[sim] SALGO POR MEMORIA %d (%.0f MB)" % [j, OS.get_static_memory_usage() / 1048576.0])
			return
		var caso: Array = mios[j]
		var clave: String = "%d|%s|%s" % [caso[0], caso[1], caso[7]]
		if clave != montado:
			# Otro piso u otro grupo: los personajes nuevos y la arena otra vez (el jugador trae a sus compañeros al entrar).
			var roles: Array = GRUPOS[caso[1]]
			var pjs: Array = []
			for r in roles:
				pjs.append(_sim.personaje_sim._personaje(caso[0], r, roles.size() > 1, caso[7]))
			Game.party.assign(pjs)
			Game.lider_idx = 0
			Game.reloj_pisos.arena_piso_juego = _sim.casos_sim._piso_local(caso[0])
			StatsMath.tier_forzado = int(ceil(float(caso[0]) / 6.0)) if StatsMath.reglas_nuevas else -1
			var ok: bool = await _sim.sala.remontar(Game.reloj_pisos.PISO_ARENA) if arrancada \
				else await _sim.sala.arrancar("simulador_peleas_%d" % _sim.pelea_sim._trozo, Game.reloj_pisos.PISO_ARENA, 424242, false)
			arrancada = true
			if not ok:
				print("[sim] MAL: no se monta la arena del piso %d" % caso[0])
				return
			montado = clave
		# EL NIVEL DE LOS ENEMIGOS (reglas nuevas): lo bakea el juego al nacer cada uno (EnemyData.crear_combatant), tambien a
		# las crias y refuerzos de mitad de pelea. El muñeco, sin nivel (como antes).
		StatsMath.nivel_enemigos = 1 if String(caso[2]) in Mod._TPeleaSim.ESC_MUNECO else _sim.casos_sim._nivel_enemigo(caso[0])
		StatsMath.vel_enemigos_factor = _sim.casos_sim._vel_ref(caso[0]) / _sim.casos_sim._vel_ref(_sim.casos_sim._piso_local(caso[0])) \
			if _vel_enemigos == "relativa" and StatsMath.nivel_enemigos > 1 else 0.0
		for _v in _veces:
			if String(caso[2]) == "seguida":
				await _seguida(caso)
				continue
			var r: String = await _sim.pelea_sim._pelea(caso)
			print(r)
			for l in _sim.pelea_sim._lineas_extra:
				print(l)
			_sim.pelea_sim._lineas_extra.clear()
			if _caer_en > 0 and _desde == 0 and _sim.pelea_sim._n_pelea >= _caer_en:
				OS.crash("caer_en: caida de prueba para el relevo de simulador.py")   # solo en su primera vida
		print("[sim] CASO_HECHO %d" % j)   # por donde va: si el Godot se cae, simulador.py sigue desde el siguiente


func _rol(c: Combatant) -> String:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	return String(pj.get_meta("rol", "guerrero")) if pj != null else "guerrero"


func _linea_error(caso: Array, que: String) -> String:
	return "R|%s|%s|%d|%s|%s|%s|%s|-|0|0|0|%s" % [_sim.pelea_sim._tanda, _sim.pelea_sim._reglas, caso[0], caso[1], caso[2], caso[7] if caso[7] != "" else "-",
		caso[3].enemy_name if caso[3] != null else "-", que]


# Una bajada entera: peleas hasta caer (o SEGUIDA_MAX). Cada pelea sale como las demas (escenario "seguida", con su numero
# en 'n_seguida'), y al final una linea S con cuantas aguanto y como acabo.
func _seguida(caso: Array) -> void:
	for p in Game.party:
		_sim.personaje_sim._reponer(p)
	Game.en_pelea.ability_cooldowns_persist.clear()
	_sim.personaje_sim._llenar_bolsa(caso[0], true)   # la bolsa de la bajada (dos y dos)
	var ganadas: int = 0
	var final: String = "TOPE"
	for k in SEGUIDA_MAX:
		_sim.pelea_sim._n_seguida = k + 1
		var r: String = await _sim.pelea_sim._pelea(caso, false)
		print(r)
		for l in _sim.pelea_sim._lineas_extra:
			print(l)
		_sim.pelea_sim._lineas_extra.clear()
		var cols: PackedStringArray = r.split("|")   # [12] = gana (ver CABECERA)
		if cols.size() > 12 and cols[12] == "GANA":
			ganadas += 1
		else:
			final = cols[12] if cols.size() > 12 else "ERROR"
			break
	var vida: Array = []
	for p in Game.party:
		vida.append("%s:%.0f" % [String(p.get_meta("rol", "?")), maxf(0.0, p.current_hp)])
	print("S|%s|%s|%d|%s|%s|%d|%s|%d|%s" % [_sim.pelea_sim._tanda, _sim.pelea_sim._reglas, caso[0], caso[1], caso[7] if caso[7] != "" else "-", ganadas, final,
		Game.consumo.consumibles_total(), ",".join(vida)])
	_sim.pelea_sim._n_seguida = 0
var _crono_t := 0

func _marca(tramo: String) -> void:
	var ahora: int = Time.get_ticks_usec()
	if _crono_t > 0:
		_sim._crono[tramo] = float(_sim._crono.get(tramo, 0.0)) + (ahora - _crono_t) / 1000.0
	_crono_t = ahora

func _apagar_scripts() -> void:
	for nd in _sim.get_tree().root.find_children("*", "", true, false):
		var sc = nd.get_script()
		if sc != null and _sim.pelea_sim._apagar.has(sc.resource_path.get_file()):
			nd.set_process(false)
			nd.set_physics_process(false)


# LO QUE CRECE (auditar=1, cada 20 peleas): el tamaño de cada array/diccionario de los autoloads y de las variables estaticas
# de los scripts cargados, y los que han crecido desde la vez anterior. Para cazar fugas de memoria.
var _tam_antes: Dictionary = {}
var _estaticas: Array = []
var _claves_dibujo: Dictionary = {}

# Cuantas ENTRADAS (no bytes: lo que se queda con objetos ocupa poco en bytes); en los diccionarios, tambien las de dentro.
func _tam(v) -> int:
	if v is Dictionary:
		var t: int = v.size()
		for x in v.values():
			if x is Array or x is Dictionary:
				t += x.size()
		return t
	if v is Array:
		return v.size()
	return -1


func _lo_que_crece() -> void:
	var ahora: Dictionary = {}
	for nd in _sim.get_tree().root.find_children("*", "", true, false):
		if nd.get_script() == null:
			continue
		for pr in nd.get_property_list():
			if int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var t: int = _tam(nd.get(pr["name"]))
			if t > 0:
				ahora["%s:%s.%s" % [nd.get_script().resource_path.get_file(), nd.name, pr["name"]]] = t
	# y las static var de todos los scripts (cargados con load: es la misma clase que usa el juego)
	if _estaticas.is_empty():
		var re := RegEx.create_from_string("(?m)^static var ([A-Za-z_0-9]+)")
		var pila: Array = ["res://scripts"]
		while not pila.is_empty():
			var dir: String = pila.pop_back()
			for sub in DirAccess.get_directories_at(dir):
				pila.append(dir + "/" + sub)
			for a in DirAccess.get_files_at(dir):
				if a.ends_with(".gd"):
					for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + a)):
						_estaticas.append([dir + "/" + a, m.get_string(1)])
	for e in _estaticas:
		if not ResourceLoader.has_cached(e[0]):
			continue
		var t2: int = _tam(load(e[0]).get(e[1]))
		if t2 > 0:
			ahora["static %s.%s" % [String(e[0]).get_file(), e[1]]] = t2
	var crecen: Array = []
	for k in ahora:
		var d: int = int(ahora[k]) - int(_tam_antes.get(k, ahora[k]))
		if d > 10:
			crecen.append([k, d, ahora[k]])
	crecen.sort_custom(func(a, b): return a[1] > b[1])
	print("[crece] ", ", ".join(crecen.slice(0, 15).map(func(c): return "%s +%d (%d)" % [c[0], c[1], c[2]])))
	_tam_antes = ahora
	# las texturas NUEVAS de la cache de dibujo del combate: de donde salen (deberian ser siempre las mismas)
	var cd: Dictionary = load("res://scripts/ui/combat_tactico.gd").get("_cache_dibujo")
	var nuevas: Dictionary = {}
	for k in cd:
		if not _claves_dibujo.has(k):
			var o = instance_from_id(int(k))
			var q: String = "libre"
			if o is AtlasTexture:
				var at: Texture2D = (o as AtlasTexture).atlas
				q = "Atlas de %s %s" % [at.get_class() if at != null else "?", at.resource_path if at != null and at.resource_path != "" else ("%dx%d" % [at.get_width(), at.get_height()] if at != null else "")]
			elif o is Texture2D:
				q = "%s %s %dx%d" % [o.get_class(), (o as Texture2D).resource_path, (o as Texture2D).get_width(), (o as Texture2D).get_height()]
			nuevas[q] = int(nuevas.get(q, 0)) + 1
	_claves_dibujo = cd.duplicate()
	print("[crece] texturas nuevas en _cache_dibujo: ", nuevas)

func _auditar_proceso() -> void:
	var cuenta: Dictionary = {}
	for nd in _sim.get_tree().root.find_children("*", "", true, false):
		if nd.is_processing() or nd.is_physics_processing():
			var sc = nd.get_script()
			var k: String = nd.get_class() + (":" + sc.resource_path.get_file() if sc != null else "") + (" P" if nd.is_processing() else "") + (" F" if nd.is_physics_processing() else "")
			cuenta[k] = int(cuenta.get(k, 0)) + 1
	var ks: Array = cuenta.keys()
	ks.sort_custom(func(a, b): return int(cuenta[a]) > int(cuenta[b]))
	print("[auditar] ", ", ".join(ks.map(func(k): return "%s x%d" % [k, cuenta[k]])))

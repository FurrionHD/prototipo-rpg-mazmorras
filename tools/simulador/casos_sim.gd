# ============================================================
# LOS CASOS: nivel y piso del enemigo, velocidades, enemigos de la tabla, casos, combinaciones, corros y manadas
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/simulador_peleas.gd")

var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


const PISOS_NIVEL := 12


const JEFES := {6: "res://scenes/actors/enemy/rey_slime.tres", 12: "res://scenes/actors/enemy/guardian_rango.tres"}
const TABLA_PISO := "res://resources/spawns/piso_comun.tres"
var _pisos: Array = []
var _grupos: Array = ["solo_guerrero", "solo_mago"]
var _escenarios: Array = ["uno"]
var _solo := ""
var _arma := "mandobles"
var _armas: Array = []
var _magias: Array = []
var _armaduras: Array = []
# LOS SETS DE HABILIDADES (19/11, lo pidio: "solo tenemos 4 huecos y hay armas con 6, y con escudo se juntan"): 'sets=todos'
# prueba CADA combinacion de 4 de las que puede llevar ese equipo (las del arma, las de la otra mano y las del escudo). Se
# apunta como 'arma@armadura#hab1;hab2;hab3;hab4'. Sin esto, las 4 primeras (el autorrelleno del juego).
var _sets_todos := false
var _sin_mutantes := false
var _sin_jefes := false
var _solo_mut := ""


func _nivel_enemigo(piso: int) -> int:
	return 1 + (piso - 1) / PISOS_NIVEL if StatsMath.reglas_nuevas else 1


func _piso_local(piso: int) -> int:
	return piso - PISOS_NIVEL * (_nivel_enemigo(piso) - 1)


# LA VELOCIDAD DE REFERENCIA DE CADA PISO (19/11, su idea): la del PERSONAJE MEDIO de ese piso (ver _vel_ref). Sirve
# para dos cosas:
#   - EL CICLO DE CADA NIVEL (ver _vel_ciclo): 2 turnos con la de su primer piso (5 en el 1-12, ~15 en el 13-24, ~41 en el
#     25-36), y asi el daño y los turnos por ciclo se comparan entre pisos.
#   - LA VELOCIDAD DE LOS ENEMIGOS CON NIVEL ("relativa"): la de su piso local x (la de referencia de este piso / la de su
#     piso local): conserva lo rapido o lento que era frente a los personajes de su piso de origen. 'vel_enemigos=bakeada'
#     la bakea como el resto (se dispara: la rata del 25 a 148).
var _vel_ref_cache: Dictionary = {}

# (19/11, corregido) EL PERSONAJE MEDIO, no el mas agil: la media de la velocidad de los cuatro roles de referencia (tanque,
# guerrero, arquero y mago) con su arma, en ese piso. Con el guerrero agil solo, bakear la Agilidad con la multiplicativa le
# llevaba a 387 en el 36 frente a los ~79 del grupo de verdad, y los enemigos iban al ritmo del mas rapido posible.
# EL CICLO VA POR NIVEL (19/11, su indicacion: "del 1 al 12 un ciclo son dos turnos de 5; del 13 al 24, de ~15; del 25 al
# 36, de lo que salga"): la velocidad del personaje medio AL EMPEZAR el nivel (pisos 1, 13, 25...); en el nivel 1, 5 justo.
func _vel_ciclo(piso: int) -> float:
	var nivel: int = 1 + (piso - 1) / PISOS_NIVEL
	return 5.0 if nivel == 1 else _vel_ref(PISOS_NIVEL * (nivel - 1) + 1)


func _vel_ref(piso: int) -> float:
	if not _vel_ref_cache.has(piso):
		var suma: float = 0.0
		for rol in ["tanque", "guerrero", "arquero", "mago"]:
			var c: Combatant = Game.ficha.crear_player_combatant(_sim.personaje_sim._personaje(piso, rol, rol != "guerrero", "mandobles" if rol == "guerrero" else ""))
			suma += c.spd()
		_vel_ref_cache[piso] = maxf(0.1, suma / 4.0)
	return float(_vel_ref_cache[piso])


# (El bakeo de los enemigos con nivel lo hace ya el juego: EnemyData._bakear_nivel, ver StatsMath.nivel_enemigos.)


# ------------------------------------------------------------
#  LOS CASOS: [piso, grupo, escenario, enemigo (EnemyData o null), mutacion, mutante, jefe]
# ------------------------------------------------------------
# LOS ENEMIGOS QUE SALEN DE VERDAD EN ESE PISO (19/11): los que la tabla del piso (piso_comun y sus familias) tiene
# disponibles alli, como los elige el juego (SpawnTable.disponibles). Antes se suponian rangos a mano (piso_min + 3 cuando
# no habia piso_max) y se colaban o faltaban bichos.
func _enemigos_de(piso: int) -> Array:
	var out: Array = []
	_recoger_de_tabla(load(TABLA_PISO), piso, out, 0)
	return out


func _recoger_de_tabla(tabla, piso: int, out: Array, hondo: int) -> void:
	if tabla == null or hondo > 6:
		return
	for en in tabla.disponibles(piso):
		if en.es_familia():
			_recoger_de_tabla(en.tabla, piso, out, hondo + 1)
		elif en.enemy_data != null and not out.has(en.enemy_data):
			out.append(en.enemy_data)


func _pasa_solo(ed: EnemyData) -> bool:
	if _sim.pelea_sim._semilla_fija >= 0 and _solo != "" and ed != null:
		return ed.resource_path.get_file().get_basename() == _solo
	return _solo == "" or ed == null or Array(_solo.split(",")).any(func(q): return String(ed.resource_path.get_file().get_basename()).contains(q))


func _casos() -> Array:
	var base: Array = _casos_base()
	if _solo_mut != "":
		base = base.filter(func(c): return String(c[4]) == _solo_mut or (_solo_mut == "mutante" and c[5] and c[4] == &""))
	var armas: Array = _armas if not _armas.is_empty() else [_arma]
	if not _armaduras.is_empty():
		var con: Array = []
		for a in armas:
			for ar in _armaduras:
				con.append("%s@%s" % [a, ar])
		armas = con
	if _sets_todos:
		var con_sets: Array = []
		var vistos: Dictionary = {}
		for a in armas:
			var pj: PersonajeData = _sim.personaje_sim._personaje(1, "guerrero", false, a)
			var pool: Array = Game.saber.pool_habilidades(pj)
			var nombres: Array = pool.map(func(ab): return ab.resource_path.get_file().get_basename())
			for combo in _combinaciones(nombres, mini(4, nombres.size())):
				var clave: String = "%s#%s" % [a, ";".join(combo)]
				if not vistos.has(clave):
					vistos[clave] = true
					con_sets.append(clave)
		armas = con_sets
		print("[sim] sets de habilidades: %d equipos con sus sets" % armas.size())
	var out: Array = []
	for c in base:
		if (Mod._TCorrerSim.GRUPOS[c[1]] as Array).has("guerrero"):
			for a in armas:
				out.append(c + [a])
		elif not _magias.is_empty() and (Mod._TCorrerSim.GRUPOS[c[1]] as Array).has("mago"):
			for m in _magias:
				out.append(c + ["~" + String(m)])
		else:
			out.append(c + [""])
	return out


# Todas las combinaciones de 'k' elementos de 'lista' (en su orden).
static func _combinaciones(lista: Array, k: int) -> Array:
	if k <= 0:
		return [[]]
	if lista.size() < k:
		return []
	var out: Array = []
	for i in lista.size() - k + 1:
		for resto in _combinaciones(lista.slice(i + 1), k - 1):
			out.append([lista[i]] + resto)
	return out


func _casos_base() -> Array:
	var out: Array = []
	for piso in _pisos:
		if piso < 1:
			continue
		for grupo in _grupos:
			if not Mod._TCorrerSim.GRUPOS.has(grupo):
				continue
			for esc in _escenarios:
				var loc: int = _piso_local(piso)
				match esc:
					"uno":
						for ed in _enemigos_de(loc):
							if not _pasa_solo(ed):
								continue
							out.append([piso, grupo, esc, ed, &"", false, false])
							if not _sin_mutantes:
								var muts: Array = (ed.mutaciones as Array).filter(func(m): return m != null)
								if muts.is_empty():
									out.append([piso, grupo, esc, ed, &"", true, false])
								for m in muts:
									out.append([piso, grupo, esc, ed, m.id, true, false])
						if JEFES.has(loc) and not _sin_jefes and _pasa_solo(load(JEFES[loc])):
							out.append([piso, grupo, esc, load(JEFES[loc]), &"", false, true])
					"piso", "seguida":
						out.append([piso, grupo, esc, null, &"", false, false])
					"manada":
						for ed in _enemigos_de(loc):
							if _pasa_solo(ed):
								out.append([piso, grupo, esc, ed, &"", false, false])
					"jefe":
						if JEFES.has(loc) and not _sin_jefes:
							out.append([piso, grupo, esc, load(JEFES[loc]), &"", false, true])
					"jefe_mut":
						# (02/12, el jefe) LOS JEFES MUTANTES: cada mutacion del jefe de ese piso (el Rey tirano, el destronado...)
						if JEFES.has(loc) and not _sin_jefes:
							var ed_j: EnemyData = load(JEFES[loc])
							for m_j in ed_j.mutaciones:
								if m_j != null:
									out.append([piso, grupo, esc, ed_j, m_j.id, true, true])
					"jefe_muneco":
						if JEFES.has(loc):
							out.append([piso, grupo, esc, load(JEFES[loc]), &"", false, true])
					"muneco", "munecos", "munecos_juntos", "muneco_pega":
						for ed in _enemigos_de(loc):
							if _pasa_solo(ed):
								out.append([piso, grupo, esc, ed, &"", false, false])
	return out


# El corro de esta pelea: [[EnemyData, mutacion, mutante, jefe], ...]
func _corro(caso: Array, n_grupo: int) -> Array:
	var piso: int = caso[0]
	match String(caso[2]):
		"uno", "muneco", "muneco_pega", "jefe_muneco", "jefe_mut":
			return [[caso[3], caso[4], caso[5], caso[6]]]
		"munecos", "munecos_juntos":
			var corro_m: Array = []
			for _i in (Mod._TPeleaSim.CORRO_MUNECOS if String(caso[2]) == "munecos" else Mod._TPeleaSim.MUNECOS_JUNTOS).size():
				corro_m.append([caso[3], &"", false, false])
			return corro_m
		"manada":
			var n: int = 3 + randi() % 3
			var out: Array = []
			for _i in n:
				out.append([caso[3], &"", false, false])
			return out
		"piso", "seguida":
			return _corro_del_piso(_piso_local(piso), _tirar_manada(n_grupo))
		"jefe":
			# EL JEFE SOLO (19/11, el: "los jefes seran solo el jefe; si invocan o aparecen enemigos, que sean por ellos"):
			# antes le acompañaba un corro del piso (5 enemigos de media en el 6) y las derrotas salian infladas.
			return [[caso[3], &"", false, true]]
	return []


# El tamaño del corro como lo tira el juego (Enemy.MANADA_POR_GRUPO, segun cuantos vais).
func _tirar_manada(n_grupo: int) -> int:
	var tabla: Array = load("res://scripts/actors/enemy/enemy.gd").MANADA_POR_GRUPO[clampi(n_grupo, 1, 4)]
	var total: int = 0
	for fila in tabla:
		total += int(fila[1])
	var r: int = randi() % maxi(1, total)
	for fila in tabla:
		r -= int(fila[1])
		if r < 0:
			return int(fila[0])
	return int(tabla[0][0])


func _corro_del_piso(piso: int, n: int) -> Array:
	var tabla = load(TABLA_PISO)
	var out: Array = []
	for _i in n:
		var ed: EnemyData = tabla.elegir(piso)
		if ed == null:
			continue
		var mut: bool = false
		var id: StringName = &""
		if not _sin_mutantes and randf() < EnemyData.MUTANTE_PROB:
			mut = true
			var de1: Array = (ed.mutaciones as Array).filter(func(m): return m != null and m.grado == 1)
			if not de1.is_empty():
				id = de1[randi() % de1.size()].id
		out.append([ed, id, mut, false])
	return out

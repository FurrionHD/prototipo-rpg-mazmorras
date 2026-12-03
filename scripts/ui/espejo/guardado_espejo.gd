# ============================================================
# GUARDAR Y RETOMAR: estado para guardar, retomar, dueño y de quien es el turno
# (tema de combat_espejo.gd: combat.espejo.guardado_espejo; llega a el por _esp)
# ============================================================
extends RefCounted

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# REVISION del roster: sube con cada ALTA de combatiente (un refuerzo enemigo, un aliado que se
# une, una invocacion). Viaja en la instantanea para que un espejo sepa si se ha perdido un alta:
# si la revision no le cuadra, pide el roster entero y se recompone (ver aplicar_roster).
var _rev: int = 0
var _log_enviadas: int = 0       # ANFITRION: frases que ya salieron en alguna instantanea


# LA PELEA PARA GUARDARLA (fase 6 de la BD): la de un jugador, entera, para seguirla al volver a cargar
# la partida: lo volatil de cada uno, que retomar() le vuelca encima a la pelea rehecha, con TODOS los aliados (son
# mios) y los enemigos marcados con "id_pelea", que su entrada en memoria_pisos lleva consigo: es lo que
# los reconoce al reconstruir el piso.
# EN LA SALA (etapa 3, paso 7) hay varias peleas por piso y las guardadas esperan a su dueño: cada una marca a los suyos
# a partir de su 'base' (la marca es base + hueco) y solo borra las de su tramo. Con base 0 (solo), todas.
# Cada aliado lleva su "dueno" (el peer que lo maneja; 0 = de esta maquina).
func estado_para_guardar(base: int = 0) -> Dictionary:
	for n in PisoVivo.nodos_de(_pantalla, &"enemy"):
		if is_instance_valid(n) and n.has_meta("id_pelea") 				and (base == 0 or (int(n.get_meta("id_pelea")) >= base and int(n.get_meta("id_pelea")) < base + 10)):
			n.remove_meta("id_pelea")   # de una pelea anterior: no puede confundirse con los de esta
	var als: Array = []
	for c in _pantalla._aliados:
		if _pantalla._huidos.has(c):
			continue
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		var fila: Dictionary = {"uid": String(pj.uid) if pj != null else "", "vol": _esp.instantanea_red._volatil(c),
			"gauge": float(_pantalla._gauge.get(c, 0.0)), "lentas": int(_pantalla._lentas.get(c, 0)),
			"defendiendo": bool(_pantalla._defendiendo.get(c, false)), "nombre": c.nombre,
			"dueno": int(_pantalla.salidas._dueno_aliado.get(c, 0))}
		if _pantalla._casteos.has(c):
			var dest = _pantalla._casteos[c].get("aliado")
			fila["casteo"] = [String((_pantalla._casteos[c]["spell"] as SpellData).resource_path),
				int(_pantalla._casteos[c]["idx"]), _pantalla._aliados.find(dest) if dest != null else -1,
				bool(_pantalla._casteos[c].get("pagado", false))]
		als.append(fila)
	var ens: Array = []
	for i in _pantalla._enemies.size():
		var e: Combatant = _pantalla._enemies[i]
		var nodo = _pantalla.pelea.enemigos[i] if i < _pantalla.pelea.enemigos.size() else null
		if not is_instance_valid(nodo):
			continue
		nodo.set_meta("id_pelea", base + i)
		ens.append({"id": i, "vivo": e.is_alive(), "invocado": _pantalla.final_pelea._slots_invocados.has(i),
			"vol": _esp.instantanea_red._volatil(e), "gauge": float(_pantalla._gauge.get(e, 0.0))})
	return {"aliados": als, "enemigos": ens, "log": _pantalla.registro.entero_codificado()}


# Corre al REHACER una pelea guardada (Net.peleas.caidos_red._rehacer), con la pantalla ya montada por el camino de siempre: le
# vuelca encima lo volatil de la pelea vieja. 'cs' son los combatientes de esta pantalla en el MISMO orden
# que estado.aliados; 'filas_e' las filas de los enemigos que SI han venido (los vivos), en el
# orden en que se le pasaron a _abrir_pelea, o sea el de _enemies.
func retomar(estado: Dictionary, cs: Array, filas_e: Array, texto := "La pelea sigue donde la dejasteis.") -> void:
	var als: Array = estado.get("aliados", [])
	for i in mini(cs.size(), als.size()):
		var c: Combatant = cs[i]
		if c == null:
			continue
		var fila: Dictionary = als[i]
		_esp.instantanea_red._aplicar_volatil(c, fila.get("vol", {}))
		_pantalla._gauge[c] = float(fila.get("gauge", 0.0))
		if int(fila.get("lentas", 0)) > 0:
			_pantalla._lentas[c] = int(fila["lentas"])
		if bool(fila.get("defendiendo", false)):
			_pantalla._defendiendo[c] = true
		# Un conjuro A MEDIAS no se pierde por cambiar de maquina: se sigue por la frase que iba.
		if fila.has("casteo"):
			var sp = Mejoras.cargar(String(fila["casteo"][0]))
			if sp != null:
				var cst: Array = fila["casteo"]
				var idest: int = int(cst[2]) if cst.size() > 2 else -1
				_pantalla._casteos[c] = {"spell": sp, "idx": int(cst[1]),
					"aliado": _pantalla._aliados[idest] if idest >= 0 and idest < _pantalla._aliados.size() else null,
					"pagado": bool(cst[3]) if cst.size() > 3 else false}
	# SEGUNDA PASADA: ya estan todos los aliados montados, asi que ahora los indices de cobertura
	# se pueden convertir en punteros. Antes no: al reconstruir el primero, su protector todavia
	# no existia.
	_pantalla.objetivos._reenlazar_coberturas()
	for i in mini(_pantalla._enemies.size(), filas_e.size()):
		var e: Combatant = _pantalla._enemies[i]
		_esp.instantanea_red._aplicar_volatil(e, filas_e[i].get("vol", {}))
		_pantalla._gauge[e] = float(filas_e[i].get("gauge", 0.0))
		if bool(filas_e[i].get("invocado", false)):
			_pantalla.final_pelea._slots_invocados[i] = true   # los invocados no dan kill ni maná: la marca viaja
	_rev += 1
	# EL REGISTRO ENTERO se viene con la pelea: antes solo la ultima frase, y la pelea rehecha
	# (y todos sus espejos detras) seguia con un registro casi vacio. Los espejos que ya tenian hasta
	# aqui siguen por su numeracion; al que le falte algo lo pedira por el hueco.
	var log_viejo = estado.get("log", [])
	if log_viejo is Array:
		_pantalla._rehacer_log(log_viejo)
		_log_enviadas = (log_viejo as Array).size()
	_pantalla._set_log(texto)
	_pantalla._update_hp()
	_pantalla._update_timeline()


# --- TURNOS COMPARTIDOS (hito 5.4-C) ---------------------------------------------------------

# En que hueco de la fila esta un aliado (-1 si no esta). El indice es el idioma comun entre las dos
# maquinas: por el se dice de quien es el turno y a quien apunta un objeto.
func indice_de_aliado(c: Combatant) -> int:
	return _pantalla._aliados.find(c)


# Apunta que ese aliado es de otro humano: cuando le toque, se le pedira a el la accion.
func marcar_dueno(c: Combatant, peer: int) -> void:
	if c != null and peer != 0:
		_pantalla.salidas._dueno_aliado[c] = peer


# Corre en EL ESPEJO: me toca mover a mi personaje. Se enseña la barra de acciones de siempre.
func turno_mio(idx: int, seq: int = 0, radio: float = 0.0, preps: Array = [], margen: float = 0.0) -> void:
	if not _pantalla._espejo or idx < 0 or idx >= _pantalla._aliados.size():
		return
	# YA CONTESTE A ESTA MISMA PETICION. Es el reenvio del heartbeat cruzandose con mi respuesta:
	# el anfitrion todavia no la ha procesado y me repite lo mismo. Volver a pintar la barra de
	# acciones aqui era el origen del turno robado (ver _pet_seq): el jugador elegia por segunda vez
	# y esa segunda respuesta acababa consumiendo el turno de otro. Con el numero se reconoce el eco.
	if seq != 0 and seq == _esp.volcado_red._seq_contestada:
		_pantalla._traza_add("me repiten la #%d, que YA conteste: la ignoro" % seq)
		return
	if seq != 0:
		_esp.volcado_red._seq_espejo = seq
	# REPETICION del anfitrion (ver _heartbeat_remoto): si YA estoy eligiendo para este mismo
	# personaje, no se toca nada — resetear los menus a media eleccion seria peor que el bug. Si en
	# cambio ya habia contestado (o nunca me llego el turno), esto lo recupera.
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla._player == _pantalla._aliados[idx]:
		return
	_pantalla._traza_add("ME TOCA (#%d) con %s" % [seq, _pantalla._aliados[idx].nombre])
	_pantalla._player = _pantalla._aliados[idx]
	# El maniqui solo trae lo que se PINTA, asi que no tiene ni habilidades ni hechizos y los
	# submenus salian vacios ("solo deja hacer basicos"). Se los pongo desde MI PROPIA ficha —la de
	# ESTE hueco, que puede ser mi lider o un acompañante mio—: aqui solo sirven para ELEGIR, quien
	# lo resuelve es el anfitrion. La vida, el mana y la energia NO se tocan: manda su instantanea.
	var mio: PersonajeData = Net.peleas.mi_pj_en_pelea(idx)
	var real: Combatant = Game.ficha.crear_player_combatant(mio) if mio != null else null
	if real != null:
		_esp.peticiones_red._vestir_maniqui(_pantalla._player, real)
	_pantalla._state = _pantalla.State.WAITING_PLAYER
	# Las preparaciones ya hechas este turno (Cargar, Untar): recortan el menu y, en el mapa, el turno SIGUE
	# desde donde empezo (no se vuelve a andar el radio entero desde donde lo he dejado).
	_pantalla._preps_turno = preps.duplicate()
	_pantalla.turno_mapa._margen_red = margen
	_pantalla.turno_jugador._mostrar_acciones()
	# EN EL MAPA: a andar, con el radio que me manda quien lleva la pelea. El cuerpo es el MIO, el de
	# verdad; su posicion la ven los demas por el canal del jugador.
	_pantalla.turno_mapa.empezar_turno(_pantalla._player, radio, not preps.is_empty())

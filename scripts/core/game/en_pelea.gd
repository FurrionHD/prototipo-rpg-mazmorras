# ============================================================
# LA PELEA: abrirla, unir gente y enemigos, y cerrarla
# ============================================================
extends Node

const Mejoras = preload("res://scripts/core/mejoras.gd")
const _RETRATO_COMBATE := preload("res://scripts/ui/retrato_combate.gd")
const _FichasEscaparate := preload("res://scripts/ui/espejo/fichas_escaparate.gd")
const _TURN_TIMELINE := preload("res://scripts/ui/turn_timeline.gd")


var _combat_scene: PackedScene = preload("res://scenes/ui/combat.tscn")
const ALBOROTO_COMBATE := 25.0      # terminar un combate
const ALBOROTO_KILL := 5.0          # por cada bicho abatido


# COOLDOWNS de habilidades que VIAJAN entre combates (KAN-57 rebalance): un nuke usado en una
# pelea sigue en cooldown en la siguiente, no se resetea al empezar cada combate. { AbilityData:
# turnos_restantes }. Baja 1 por cada combate que EMPIEZAS (ademas de por turno dentro). Se pone
# a cero en partida nueva; es estado de runtime, no va al save (los CD son cortos y efimeros).
# Es POR PERSONA ({PersonajeData: {AbilityData: turnos}}): cada uno gasta sus propias habilidades,
# y un nuke que soltó la guerrera no puede dejar en cooldown el de la maga.
var ability_cooldowns_persist: Dictionary = {}
# MODO PRUEBA (muñeco): 0 = off, 1 = Saco (mucha vida, no pega, sin esquiva -> mide tu DPS),
# 2 = Pegador (aguanta y te pega -> mide la mitigacion de tu armadura). Ambos: velocidad
# estandar (cadencia regular) y el jugador es invulnerable (tests largos sin morir).
#
# Lo ponen los botones del SPAWNER (no el panel de debug), que solo existe en la arena y lo apaga
# al salir: antes esto te seguia a la mazmorra de verdad y peleabas invulnerable sin saberlo.
# Se aplica a TODOS los de la pelea, tambien a los refuerzos que llegan tarde (ver volver_muneco);
# ya no se fuerza el 1v1, en la arena se entra en grupo como en cualquier combate normal.
var debug_dummy_mode: int = 0
var debug_dummy_hp: float = 500.0


# ¿Hay un combate en marcha en ESTA maquina? Solo cabe uno a la vez (_active_enemies, _active_layer
# y _active_player_cs son singulares). Lo consulta el enemigo ANTES de congelar a su grupo: sin la
# pausa global (multi) el mundo sigue vivo y otro bicho puede alcanzarte a mitad de pelea; si se
# congelara sin que la pelea llegue a arrancar, se quedaria de estatua para siempre.
# ENTRANDO EN UNA PELEA (playtest 08/10): desde que te pegan (o pegas) hasta que la pantalla se abre pasan varios
# saltos de red en multi, y mientras tanto podias seguir andando; la pelea te pillaba luego fuera de su zona. En ese
# rato el jugador se queda QUIETO (player._physics_process). Con tope por si la respuesta no llega nunca.
const ENTRANDO_EN_PELEA_MAX_MS := 4000
var _entrando_pelea_hasta_ms: int = 0

func marcar_entrando_en_pelea() -> void:
	_entrando_pelea_hasta_ms = Time.get_ticks_msec() + ENTRANDO_EN_PELEA_MAX_MS

func soltar_entrando_en_pelea() -> void:
	_entrando_pelea_hasta_ms = 0

func entrando_en_pelea() -> bool:
	if _entrando_pelea_hasta_ms == 0:
		return false
	if not Game._active_enemies.is_empty() or Time.get_ticks_msec() >= _entrando_pelea_hasta_ms:
		_entrando_pelea_hasta_ms = 0
		return false
	return true

func combate_activo(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	_destrabar_combate(pe)
	return not pe.enemigos.is_empty()


# EL COMBATE ENCASQUILLADO. Hay DOS formas de preguntar "¿hay pelea?" y se pueden separar:
# combate_activo() mira _active_enemies y hay_pelea_en_pantalla() mira _active_layer. El array se
# llena AL PRINCIPIO de _abrir_pelea y solo se vacia AL CERRAR la pelea, asi que cualquier cosa que
# se lleve los nodos o la pantalla por en medio lo deja lleno de basura para siempre:
#   * el boton Limpiar del spawner liberaba bichos que estaban en la lista,
#   * un cambio de escena,
#   * o un error a media construccion, entre llenar el array y montar la pantalla.
#
# Y a partir de ahi el juego se rompe ENTERO, en silencio y en cualquier sala: el bicho te toca,
# combate_activo() dice que si, unir_enemigo_al_combate falla porque no hay pantalla a la que
# unirse, se queda _esperando_hueco, al frame siguiente ve que no hay pantalla y se suelta, te
# vuelve a tocar... y asi para siempre. Pegado a ti, atacandote, sin que se abra una sola pelea.
#
# Aqui se cierra por los dos lados: fuera los nodos que ya no existen, y si queda gente apuntada
# pero NO hay pantalla, es que la pelea nunca llego a montarse. Se avisa (esto no puede volver a
# fallar mudo) y se limpia, que es lo unico que permite que la siguiente pelea arranque.
func _destrabar_combate(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	# MIENTRAS SE MONTA LA PELEA esto no puede opinar: entre que se apuntan los enemigos y se cuelga
	# la pantalla hay medio _abrir_pelea de por medio, y ahi el estado "lista llena, capa nula" es
	# NORMAL. Sin el pestillo, cualquier cosa que preguntara combate_activo() en ese hueco borraba
	# la pelea que se estaba montando.
	#
	# El pestillo es una MARCA DE TIEMPO y no un booleano a proposito: montar la pelea es sincrono
	# (pasa entero en un frame), asi que si al llegar aqui la marca tiene mas de un segundo es que
	# el montaje se quedo a medias -- y precisamente ese es el caso que hay que destrabar. Con un
	# booleano, un error a mitad de _abrir_pelea dejaba el pestillo echado para siempre y esto no
	# volvia a mirar nunca: el mismo cuelgue de antes, pero ahora tapado por la propia red.
	if Time.get_ticks_msec() - pe.montaje_ms < 1000 or pe.enemigos.is_empty():
		return
	# CON PANTALLA NO SE TOCA: la lista va POR INDICE con combat._enemies, y quitarle un hueco vacio
	# (la cria del Brote cuyo cuerpo aun viene por red, o un nodo liberado a media pelea) corria a todos
	# los de detras un puesto -- cada tarjeta acababa con el cuerpo de otro (28/09).
	if is_instance_valid(pe.capa):
		return
	var vivos: Array[Node] = []   # TIPADO: pe.enemigos es Array[Node] y no traga un Array pelado
	for n in pe.enemigos:
		if is_instance_valid(n):
			vivos.append(n)
	pe.enemigos = vivos
	if pe.enemigos.is_empty():
		return
	if not is_instance_valid(pe.capa):
		push_warning("[combate] Habia %d enemigos apuntados sin pantalla de combate: pelea a medio montar. Se sueltan." % pe.enemigos.size())
		pe.enemigos.clear()
		_soltar_cola_combate(pe)


# ¿Tengo una pantalla de combate delante? Es distinto de combate_activo(): un ESPEJO (la pelea de
# otro humano) no tiene _active_enemies —los bichos los lleva la maquina que la ejecuta— pero estas
# igual de metido en una pelea. Preguntar por combate_activo() para "¿le abro una pelea?" dejaba
# que a alguien que estaba espejando le montaran OTRA pelea local encima: se le robaba la pantalla y
# el anfitrion se quedaba esperando para siempre un turno suyo que ya no iba a llegar.
# El modo de muñeco que lleva un enemigo del mapa ({} si ninguno). Lo pone el spawner de la arena.
func muneco_de(nodo) -> Dictionary:
	if is_instance_valid(nodo) and nodo is Node and (nodo as Node).has_meta("muneco"):
		return (nodo as Node).get_meta("muneco")
	return {}


# Convierte UN combatiente en muñeco de pruebas. Sacado a funcion porque hay DOS caminos de
# entrada al combate y el segundo se olvida siempre: el del setup (_abrir_pelea) y el del refuerzo
# que se une a mitad (unir_enemigo_al_combate). Sin esto, un bicho que llegaba tarde entraba con
# sus stats de verdad y ensuciaba la medida sin que nada lo dijera.
#   modo 1 (Saco):    DPS limpio -- ni defensa, ni esquiva, y no pega.
#   modo 2 (Pegador): conserva sus stats y te pega, para medir la mitigacion de tu armadura.
#   'muneco' = el modo que lleva el ENEMIGO ({modo, hp}, lo pone el spawner de la arena y viaja con su
#   alta, asi que vale en la sala). Vacio = el modo global de esta maquina, como antes.
func volver_muneco(enemy_c: Combatant, player_c: Combatant, muneco: Dictionary = {}) -> void:
	var modo: int = int(muneco.get("modo", debug_dummy_mode))
	var hp: float = float(muneco.get("hp", debug_dummy_hp))
	if enemy_c == null or modo <= 0:
		return
	enemy_c.es_dummy = true
	enemy_c.max_hp = hp
	enemy_c.current_hp = hp
	if player_c != null:
		enemy_c.dummy_speed_override = player_c.spd()   # velocidad estandar (cadencia ~1:1)
	if modo == 1:
		enemy_c.dummy_dmg_out_mult = 0.0
		enemy_c.abilities.resistencia = 0
		enemy_c.abilities.agilidad = 0


# ¿Este nodo concreto esta metido en la pelea en curso? Lo pregunta enemy.gd tras arrancar un
# combate: congela a todo el grupo ANTES de pedirlo, y _abrir_pelea puede quedarse con solo una
# parte (descarta a los que no traigan EnemyData). Al que se quedo fuera hay que descongelarlo.
func esta_en_combate(nodo: Node) -> bool:
	return is_instance_valid(nodo) and PeleaViva.de_enemigo(nodo) != null


# is_instance_valid y no '!= null': una capa LIBERADA pero sin nular cumple el != null y falla el
# is_instance_valid que usa unir_enemigo_al_combate, y esa diferencia sola basta para trabar el
# combate igual que arriba (uno cree que hay pantalla, el otro no la encuentra).
func hay_pelea_en_pantalla(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	return is_instance_valid(pe.capa)


# Mata a UN enemigo del combate: le apunta el credito de guardian (si lo era) y lo convierte en
# cadaver. Extraido del cierre del combate porque ahora tambien se usa a MITAD de pelea: cuando un
# refuerzo reutiliza el hueco de un cadaver (hito 5.4), el nodo al que desplaza ya esta muerto y hay
# que procesarlo EN ESE MOMENTO, o se quedaria congelado para siempre sin morir ni reanudarse.
# OJO con el parametro SIN TIPAR: a esto le pueden llegar nodos YA LIBERADOS (un bicho reciclado o
# desvanecido a mitad de pelea), y pasar una instancia liberada a un parametro TIPADO lanza error en
# Godot 4. Misma trampa que en los diccionarios de red (ver la cabecera de net.gd).
# LOS CADAVERES QUE SE DESVANECEN EN LA PELEA NO VUELVEN A VERSE HASTA QUE ACABA (09/10, playtest 08/10: "en combate a
# veces los cadaveres no desaparecen"). Un muerto se desvanece en el mapa (CombatTactico.morir_en_mapa) y al volverse
# cadaver de verdad (morir / marcar_cadaver) se le volvia a enseñar para recogerlo... pero eso pasa tambien A MITAD de
# pelea: cuando un refuerzo o una cria reestrena su hueco (unir_enemigo_al_combate / dar_cuerpo_a_cria lo rematan) y,
# en las demas maquinas, cuando llega su aviso de muerte por red. Ahora, si hay pelea, se apunta y se enseña al acabar.
var _cadaveres_ocultos: Array = []

#
# LA PELEA EN LA QUE CAYO, no la de esta maquina (26/10): en la sala cada pelea va colgada de su piso (Game.pelea no es
# ninguna de ellas) y el muerto se volvia a ver en mitad de la pelea. La apunta combat_tactico.morir_en_mapa.
func quitar_muerto_o_aplazar(n) -> void:
	if not is_instance_valid(n):
		return
	# SIN tipar: puede estar liberada. Y con has_meta: get_meta(x, null) se queja si no esta (null = sin defecto, 28/10).
	var pe = n.get_meta("muerto_en_pelea_pe") if n.has_meta("muerto_en_pelea_pe") else null
	if not (pe is PeleaViva and is_instance_valid(pe)):
		pe = Game.pelea
	if n.has_meta("muerto_en_pelea") and (combate_activo(pe) or hay_pelea_en_pantalla(pe)):
		if not _cadaveres_ocultos.has(n):
			_cadaveres_ocultos.append(n)
			_soltar_cadaver_al_acabar(n, pe)
		return
	n.quitar_muerto_en_pelea()


func _soltar_cadaver_al_acabar(n, pe: PeleaViva) -> void:
	while is_instance_valid(pe) and (combate_activo(pe) or hay_pelea_en_pantalla(pe)):
		await get_tree().process_frame   # la señal del arbol salta cada fotograma, tambien en pausa
	_cadaveres_ocultos.erase(n)
	if is_instance_valid(n) and n.has_method("quitar_muerto_en_pelea"):
		n.quitar_muerto_en_pelea()


# EL GUARDIAN DEL RANGO: vencerlo desbloquea SU nivel (persistente), a TODOS los que estaban en la pelea, cada uno en su ficha.
# (04/12) Antes se apuntaba "al lider" DESPUES de devolver las fichas, y desde que las peleas las lleva la sala ese lider es un
# fantasma: nadie podia ascender. Lo llama el final de la pelea (final_pelea._end): despues, cada uno ya se ha llevado su ficha.
func credito_guardian(pantalla: Node) -> void:
	for e in pantalla._enemies:
		if e.is_alive():
			continue
		var cuerpo = pantalla.turno_mapa.cuerpo_de(e) if pantalla.turno_mapa != null else null
		var data = cuerpo.get("data") if is_instance_valid(cuerpo) else null
		if not (data is EnemyData) or int(data.nivel_que_otorga) <= 0:
			continue
		for al in pantalla._aliados:
			var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(al)
			if pj != null:
				pj.guardianes_vencidos[int(data.nivel_que_otorga)] = true
		print("[nivel] Vencido el guardián del nivel %d: los que estaban podrán ascender si tienen rango C." % int(data.nivel_que_otorga))


func matar_enemigo_de_combate(n) -> void:
	if not is_instance_valid(n):
		return
	if n.has_method("morir"):
		n.morir()


# Mete un PERSONAJE en el combate EN CURSO (hito 5.4-C): el compañero de otro humano que se une a
# tu pelea. Devuelve false si no cabe o la pelea ya se cierra.
#
# Lo delicado son los DOS arrays paralelos: _active_player_cs (Combatants) y _active_player_pjs
# (fichas). pj_de_combatant cruza el uno con el otro, y de el cuelgan la excelia, la regeneracion y
# el volcado de HP/MP al cerrar. Si se añade a uno y no al otro, ese personaje pelea pero no gana
# nada y sale de la pelea sin guardar su vida.
func unir_aliado_al_combate(pj: PersonajeData, overload: float = 1.0, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	if not combate_activo(pe) or pj == null or pe.aliados_pjs.has(pj):
		return false
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat == null or not combat.has_method("anadir_aliado"):
		return false
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	if c == null:
		return false
	# Su SOBREPESO (el del humano al que pertenece este doble): va lento EL, no todo el grupo.
	c.overload_factor = overload
	# TRAMPA para el bug de "pelea con PUÑOS llevando arma": si la ficha trae arma pero el
	# combatiente sale con las manos vacias, algo se perdio por el camino y hay que saberlo AQUI,
	# no descubrirlo en mitad de la pelea por el log de un golpe.
	if pj.equipped_main != null and c.current_hand_name() == "Puños":
		push_warning("[multi] %s entra con PUÑOS y su ficha lleva '%s' (ruta_base='%s')" % [
			pj.nombre, str(pj.equipped_main.get("nombre")), Game.plantillas_item.ruta_base_de(pj.equipped_main)])
	# Y LA MANO SECUNDARIA, por lo mismo: una off-hand que no viaje no dejaba al doble con los puños,
	# lo dejaba peleando A UNA MANO en silencio (Rafaga a 48 EN y 2 golpes en vez de 70 y 4). Es
	# justo el sintoma que no avisaba de nada. Solo cuentan las ARMAS: un escudo no hace dual.
	if pj.equipped_off is WeaponData and c.hands.size() < 2:
		push_warning("[multi] %s entra a UNA mano y su ficha lleva de secundaria '%s' (ruta_base='%s')" % [
			pj.nombre, str(pj.equipped_off.get("nombre")), Game.plantillas_item.ruta_base_de(pj.equipped_off)])
	# ENERGIA DE COMBATE. No la calcula crear_player_combatant: se la inyecta _abrir_pelea leyendo
	# el aguante del mapa. Un aliado que se une A MITAD no pasa por ahi, asi que entraba con la
	# barra a CERO y sin poder usar habilidades ni Defender. aguante_de_grupo tira de la ficha para
	# quien no es el lider, asi que sirve igual para el personaje de otro humano (su stamina viaja
	# con la ficha; y si la trae medida por su dueño, esa manda: ver aguante_para_combate).
	var ag: Vector2 = aguante_para_combate(pj)
	if ag.y >= 0.0:
		c.max_energy = maxf(1.0, ag.y)
		c.current_energy = clampf(ag.x if ag.x >= 0.0 else ag.y, 0.0, c.max_energy)
	# Y su POCION a medias, por el mismo motivo que la energia: quien se une a mitad no pasa por
	# _abrir_pelea, asi que entraba sin la Regeneracion y la cura se le quedaba goteando fuera de la
	# pelea, al vacio. Es EL MISMO olvido que ya tenia la energia, dos lineas mas arriba.
	Game.estados_mapa.cola_pocion_a_estado(pj, c)
	# COOLDOWNS que viajan entre combates, con el mismo -1 por ENTRAR que hace _abrir_pelea. Sin
	# esto, unirse a mitad de pelea te los reseteaba: soltabas el nuke, salias, te unias a la pelea
	# del compañero y lo volvias a tener listo. Para el doble de otro humano no valia mirar
	# ability_cooldowns_persist (es un PersonajeData recien creado, no ha estado nunca ahi): sus CD
	# llegan con la ficha, en la meta 'cds' que pone Net.partida.ficha_de_dict ({ruta: turnos}).
	var cd_carry: Dictionary = {}
	var suyos: Dictionary = ability_cooldowns_persist.get(pj, _cds_de_meta(pj))
	for ab in suyos:
		var left: int = int(suyos[ab]) - 1
		if left > 0:
			cd_carry[ab] = left
	ability_cooldowns_persist[pj] = cd_carry
	c.ability_cooldowns = cd_carry.duplicate()
	# ¿VUELVE UNO QUE HUYO de esta misma pelea? Entonces no entra por el final: recupera SU hueco.
	#
	# Huir no saca a nadie de la fila de aliados (se cruza por INDICE con _active_player_pjs), asi que
	# reentrar por append dejaba DOS entradas del mismo personaje: en el anfitrion se veia por el
	# "(2)" que le pone _desambiguar, y en la pantalla del compañero directamente duplicado. La guarda
	# de arriba no lo pilla porque compara identidad de objeto y el que reentra llega con un
	# PersonajeData recien creado por Net.partida.ficha_de_dict; la llave buena es el uid, que si viaja.
	var hueco: int = -1
	if combat.has_method("hueco_huido_de"):
		hueco = int(combat.hueco_huido_de(pj.uid))
	if hueco >= 0 and hueco < pe.aliados_cs.size() and hueco < pe.aliados_pjs.size():
		var cs_viejo: Combatant = pe.aliados_cs[hueco]
		var pj_viejo: PersonajeData = pe.aliados_pjs[hueco]
		pe.aliados_cs[hueco] = c
		pe.aliados_pjs[hueco] = pj
		if combat.readmitir_aliado(hueco, c, bool(pj.get_meta("sin_fuelle", false))):
			Game.conjuros._soltar_hechizo_de_entrada(combat, pj, pe)
			Game.conjuros._soltar_canto_a_medias(combat, pj, pe)
			return true
		# No ha colado: se deshace, que dejar la fila apuntando a un combatiente que la pantalla no
		# conoce es peor que no dejarle volver.
		pe.aliados_cs[hueco] = cs_viejo
		pe.aliados_pjs[hueco] = pj_viejo
		return false
	# A los DOS arrays y en el mismo orden ANTES de avisar al combate: anadir_aliado ya consulta
	# pj_de_combatant para pintar su color en el marcador de turnos.
	pe.aliados_cs.append(c)
	pe.aliados_pjs.append(pj)
	# El AGOTAMIENTO de correr por el mapa: quien llega sin fuelle pelea lento tambien si se une a
	# mitad (_abrir_pelea ya lo pasaba por 'exhausted'; este camino se lo saltaba). La meta viaja en
	# la ficha para los dobles de otros humanos, igual que el sobrepeso.
	if combat.anadir_aliado(c, bool(pj.get_meta("sin_fuelle", false))):
		# El OTRO camino de entrada: te unes a una pelea que ya estaba abierta lanzando tu conjuro
		# desde el mapa. Lo que solo se escribe en _abrir_pelea no existe para el que se une.
		Game.conjuros._soltar_hechizo_de_entrada(combat, pj, pe)
		Game.conjuros._soltar_canto_a_medias(combat, pj, pe)
		return true
	# No cabia: deshacer para no dejar los arrays desparejados.
	pe.aliados_cs.pop_back()
	pe.aliados_pjs.pop_back()
	return false


# --- COOLDOWNS QUE VIAJAN POR LA RED --------------------------------------------------------
# ability_cooldowns_persist va con AbilityData de clave y es un dict de Game, no un campo de la
# ficha, asi que no cabe ni en _VUELVE ni en un RPC. Por la red van sus RUTAS; estas dos funciones
# son la traduccion, y viven aqui (no en Net) porque es Game quien manda sobre los cooldowns.

# {AbilityData: turnos} -> {ruta: turnos}, para meterlo en un dict que se manda por la red.
func cds_a_rutas(cds: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for ab in cds:
		if ab is AbilityData and String(ab.resource_path) != "":
			d[String(ab.resource_path)] = int(cds[ab])
	return d

# {ruta: turnos} -> {AbilityData: turnos}. Una ruta que ya no carga (habilidad renombrada o
# borrada entre versiones) se ignora en silencio: perder un cooldown no puede tumbar una union.
func cds_de_rutas(rutas: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for ruta in rutas:
		# Por la red llegan por ID (IdsRed: el lote del desgaste); de una ficha guardada, por ruta.
		var ab = IdsRed.cargar(int(ruta)) if ruta is int \
			else Mejoras.cargar(String(ruta))   # (22/11) tambien la montada con sus nodos
		if ab is AbilityData:
			d[ab] = int(rutas[ruta])
	return d

# Los cooldowns que trae la ficha de un doble (los deja Net.partida.ficha_de_dict al reconstruirla).
func _cds_de_meta(pj: PersonajeData) -> Dictionary:
	return cds_de_rutas(pj.get_meta("cds", {}) as Dictionary)

# Lo mas lejos de la zona (por fuera de su borde) desde donde un enemigo puede entrar en una pelea tactica ya empezada.
const ENTRAR_DESDE_FUERA := 40.0

# ¿Es ya un cadaver? (el bicho de esta maquina o su espejo de red; las fichas de la sala no tienen el metodo)
func _muerto(nodo: Node) -> bool:
	return is_instance_valid(nodo) and nodo.has_method("esta_muerto") and bool(nodo.esta_muerto())


func unir_enemigo_al_combate(nodo: Node, hueco: int = -1, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	if not combate_activo(pe) or not is_instance_valid(nodo):
		return false
	if not ("data" in nodo) or nodo.data == null or pe.enemigos.has(nodo):
		return false
	if _muerto(nodo):
		return false   # (09/10) un cadaver no entra en ninguna pelea (rutas de red con el aviso de muerte en camino)
	if pe.cola.has(nodo):
		return true   # ya esta dentro, esperando turno
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat == null or not combat.has_method("anadir_enemigo"):
		return false
	if combat.has_method("acabada") and combat.acabada():
		return false   # se esta cerrando: ni entra ni se encola
	# EN UNA PELEA TACTICA, SOLO DESDE LA ZONA (05/10, playtest: "ese salio de la nada; esta fuera del area y bastante
	# lejos"). Ningun camino de entrada a mitad de pelea miraba donde estaba el que entraba: uno lejos, o al otro lado de
	# una pared, quedaba metido en la pelea sin poder llegar a nadie. Dentro de la zona, o pegado a su borde (el que
	# entra por el, ver ArenaCombate.punto_de_entrada). Si no, no entra y sigue esperando: si se acerca, entra.
	if (combat.get("turno_mapa") != null) and is_instance_valid(pe.arena_nodo) and nodo is Node2D:
		var ar: ArenaCombate = pe.arena_nodo as ArenaCombate
		if ar != null and ar.distancia_al_borde((nodo as Node2D).global_position) < -ENTRAR_DESDE_FUERA:
			return false
	var t: float = float(nodo.current_t) if "current_t" in nodo else 0.5
	var hp: float = float(nodo.hp_restante) if "hp_restante" in nodo else -1.0
	# Los estados que traiga puestos entran con el (el veneno del que huiste y te ha vuelto a pillar).
	var est: Array = nodo.estados_restantes if "estados_restantes" in nodo else []
	var slot: int = combat.anadir_enemigo(nodo.data, t, hp, est, bool(nodo.get("es_boss")),
		bool(nodo.get("mutante")), hueco, muneco_de(nodo),
		StringName(nodo.get("mutacion")) if nodo.get("mutacion") != null else &"")
	if slot < 0:
		# Pelea llena: A LA COLA, dentro de la pelea.
		pe.cola.append(nodo)
		if nodo.has_method("congelar_en_cola"):
			nodo.congelar_en_cola()
		elif nodo.has_method("entrar_en_pelea"):
			nodo.entrar_en_pelea()   # un espejo: el de verdad ya lo congelo su dueño al reservarlo
		_pintar_cola(combat, pe)
		print("[cola] %s espera hueco en la pelea (%d en cola)" % [String(nodo.data.resource_path).get_file(), pe.cola.size()])
		return true
	if slot < pe.enemigos.size():
		matar_enemigo_de_combate(pe.enemigos[slot])   # el cadaver al que releva
		Net.peleas.soltar_reserva_del_cadaver(pe.enemigos[slot])
		pe.enemigos[slot] = nodo
	else:
		pe.enemigos.append(nodo)
	# EN EL MAPA, el roster OTRA VEZ. La pantalla ya lo mando al darle de alta (_alta_de_combatiente),
	# pero eso fue DENTRO de anadir_enemigo, antes de que el nodo estuviera aqui arriba: su direccion de
	# red (el net_id con el que el espejo encuentra su cuerpo) salio a 0 y el compañero veia al refuerzo
	# en la pelea sin cuerpo en el mapa. Ahora ya esta.
	if (combat.get("turno_mapa") != null):
		combat.altas._alta_de_combatiente()
	# UN JEFE QUE ENTRA A MITAD cambia la musica. Pasa de verdad: los refuerzos y el traspaso meten
	# bichos en una pelea ya abierta, y el jefe podia aparecer con la pista de combate normal puesta.
	if bool(nodo.get("es_boss")):
		Musica.cambiar_cima("jefe")
	return true


# LAS CRIAS DEL BROTE CON CUERPO (28/09). Antes el Rey metia slimes en la pelea SIN nodo en el mapa: no se
# les veia, no andaban y no dejaban cadaver (y si reestrenaban el hueco de un muerto, heredaban SU cuerpo).
# Ahora nacen como enemigos DE VERDAD en el piso, en 'pos', y ocupan el hueco 'slot' del cruce por indice
# con combat._enemies. Los crea aqui mismo quien lleva la pelea, que es quien simula el piso: la sala (sin sesion, en
# las pruebas, esta misma maquina). Los demas los ven llegar como cualquier enemigo (Net.enemigos).
# 'mutacion' (09/11, los florecidos del micónido): el cuerpo nace con esa mutacion (el mismo sprite que el que cayo).
func dar_cuerpo_a_cria(slot: int, data: EnemyData, pos: Vector2, t: float, pe: PeleaViva = null,
		mutacion: StringName = &"") -> void:
	if pe == null:
		pe = Game.pelea
	if not combate_activo(pe) or data == null or slot < 0:
		return
	# El hueco YA, aunque el cuerpo llegue luego por red: el cruce por indice no puede esperar.
	while pe.enemigos.size() <= slot:
		pe.enemigos.append(null)
	if pe.enemigos[slot] != null:
		matar_enemigo_de_combate(pe.enemigos[slot])   # el cadaver al que releva (como un refuerzo)
		Net.peleas.soltar_reserva_del_cadaver(pe.enemigos[slot])
	pe.enemigos[slot] = null
	var lugar_cria: String = pe.piso.lugar if Net.soy_sala and is_instance_valid(pe.piso) else ""
	_poner_cuerpo_de_cria(slot, nacer_cria_aqui(data, pos, t, multiplayer.get_unique_id(), lugar_cria, mutacion), pe)


# SOLO quien simula el piso: la cria, congelada y reservada para la pelea de 'para' (0 = la mia, en solitario).
func nacer_cria_aqui(data: EnemyData, pos: Vector2, t: float, para: int, lugar: String = "",
		mutacion: StringName = &"") -> Node:
	var piso: Node = Net.pisos._suelo_de(lugar)   # en la sala, el de ESE piso
	if piso == null or not piso.has_method("crear_enemigo"):
		return null
	var n = piso.crear_enemigo(data, pos, 0.0, t, 1 if mutacion != &"" else 0, false, {}, mutacion)   # una cria no muta (salvo un florecido: la suya)
	if n == null:
		return null
	n.set_meta("cria_brote", true)   # si sobrevive a la pelea se deshace (enemy.reanudar_tras_combate)
	n._combat_triggered = true
	n.velocity = Vector2.ZERO
	if Net.activo and para != 0 and n.has_meta("net_id"):
		Net.peleas._enem_ocupados[int(n.get_meta("net_id"))] = para
	return n


# El cuerpo recien nacido (nacer_cria_aqui), a su hueco de la pelea.
func _poner_cuerpo_de_cria(slot: int, n, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if n == null or not is_instance_valid(n) or not combate_activo(pe) or slot >= pe.enemigos.size():
		return
	if pe.enemigos[slot] != null:
		return   # el hueco se lo ha quedado otro mientras llegaba (no deberia)
	pe.enemigos[slot] = n
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat != null and (combat.get("turno_mapa") != null):
		combat.turno_mapa.crias.cria_con_cuerpo(slot)
		combat.altas._alta_de_combatiente()   # que los espejos le encuentren el cuerpo (su net_id)


# Ha caido uno en la pelea: el primero de la cola entra en SU hueco. En ese hueco y no en "el primer
# cadaver": con un golpe de area caen varios a la vez y el siguiente todavia no se ha procesado, asi
# que meterlo encima de ese le quitaria la tarjeta a un muerto a medio rematar.
func meter_de_la_cola(hueco: int, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	while not pe.cola.is_empty():
		var n = pe.cola.pop_front()   # sin tipar: puede estar liberado
		if not is_instance_valid(n) or (n.has_method("esta_muerto") and n.esta_muerto()):
			continue
		if not unir_enemigo_al_combate(n, hueco, pe):
			pe.cola.push_front(n)   # la pelea se cierra: se queda para que la suelte el cierre
			break
		# Si ha vuelto a la cola es que no cabia (el hueco ya no estaba libre): se deja para el siguiente.
		if pe.cola.has(n):
			pe.cola.erase(n)
			pe.cola.push_front(n)
		break
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	_pintar_cola(combat, pe)


func _pintar_cola(combat: Node, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if combat != null and combat.has_method("fijar_cola"):
		combat.fijar_cola(pe.cola.size())


# Se cierra la pelea con gente en la cola: salen como los supervivientes (quietos un rato y con sus
# heridas). En multi un espejo avisa a su dueño desde su propio reanudar_tras_combate.
func _soltar_cola_combate(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	for n in pe.cola:
		if is_instance_valid(n) and n.has_method("reanudar_tras_combate"):
			var hp: float = float(n.hp_restante) if "hp_restante" in n else -1.0
			var est: Array = n.estados_restantes if "estados_restantes" in n else []
			n.reanudar_tras_combate(hp, est)
	pe.cola.clear()


# LA PELEA SIN GRUPO PROPIO (el combate lo ejecuta la sala, sin ventana). Aqui no hay
# jugador ni equipo: TODOS los aliados son DOBLES montados con las fichas que mandan los humanos, y
# cada uno queda marcado con su dueño, asi que sus turnos se les piden a ellos y al cerrar a cada uno
# le vuelve lo suyo (Net.peleas.cerrar_pelea). No es un combate nuevo: el primer grupo entra por el
# mismo _abrir_pelea que la pelea de siempre (con la iniciativa) y los demas por el camino de unirse.
#
# 'grupos' = [{"peer": id, "fichas": [Net.partida.ficha_a_dict...]}], el primero el que la abre.
# Devuelve {peer: [huecos en la fila de aliados]} de los que han entrado; {} si no se ha montado.
func abrir_pelea_de_fichas(enemy_nodes: Array, enemy_initiated: bool, grupos: Array, pe: PeleaViva = null) -> Dictionary:
	if pe == null:
		pe = Game.pelea
	if grupos.is_empty():
		return {}
	var peer0: int = int((grupos[0] as Dictionary).get("peer", 0))
	var fichas0: Array = (grupos[0] as Dictionary).get("fichas", [])
	var dobles0: Array = []
	for f in fichas0:
		dobles0.append(Net.partida.ficha_de_dict(f))
	# LA ARENA (combate tactico, 27/09): se calcula con los cuerpos de los que pelean en ESTA maquina (su avatar
	# y el de sus compañeros), que aqui no hay jugador.
	pe.puntos_arena_fichas.clear()
	for k in fichas0.size():
		var cu: Node2D = Game.arena_mapa.cuerpo_de_red(peer0, int((fichas0[k] as Dictionary).get("cuerpo", k)))
		if cu != null:
			pe.puntos_arena_fichas.append(cu.global_position)
	var abierta: bool = not dobles0.is_empty() and _abrir_pelea(enemy_nodes, enemy_initiated, dobles0, pe)
	pe.puntos_arena_fichas.clear()
	if not abierta:
		return {}
	var combat: Node = pe.capa.get_child(0)
	var huecos: Dictionary = {peer0: []}
	var dobles_por_peer: Dictionary = {peer0: dobles0}
	for i in dobles0.size():
		var f: Dictionary = fichas0[i]
		var c: Combatant = pe.aliados_cs[i]
		# setup le puso a todos el sobrepeso de ESTA maquina (que no tiene mochila): va el de su dueño.
		c.overload_factor = float(f.get("overload", 1.0))
		combat.marcar_dueno(c, peer0)
		var idx: int = combat.indice_de_aliado(c)
		huecos[peer0].append(idx)
		var cast: Dictionary = f.get("casteo", {})
		if not cast.is_empty():
			combat.aplicar_casteo_entrante(idx, cast)
	for g in grupos.slice(1):
		var peer: int = int((g as Dictionary).get("peer", 0))
		var r: Dictionary = Net.peleas.unirse_pelea.meter_dobles(combat, peer, (g as Dictionary).get("fichas", []), pe)
		if (r["dobles"] as Array).is_empty():
			continue
		dobles_por_peer[peer] = r["dobles"]
		huecos[peer] = r["idxs"]
	Net.peleas.unirse_pelea.adoptar_pelea(dobles_por_peer, pe)
	# LOS NUMEROS CON LOS QUE PELEA CADA DOBLE, al registro de quien ejecuta la pelea. Es lo unico que dice, sin
	# ventana, si un personaje entro con menos defensa de la que tiene en casa (lo miran las pruebas de la sala).
	for i in pe.aliados_cs.size():
		var cc: Combatant = pe.aliados_cs[i]
		var pp: PersonajeData = pe.aliados_pjs[i] if i < pe.aliados_pjs.size() else null
		if cc != null and pp != null:
			print("[pelea] doble %s def=%.3f red=%.4f spd=%.3f cast=%.3f amp=%.3f hpmax=%.2f" % [
				String(pp.uid), cc.def_value(), cc.armor_reduction, cc.spd(), cc.cast_spd(), cc.magic_amp, cc.max_hp])
	# Y los de cada ENEMIGO: se montan desde el nodo (espejo) con su tirada, mutacion y piso; si algo no viaja,
	# aqui se ve que pega o aguanta distinto que en casa del jugador.
	var pantalla_e: Array = combat.get("_enemies")
	for i in mini(pe.enemigos.size(), pantalla_e.size()):
		var ne = pe.enemigos[i]
		var ce: Combatant = pantalla_e[i]
		if is_instance_valid(ne) and ne.has_meta("net_id") and ce != null:
			print("[pelea] enemigo %d atk=%.3f def=%.3f spd=%.3f hpmax=%.2f piso=%d" % [
				int(ne.get_meta("net_id")), ce.atk(), ce.def_value(), ce.spd(), ce.max_hp, PisoVivo.numero_de(ne)])
	return huecos


# EL AGUANTE con el que entra un personaje a pelear, como Vector2(actual, maximo); (-1, -1) = no se
# sabe (y entonces no se toca la energia). Manda el que trae la FICHA (lo midio su dueño, con su cuerpo
# delante, ver Net.partida.ficha_a_dict); si no lo trae, el del jugador de esta maquina.
func aguante_para_combate(pj: PersonajeData) -> Vector2:
	# has_meta y no get_meta(..., null): con null de valor por defecto Godot lo da por "sin defecto" y protesta.
	var ag = pj.get_meta("aguante") if pj != null and pj.has_meta("aguante") else null
	if ag is Array and (ag as Array).size() == 2:
		return Vector2(float(ag[0]), float(ag[1]))
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("aguante_de_grupo"):
		return pnode.aguante_de_grupo(pj)
	return Vector2(-1.0, -1.0)

func precalentar_pelea() -> void:
	Musica.precargar(["combate", "jefe"])
	for pj in Game.party:
		_RETRATO_COMBATE.precalentar(pj, _TURN_TIMELINE.RADIO * 2.0)
	_FichasEscaparate.precalentar(Game.party)   # las fichas de mi grupo y los iconos de los botones


func _abrir_pelea(enemy_nodes: Array, enemy_initiated: bool, pjs: Array, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	if not pe.enemigos.is_empty() or enemy_nodes.is_empty():
		return false  # ya hay un combate o faltan datos
	# UNA PANTALLA POR MAQUINA, sin excepciones. Sin esto, alguien que estuviera espejando la pelea
	# de otro (donde _active_enemies esta vacio) podia recibir OTRA pelea encima: dos pantallas
	# apiladas, y el anfitrion esperando eternamente una accion suya.
	# Aqui cae tambien el caso del PLAYTEST: estas trabajando (mineria/tala/herboristeria/extraccion
	# ponen _active_layer) y te alcanza un bicho. En multi el mundo NO se pausa, asi que pasa a
	# menudo. No se le abre la pelea encima del minijuego: se le devuelve un false y quien lo pidio
	# lo suelta para que siga rondando y vuelva a intentarlo.
	if pe.capa != null:
		return false
	# Y NUNCA se pelea con un menu tapando la pantalla: en multi el mundo no se para, asi que te
	# pueden embestir mirando el inventario. Se cierra a la fuerza ANTES de montar nada.
	Game.menus_juego.cerrar_menus_abiertos()

	# Se filtran aqui los que no traigan EnemyData: abajo se les pide crear_combatant() y sin
	# data reventaria a media construccion, con medio combate ya montado.
	# PESTILLO: a partir de aqui y hasta que la pantalla esta colgada, la lista de enemigos esta
	# llena pero la capa todavia no existe. Ese estado es normal AQUI y es justo el que
	# _destrabar_combate considera una pelea rota, asi que se le pide que no mire.
	pe.montaje_ms = Time.get_ticks_msec()
	pe.enemigos.clear()
	for n in enemy_nodes:
		if is_instance_valid(n) and "data" in n and n.data != null and not _muerto(n):
			pe.enemigos.append(n)
	if pe.enemigos.is_empty():
		pe.montaje_ms = 0
		return false
	pe.piso = PisoVivo.de(pe.enemigos[0])   # el piso donde se pelea: su suelo, su arena (etapa 3)

	# 'pjs' = quienes bajan a la pelea, el primero con la iniciativa.
	var player_cs: Array = []
	for pj in pjs:
		player_cs.append(Game.ficha.crear_player_combatant(pj))
	# UNA COPIA, no la lista que me pasan. unir_aliado_al_combate le hace append a _active_player_pjs,
	# y abrir_pelea_de_fichas se guarda ESA MISMA lista como "los dobles del primer humano": cada uno
	# que se unia pasaba tambien por suyo, y al cerrar se le mandaba su desgaste al que abrio la pelea
	# (el "desgaste sin dueño" del playtest del 15/09).
	pe.aliados_pjs = pjs.duplicate()
	pe.aliados_cs = player_cs
	var player_c: Combatant = player_cs[0]   # el lider (el modo prueba de dev se calibra con el)

	# CURA DE POCIÓN pendiente del MAPA: si alguien bebio una poción fuera de combate y aún le
	# quedaba cura por gotear al entrar, NO se pierde con la pausa del árbol: se convierte en
	# Regeneración dentro del combate (repartida en turnos) y se consume el pendiente.
	# Simétrico a arrastrar_regen (que lleva la regen de combate de vuelta al mapa).
	# CADA UNO arrastra la suya: la poción se la bebio una persona, no el grupo.
	for i in pjs.size():
		Game.estados_mapa.cola_pocion_a_estado(pjs[i], player_cs[i])

	# Un Combatant por nodo, en el mismo orden.
	var enemy_cs: Array[Combatant] = []
	for n in pe.enemigos:
		var t: float = 0.5
		if "current_t" in n:
			t = n.current_t
		# La MUTACION, como la 't', es del NODO: el mismo .tres pare bichos normales y mini-jefes.
		# La bandera de jefe va con ella porque un jefe mutante lleva multiplicadores mas suaves.
		var ec: Combatant = n.data.crear_combatant(t, bool(n.get("mutante")),
			bool(n.get("es_boss")), StringName(n.get("mutacion")) if n.get("mutacion") != null else &"",
			PisoVivo.numero_de(n))
		# VIDA ARRASTRADA: si huiste de este bicho, sigue con las heridas que le dejaste. El
		# Combatant nace siempre a tope (crear_combatant), asi que la vida guardada se aplica
		# aqui encima. hp_restante < 0 = intacto (nunca ha peleado o ya se curo).
		if "hp_restante" in n and n.hp_restante >= 0.0:
			ec.current_hp = clampf(n.hp_restante, 1.0, ec.max_hp)
		# Y LOS ESTADOS que se llevo de la ultima pelea, con lo que les quede de duracion: si huiste
		# dejandolo envenenado, vuelve a la pelea envenenado. Igual que el grupo, por apply_status.
		Game.estados_mapa.aplicar_estados_a_enemigo(ec, n)
		# La bandera de jefe es del NODO (la reparte dungeon_floor), no del EnemyData: se copia aqui
		# para que viaje en el roster y el espejo sepa que musica poner. Ver Combatant.es_jefe.
		ec.es_jefe = bool(n.get("es_boss"))
		enemy_cs.append(ec)

	# MODO PRUEBA (dev): convierte en muñeco a TODOS los de la pelea, no solo al primero. Antes se
	# forzaba 1v1 (enemy.gd no reclutaba vecinos) para que el DPS por turno se midiera contra UNA
	# cadencia; ahora en la arena se entra en grupo como en cualquier pelea normal, asi que para
	# medir DPS limpio basta con poner un solo bicho.
	var algun_muneco := false
	for i in enemy_cs.size():
		var mun: Dictionary = muneco_de(pe.enemigos[i])
		if int(mun.get("modo", debug_dummy_mode)) > 0:
			volver_muneco(enemy_cs[i], player_c, mun)
			algun_muneco = true
	if algun_muneco:
		player_c.invulnerable = true                    # no mueres durante la prueba

	# ENERGIA de combate (KAN-57) = la stamina de exploracion con la que ENTRA CADA UNO (correr por
	# la mazmorra lo pagan todos, ver player.gd), y quien llegue sin fuelle empieza lento. El
	# aguante del que va en cabeza vive en el nodo del jugador; el de los demas, en su ficha. Un DOBLE
	# lo trae medido por su dueño (ver aguante_para_combate).
	var exhausted: Array = []
	for i in pjs.size():
		var pj_i: PersonajeData = pjs[i]
		var c_i: Combatant = player_cs[i]
		var ag: Vector2 = aguante_para_combate(pj_i)
		if ag.y >= 0.0:
			c_i.max_energy = ag.y
			c_i.current_energy = clampf(ag.x, 0.0, ag.y)
		exhausted.append(bool(pj_i.get_meta("sin_fuelle", false)))

	# COOLDOWNS que viajan entre combates: bajan 1 por ENTRAR a este combate (ademas de por turno
	# dentro), y se cargan en el combatiente para que un nuke usado en la pelea anterior siga
	# cociendo. Sin esto, el Combatant nace con los CD a cero cada combate y podias repetir el
	# mazazo en cada pelea. Van POR PERSONA: son SUS habilidades. Los de un DOBLE llegan con su ficha.
	for i in pjs.size():
		var cd_carry: Dictionary = {}
		var suyos: Dictionary = ability_cooldowns_persist.get(pjs[i], _cds_de_meta(pjs[i]))
		for ab in suyos:
			var left: int = int(suyos[ab]) - 1
			if left > 0:
				cd_carry[ab] = left
		ability_cooldowns_persist[pjs[i]] = cd_carry
		player_cs[i].ability_cooldowns = cd_carry.duplicate()

	var combat := _combat_scene.instantiate()
	combat.pelea = pe   # la pantalla habla con SU pelea (etapa 3)
	# PROCESS_MODE_ALWAYS = el combate sigue funcionando aunque el arbol este en pausa.
	combat.process_mode = Node.PROCESS_MODE_ALWAYS
	# LA ARENA, antes de setup. Se calcula UNA vez y se guarda: preguntarlo dos veces podria dar dos arenas distintas si alguien se ha
	# movido entre medias.
	var forma: Dictionary = Game.arena_mapa._forma_de_arena(pe.enemigos, true, pe)
	var rect_arena: Rect2i = forma["rect"]
	combat.arena_celdas = rect_arena   # viaja al espejo en el roster
	combat.arena_mascara = forma["mascara"]
	combat.setup(player_cs, enemy_cs, enemy_initiated, exhausted, Game.overload_speed_factor())
	combat.combat_finished.connect(_on_combat_finished.bind(pe))
	# MULTI: esta pelea pasa a EXISTIR en la red, para que un compañero pueda unirse a ella.
	Net.peleas.registrar_pelea(pe)

	_montar_pantalla_combate(combat, -1, pe)
	# LA ARENA, despues de colgar la pantalla: se dibuja en el suelo del piso, no en la pantalla.
	Game.arena_mapa._montar_arena_tactica(rect_arena, combat.arena_mascara, pe)
	# Y a los de mi piso: la ven desde fuera, y el que se quedo quieto al impacto entra si le pilla dentro.
	if Net.activo and not Net.soy_sala:
		Game.arena_mapa.anunciar_mi_zona(pe.id, pe)
	pe.montaje_ms = 0   # ya hay pantalla: el destrabe puede volver a vigilar
	# La magia de apoyo con la que has entrado (ver player.casteo_jug._soltar_apoyo).
	var quien: PersonajeData = pe.aliados_pjs[0] if not pe.aliados_pjs.is_empty() else Game.grupo.lider()
	Game.conjuros._soltar_hechizo_de_entrada(combat, quien, pe)
	# Y el canto que te interrumpieron al abrirse esta misma pelea: se sigue por su frase.
	Game.conjuros._soltar_canto_a_medias(combat, quien, pe)
	return true


# Cuelga la pantalla de combate y deja el mundo en modo "estoy peleando". Se saco de _abrir_pelea
# porque el ESPEJO (hito 5.4-C) monta exactamente lo mismo: misma capa, mismo modal, mismo aviso.
#
# 'jefe' se pasa desde fuera (−1 = deducelo tu). No se puede deducir SIEMPRE aqui: _active_enemies
# son los bichos que simula ESTA maquina, y el que se une a la pelea de otro no tiene ninguno, asi
# que el espejo se comia siempre la pista de "combate" aunque enfrente hubiera un jefe. El espejo la
# saca del roster, que ya trae la bandera (ver combat._fila_de_roster).
func _montar_pantalla_combate(combat: Node, jefe: int = -1, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	# EN LA SALA (etapa 3): la pelea va colgada de SU pelea (que cuelga del piso), sin dibujar y sin nada de pantalla:
	# ni musica, ni modal (pausaria el arbol, con todos los pisos dentro), ni mundo escondido, ni avisos. Varias a la vez.
	if Net.soy_sala:
		var capa := CanvasLayer.new()
		capa.layer = 100
		capa.visible = false
		capa.process_mode = Node.PROCESS_MODE_ALWAYS
		pe.add_child(capa)
		capa.add_child(combat)
		pe.capa = capa
		return
	# LA MUSICA DE PELEA. Va AQUI y no en _abrir_pelea porque por aqui pasan TODAS las peleas: la
	# tuya, la del espejo que se une a la de otro y la que te embiste. Enganchandola arriba, el que
	# se une entraria a pelear con la musica de la mazmorra puesta.
	#
	# Se APILA en vez de ponerse: al acabar, la de mazmorra vuelve donde estaba en vez de empezar
	# de cero cada vez que matas una rata.
	var hay_jefe: bool = _hay_jefe_en_pelea(pe) if jefe < 0 else jefe > 0
	Musica.apilar("jefe" if hay_jefe else "combate")
	# Y el ambiente de la mazmorra se calla mientras dure. Es POR MAQUINA: el compañero que se quede
	# fuera lo sigue oyendo, que es lo correcto -- el sigue ahi.
	Ambiente.pausar(true)
	# Si estabas recitando en el mapa, el canto se lo lleva la pelea por delante: el conjuro se
	# pierde y NO se cobra (ver casteo_mapa.interrumpir). Va aqui, en el sitio por el que pasan
	# TODAS las peleas —la tuya, la del espejo, la que te embiste—, y no en _abrir_pelea.
	var pnode: Node = get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("interrumpir_casteo"):
		pnode.interrumpir_casteo()
	# Lo metemos en una CanvasLayer: asi NO le afecta la camara 2D de la
	# mazmorra (si no, la pantalla de combate sale descentrada).
	var layer := CanvasLayer.new()
	layer.layer = 100  # por encima de todo
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(combat)
	pe.capa = layer

	Game.modales.entrar_modal(Game.menus_juego.Modal.COMBATE, layer)  # congela la mazmorra mientras luchas
	# ...y deja de PINTARLA: la pantalla de combate la tapa entera.
	# EN EL TACTICO NO: ahi la pelea ES el mapa. La capa es transparente y debajo tiene que verse la
	# mazmorra, con los cuerpos en su sitio y la arena dibujada en el suelo. La pausa se queda
	# puesta igual -- lo que se congela es el resto del piso, no el combate, que va con
	# PROCESS_MODE_ALWAYS como siempre.
	if not (combat.get("turno_mapa") != null):
		Game.recolectar.esconder_mundo(true)
	# MULTI: que los demas sepan que estoy peleando. En multi el mundo NO se para, asi que las
	# paredes seguirian pariendo: saberlo les sirve para no plantarme un bicho en las narices
	# mientras estoy en una pantalla donde no puedo ni verlo (ver spawn_zone).
	Net.jugadores.avisar_combate(true)


# ABRE LA PANTALLA EN MODO ESPEJO (hito 5.4-C): me he unido a la pelea de otro. Aqui no se simula
# nada; se pinta lo que llegue por instantaneas. Devuelve la pantalla, o null si ya habia una.
func abrir_combate_espejo(roster: Dictionary) -> Node:
	if Game._active_layer != null:
		return null   # ya estoy en otra pantalla (una por maquina)
	Game.menus_juego.cerrar_menus_abiertos()   # tampoco se espeja una pelea con un menu delante
	var combat := _combat_scene.instantiate()
	combat.pelea = Game.pelea
	combat.process_mode = Node.PROCESS_MODE_ALWAYS
	# ¿LA PELEA ES EN EL MAPA? Lo dice quien la lleva: su roster trae la ARENA (el rectangulo, en
	# celdas) si es tactica. No se recalcula aqui: con el trazado de esta maquina podria salir otra
	# arena, y el que se atasca contra una pared que el otro no ve es un desincronizado de los caros.
	var arena: Array = roster.get("arena", [])
	var rect_arena := Rect2i()
	if arena.size() == 4:
		rect_arena = Rect2i(int(arena[0]), int(arena[1]), int(arena[2]), int(arena[3]))
	# La FORMA (03/10): sin ella (una version vieja, o la arena de siempre), el rectangulo entero.
	var mascara_arena: PackedByteArray = roster.get("arena_m", PackedByteArray())
	combat.arena_celdas = rect_arena
	combat.arena_mascara = mascara_arena
	Game.arena_mapa._log_zona_recibida(rect_arena, mascara_arena)
	combat.setup_espejo(roster)
	combat.combat_finished.connect(_on_combate_espejo_cerrado)
	# LA MUSICA SALE DEL ROSTER, no de _active_enemies: aqui no simulo ningun bicho, asi que la
	# deduccion de siempre daba "no hay jefe" y unirse a la pelea del Rey Slime sonaba a pelea de rata.
	_montar_pantalla_combate(combat, 1 if _hay_jefe_en_roster(roster) else 0)
	Game.arena_mapa._montar_arena_tactica(rect_arena, mascara_arena)
	return combat


func _hay_jefe_en_roster(roster: Dictionary) -> bool:
	for fila in roster.get("enemigos", []):
		if bool((fila as Dictionary).get("jefe", false)):
			return true
	return false


# El espejo se cierra: NO hay resultados que volcar (los personajes que peleaban de verdad los
# lleva quien ejecuta la pelea, y sus vidas vuelven por el camino de siempre). Solo se recoge la
# pantalla y se devuelve el mundo.
#
# El desenganche de la red lo lleva Net.peleas.salir_del_espejo y NO cerrar_pelea, que es lo que habia
# aqui. La diferencia importa solo en un caso -cuando el que cierra soy YO, pulsando Continuar
# antes que el anfitrion-, pero en ese caso cerrar_pelea vaciaba _mis_en_pelea y tiraba a la basura
# el desgaste que venia de camino: salias de la pelea sin la excelia que habias ganado. Los demas
# cierres (el anfitrion cierra, me muero, se cae el anfitrion) ya llegan aqui con la red apagada
# por su cuenta, y para ellos salir_del_espejo no hace nada.
func _on_combate_espejo_cerrado(_won: bool = false, _hp := [], _mp := [], _en := [],
		_muertos := [], _ehp := [], _duenos := [], _eest := []) -> void:
	var acabada: bool = Game.arena_mapa._pelea_en_pantalla_acabada()   # antes de soltar la pantalla (ver _olvidar_zona_de_mi_pelea)
	var huyo: bool = Game.arena_mapa._huyo_en_pantalla(Game.grupo._huida_pj)      # (tambien antes: lo mira en la pantalla)
	Game.modales.salir_modal(Game._active_layer)
	Game.recolectar.esconder_mundo(false)
	Game.arena_mapa._desmontar_arena_tactica(acabada)   # la arena y el encuadre de la camara, a su sitio
	Game.grupo._aplicar_huida(acabada, huyo)
	# ⚠️ LO QUE APILO _montar_pantalla_combate HAY QUE DESAPILARLO AQUI TAMBIEN. El espejo monta la
	# pantalla por el mismo sitio que una pelea de verdad, pero se cierra por OTRA funcion: como esto
	# faltaba, al pulsar Continuar en el espejo la musica de combate (o la de jefe) se quedaba en lo
	# alto de la pila para siempre y te seguia por la mazmorra, con el ambiente mudo encima. Bajar de
	# piso no lo arregla: Musica.poner solo corta la pila al CAMBIAR DE ESCENA, y la mazmorra entera
	# es la misma escena.
	Musica.desapilar()
	Ambiente.pausar(false)
	Game.menus_juego._bloquear_interaccion_jugador()
	Net.jugadores.avisar_combate(false)
	Net.peleas.salir_del_espejo()
	if is_instance_valid(Game._active_layer):
		Game._active_layer.queue_free()
	Game._active_layer = null


# Los tres primeros arrays vienen POR ALIADO, en el orden en que se le pasaron a la pantalla
# (el lider el primero): con quE vida, maná y energia sale cada uno.
func _hay_jefe_en_pelea(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = Game.pelea
	for n in pe.enemigos:
		if is_instance_valid(n) and n.get("es_boss"):
			return true
	return false


func _on_combat_finished(player_won: bool, hp_left: Array = [], mp_left: Array = [],
		energy_left: Array = [], muertos: Array = [], enemy_hp_left: Array = [],
		duenos: Array = [], enemy_estados_left: Array = [], pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	# Se acabo la pelea: vuelve la musica de debajo y suena el remate encima. La huida no lleva
	# remate -- no has ganado, pero tampoco es para tocar la marcha funebre.
	# Se pulso Continuar: se corta el remate y vuelve la musica de debajo POR DONDE IBA. El remate
	# ya sono al aparecer el boton, no aqui (ver combat.final_pelea._end).
	# EN LA SALA (etapa 3) no hay pantalla ni jugador: solo la arena y lo de cada uno (abajo).
	var en_sala: bool = Net.soy_sala
	var acabada: bool = true
	if not en_sala:
		Musica.desapilar()
		Ambiente.pausar(false)
		acabada = Game.arena_mapa._pelea_en_pantalla_acabada()   # antes de soltar la pantalla (ver _olvidar_zona_de_mi_pelea)
		Game.modales.salir_modal(pe.capa)
		Game.recolectar.esconder_mundo(false)
	# La arena se va y la camara vuelve a su sitio. VA EN LOS DOS CIERRES (este y el del espejo):
	# si se quedara puesta, seguirias jugando la mazmorra desde lejos y con un rectangulo pintado.
	Game.arena_mapa._desmontar_arena_tactica(acabada, pe)
	if not en_sala:
		Game.grupo._aplicar_huida(acabada)
		Game.menus_juego._bloquear_interaccion_jugador()  # que la tecla que cerro el combate no ataque otra vez al salir
		Net.jugadores.avisar_combate(false)
	# OJO: Net.peleas.cerrar_pelea() NO va aqui. Es la que le devuelve a cada humano lo que vivio su
	# doble, y lo lee de la ficha del doble... que todavia no se ha actualizado con el resultado
	# (eso pasa unas lineas mas abajo, con hp_left/mp_left/energy_left). Llamandola aqui se les
	# mandaba la vida y el mana con los que ENTRARON: el que se unia salia de la pelea intacto.
	# La HUIDA que entrena Agilidad mide el hueco que le abres a tu perseguidor. En multi el mundo
	# sigue vivo mientras peleas, asi que al salir la distancia puede haber dado un salto enorme
	# (el bicho se movio, o cambiaste de perseguidor) y el primer tick lo cobraria como si lo
	# hubieras abierto corriendo: excelia regalada. Se reinicia la marca, como al cambiar de lider.
	var _pj_huida: Node = get_tree().get_first_node_in_group("player")
	if _pj_huida != null and _pj_huida.has_method("reset_huida"):
		_pj_huida.reset_huida()

	# Como sale CADA UNO. El que cayo (0 de vida) se levanta con 1: queda KO, no muerto. Perderlo
	# para siempre no encaja con que a nadie se le despide, y dejarlo a 0 lo dejaria tumbado sin
	# forma de curarlo (las pociones no reviven). Con 1 punto sales del paso: hay que curarlo antes
	# de la siguiente pelea o vuelve a caer al primer golpe.
	#
	# DERROTA POR HUMANO (multi): 'duenos[i]' dice de que humano es cada aliado (0 = anfitrion). Un
	# humano esta derrotado cuando TODOS sus combatientes cayeron; entonces vuelve al pueblo con la
	# penalizacion (el anfitrion aqui mismo, los demas por _moriste). Se mira la vida REAL, ANTES de
	# levantarla a 1. En solitario todos son dueño 0, asi que equivale al viejo "cayo todo el grupo".
	var vivo_por_dueno: Dictionary = {}   # dueno -> tiene al menos uno en pie
	var existe_dueno: Dictionary = {}     # dueno -> participo en la pelea
	for i in pe.aliados_pjs.size():
		var pj: PersonajeData = pe.aliados_pjs[i]
		var hp: float = float(hp_left[i]) if i < hp_left.size() else -1.0
		var dn: int = int(duenos[i]) if i < duenos.size() else 0
		existe_dueno[dn] = true
		if hp > 0.0:
			vivo_por_dueno[dn] = true
		pj.current_hp = maxf(1.0, hp)
		if i < mp_left.size() and float(mp_left[i]) >= 0.0:
			pj.current_mp = float(mp_left[i])   # el mana gastado persiste al salir
		# La energia gastada/regenerada en combate persiste en la STAMINA de exploracion.
		if i < energy_left.size() and float(energy_left[i]) >= 0.0:
			pj.stamina = float(energy_left[i])
			pj.set_meta("sin_fuelle", false)
		# Y la IMBUICION con las cargas que le queden: el manto sigue puesto al salir de la pelea.
		# Los ESTADOS igual (el veneno no se cura al cerrar la pantalla), y con ellos las cargas de
		# Foco arcano, que son munición y no caducan.
		if i < pe.aliados_cs.size():
			Game.estados_mapa.guardar_imbue_en_ficha(pe.aliados_cs[i], pj)
			Game.estados_mapa.guardar_estados_en_ficha(pe.aliados_cs[i], pj)
	# ¿Cayo mi propio grupo (dueño 0)? Y ¿que PEERS cayeron enteros? (para mandarlos al pueblo).
	var anfitrion_derrotado: bool = existe_dueno.has(0) and not vivo_por_dueno.has(0)
	var peers_derrotados: Array = []
	for dn in existe_dueno:
		if dn != 0 and not vivo_por_dueno.has(dn):
			peers_derrotados.append(dn)
	# El cuerpo del mapa lleva SU propio aguante en variables vivas: hay que recargarselo de la
	# ficha, o el del lider volveria al valor con el que entro al combate.
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("recargar_aguante_lider"):
		pnode.recargar_aguante_lider()

	# Los COOLDOWNS que queden al terminar viajan al siguiente combate (ver _abrir_pelea).
	for i in pe.aliados_pjs.size():
		if i < pe.aliados_cs.size():
			ability_cooldowns_persist[pe.aliados_pjs[i]] = \
				(pe.aliados_cs[i].ability_cooldowns as Dictionary).duplicate()
			# LA MUNICION CARGADA QUE NO SE DISPARO se QUEDA PUESTA para la siguiente (03/10, como una
			# imbuicion): va a la ficha, tambien la del doble de otro humano (le vuelve con el desgaste,
			# PersonajeData.municion_cargada esta en _VUELVE). A la bolsa solo vuelve lo que se QUITO cargando
			# otra encima, y solo la de los MIOS: la del doble vuelve a SU bolsa (Net.partida.desgaste_a_dict).
			pe.aliados_pjs[i].municion_cargada = pe.aliados_cs[i].municion_cargada_dict()
			if Game.party.has(pe.aliados_pjs[i]):
				Game.consumo.devolver_municion_a_bolsa(pe.aliados_cs[i].municion_devolver)

	# AHORA si: las fichas (incluidas las de los DOBLES de otros humanos) ya llevan el resultado,
	# asi que se le puede devolver a cada uno lo suyo y cerrarles el espejo. A los peers DERROTADOS
	# (todo su grupo cayo) se les manda al pueblo en vez de devolverles el desgaste (ver _moriste).
	Net.peleas.cerrar_pelea(peers_derrotados, pe)

	pe.aliados_cs = []
	pe.aliados_pjs = []

	# Los que CAYERON no desaparecen: quedan como cadaver para poder extraerles el cristal
	# (minijuego, Fase 5). El criterio son los 'muertos' que manda el combate, NO player_won:
	# si huyes tras llevarte a dos de cuatro por delante, esos dos estan muertos igual y su
	# cadaver te lo has ganado. Mirando player_won se perderian.
	for i in muertos:
		# Sin tipar: el nodo puede estar ya liberado (ver matar_enemigo_de_combate).
		var n = pe.enemigos[i] if i < pe.enemigos.size() else null
		matar_enemigo_de_combate(n)

	# Los SUPERVIVIENTES (huiste, o te mataron y aun no lo saben): se quedan quietos unos
	# segundos para darte la ventana de escape, y CONSERVAN las heridas que les hiciste.
	for i in pe.enemigos.size():
		if muertos.has(i):
			continue
		# ...salvo los que se han ido con un TRASPASO: esos siguen peleando en la pantalla de otro.
		# Reanudarlos aqui los devolveria al mundo en mitad de esa pelea, con dos maquinas mandando
		# sobre el mismo bicho.
		var n = pe.enemigos[i]   # sin tipar: puede estar liberado
		if not is_instance_valid(n) or not n.has_method("reanudar_tras_combate"):
			continue
		var hp: float = float(enemy_hp_left[i]) if i < enemy_hp_left.size() else -1.0
		# Y los ESTADOS que le dejaste puestos: al que huyes envenenado le sigue corriendo el veneno
		# por el mapa, y puede morirse solo. El espejo de un enemigo (remote_enemy) no los recibe: el
		# que manda sobre ese bicho es su dueño, y es el quien lo tiquea.
		var est: Array = enemy_estados_left[i] if i < enemy_estados_left.size() else []
		n.reanudar_tras_combate(hp, est)
	pe.enemigos.clear()
	_soltar_cola_combate(pe)
	var lugar_ruido: String = pe.piso.lugar if en_sala and is_instance_valid(pe.piso) else ""
	pe.piso = null

	# ALBOROTO: una pelea mete ruido, y mas cuanto mas grande. El fragor llama a la pared: pelear
	# es la forma mas directa de provocar un brote (y de que se te acumule si encadenas combates).
	# (En la sala el ruido es del humano que la abrio: el brote sale delante de el.)
	var causante: int = Net.peleas.causante_alboroto(pe)
	if causante != 0:
		print("[alboroto] la pelea que ejecuto es de %d: su ruido va a su nombre" % causante)
	Game.reloj_pisos.sumar_alboroto(ALBOROTO_COMBATE + ALBOROTO_KILL * float(muertos.size()), causante, lugar_ruido)

	# Quitamos la capa del combate (con la pantalla dentro).
	if is_instance_valid(pe.capa):
		pe.capa.queue_free()
	pe.capa = null

	# ¿DERROTA MIA? Se mira la VIDA, no player_won: al HUIR tambien llega player_won = false
	# (combat.final_pelea._end(false, true)), y huir es una decision legitima que ya pagas perdiendo el
	# combate. Castigar la huida como la muerte seria un error muy facil de colar aqui.
	# Solo cuento MI grupo (dueño 0): en multi, el grupo de cada humano decide SU derrota por
	# separado (los demas ya recibieron _moriste arriba). En solitario, mi grupo es el unico.
	if anfitrion_derrotado:
		Game.muerte.morir_jugador()

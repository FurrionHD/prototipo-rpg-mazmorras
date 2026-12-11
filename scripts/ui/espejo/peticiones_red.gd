# ============================================================
# PETICIONES: vestir maniqui, pedir al remoto, latido y aplicar la accion remota
# (tema de combat_espejo.gd: combat.espejo.peticiones_red; llega a el por _esp)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# LO ULTIMO QUE LE PEDI a ese remoto, para poder REENVIARSELO si no contesta. Un turno remoto que
# se pierde por el camino (su _tu_turno no llego porque su pantalla aun no estaba montada, o su
# respuesta se descarto) dejaba la pelea COLGADA PARA SIEMPRE: nadie mas puede actuar porque el ATB
# esta congelado esperandole. Con el reenvio, el turno se recupera solo.
var _peticion_pendiente: Dictionary = {}
var _espera_acum: float = 0.0
var _reenvios: int = 0   # cuantas veces le he repetido la peticion pendiente (solo para el log)
# NUMERO DE PETICION. Sube con CADA cosa que se le pide a un remoto (su turno, una frase, el
# disparo) y viaja con ella; el remoto lo devuelve en su respuesta. Es lo que distingue "me
# contesta a lo que le acabo de pedir" de "me llega, tarde, la respuesta a lo de hace dos turnos".
#
# Sin esto se perdian turnos, y el camino era este: el espejo contesta y se pone en ADVANCING; si su
# respuesta tarda mas de REENVIO_TURNO el heartbeat le repite la peticion; como ya no esta en
# WAITING_PLAYER, el guardia de turno_mio no aplicaba y le volvia a pintar la barra de acciones de un
# turno YA contestado -> segunda respuesta. Esa segunda llegaba cuando el anfitrion ya esperaba a
# OTRO jugador y, como no se validaba nada, se aplicaba al turno de ese otro: le robaba el turno. Y
# encima dejaba _esperando_a a 0 con el estado en WAITING_PLAYER, que es justo la combinacion que
# apaga el heartbeat (ver _heartbeat_remoto) y deja la pelea muerta.
var _pet_seq: int = 0
# Cada cuanto se le repite la peticion a un remoto que no contesta. Generoso a proposito: un humano
# tarda en decidir, y el reenvio NO le molesta (ver turno_mio, que lo ignora si ya esta eligiendo).
const REENVIO_TURNO := 4.0
const REENVIOS_POR_LINEA := 4   # en el log, una linea cada 16 s de espera


# ESPEJO: le pone al maniqui todo lo que la barra de acciones necesita para ELEGIR, copiado del
# combatiente de VERDAD (el que monta Game.ficha.crear_player_combatant con mi ficha y mi equipo).
#
# TODO LO QUE LOS MENUS CONSULTEN VA AQUI. El maniqui nace con lo minimo (ver _maniqui_de_fila) y
# cada campo que falte no da error: devuelve su valor por defecto y MIENTE en silencio. Asi se
# perdio el DUAL — sin `ability_hands`, ability_hand_indices devuelve [0] y toda la pantalla se
# calculaba a UNA mano: Rafaga a 48 EN en vez de 70, el tooltip con 2 golpes en vez de 4, y la
# puerta de energia dejando pulsar con 48 (el anfitrion la rechazaba y la pelea se quedaba colgada).
#
# La vida, el mana y la energia NO se tocan: de eso manda la instantanea del anfitrion.
func _vestir_maniqui(m: Combatant, real: Combatant) -> void:
	m.abilities_combate = real.abilities_combate
	m.spells = real.spells
	m.magic_amp = real.magic_amp
	m.mana_reduccion = real.mana_reduccion
	# Las MANOS del loadout (dual): set_hands va ANTES de motion_value porque activa la mano 0 y
	# pisa motion_value/ataque_arma/etc. con los de esa mano (que es la principal: mismo valor).
	m.set_hands(real.hands)
	m.ability_hands = real.ability_hands
	m.motion_value = real.motion_value
	# LAS CARGAS DE FOCO Y LOS COOLDOWNS NO SE COPIAN DE AQUI, y es a proposito.
	#
	# 'real' es un Combatant recien creado con la ficha, o sea que su foco vale 0 y su tabla de
	# cooldowns esta VACIA (crear_player_combatant no los siembra: los pone _abrir_pelea /
	# unir_aliado_al_combate despues). Copiarlos de aqui no era medio arreglo, era pintar ceros:
	# el espejo enseñaba TODAS las habilidades listas, pulsabas una que en el anfitrion estaba en
	# cooldown, y alli se rechazaba y salia un BASICO. El mismo agujero que el dual y que el foco,
	# tres veces seguidas y siempre igual: un campo que el maniqui no tiene devuelve su valor por
	# defecto y MIENTE en silencio.
	#
	# Los dos se ganan y se gastan DENTRO de la pelea, asi que cambian turno a turno: viajan en la
	# INSTANTANEA, como la vida (ver _valores, campos 8 y 9).


# LE PIDO ALGO A UN REMOTO (su turno, una frase, el disparo) y me quedo esperando. Se recuerda QUE
# le pedi para poder REPETIRSELO si no contesta: ver _heartbeat_remoto. Un turno remoto perdido
# congelaba la pelea entera para todos.
func _pedir_a_remoto(dueno: int, pet: Dictionary) -> void:
	_pantalla._esperando_a = dueno
	# CADA peticion lleva su numero. Es lo que permite luego distinguir su respuesta de una respuesta
	# rezagada a algo que le pedi antes (ver _pet_seq y aplicar_accion_remota).
	_pet_seq += 1
	pet["seq"] = _pet_seq
	_peticion_pendiente = pet
	_espera_acum = 0.0
	_reenvios = 0
	_pantalla._traza_add("PIDO #%d '%s' al peer %d (para %s)" % [
		_pet_seq, String(pet.get("tipo", "?")), dueno,
		_pantalla._player.nombre if _pantalla._player != null else "?"])
	_enviar_peticion()


func _enviar_peticion() -> void:
	if _pantalla._esperando_a == 0 or _peticion_pendiente.is_empty():
		return
	var pet: Dictionary = _peticion_pendiente
	var seq: int = int(pet.get("seq", 0))
	match String(pet.get("tipo", "")):
		"accion":
			Net.peleas.pedir_accion(_pantalla._esperando_a, int(pet.get("idx", 0)), seq,
				float(pet.get("radio", 0.0)), pet.get("preps", []) as Array, _pantalla.pelea,
				float(pet.get("margen", 0.0)))
		"frase":
			Net.peleas.pedir_frase(_pantalla._esperando_a, int(pet.get("idx", 0)), pet.get("opciones", []),
				String(pet.get("nombre", "")), int(pet.get("largo", 1)), seq, _pantalla.pelea, String(pet.get("apuntar", "")))
		"disparo":
			Net.peleas.pedir_disparo(_pantalla._esperando_a, String(pet.get("nombre", "")), seq, _pantalla.pelea,
				bool(pet.get("reelegir", false)), String(pet.get("apuntar", "")))
		"soltar":
			Net.peleas.pedir_soltar(_pantalla._esperando_a, String(pet.get("nombre", "")), seq, _pantalla.pelea)


# Deja de esperar (llego su respuesta, o se fue).
func _fin_de_espera() -> void:
	_pantalla._esperando_a = 0
	_peticion_pendiente = {}
	_espera_acum = 0.0
	_reenvios = 0


# HEARTBEAT: mientras espero a un remoto, le repito la peticion cada REENVIO_TURNO. Si su pantalla
# no llego a mostrarle el turno (o su respuesta se perdio), esto lo despierta; y si ya esta
# eligiendo, el reenvio se ignora al otro lado y no le molesta. Sin esto, cualquier mensaje perdido
# dejaba la pelea muerta: el ATB esta congelado esperando a alguien que no va a contestar.
func _heartbeat_remoto(delta: float) -> void:
	if _pantalla._esperando_a == 0 or _pantalla._state != _pantalla.State.WAITING_PLAYER or _peticion_pendiente.is_empty():
		_espera_acum = 0.0
		return
	_espera_acum += delta
	if _espera_acum < REENVIO_TURNO:
		return
	_espera_acum = 0.0
	# ¿Se le ha caido la conexion? En su rato de cortesia lo pedido se resuelve solo (fase 5 de la BD).
	if Net.peleas.esta_caido(_pantalla._esperando_a):
		_pantalla.salidas.caido_de_la_red(_pantalla._esperando_a)
		return
	# ¿Sigue en la pelea? Si se fue, sus personajes salen y la pelea continua (no se espera a un
	# fantasma). Si sigue, se le repite lo que le pedi.
	if not Net.peleas.esta_en_mi_pelea(_pantalla._esperando_a, _pantalla.pelea):
		var quien: int = _pantalla._esperando_a
		_fin_de_espera()
		_pantalla.salidas.sacar_a(quien)
		return
	# EL LOG, SIN RUIDO (09/10, logs del 08/10: 254 lineas en los trabajadores, y todas eran gente pensando: ninguna
	# peticion se perdio). Se repite igual cada REENVIO_TURNO, pero se escribe la primera vez y luego cada
	# REENVIOS_POR_LINEA, con lo que lleva esperando.
	_reenvios += 1
	if _reenvios == 1 or _reenvios % REENVIOS_POR_LINEA == 0:
		print("[combate] repito la peticion a %d (%s #%d): lleva %.0f s sin contestar" % [
			_pantalla._esperando_a, String(_peticion_pendiente.get("tipo", "?")),
			int(_peticion_pendiente.get("seq", 0)), REENVIO_TURNO * _reenvios])
	_pantalla._traza_add("REENVIO #%d '%s' al peer %d (sin respuesta en %.0fs)" % [
		int(_peticion_pendiente.get("seq", 0)), String(_peticion_pendiente.get("tipo", "?")),
		_pantalla._esperando_a, REENVIO_TURNO])
	_enviar_peticion()


# Corre en EL ANFITRION: ha llegado la accion que eligio el dueño. Se ejecuta como si la hubiera
# pulsado aqui, reusando las mismas funciones (asi el combate es UNO, sin reglas paralelas).
func aplicar_accion_remota(accion: Dictionary, emisor: int = 0) -> void:
	var tipo: String = String(accion.get("tipo", "?"))
	if _pantalla._espejo or _pantalla._state != _pantalla.State.WAITING_PLAYER or _pantalla._esperando_a == 0:
		# Descartarla EN SILENCIO era lo que dejaba el turno colgado sin dejar rastro. Ahora se dice,
		# y el heartbeat volvera a pedirsela si de verdad seguimos esperando.
		print("[combate] accion remota IGNORADA (%s): espejo=%s estado=%d esperando_a=%d" % [
			tipo, str(_pantalla._espejo), _pantalla._state, _pantalla._esperando_a])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: no estoy esperando (estado=%d, esperando_a=%d)" % [
			tipo, emisor, _pantalla._state, _pantalla._esperando_a])
		return

	# ¿ME CONTESTA A QUIEN LE PREGUNTE? Antes no se miraba, y eso es lo que convertia una respuesta
	# rezagada en un turno robado: llegaba la de un jugador cuando ya se esperaba a otro, se aplicaba
	# al _player de turno (que era del otro) y se consumia su turno sin que el hubiera elegido nada.
	if emisor != 0 and emisor != _pantalla._esperando_a:
		print("[combate] accion remota IGNORADA (%s): la manda el peer %d y yo espero al %d" % [
			tipo, emisor, _pantalla._esperando_a])
		_pantalla._traza_add("DESCARTO '%s': viene del peer %d y espero al %d (respuesta de otro)" % [
			tipo, emisor, _pantalla._esperando_a])
		return

	# ¿ME CONTESTA A LO QUE LE PREGUNTE, Y NO A LO DE ANTES? El numero de peticion lo distingue: una
	# respuesta con un numero viejo es un eco de un turno ya resuelto y hay que tirarla, no aplicarla.
	var seq_pet: int = int(_peticion_pendiente.get("seq", 0))
	var seq_res: int = int(accion.get("seq", 0))
	if seq_res != 0 and seq_pet != 0 and seq_res != seq_pet:
		print("[combate] accion remota IGNORADA (%s): responde a la #%d y la pendiente es la #%d" % [
			tipo, seq_res, seq_pet])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: responde a #%d y pido la #%d (rezagada)" % [
			tipo, emisor, seq_res, seq_pet])
		return

	# ¿Y ME CONTESTA LO QUE LE PREGUNTE? Un "atacar" retrasado cuando lo pendiente es una FRASE se
	# colaba por el `_:` de mas abajo y se resolvia como un ataque, saltandose el recitado.
	var pendiente: String = String(_peticion_pendiente.get("tipo", ""))
	if not _encaja_con_lo_pedido(tipo, pendiente):
		print("[combate] accion remota IGNORADA (%s): lo pendiente era '%s'" % [tipo, pendiente])
		_pantalla._traza_add("DESCARTO '%s' del peer %d: lo pendiente era '%s' (no encaja)" % [
			tipo, emisor, pendiente])
		return

	# EN EL MAPA: donde dejo su personaje al elegir, sellado con esta misma respuesta. Se apunta YA,
	# antes de resolver nada, porque el golpe se resuelve desde ahi. Nunca tumba la accion: una
	# posicion rara se recorta, no se rechaza (ver turno_mapa.anotar_pos_remota).
	if accion.has("pos"):
		_pantalla.turno_mapa.anotar_pos_remota(_pantalla._player, accion.get("pos", []))

	# Y LAS PUERTAS SE MIRAN AQUI TAMBIEN. Una accion que llega por red no puede validarse solo en el
	# boton del otro lado: su pantalla es un espejo y puede ir un paso por detras (o llevar una version
	# donde esa puerta no existia). El Silencio se saltaba entero por aqui -- el invitado tiraba
	# habilidades silenciado y esta maquina se las resolvia sin rechistar.
	#
	# Las dos puertas son EXACTAMENTE las de _accion_disponible, ni una mas: bloquean EMPEZAR una
	# jugada, no terminar la que ya estaba en marcha. Un conjuro a medias se sigue recitando aunque te
	# silencien (aqui y en local: es la misma regla), o el invitado perderia el mana por un camino que
	# al de al lado no le pasa.
	# (Enraizado en el mapa no bloquea nada: solo clava en el sitio, ver combat._pasa_el_turno.)
	var bloqueada: bool = (tipo == "habilidad" and (_pantalla._player.silenciado())) \
		or (tipo == "magia" and _pantalla._player.silenciado())
	# ENROSCADO (el ciempies, en el mapa): solo vale pasar; cualquier otra cosa se queda en forcejear.
	if _pantalla._player.enroscado() and tipo != "esperar":
		print("[combate] '%s' de %s rechazada: esta enroscado" % [tipo, _pantalla._player.nombre])
		_fin_de_espera()
		_pantalla.acciones._accion_esperar()
		return
	if bloqueada:
		print("[combate] '%s' de %s rechazada: esta silenciado o enraizado" % [tipo, _pantalla._player.nombre])
		_pantalla._traza_add("RECHAZO '%s' del peer %d: %s no puede (silencio/enraizado)" % [
			tipo, emisor, _pantalla._player.nombre])
		_fin_de_espera()
		_pantalla.acciones._accion_atacar()   # no se pierde el turno: el basico siempre esta (y enraizado, pasa)
		return
	_pantalla._traza_add("RECIBO #%d '%s' del peer %d -> la aplico a %s" % [
		seq_res, tipo, emisor, _pantalla._player.nombre if _pantalla._player != null else "?"])
	_fin_de_espera()
	var obj: int = int(accion.get("obj", -1))
	if obj >= 0 and obj < _pantalla._enemies.size():
		_pantalla._target_idx = obj
	match String(accion.get("tipo", "atacar")):
		"atacar":
			# EL BASICO TIENE SU CASO. Antes caia por el `_:` del final y se resolvia igual (es lo que
			# hace ese saco roto), pero soltando el aviso de "tipo desconocido" — 134 en una sesion del
			# playtest del 19/09. Y ese aviso esta puesto para delatar que las dos maquinas llevan
			# versiones distintas: con 134 falsos no delata nada.
			# EN EL MAPA, su pantalla le dejo pegar con lo que veia. Si con la posicion sellada no llega,
			# se apunta y se resuelve igual: nunca se rechaza un turno (congelaria la pelea).
			if not _pantalla.turno_mapa.llega(_pantalla._player, _pantalla._objetivo()):
				_pantalla._traza_add("ATACAR de %s FUERA DE ALCANCE aqui (hueco %.0f, alcance %.0f): lo resuelvo igual" % [
					_pantalla._player.nombre,
					_pantalla.turno_mapa.hueco_entre(_pantalla._player, _pantalla._objetivo()),
					_pantalla.turno_mapa.alcance_de(_pantalla._player)])
			_pantalla.acciones._accion_atacar()
		"esperar":
			_pantalla.acciones._accion_esperar()
		"defender":
			_pantalla.acciones._accion_defender()
		"huir":
			_pantalla.acciones._accion_huir()
		"habilidad":
			# Se busca en SU loadout (el doble lleva su mismo equipo): asi nadie puede colar una
			# habilidad que su personaje no tiene.
			var ruta: String = String(accion.get("ruta", ""))
			var elegida: AbilityData = null
			for ab in _pantalla._player.abilities_combate:
				if ab != null and String(ab.resource_path) == ruta:
					elegida = ab
					break
			if elegida != null:
				# EN EL MAPA, a donde la apunto (sellado): la huella se rehace aqui desde su posicion.
				if accion.has("apunte"):
					_pantalla.turno_mapa.ataque_enemigo.anotar_apunte(accion.get("apunte", []))
				var ia_h: int = int(accion.get("aliado", -1))
				_pantalla._hab_aliado = _pantalla._aliados[ia_h] if ia_h >= 0 and ia_h < _pantalla._aliados.size() else null
				# (10/11) PROVOCADO: la sala lo vuelve a mirar con el apunte sellado. Si no pilla a quien le provoco, no se
				# pierde el turno: pega su basico a el (su objetivo fijado).
				if _provocado_no_deja(_pantalla.turno_mapa.apuntado.bloqueo_provocado(elegida, _pantalla._player), tipo, emisor):
					return
				_pantalla.habilidades._usar_habilidad(elegida)
			else:
				_pantalla.acciones._accion_atacar()   # ya no la tiene: no se pierde el turno
		"magia":
			# Empieza a recitar. El hechizo se busca en SU loadout (mismo criterio que las
			# habilidades: nadie puede colar una magia que su personaje no lleva).
			var ruta_s: String = String(accion.get("ruta", ""))
			var hechizo: SpellData = null
			for sp in _pantalla._player.spells:
				if sp != null and String(sp.resource_path) == ruta_s:
					hechizo = sp
					break
			if hechizo != null:
				# El destinatario viaja como indice en _aliados (igual que la pocion). -1 = a si mismo.
				var ia_m: int = int(accion.get("aliado", -1))
				var al_m: Combatant = _pantalla._aliados[ia_m] if ia_m >= 0 and ia_m < _pantalla._aliados.size() else null
				# EN EL MAPA, el sitio que apunto (sellado). Sin el, false: aqui no se apunta por el.
				_pantalla.magia.nodos_magia.voragine.de_la_red(_pantalla._player, accion)   # (11/12) Dos pozos: su pozo de salida
				var pt_m: Array = accion.get("punto", [])
				if pt_m.size() >= 2:
					_pantalla.turno_mapa.apunte = Vector2(float(pt_m[0]), float(pt_m[1]))
					_pantalla.turno_mapa._hay_apunte = true
					if _provocado_no_deja(_pantalla.turno_mapa.apuntado.bloqueo_provocado(null, _pantalla._player, hechizo), tipo, emisor):
						return
				_pantalla.magia._elegir_hechizo(hechizo, al_m,
					Vector2(float(pt_m[0]), float(pt_m[1])) if pt_m.size() >= 2 else false)
			else:
				_pantalla.acciones._accion_atacar()   # ya no lo lleva: no se pierde el turno
		"frase":
			# Ha respondido al examen de una frase. Quien dice si acerto soy YO: la frase correcta
			# nunca sale de aqui, solo vuelve el texto que eligio.
			if _pantalla._cast_spell == null or _pantalla._cast_index >= _pantalla._cast_spell.longitud():
				return
			# El sitio de un conjuro que entro sin el: lo eligio antes de esta frase.
			var pt_f: Array = accion.get("punto", [])
			if pt_f.size() >= 2:
				_pantalla.magia.disparo_magia.aplicar_reapunte(Vector2(float(pt_f[0]), float(pt_f[1])), null)
			_pantalla.magia.canto._responder_frase(String(accion.get("texto", "")), _pantalla._cast_spell.frases[_pantalla._cast_index])
		"cancelar":
			# Se ha echado atras ANTES de recitar nada: el conjuro se cae sin coste y le devuelvo el
			# turno entero. Con una frase ya recitada NO se acepta (solo puede ser un eco: el boton
			# no existe a partir de la segunda).
			if _pantalla._cast_spell == null or _pantalla._cast_index > 0:
				return
			_pantalla.magia.estado_magia._limpiar_casteo()
			_pantalla._update_hp()
			_pantalla.turno_jugador._pedir_accion_del_turno()
		"disparar":
			if _pantalla._cast_spell == null:
				return
			# Lo recolocado y el aliado nuevo, si los trae (los recorta aplicar_reapunte).
			var pt_d: Array = accion.get("punto", [])
			var ia_d: int = int(accion.get("aliado", -1))
			_pantalla.magia.disparo_magia.aplicar_reapunte(Vector2(float(pt_d[0]), float(pt_d[1])) if pt_d.size() >= 2 else null,
				_pantalla._aliados[ia_d] if ia_d >= 0 and ia_d < _pantalla._aliados.size() else null)
			_pantalla.magia._disparar_hechizo()
		"soltar":
			# Su carga, con SU objetivo (_target_idx ya viene puesto de accion["obj"], arriba).
			if _pantalla._player.charging == null:
				_pantalla.acciones._accion_atacar()   # se la interrumpieron entre medias: no se pierde el turno
			else:
				_pantalla.habilidades.municion_hab._soltar_la_carga()
		"cargar":
			# (04/12, SALA DUENA) La municion la saca la SALA de SU bolsa (Net.cartera.cobrar_de), con las calidades que
			# tenga de verdad: antes la sacaba su juego y la sala se creia las calidades que le mandaba.
			var md_c: MunicionData = load(String(accion.get("ruta", ""))) as MunicionData
			var ab_c: AbilityData = load(String(accion.get("hab", ""))) as AbilityData 				if String(accion.get("hab", "")) != "" else null
			var hab_c: AbilityData = ab_c if ab_c != null else Game.HAB_CARGAR
			var r_c: Dictionary = Net.cartera.cobrar_de(_dueno_de(emisor), "sacar_municion",
				[md_c.resource_path if md_c != null else "", int(hab_c.cargar_municion)])
			if md_c != null and bool(r_c.get("ok", false)):
				_pantalla.habilidades.municion_hab.aplicar_carga(hab_c, md_c, r_c["res"] as Array)
			else:
				_pantalla.acciones._accion_atacar()
		"untar":
			# (04/12) La untura la gasta la SALA de su bolsa.
			var cons_u: ConsumableData = load(String(accion.get("ruta", ""))) as ConsumableData
			var ab_u: AbilityData = load(String(accion.get("hab", ""))) as AbilityData 				if String(accion.get("hab", "")) != "" else null
			if cons_u != null and cons_u.es_untura() and bool(Net.cartera.cobrar_de(_dueno_de(emisor),
					"gastar_consumible", [cons_u.resource_path]).get("ok", false)):
				_pantalla.habilidades.municion_hab.aplicar_untura(ab_u if ab_u != null else Game.HAB_UNTAR, cons_u)
			else:
				_pantalla.acciones._accion_atacar()
		"objeto":
			var cons = load(String(accion.get("ruta", "")))
			var ia: int = int(accion.get("aliado", -1))
			var al: Combatant = _pantalla._aliados[ia] if ia >= 0 and ia < _pantalla._aliados.size() else _pantalla._player
			# (04/12) La pocion la gasta la SALA de su bolsa; si ya no la tiene, ataca de basico (no se pierde el turno).
			if cons is ConsumableData and bool(Net.cartera.cobrar_de(_dueno_de(emisor), "gastar_consumible",
					[(cons as Resource).resource_path]).get("ok", false)):
				_pantalla.objetos._usar_objeto(cons, al, false)
			else:
				_pantalla.acciones._accion_atacar()
		_:
			# Un tipo de accion que esta maquina no conoce. Atacar de basico es lo correcto (no se
			# puede colgar la pelea por eso), pero en silencio era otro "se tira un basico solo" sin
			# rastro: si las dos puntas van con versiones distintas, esto es lo unico que lo delata.
			push_warning("[multi] accion remota de tipo desconocido '%s': ataca de basico"
				% String(accion.get("tipo", "")))
			_pantalla.acciones._accion_atacar()


# ¿La respuesta que llega es de la clase de lo que se pidio? Un turno ("accion") admite cualquiera de
# las acciones del menu; una FRASE solo admite la frase, y el DISPARO solo el disparo. Mezclarlos era
# lo que dejaba que un "atacar" rezagado se resolviera en mitad de un recitado.
# (10/11, tanda 4) La sala vuelve a mirar la PROVOCACION de lo que le llega: 'motivo' = CombatTactico._TApuntado.bloqueo_provocado ("" =
# vale). Si no vale (su pantalla se lo dejo con otra posicion, o un cliente viejo), no se rechaza el turno -congelaria la
# pelea-: pega su basico a quien le provoco (su objetivo fijado). Devuelve true si lo ha cambiado.
# De QUIEN es lo que se gasta: el que manda la accion (o al que se esperaba, si llega sin emisor).
func _dueno_de(emisor: int) -> int:
	return emisor if emisor != 0 else int(_pantalla._esperando_a)


func _provocado_no_deja(motivo: String, tipo: String, emisor: int) -> bool:
	if motivo == "":
		return false
	_pantalla._traza_add("'%s' del peer %d de %s NO pilla a quien le provoca (%s): pega su basico" % [
		tipo, emisor, _pantalla._player.nombre, motivo])
	_pantalla._set_log("%s. %s se lanza a por él. 💢" % [motivo, _pantalla._player.nombre])
	_pantalla.acciones._accion_atacar()
	return true


func _encaja_con_lo_pedido(tipo: String, pendiente: String) -> bool:
	match pendiente:
		# La frase admite tambien el "cancelar": desde el examen de la PRIMERA se puede volver atras.
		"frase":   return tipo in ["frase", "cancelar"]
		"disparo": return tipo == "disparar"
		# Soltar una carga no admite nada mas: ese turno no tiene otra accion posible.
		"soltar":  return tipo == "soltar"
		"accion":  return tipo in ["atacar", "esperar", "defender", "huir", "habilidad", "magia", "objeto", "cargar", "untar"]
		_:         return true   # peticion sin tipo conocido: no se bloquea nada

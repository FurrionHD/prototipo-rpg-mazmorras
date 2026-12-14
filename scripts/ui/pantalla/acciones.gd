# ============================================================
# LAS ACCIONES: atacar, el basico, flechas, esperar, defender y huir
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const _TVacio = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const CombatBasico = preload("res://scripts/ui/combat_basico.gd")
const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# Huir (KAN-55): entrar agotado dificulta la huida (la probabilidad se multiplica).
const FLEE_EXHAUSTED_MULT := 0.6
# El basico REGENERA energia: es la "recarga" entre habilidades. Subido de 12 a 28 (KAN-57
# rebalance): las habilidades ahora gastan mucho mas, asi que pegar basico tiene que devolver
# energia de verdad -> el ritmo es habilidad -> un par de basicos para recargar -> habilidad,
# en vez de spamear habilidades. PROVISIONAL -> Excel.
# (20/11) Subido un 30 % a todas las armas (28 -> 36; las de 35 -> 45 y las de 42 -> 55): el simulador vio que todas
# empezaban el 49-73 % de sus turnos sin energia para su habilidad mas barata (el jefe: "subir la energia por golpe de las
# armas en general para que no tengan que pegar tantos basicos").
const ATTACK_ENERGY_REGEN := 36.0
# PASAR el turno en el mapa tambien repone energia (lo pidio el usuario el 24/09), pero MENOS que
# pegar: si repusiera lo mismo, quedarse quieto saldria gratis. Fraccion de lo que da tu basico.
const PASAR_ENERGIA_FRAC := 0.5

# Sistema de ACCIONES (KAN-55): barra con Atacar / Magia / Defender / Huir. Se
# genera por codigo (convencion: UI por codigo por ahora) y es de datos, asi
# futuras acciones (habilidades, objetos) solo añaden una entrada.
enum Action { ATTACK, HABILIDAD, MAGIC, DEFEND, OBJETO, FLEE }


# Despacha la accion elegida (solo en tu turno).
func _on_action(id: int) -> void:
	if _pantalla._state != Mod.State.WAITING_PLAYER:
		return
	match id:
		Action.ATTACK:
			if _pantalla.turno_jugador._accion_disponible(Action.ATTACK):
				_accion_atacar()
		Action.DEFEND: _accion_defender()
		Action.FLEE:
			if _pantalla.turno_jugador._huir_es_pasar():
				_accion_esperar()
			else:
				_accion_huir()
		Action.MAGIC: _pantalla.magia._accion_magia()
		Action.HABILIDAD: _pantalla.habilidades._accion_habilidad()
		Action.OBJETO: _pantalla.objetos._accion_objeto()


# El boton reutilizado (antes "Atacar") cierra la pantalla al terminar el combate.
func _on_continue_pressed() -> void:
	if _pantalla._state != Mod.State.FINISHED:
		return
	# EN UN ESPEJO NO SE REPARTE NADA. Esta pantalla no simula la pelea: solo la pinta, y sus
	# combatientes son maniquies que traen lo que se ve y nada mas. Todo lo de abajo (arrastrar el
	# goteo de las pociones, tirar por las pasivas slayer de cada bicho abatido, decir con cuanta
	# vida sale cada uno) lo resuelve el ANFITRION, que es quien lleva la pelea. Ejecutarlo aqui
	# seria repartir premios dos veces y sobre datos que no son.
	#
	# Lo unico que hace el espejo al pulsar Continuar es CERRAR SU PANTALLA, y cerrarla de verdad:
	# antes se quedaba con un "esperando..." y el boton apagado hasta que el anfitrion pulsaba el
	# suyo, o sea que el final de la pelea lo decidia otro por ti. Lo que vivieron tus personajes
	# viene igual, por el camino de siempre (Net.peleas.salir_del_espejo se lo pide al anfitrion y llega en
	# _devolver_desgaste); no hace falta seguir mirando la pantalla para cobrarlo.
	if _pantalla._espejo:
		_pantalla.combat_finished.emit(false, [], [], [], [], [], [], [])
		if not _pantalla._injected:
			_pantalla.queue_free()
		return
	# Si sobrevives, la cura/maná de poción que quedaba a medias se arrastra a fuera de
	# combate (no se malgasta). Si caiste, no hay nada que arrastrar. (KAN-57)
	# CADA superviviente arrastra la SUYA a su ficha: la cola de goteo del mapa es por persona.
	for c in _pantalla._aliados_vivos():
		var pj_c: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		if pj_c == null:
			continue   # combatiente de prueba (F6): no tiene ficha a la que arrastrar nada
		Game.consumo.arrastrar_regen(c.regen_pendiente(), pj_c, c.regen_turnos_pendientes())
		Game.consumo.arrastrar_regen_mana(c.regen_mana_pendiente(), pj_c, c.regen_mana_turnos_pendientes())
	# Quien cayo y con cuanta vida se queda cada superviviente (huir no los cura: te vuelves a
	# encontrar al mismo bicho herido que dejaste).
	var muertos: Array = []
	var hp_left: Array = []
	var estados_left: Array = []
	for i in _pantalla._enemies.size():
		var e_muerto: bool = not _pantalla._enemies[i].is_alive()
		# Los INVOCADOS (Rey Slime) van SIEMPRE como muertos: no tienen nodo en la mazmorra, asi que
		# no dejan cadaver que reanimar. Ademas, si el slot reutiliza el hueco de un enemigo real que
		# cayo, forzarlo a muerto evita que Game reanime al original (con la vida del invocado) al huir.
		# EN EL MAPA (28/09) el invocado SI tiene nodo, el suyo (Game.en_pelea.dar_cuerpo_a_cria): va como cualquiera, y
		# el que sobrevive se deshace en baba al reanudarlo (enemy.reanudar_tras_combate, meta 'cria_brote').
		if e_muerto:
			muertos.append(i)
		# (La pasiva slayer de cada abatido se tira en _end, no aqui: ver alli.)
		hp_left.append(_pantalla._enemies[i].current_hp)
		estados_left.append(StatusEffects._TInstancias.estados_que_salen(_pantalla._enemies[i].statuses))
	# Como sale cada uno de los tuyos, por indice (el mismo orden que llego a setup()).
	var mi_hp: Array = []
	var mi_mp: Array = []
	var mi_en: Array = []
	# De qué HUMANO es cada aliado (0 = el anfitrion), paralelo a mi_hp. Con esto Game reparte la
	# muerte POR HUMANO: cada uno cuyo grupo entero cayo vuelve al pueblo con su castigo.
	var mi_duenos: Array = []
	for c in _pantalla._aliados:
		# La vida que sale de la pelea tiene que estar en su escala DE VERDAD. Si alguien termina con
		# la Guardia de carne puesta, su max_hp y su vida estan al doble (ver Combatant), y volcarlos
		# asi le regalaba vida o se la recortaba el clamp del siguiente combate.
		c.deshacer_escalados_hp()
		mi_hp.append(c.current_hp)
		mi_mp.append(c.current_mp)
		mi_en.append(c.current_energy)
		mi_duenos.append(int(_pantalla.salidas._dueno_aliado.get(c, 0)))
	_pantalla.combat_finished.emit(_pantalla.final_pelea._player_won, mi_hp, mi_mp, mi_en, muertos, hp_left, mi_duenos, estados_left)
	# Si lo abrio Game, el cierra la capa; si es prueba (F6), nos cerramos solos.
	if not _pantalla._injected:
		_pantalla.queue_free()


# MANÁ AL PEGAR: cada golpe de arma que ACIERTA (basico, golpe de habilidad o contraataque)
# devuelve un pellizco PLANO de maná (StatsMath.MP_BASE). Recuperarlo es CONSECUENCIA de pelear,
# no de esperar plantado. Es un pellizco pequeño a proposito: el maná de verdad lo dan el arma
# magica (goteo por turno) y los nucleos de los que matas, que tambien escalan con ella. Sin
# baston ni varita se puede castear, pero a cuentagotas.
# Devuelve lo ganado (0 si el jugador no tiene maná: un guerrero puro).
func _ganar_mana_golpe(basico: bool = false) -> float:
	if _pantalla._player.max_mp <= 0.0 or _pantalla._player.current_mp >= _pantalla._player.max_mp:
		return 0.0
	var antes: float = _pantalla._player.current_mp
	# EL BASICO DEL BASTON / CON VARITA (23/11): un % del mana maximo (Combatant.mana_golpe_pct); si no, el pellizco plano.
	var cuanto: float = StatsMath.mp_por_golpe()
	if basico:
		# (23/11) + lo del arbol del baston (piso 4 de cada nivel: +0,5 puntos)
		cuanto = maxf(cuanto, (_pantalla._player.mana_golpe_pct + _pantalla.arbol_basico.mana_extra(_pantalla._player)) * _pantalla._player.max_mp)
	_pantalla._player.regen_mana(cuanto)
	return _pantalla._player.current_mp - antes


func _accion_atacar() -> void:
	if _pantalla.espejo.volcado_red._enviar_si_espejo("atacar"):
		return
	# ENRAIZADO: el basico se convierte en CEDER EL TURNO. Va aqui abajo, DESPUES del envio al
	# espejo, y no en el boton: el anfitrion despacha por esta misma funcion el "atacar" que le
	# manda el invitado (ver aplicar_accion_remota), asi que atajando arriba el invitado pasaria
	# turno en su pantalla y el anfitrion le resolveria un ataque. Una sola autoridad, un solo sitio.
	# Objetivo capturado una vez (ver _usar_habilidad): el golpe va a quien elegiste.
	_pantalla.habilidades.tiro.fijar_quieto(_pantalla._player)   # (03/12) PLANTADO
	var obj: Combatant = _pantalla._objetivo()
	# A DISTANCIA EN EL MAPA (02/10): el disparo se lo come el primer enemigo que se cruce en la linea (puede no ser
	# el elegido), y el virote de la ballesta sigue al de detras. Cada uno con su escala (quemarropa, perforar).
	var blancos: Array = [{"c": obj, "escala": 1.0, "nota": ""}]
	if _pantalla._player.a_distancia:
		var b: Array = _pantalla.turno_mapa.disparos.blancos_del_disparo(_pantalla._player, obj)
		if not b.is_empty():
			blancos = b
			obj = b[0]["c"]
	elif _pantalla._player.fac("barrido") > 0.0:
		# (23/11) BARRIDO (arbol del basico del mandoble): el basico barre un cono hacia el objetivo; los demas de dentro
		# se llevan el % de la facultad.
		for e in _pantalla.arbol_basico.barridos(_pantalla._player, obj):
			blancos.append({"c": e, "escala": _pantalla._player.fac("barrido"), "nota": "barrido"})
	# Excelia: atacar sube Fuerza aunque el enemigo esquive (has practicado el
	# golpe). arma_factor = motion_value de la MANO ACTIVA (KAN-82); tope fisico (5).
	var arma_factor: float = _pantalla._player.motion_value
	var pj_atacante: PersonajeData = Game.estados_mapa.pj_de_combatant(_pantalla._player)
	Game.excelia.ganar_golpe(_pantalla._reto(obj, pj_atacante) * arma_factor, pj_atacante, _pantalla._player)
	var con_arma: String = _pantalla._player.current_hand_name()
	if con_arma == "":
		con_arma = "los puños"   # sin arma salia "golpea con  e inflige" (pase de textos 06/11)
	# EL GESTO DEL ARMA. Sale por el mismo camino que el basico de un bicho: sin habilidad, manda
	# como pega el que pega (Combatant.fx_basico), que en el jugador lo pone la MANO ACTIVA. Por eso
	# en dual cada golpe se ve con su arma sin tener que preguntarlo aqui.
	var estilo_bas: int = _pantalla.efectos._estilo_de_habilidad(null, _pantalla._player)
	# LA MUNICION CARGADA (Cargar): este disparo gasta una y pega con su bonus (a todos los que se coma: el
	# virote que atraviesa es el mismo virote). Sin cargadas, la normal.
	var tiro: Dictionary = _pantalla._player.disparar_municion() if _pantalla._player.a_distancia else {}
	if not tiro.is_empty():
		var md_t: MunicionData = tiro["md"]
		con_arma = "%s (%s)" % [con_arma, md_t.nombre.to_lower()]
		for bl in blancos:
			bl["escala"] = float(bl["escala"]) * (1.0 + md_t.dano_bonus)
	var aciertos: Array = []
	# DE QUE ES LA PUNTA (madera o el metal cargado): viaja en la semilla del golpe (DistanciaAire.semilla_con_punta).
	var semilla_fx: int = DistanciaAire.semilla_con_punta((randi() & 0x3FFFFFFF) | 1, tiro.get("md")) \
		if _pantalla._player.a_distancia else 0
	for i in blancos.size():
		# El virote que ATRAVIESA al primero no se clava en el: asoma por su espalda y sigue al de detras.
		var estilo_i: int = CombatFX.Estilo.VIROTE_PASA \
			if estilo_bas == CombatFX.Estilo.VIROTE and i < blancos.size() - 1 else estilo_bas
		aciertos.append(_golpe_basico(blancos[i]["c"], float(blancos[i]["escala"]), String(blancos[i]["nota"]), i == 0,
			estilo_i, con_arma, arma_factor, pj_atacante, semilla_fx))
	# (23/11) EL ARBOL DEL BASICO, despues del golpe: el BASICO DOBLE (daga, espada corta: con dos del mismo tipo, la otra
	# mano pega tambien, con su propio arbol) y el ESCUDAZO DE SEGUIDA (espada larga con escudo).
	if bool(aciertos[0]) and obj.is_alive():
		var dob: float = _pantalla._player.fac("doble")
		if dob > 0.0 and _pantalla.arbol_basico.dos_del_mismo_tipo(_pantalla._player) and randf() < dob:
			var idx: int = _pantalla._player._hand_idx
			_pantalla._player.set_active_hand(1 - idx)
			_golpe_basico(obj, float(_pantalla.arbol_basico.param_mano(_pantalla._player, "doble", "dano", 0.5)), "golpe doble", false,
				_pantalla.efectos._estilo_de_habilidad(null, _pantalla._player), _pantalla._player.current_hand_name(), _pantalla._player.motion_value, pj_atacante)
			_pantalla._player.set_active_hand(idx)
			CombatBasico._salta("doble")
	if bool(aciertos[0]) and obj.is_alive() and _pantalla._player.fac("escudazo") > 0.0 and _pantalla._player.defend_defense > 0.0 			and randf() < _pantalla._player.fac("escudazo"):
		_escudazo_basico(obj)
	# DONDE SE QUEDA LA FLECHA DE MATERIAL: clavada en el ultimo al que le entra (el segundo, si el virote lo
	# atraviesa) o, si el ultimo la esquiva, en el suelo detras de el. Se apunta para tirar al acabar si se rompe.
	if not tiro.is_empty():
		var ultimo: int = blancos.size() - 1
		var clavada: Combatant = blancos[ultimo]["c"] if bool(aciertos[ultimo]) else null
		var al_suelo: Vector2 = _pantalla.turno_mapa.disparos.detras_de(_pantalla._player, blancos[ultimo]["c"])
		_pantalla._player.municion_disparada.append({"md": tiro["md"], "cal": int(tiro["cal"]), "en": clavada, "pos": al_suelo})
	_pantalla.magia.textos_magia._gastar_imbue()   # blandir el arma gasta un uso, acierte o falle
	# DURABILIDAD: blandir el arma la desgasta (acierte o falle: has dado el golpe). Los puños
	# (main vacio) no se gastan (lo filtra Game.desgaste.desgastar_arma).
	Game.desgaste.desgastar_arma(_pantalla._player.current_hand_slot(), pj_atacante)
	# El ataque basico REGENERA energia (KAN-57): te "cargas" pegando. Las armas PESADAS reponen mas
	# por golpe (su energia_regen propia): pegan menos veces, asi que cada golpe carga mas.
	# (23/11) con la linea del arbol del basico de esta mano (Combatant.arbol_mano: piso 8 y 12 de cada nivel).
	_pantalla._player.regen_energy(_pantalla.arbol_basico.energia(_pantalla._player, _pantalla._player.energia_regen if _pantalla._player.energia_regen > 0.0 else ATTACK_ENERGY_REGEN))
	# (24/11) SALIR DE LAS SOMBRAS: si este basico ha entrado oculto, el sigilo se gasta.
	if aciertos.has(true):
		_pantalla.habilidades.arbol_golpe_hab.gastar_salir_de_sombras(_pantalla._player)
	_pantalla._update_hp()
	_pantalla._player.advance_hand()  # dual-wield: el proximo golpe sera con la otra mano
	_pantalla.turno_jugador._fin_de_eleccion()
	# (09/10, playtest 08/10: cadaveres que no desaparecian) Se rematan TODOS los que ha tocado el basico, no solo el
	# primero: el que atraviesa el virote y el SUBDITO que se pone delante (escudo_subdito cambia el objetivo dentro de
	# _golpe_basico) se morian sin pasar por _morir_enemigo y su cuerpo se quedaba de pie.
	var tocados: Array = [obj]
	for bl in blancos:
		if not tocados.has(bl["c"]):
			tocados.append(bl["c"])
	for v in _pantalla.final_pelea.golpeados_en_la_accion:
		if not tocados.has(v):
			tocados.append(v)
	# EL SET FILO DE AIRE: el golpe a uno sigue por detras con un corte de viento.
	for v in _pantalla.habilidades.efectos_hab.filo_de_aire(_pantalla._player, null, tocados, obj):
		if not tocados.has(v):
			tocados.append(v)
	_pantalla.final_pelea._tras_accion_jugador_varios(tocados)


# EL ESCUDAZO DE SEGUIDA (23/11, arbol del basico de la espada larga): tras el basico, un golpe de escudo que pega con tu
# DEFENSA (Combatant.atk_escudo, como el segundo golpe de Guardia rota) y, como es contundente, puede aturdir o retrasar.
const ESCUDAZO_ATURDIR := 0.12   # PROVISIONAL: lo que aturde un escudo de base (el de la maza)

func _escudazo_basico(obj: Combatant) -> void:
	var def_e: bool = _pantalla.pasivas_mult.enemigo_defiende(obj, _pantalla._player)
	var at_antes: float = _pantalla._player.aturdir_base
	_pantalla._player.aturdir_base = ESCUDAZO_ATURDIR
	var result := StatsMath.resolve_attack(_pantalla._player, obj, def_e, _pantalla._player.atk_escudo())
	_pantalla._player.aturdir_base = at_antes
	if result.evaded:
		_pantalla.efectos._fx_golpe(_pantalla._player, obj, 0.0, false, true, Elementos.Elemento.NINGUNO, CombatFX.Estilo.ESCUDAZO)
		_pantalla._set_log("%s esquiva el escudazo de %s. 💨" % [_pantalla._etq(obj), _pantalla._player.nombre])
		return
	obj.take_damage(result.damage)
	_pantalla.efectos._fx_golpe(_pantalla._player, obj, result.damage, result.crit, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.ESCUDAZO)
	_pantalla.efectos.verdadero.de_golpe(_pantalla._player, obj, result.damage, false)   # (13/12)
	_pantalla.pasivas_mult._apuntar_dano(obj, result.damage, _pantalla._player)
	_pantalla.salidas._dps_add("Escudazo de seguida", result.damage)
	var txt: String = "%s remata con el escudo e inflige %s de daño." % [_pantalla._player.nombre, Mod._n(result.damage)]
	if result.aturde:
		txt += _pantalla.control_golpe._aplicar_aturdir(obj, result.crit)
	_pantalla._set_log(txt)
	CombatBasico._salta("escudazo")


# UN GOLPE DEL BASICO sobre 'obj'. Casi siempre es uno solo; con la ballesta pueden ser dos (el que atraviesa).
# 'escala' rebaja el daño (quemarropa, el segundo del virote) y 'nota' lo cuenta en el registro. Solo el
# 'principal' repone maná: el virote que atraviesa no es un golpe mas de tu turno.
func _golpe_basico(obj: Combatant, escala: float, nota: String, principal: bool, estilo_bas: int,
		con_arma: String, arma_factor: float, pj_atacante: PersonajeData, semilla_fx: int = 0) -> bool:
	# (07/10) EL ESCUDO DE SUBDITOS del Rey tirano: a veces un subdito suyo se pone delante.
	obj = _pantalla.pasivas_mult.escudo_subdito(obj, _pantalla._player)
	# (09/11) Y si lo cubre otro de los suyos (el Muro del florecido), le llega a ese; y si defiende, lo para.
	obj = _pantalla.pasivas_mult.cobertura_enemiga(obj)
	var def_e: bool = _pantalla.pasivas_mult.enemigo_defiende(obj, _pantalla._player)
	# EL ARBOL DEL BASICO (23/11, combat_basico.gd): lo que mira antes (objetivo, tu vida...) y la defensa que ignora;
	# despues, el critico y el aturdir.
	var mult_antes: float = _pantalla.arbol_basico.mult_antes(_pantalla._player, obj)
	var result := StatsMath.resolve_attack(_pantalla._player, obj, def_e, -1.0, 0.0, _pantalla.arbol_basico.penetra(_pantalla._player))
	escala *= _pantalla._player.mult_arbol_basico * mult_antes * _pantalla.arbol_basico.mult_despues(_pantalla._player, result) \
		* (1.0 + _pantalla._player.sigilo("golpe"))   # (24/11) Salir de las sombras (Desaparecer): pegando oculto
	# (27/11, espada larga) EL BASICO DESDE EL BUEY: el Tajo del buey, x1,5, y la postura se gasta.
	var buey_b = _pantalla._player.get_status(StatusEffects.Id.GUARDIA_BUEY)
	if buey_b != null:
		escala *= BUEY_BASICO + float(buey_b.extra("buey_nivel", 0.0))   # (10/12) +1 % por nivel
		_pantalla._log_extra("%s baja la hoja desde el buey: Tajo del buey" % _pantalla._player.nombre)
		if buey_b.gastar_uso():
			_pantalla._player.quitar_estado(StatusEffects.Id.GUARDIA_BUEY)
	# (27/11, espada larga) INERCIA (Corte en cruz): lo guardado para el siguiente ataque, y se gasta.
	if _pantalla._player.extra_siguiente > 0.0:
		escala *= 1.0 + _pantalla._player.extra_siguiente
		_pantalla._player.extra_siguiente = 0.0
	if escala != 1.0:
		result.damage = float(result.damage) * escala
		if result.has("dmg_imbue"):
			result.dmg_imbue = float(result.dmg_imbue) * escala
	_pantalla.pasivas_mult._aplicar_pasivas(result, _pantalla._player, obj)
	_pantalla._debug_ataque(_pantalla._player, obj, result)
	var de_nota: String = " (%s)" % nota if nota != "" else ""
	# EN EL MAPA, el basico del MANDOBLE es un corte SOBRE el enemigo (BarridoAire.TAJO): va por el camino
	# del suelo que se rompe (red, instante del golpe), y ese camino apaga su dibujo viejo.
	# Tambien si lo ESQUIVA: el corte sale al lado, al aire y tenue (con el dibujo viejo salia la raya de antes).
	var corte_mapa: bool = estilo_bas == CombatFX.Estilo.MANDOBLE_TAJO
	if corte_mapa:
		var fc: CombatFormas.Forma = _pantalla.turno_mapa.gestos.forma_corte(_pantalla._player, obj, bool(result.evaded))
		_pantalla.efectos.fijar_suelo(_TVacio.disfrazar(SueloRoto.Tipo.TAJO, _pantalla._player, estilo_bas), fc, (randi() & 0x3FFFFFFF) | 1, 0.0)
	if result.evaded:
		_pantalla._set_log("%s esquiva el golpe de %s. 💨" % [_pantalla._etq(obj), _pantalla._player.nombre])
		_pantalla.efectos._fx_golpe(_pantalla._player, obj, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo_bas, 1.0, false, "",
			AbilityData.Gesto.AUTO, null, semilla_fx)
		if corte_mapa:
			_pantalla.efectos.soltar_suelo()
		var resp_ev: String = _pantalla.pasivas_mult.respuesta_enemiga(obj, _pantalla._player, true, def_e)
		if resp_ev != "":
			_pantalla._set_log(resp_ev)
		return false
	else:
		# (31/10) EL ESCUDO DE CARNE del rey rata: una rata pegada puede llevarse parte del golpe.
		result.damage = _pantalla.pasivas_mult.escudo_carne(obj, float(result.damage), _pantalla._player, estilo_bas)
		result.damage = float(result.damage) * _pantalla.turno_mapa.muros_hab.mult_para(obj, _pantalla._player, _pantalla._player.a_distancia)   # (14/12)
		var vida_antes: float = obj.current_hp
		obj.take_damage(result.damage)
		# (31/10) la imbuicion de FUEGO le quema el musgo al Jabali ancestral.
		if float(result.get("dmg_imbue", 0.0)) > 0.0:
			_pantalla.pasivas_golpe.fuego_al_musgo(obj, _pantalla._player.imbue_elemento)
		_pantalla.efectos._fx_golpe(_pantalla._player, obj, result.damage, result.crit, false,
			_pantalla._player.imbue_elemento if float(result.get("dmg_imbue", 0.0)) > 0.0 \
			else Elementos.Elemento.NINGUNO, estilo_bas, 1.0, false, "", AbilityData.Gesto.AUTO, null, semilla_fx)
		_pantalla.efectos.verdadero.de_golpe(_pantalla._player, obj, result.damage, false, 0.0, float(result.get("parte_imbue", 0.0)))   # (13/12) las runas de Daño final
		_pantalla.pasivas_mult._apuntar_dano(obj, result.damage, _pantalla._player)   # contador oculto de Cazador
		_pantalla.pasivas_golpe._pasiva_al_golpearle(obj, _pantalla._player, result.damage)
		_pantalla.habilidades.tiro.clavar(_pantalla._player, obj)   # (03/12) la flecha se queda clavada
		_pantalla.boca_simas_golpe(_pantalla._player, result.damage)
		# El filo imbuido tambien gasta lo que lo amplificaba (arma de Rayo sobre un Mojado).
		if float(result.get("dmg_imbue", 0.0)) > 0.0:
			_pantalla.magia.textos_magia._gastar_amplificadores(obj, _pantalla._player.imbue_elemento)
		if corte_mapa:
			_pantalla.efectos.soltar_suelo()
		_pantalla.salidas._dps_add("Básico (%s)" % con_arma, result.damage)
		var txt: String
		if result.crit:
			txt = "¡Crítico! %s golpea con %s%s e inflige %s de daño. 💥" % [_pantalla._player.nombre, con_arma, de_nota, Mod._n(result.damage)]
			# Excelia: clavar un critico entrena Agilidad (encontraste el hueco). Escala con el
			# PESO del arma (motion_value): un arma pesada critea poco, asi que cuando SI lo clava
			# entrena mas Agilidad; una ligera critea a menudo y aporta menos por golpe. El factor
			# va CAPADO (ver GAIN_AGILIDAD_CRIT_MV_MAX): ahora que las pesadas critean de verdad,
			# sin tope entrenarian Agilidad de mas.
			var agi_factor: float = minf(arma_factor, Game.GAIN_AGILIDAD_CRIT_MV_MAX)
			Game.excelia.ganar("agilidad", _pantalla._reto(obj, pj_atacante) * agi_factor, Game.GAIN_AGILIDAD_CRITICO,
				Game.recolectar.RETO_MAX_FISICO, pj_atacante)
		else:
			txt = "%s golpea con %s%s e inflige %s de daño." % [_pantalla._player.nombre, con_arma, de_nota, Mod._n(result.damage)]
		# Cuanto de ese daño lo ha puesto la IMBUICION, y si el objetivo era debil/resistente
		# a ella. Sin esto el bonus elemental era invisible: el daño total no lo delata.
		txt += _pantalla.magia.textos_magia._imbue_dmg_txt(result)
		# Aturdir/retrasar (arma contundente): el enemigo pierde tempo (barra ATB).
		# Retraso parcial normal; si el golpe fue CRITICO, aturdimiento completo.
		if result.aturde:
			txt += _pantalla.control_golpe._aplicar_aturdir(obj, result.crit, _pantalla.arbol_basico.arrastre(_pantalla._player))
		# EL ARBOL DEL BASICO: todo lo que pasa tras acertar (estados, energia, los tuyos...).
		txt += _pantalla.arbol_basico.tras_acierto(_pantalla._player, obj, float(result.damage), result, vida_antes)
		# Estados "al golpear" del jugador (arma; futuro: sangrado de cortantes).
		for nom in _pantalla._player.roll_on_hit(obj):
			txt += "  Causa %s a %s." % [nom, _pantalla._etq(obj)]
		# IMBUICION (KAN-58): el elemento de tus golpes puede prender su estado.
		var imb: String = _pantalla._player.roll_imbue(obj)
		_pantalla.magia.nodos_magia.filos.tras_golpe(_pantalla._player, obj, result)   # (10/12) los nodos de los Filos
		_pantalla.magia.nodos_magia.debilidad.tras_golpe(_pantalla._player, obj)   # (10/12) Lo que pierde, lo ganas
		if imb != "":
			txt += "  ⚡ Causa %s a %s." % [imb, _pantalla._etq(obj)]
		# El golpe que conecta REPONE maná (no los que fallan: hay que acertar).
		if principal:
			var mp: float = _ganar_mana_golpe(true)
			if mp > 0.0:
				txt += "  Recupera %s de maná. 🔷" % Mod._n(mp)
		if def_e:
			txt += "  %s estaba en guardia y recibe menos. 🛡️" % _pantalla._etq(obj)
		_pantalla._set_log(txt)
		var resp: String = _pantalla.pasivas_mult.respuesta_enemiga(obj, _pantalla._player, false, def_e)
		if resp != "":
			_pantalla._set_log(resp)
		return true


# LAS FLECHAS Y VIROTES DE MATERIAL QUE SE DISPARARON (02/10): cada una tira si se ROMPE contra lo que se le clavo
# (su dureza contra la del enemigo o la del suelo del piso; el fuego y el veneno las destrozan aparte). Las que
# aguantan se quedan en el suelo DONDE ESTAN (el cuerpo del enemigo, o donde cayo), juntas por tipo y sitio, y solo
# las ve quien lleve arco o ballesta (ver drop_pickup). Lo hace quien lleva la pelea, que es quien sabe donde esta
# cada cuerpo; el suelo lo reparte Net a todos.
func _recoger_flechas() -> void:
	var montones: Dictionary = {}   # "ruta|cal|x|y" -> {md, cal, pos, n}
	var rotas: int = 0
	var quedan: int = 0
	for c in _pantalla._aliados:
		for d in c.municion_disparada:
			var md: MunicionData = d["md"]
			var en: Combatant = d.get("en")
			var dur: float = en.dureza if en != null else MunicionData.dureza_suelo(PisoVivo.numero_de(_pantalla))
			var rompe: float = en.rompe_flechas if en != null else 0.0
			if randf() < md.prob_romper(int(d["cal"]), dur, rompe):
				rotas += 1
				continue
			var pos: Vector2 = Vector2(d.get("pos", Vector2.INF))
			if en != null and _pantalla.turno_mapa.cuerpo_de(en) != null:
				pos = _pantalla.turno_mapa.pies_de(en)
			if pos == Vector2.INF:
				continue   # sin mapa (la fila de siempre) no hay donde dejarla: se pierde como una rota
			var clave: String = "%s|%d|%d|%d" % [md.resource_path, int(d["cal"]), roundi(pos.x), roundi(pos.y)]
			if not montones.has(clave):
				montones[clave] = {"md": md, "cal": int(d["cal"]), "pos": pos, "n": 0}
			montones[clave]["n"] = int(montones[clave]["n"]) + 1
			quedan += 1
		c.municion_disparada.clear()
	for k in montones:
		var m: Dictionary = montones[k]
		# En el piso de ESTA pelea (en la sala, el de sus enemigos: su lugar no es ningun piso).
		Game.al_suelo.soltar_en_suelo(MaterialItem.crear(m["md"], int(m["cal"])), m["pos"], int(m["n"]),
			_pantalla.pelea.piso.lugar if _pantalla.pelea != null and is_instance_valid(_pantalla.pelea.piso) else "")
	if rotas + quedan > 0:
		print("[municion] al acabar: %d rotas, %d quedan en el suelo para recoger" % [rotas, quedan])


# EN EL MAPA, PASAR: te quedas donde has andado y cedes el turno, recuperando algo de energia. Es un
# tipo de accion PROPIO en la red ("esperar") y no un "atacar" o un "huir" que el anfitrion convierta:
# si lo decidiera el con sus posiciones, dos pixeles de diferencia harian que tu pantalla dijera
# Pasar y la suya huyera. Lo que eliges es lo que viaja.
func _accion_esperar() -> void:
	if _pantalla.espejo.volcado_red._enviar_si_espejo("esperar"):
		return
	var basico: float = _pantalla._player.energia_regen if _pantalla._player.energia_regen > 0.0 else ATTACK_ENERGY_REGEN
	_pantalla._player.regen_energy(basico * PASAR_ENERGIA_FRAC)
	# ENROSCADO: pasar es forcejear, con su probabilidad de soltarse (CombatTactico.forcejear).
	if _pantalla._player.enroscado():
		_pantalla._set_log(_pantalla.turno_mapa.agarres.forcejear(_pantalla._player))
	else:
		_pantalla._set_log("%s pasa el turno y recupera el aliento. ⏳" % _pantalla._player.nombre)
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	_pantalla._state = Mod.State.ADVANCING


# PONE EN DEFENSA a 'c' hasta su proximo turno, como el boton Defender. Lo usan el propio Defender y el Voto
# de guardia, que se lo pone a los tuyos de alrededor (25/09). EN EL MAPA SE VE: el gesto de defenderse
# sobre uno mismo (CombatFX.Estilo.DEFENSA), por el camino de los golpes para que lo vean todas las
# maquinas; el muñeco se queda en su postura hasta su turno. Solo cubre por delante: hacia donde mira AHORA.
func _poner_en_defensa(c: Combatant) -> void:
	_pantalla._defendiendo[c] = true
	_pantalla.turno_mapa.impactos.fijar_frente_defensa(c)
	_pantalla.efectos._fx_golpe(c, c, 0.0, false, false, Elementos.Elemento.NINGUNO,
		CombatFX.Estilo.DEFENSA, 1.0, true)


# Accion Defender (KAN-54): mitiga el proximo daño, suma la defensa del escudo y deja los criticos
# en tu contra a la MITAD (no los anula, ver StatsMath.DEFEND_CRIT_MULT) hasta tu siguiente turno.
# Cuesta el turno (no atacas).
func _accion_defender() -> void:
	if _pantalla.espejo.volcado_red._enviar_si_espejo("defender"):
		return
	_pantalla._player.spend_energy(Mod._TSalidas.DEFEND_ENERGY_COST)   # Defender consume energia (KAN-57)
	_poner_en_defensa(_pantalla._player)
	var fac_txt: String = _facultades_al_defender(_pantalla._player)
	if _pantalla._fx != null:
		_pantalla._fx.arrancar_cola()
	_pantalla.espejo.impactos_red._soltar_impactos_red()
	_pantalla._set_log("%s se pone en guardia: recibe menos daño hasta su próximo turno. 🛡️" % _pantalla._player.nombre + fac_txt)
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	_pantalla._state = Mod.State.ADVANCING


# (30/11) LAS FACULTADES DEL BOTON DEFENDER (arbol del basico del escudo) al ponerte en guardia con el boton: las que hacen
# algo YA (Recobrar, Firme, Coraza por cargas, preparar Cargas que anulan, Cubrir al de al lado). Las que saltan al parar un
# golpe van en CombatEnemigos.al_parar. Devuelve lo que añadir al registro.
func _facultades_al_defender(c: Combatant) -> String:
	c.defiende_boton = true
	if c.fac_escudo.is_empty():
		return ""
	var txt: String = ""
	var rec: float = c.fac_e("recobrar")
	if rec > 0.0:
		c.regen_energy(rec * c.max_energy)
		txt += "  Recobra el aliento (+%d de energía)." % roundi(rec * c.max_energy)
	c.fac_resist_def = c.fac_e("firme")
	if c.fac_e("coraza_cargas") > 0.0:
		c.fac_coraza_cargas = int(c.fac_e_param("coraza_cargas", "cargas"))
	if c.fac_e("cargas_anulan") > 0.0 and c.fac_anula_espera <= 0:
		c.fac_anula_lista = true
	var lado: float = c.fac_e("cubrir_lado")
	if lado > 0.0:
		for al in _pantalla._aliados_vivos():
			if al == c:
				continue
			# pegado: en el mapa, a su alcance; en la fila, el de al lado
			var pegado: bool = _pantalla.turno_mapa.llega(c, al)
			if pegado:
				al.fac_capa_lado = maxf(al.fac_capa_lado, lado)
				c.fac_cubiertos.append(al)
		if not c.fac_cubiertos.is_empty():
			txt += "  Cubre a %s." % ", ".join(c.fac_cubiertos.map(func(x): return (x as Combatant).nombre))
	return txt


# El enemigo VIVO mas rapido: el que decide si te escapas. Null si no queda ninguno.
func _mas_rapido() -> Combatant:
	var best: Combatant = null
	for e in _pantalla._vivos():
		if best == null or e.abilities.agilidad > best.abilities.agilidad:
			best = e
	return best


# Accion Huir (KAN-55): intento de escapar. Probabilidad = CONTEST de Agilidad
# (tu Agilidad vs la del enemigo); entrar agotado la reduce. Si funciona, sales
# del combate SIN loot y los enemigos siguen vivos; si fallas, pierdes el turno.
#
# Con varios enemigos se mide contra el MAS RAPIDO de los que siguen en pie, no contra una
# media: de un grupo escapas tanto como te deje el que mejor te alcanza. Promediar haria que
# sumarle tres slimes lentos a un lobo veloz te FACILITARA huir, que es absurdo.
func _accion_huir() -> void:
	# EL QUE HUYE PASA A IR EN CABEZA DE SU GRUPO (12/10, lo pidio el jefe: "que se quede en la posicion desde la que
	# sales"). Se apunta aqui y lo aplica Game al cerrar la pantalla, en la maquina de ese jugador y solo con SU grupo.
	var pj_huye: PersonajeData = Game.grupo.pj_mio_de(_pantalla._player)
	if _pantalla.espejo.volcado_red._enviar_si_espejo("huir"):
		Game.grupo.apuntar_huida(pj_huye, true)   # en un espejo: solo cuenta si de verdad me voy (ver Game)
		return
	var perseguidor: Combatant = _mas_rapido()
	var chance := StatsMath.flee_chance(
		float(_pantalla._player.abilities.agilidad), float(perseguidor.abilities.agilidad))
	if _pantalla._slow_actions_left > 0:
		chance *= FLEE_EXHAUSTED_MULT
	var ok := randf() < chance
	_pantalla.turno_jugador._fin_de_eleccion()
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(_pantalla._player, 0))
	# Excelia: escaparse entrena Agilidad, igual que abrir hueco corriendo por el mapa
	# (player.huida_ruido._tick_huida). Antes esta accion no pagaba NADA a nadie, y era el agujero que se notaba
	# en el playtest: el que va de acompañante no veia subir su Agilidad por mucho que huyerais.
	#
	# Se paga por INTENTARLO, salga o no: el dado decide si escapas, no lo que aprendes de intentarlo,
	# y si solo pagara al lograrlo la Agilidad dependeria de la suerte. Y lo cobra el GRUPO ENTERO,
	# mismo criterio que el mapa: huyendo corren todos, no solo el que va delante. El reto se calcula
	# para CADA UNO (al mas flojo el mismo bicho le exige mas).
	#
	# Lo cobra el GRUPO DE QUIEN HUYE. Si es de otro humano, a sus DOBLES (nunca a mi party ni a mi lider):
	# su ficha le vuelve en el lote. Antes solo pagaba a los mios, y en la pelea de la sala -donde
	# todos son de otros- nadie ganaba nada por huir.
	if dueno != 0:
		for c in _pantalla._aliados:
			var pj_d: PersonajeData = Game.estados_mapa.pj_de_combatant(c) if int(_pantalla.salidas._dueno_aliado.get(c, 0)) == dueno else null
			if pj_d != null:
				Game.excelia.ganar("agilidad", _pantalla._reto(perseguidor, pj_d), Game.GAIN_AGILIDAD_HUIDA_COMBATE,
					Game.recolectar.RETO_MAX_FISICO, pj_d)
	if dueno == 0:
		for pj in Game.party:
			Game.excelia.ganar("agilidad", _pantalla._reto(perseguidor, pj), Game.GAIN_AGILIDAD_HUIDA_COMBATE,
				Game.recolectar.RETO_MAX_FISICO, pj)
	if ok:
		if dueno == 0:
			Game.grupo.apuntar_huida(pj_huye, false)
		# HUIR ES INDIVIDUAL (regla del usuario): si el que escapa es el personaje de OTRO humano,
		# se va EL con los suyos y la pelea sigue para los que quedan. Solo se acaba para todos si
		# con eso no queda nadie en pie.
		if dueno != 0 and _huir_solo(dueno):
			_pantalla._state = Mod.State.ADVANCING
			return
		_pantalla.final_pelea._end(false, true)  # huida: no ganas, pero tampoco es derrota
	else:
		# Se nombra al mas rapido: es quien explica el numero que acabas de ver.
		_pantalla._set_log("%s intenta huir, pero %s se lo impide (tenía un %s %% de probabilidad de huir)." % [
			_pantalla._player.nombre, perseguidor.nombre, Mod._n(roundf(chance * 100.0))])
		_pantalla._state = Mod.State.ADVANCING


# SE VA UN JUGADOR (y con el TODOS sus personajes: hay una pantalla por maquina, el que huye huye
# entero). Devuelve false si con eso no queda nadie de pie -> entonces la pelea acaba para todos.
func _huir_solo(peer: int) -> bool:
	var suyos: Array = []
	for c in _pantalla._aliados:
		if int(_pantalla.salidas._dueno_aliado.get(c, 0)) == peer:
			suyos.append(c)
	if suyos.is_empty():
		return false
	for c in suyos:
		_pantalla.salidas._retirar_aliado(c)
	if _pantalla._aliados_vivos().is_empty():
		return false   # no queda nadie: que se cierre como una huida normal
	var quien: String = suyos[0].nombre if suyos.size() == 1 else "%s y los suyos" % suyos[0].nombre
	_pantalla._set_log("%s escapa de la pelea. 🏃  Los demás seguís peleando." % quien)
	# El turno lo tenia el que se ha ido: pasa a alguien que siga en pie, o las acciones se
	# quedarian colgadas de alguien que ya no esta.
	if _pantalla._huidos.has(_pantalla._player):
		_pantalla._player = _pantalla._aliados_vivos()[0]
	Net.peleas.sacar_de_la_pelea(peer, _pantalla.pelea)   # le devuelve lo suyo y le cierra el espejo (a el solo)
	_pantalla._update_hp()
	return true
const BUEY_BASICO := 1.5   # (27/11) el basico desde la Guardia del buey

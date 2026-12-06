# ============================================================
# ESTADOS, CURAS E IMBUICIONES FUERA DE LA PELEA: lo que se lleva de una pelea a otra y corre en el mapa
# ============================================================
extends Node
const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")   # (06/12) el % de la Magia en las curas


# De quien es este combatiente. null si no es de los tuyos (un enemigo) o si el combate se abrio
# suelto para probar (F6), que no tiene fichas detras.
#
# EN UN ESPEJO no hay _active_player_cs (los personajes de verdad los lleva la maquina que ejecuta
# la pelea), asi que la busqueda de arriba siempre fallaba y TODO lo que depende de la ficha se
# degradaba: el color, el material y sobre todo el muñeco, que no se pintaba en absoluto. Por eso el
# que se unia a una pelea veia cuadrados de color en vez de a sus compañeros. La ficha de escaparate
# la trae el roster y vale para pintar (aspecto + equipo); NO para nada de simulacion, que alli no
# se tira ni un dado.
func pj_de_combatant(c) -> PersonajeData:
	var pe: PeleaViva = PeleaViva.de_combatiente(c)   # su pelea, sea cual sea (etapa 3)
	var i: int = pe.aliados_cs.find(c) if pe != null else -1
	if i >= 0 and i < pe.aliados_pjs.size():
		return pe.aliados_pjs[i]
	if c != null and c is Combatant and c.pj_escaparate is PersonajeData:
		return c.pj_escaparate
	return null


# El inverso: que combatiente de la pelea corresponde a esa ficha. Lo usa el multijugador para
# saber cual de los que pelean es el personaje de otro humano (y pedirle a EL sus acciones).
func combatant_de_pj(pj: PersonajeData) -> Combatant:
	var pe: PeleaViva = PeleaViva.de_ficha(pj)
	var i: int = pe.aliados_pjs.find(pj) if pe != null else -1
	return pe.aliados_cs[i] if i >= 0 and i < pe.aliados_cs.size() else null


# Vuelca en la FICHA lo que su combatiente lleva vivido: vida, maná y aguante. Durante la pelea eso
# vive en el Combatant y solo baja a la ficha AL CERRAR (_on_combat_finished); pero un humano que
# HUYE se lleva las suyas a mitad, y sin esto se le devolverian con las que entro. Mismas reglas
# que el cierre: el que cae se levanta con 1 (queda KO, no muerto).
func volcar_desgaste_en_ficha(pj: PersonajeData) -> void:
	var c: Combatant = combatant_de_pj(pj)
	if c == null:
		return
	c.deshacer_escalados_hp()   # con la Guardia de carne puesta, su vida esta al doble
	pj.current_hp = maxf(1.0, c.current_hp)
	if c.max_mp > 0.0:
		pj.current_mp = c.current_mp
	if c.max_energy > 0.0:
		pj.stamina = c.current_energy
	guardar_imbue_en_ficha(c, pj)
	guardar_estados_en_ficha(c, pj)
	# Y la POCION que le quedara goteando, igual que al pulsar Continuar (combat.acciones._on_continue_pressed). Quien
	# sale por aqui (huye, o cierra su espejo antes que quien ejecuta la pelea -en la de la sala,
	# siempre-) no pasa por aquel, y la cura a medias se perdia. Los estados de curacion no se guardan
	# arriba (StatusEffects._TInstancias.estados_que_salen), asi que no cuenta dos veces.
	if c.is_alive():
		Game.consumo.arrastrar_regen(c.regen_pendiente(), pj, c.regen_turnos_pendientes())
		Game.consumo.arrastrar_regen_mana(c.regen_mana_pendiente(), pj, c.regen_mana_turnos_pendientes())


# La IMBUICION que quede al salir de la pelea se queda en la ficha: dura ENTRE combates. Se llama
# desde los dos caminos de salida -- el cierre normal (_on_combat_finished) y la huida individual
# (volcar_desgaste_en_ficha) -- porque si solo estuviera en uno, escapar te la borraria.
# IMBUIR A ALGUIEN DESDE EL MAPA (fuera de combate). Devuelve el elemento que se le ha puesto.
#
# Las cargas viven en el Combatant, que es de la pelea, pero la imbuicion PERSISTE entre combates por
# diseño (ver guardar_imbue_en_ficha) y la ficha tiene su hueco. Asi que se monta un Combatant de usar
# y tirar que sabe aplicarla y de ahi a la ficha: sin una segunda implementacion que se desincronice
# con la de combat._aplicar_imbuicion, que es la que manda.
#
# Vive aqui y no en el player porque la usan DOS maquinas: la del que la lanza a los suyos, y en multi
# la del dueño del personaje cuando se la pone otro jugador (ver Net.jugadores._apoyarte).
func imbuir_desde_mapa(spell: SpellData, pj: PersonajeData, lanzador: String) -> int:
	var cuerpo: bool = spell.imbue_tipo == 2
	# UNA sola pregunta por el elemento, como en combat._aplicar_imbuicion: los que van al azar dan
	# uno distinto cada vez que se les pregunta, y el aviso tiene que decir el que se ha puesto.
	var elem_id: int = spell.elemento_imbuido()
	var c := Combatant.new(pj.nombre, 1, Abilities.new(), 1.0, 0.0, 0.0, 0.0)
	c.aplicar_imbue(elem_id, spell.imbue_pct, spell.imbue_usos, cuerpo,
		spell.imbue_estado, spell.imbue_prob, spell.imbue_intensidad,
		0.0, false, spell.imbue_spd_mult, spell.imbue_prisma)
	guardar_imbue_en_ficha(c, pj)
	print("[imbuicion] %s imbuye %s de %s a %s desde el mapa: +%d%% durante %d cargas" % [
		lanzador, ("el CUERPO" if cuerpo else "el ARMA"), Elementos.nombre(elem_id), pj.nombre,
		roundi(spell.imbue_pct * 100.0), spell.imbue_usos])
	# Y que se le vea el rastro a los demas: la imbuicion tiene su propio canal de red, y sin esto en
	# la pantalla del compañero seguiria sin teñir hasta el siguiente combate.
	Net.jugadores.anunciar_imbue()
	return elem_id


# APOYO DESDE EL MAPA a UN personaje: imbuir, curar o poner un buff. Devuelve lo que le ha hecho, en
# corto ("" = nada, p.ej. porque estaba KO). Como imbuir_desde_mapa, la usan las dos maquinas: la del
# que la lanza a los suyos y la del dueño del personaje cuando se la echa otro jugador.
#
# 'cura_magica' es la parte de la cura que sale del PODER DEL QUE LANZA (StatsMath.resolve_heal): se
# calcula en su maquina, que es donde estan su Magia y su baston, y viaja ya hecha.
#
# La cura y el buff pasan por un Combatant montado con la fabrica de siempre y vuelven a la ficha: asi
# la Herida profunda sigue recortando la cura (Combatant.heal) y el buff queda en pj.estados, que es
# donde lo recoge la siguiente pelea. Sin una segunda implementacion.
#
# 'entre' = a cuantos se reparte la cura (la de grupo divide entre todos los que alcanza el area). La vida
# NO entra de golpe: sube lo que dura la espiral (CuraEnCurso), sobre el cuerpo de ese personaje.
func apoyo_desde_mapa(spell: SpellData, pj: PersonajeData, lanzador: String, cura_magica: float,
		entre: int = 1, pct_m: float = 0.0) -> String:
	if spell == null or pj == null:
		return ""
	if spell.es_imbuicion():
		if int(spell.imbue_tipo) == 1 and pj.equipped_main == null:
			return ""   # a manos vacias no hay acero que teñir
		var elem: int = imbuir_desde_mapa(spell, pj, lanzador)
		return "%s de %s" % [spell.imbue_texto(), Elementos.nombre(elem)]
	if Game.numeros_jugador.player_hp(pj) <= 0.0:
		return ""
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	var partes: PackedStringArray = []
	if spell.tipo == SpellData.TipoEfecto.CURACION:
		var antes: float = c.current_hp
		var pedida: float = spell.cura_de(c.max_hp, cura_magica, entre, pct_m) * c.status_heal_recv_mult()
		c.heal(spell.cura_de(c.max_hp, cura_magica, entre, pct_m))
		var real: float = c.current_hp - antes
		# Sin cuerpo en el mundo (en un menu, sin escena de mapa) entra de golpe, como antes.
		if CuraEnCurso.lanzar(cuerpo_de(pj), pj, real, pedida) == null:
			pj.current_hp = c.current_hp
		partes.append("+%.0f de vida" % pedida)
	var con_estado := false
	for a in spell.efectos:
		if a == null or a.estado < 0 or a.en_objetivo:
			continue
		if c.es_inmune(a.estado):
			continue
		c.apply_status(a.estado, a.turns, a.magnitud, 1, false, a.cap)
		partes.append(str(StatusEffects.def(a.estado).get("nombre", "?")))
		con_estado = true
	if con_estado:
		guardar_estados_en_ficha(c, pj)
	print("[apoyo] %s echa %s a %s desde el mapa: %s" % [lanzador, spell.nombre, pj.nombre, ", ".join(partes)])
	return ", ".join(partes)


# EL CUERPO DEL MUNDO de uno de mis personajes: el jugador si va en cabeza, o su hueco en el sequito.
# null si no hay mapa (menus, pantalla de carga) o no va en el grupo.
func cuerpo_de(pj: PersonajeData) -> Node2D:
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo == null or not yo.has_method("cuerpo_de"):
		return null
	return yo.cuerpo_de(pj)


# (06/12) EL % DE LA VIDA del curado que pone la Magia del que lanza (formula_cura.gd). 0 si el hechizo no cura.
func pct_magia_de(spell: SpellData, lanzador: PersonajeData) -> float:
	if spell == null or spell.tipo != SpellData.TipoEfecto.CURACION:
		return 0.0
	return _TFormulaCura.pct_magia(Game.ficha.crear_player_combatant(lanzador))


# La parte de la cura que pone EL QUE LANZA (su Magia y su baston). 0 si el hechizo no cura.
func cura_magica_de(spell: SpellData, lanzador: PersonajeData) -> float:
	if spell == null or spell.tipo != SpellData.TipoEfecto.CURACION:
		return 0.0
	return StatsMath.resolve_heal(Game.ficha.crear_player_combatant(lanzador), spell)


func guardar_imbue_en_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	# "No lleva nada" = ni bonus elemental ni estado. Preguntar SOLO por el elemento dejaba fuera
	# las imbuiciones que no son elementales (el veneno que pone la daga tiene elemento NINGUNO y
	# solo mete estado): se guardaban como vacias y se perdian al cambiar de combate.
	if c.imbue_usos <= 0 or (c.imbue_elemento == Elementos.Elemento.NINGUNO and c.imbue_estado < 0):
		pj.imbue = {}
		return
	pj.imbue = {"elem": c.imbue_elemento, "pct": c.imbue_pct, "usos": c.imbue_usos,
		"cuerpo": c.imbue_cuerpo, "estado": c.imbue_estado, "prob": c.imbue_prob,
		"intensidad": c.elemento_intensidad,
		"prob_doble": c.imbue_prob_doble, "destreza": c.imbue_por_destreza,
		# La VELOCIDAD viaja con lo demas: si no, el manto mitico duraria 25 ataques pero solo
		# ligerearia en el combate donde se lanzo, y al siguiente volveria mudo sin decir por que.
		"spd": c.imbue_spd_mult, "prisma": c.imbue_prisma,
		# El TOPE de acumulaciones: si no viajara, el veneno de la daga volveria sin tope a la pelea siguiente.
		"tope": c.imbue_tope, "reparto": c.imbue_reparto,
		"extra": c.imbue_extra_estado, "extra_prob": c.imbue_extra_prob}


# Y la vuelta: se la devuelve al Combatant recien creado. Va por aplicar_imbue y no asignando los
# campos a mano porque es quien fija 'elemento'/'elemento_intensidad' cuando es de CUERPO -- sin
# eso volveria el bonus de daño pero NO las resistencias ni las inmunidades, que es medio manto.
# La cola de POCION del mapa se convierte en Regeneracion dentro del combate (repartida en turnos)
# y se consume el pendiente. Simetrico a arrastrar_regen, que la lleva de vuelta al mapa.
# CADA UNO arrastra la suya: la poción se la bebio una persona, no el grupo.
#
# Vive aparte y NO dentro de _abrir_pelea porque hay DOS caminos de entrada a una pelea, y tenerlo
# escrito solo en uno es lo que hacia que al que se UNE a mitad se le malgastara la poción: entraba
# sin la Regeneración, y su cola seguia goteando al vacio en su propia maquina.
func cola_pocion_a_estado(pj: PersonajeData, c: Combatant) -> void:
	if pj == null or c == null:
		return
	if pj.heal_left > 0.0:
		var t: int = Game.consumo._turnos_de_cola(pj.heal_turnos)
		c.apply_status(StatusEffects.Id.REGENERACION, t, pj.heal_left / float(t))
		print("[objeto] %s entra con %.1f de cura pendiente: %.1f/turno x %d turnos" % [
			pj.nombre, pj.heal_left, pj.heal_left / float(t), t])
		pj.heal_left = 0.0
		pj.heal_rate = 0.0
		pj.heal_turnos = 0.0
	if pj.mana_heal_left > 0.0:
		var tm: int = Game.consumo._turnos_de_cola(pj.mana_heal_turnos)
		c.apply_status(StatusEffects.Id.REGEN_MANA, tm, pj.mana_heal_left / float(tm))
		print("[objeto] %s entra con %.1f de maná pendiente: %.1f/turno x %d turnos" % [
			pj.nombre, pj.mana_heal_left, pj.mana_heal_left / float(tm), tm])
		pj.mana_heal_left = 0.0
		pj.mana_heal_rate = 0.0
		pj.mana_heal_turnos = 0.0


# ============================================================
#  ESTADOS QUE SOBREVIVEN A LA PELEA
# ------------------------------------------------------------
# Los estados vivian y morian con el Combatant: cerrabas la pantalla y el veneno, el Pegajoso y la
# Fortaleza que acababas de echarte se evaporaban. Ahora salen contigo y siguen corriendo por el mapa
# (ver tick_estados). Mismo patron y MISMOS TRES SITIOS que la imbuicion -- el cierre normal, la
# huida individual y la fabrica del combatiente --, porque hay dos caminos de entrada a una pelea y
# escribirlo solo en uno se lo pierde para el que se une a mitad.
#
# QUE sale y que se queda en la pelea lo decide StatusEffects._TInstancias.estados_que_salen, que es la misma
# regla que usan los enemigos (ver combat.gd): no hay dos versiones de lo que sobrevive.
# ============================================================
#  A OSCURAS FUERA DE LA PELEA (18/11, los mutantes del chillon; su regla: "para que no puedas hacer trampa cambiando a un
#  personaje que no tenga el debuff para poder ver bien")
# ------------------------------------------------------------
# Dentro de la pelea es un estado como cualquiera, en el combatiente. Al salir NO se queda en la ficha de cada uno: pasa a
# un RELOJ DEL GRUPO (a_oscuras_seg), con 'seg_fuera' s (30) por cada turno que le quedaba al que MAS le quedaba, asi que
# cambiar de lider no te devuelve la luz. Se saca de la ficha en refrescar_cache_estados, que es el paso por el que pasan
# TODAS las escrituras de pj.estados (el cierre, la huida y lo que llega por la red). Si entras en otra pelea con el reloj
# en marcha, vuelve a ser el estado en los tuyos (restaurar_estados_de_ficha), con los turnos que le queden.
var a_oscuras_seg: float = 0.0
var _oscuras_turnos_pelea: int = 0   # lo que se convirtio al entrar en ESTA pelea (lo comparten todos los tuyos)


func a_oscuras() -> bool:
	var p: Node = Net.peleas.llegada._pantalla_combate() if Net.peleas != null else null
	if p != null and is_instance_valid(p) and p.get("_aliados") is Array:
		var mios: Dictionary = {}
		for pj in Game.party:
			mios[String(pj.uid)] = true
		for c in p._aliados:
			if mios.has(String(c.uid_formacion)) and c.has_status(StatusEffects.Id.A_OSCURAS):
				return true
		return false
	return a_oscuras_seg > 0.0


func _sacar_oscuras(pj: PersonajeData) -> void:
	var seg: float = float(StatusEffects.def(StatusEffects.Id.A_OSCURAS).get("seg_fuera", 30.0))
	var quedan: Array = []
	var antes: float = a_oscuras_seg
	for d in pj.estados:
		if int(d.get("id", -1)) == StatusEffects.Id.A_OSCURAS:
			a_oscuras_seg = maxf(a_oscuras_seg, float(d.get("turns", 0)) * seg)
		else:
			quedan.append(d)
	if quedan.size() == pj.estados.size():
		return
	pj.estados = quedan
	if a_oscuras_seg > antes:
		print("[estado] A oscuras fuera de la pelea: todo el grupo, %.0f s" % a_oscuras_seg)


func guardar_estados_en_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	var out: Array = StatusEffects._TInstancias.estados_que_salen(c.statuses)
	pj.estados = out
	pj.foco_cargas = c.foco_cargas
	refrescar_cache_estados(pj)
	# (Se guarda en el cierre y otra vez al cerrar la pelea quien la lleva: se dice una vez por combatiente.)
	if not out.is_empty() and not c.has_meta(&"estados_dichos"):
		c.set_meta(&"estados_dichos", true)
		print("[estado] %s sale de la pelea con %d estado(s) encima" % [pj.nombre, out.size()])


# Y la vuelta: se los devuelve al Combatant recien creado, junto con sus cargas de Foco (que son
# munición y no caducan: canalizas, sales de la pelea y siguen ahi).
func restaurar_estados_de_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	c.foco_cargas = pj.foco_cargas
	# (18/11) A OSCURAS: el reloj del grupo vuelve a ser el estado en cada uno de los tuyos (con los turnos que le queden)
	if a_oscuras_seg > 0.0:
		_oscuras_turnos_pelea = ceili(a_oscuras_seg / float(StatusEffects.def(StatusEffects.Id.A_OSCURAS).get("seg_fuera", 30.0)))
		a_oscuras_seg = 0.0
	if _oscuras_turnos_pelea > 0:
		c.apply_status(StatusEffects.Id.A_OSCURAS, _oscuras_turnos_pelea)
	if pj.estados.is_empty():
		return
	StatusEffects._TInstancias.aplicar_a(c, pj.estados)
	# La ficha NO se vacia aqui: el cierre de la pelea la reescribe con lo que quede
	# (guardar_estados_en_ficha). Vaciarla seria un agujero por dos sitios -- si la pelea se
	# abandona sin cerrarse pierdes los estados, y el espejo llama a esta fabrica UNA VEZ POR TURNO
	# sobre un combatiente de usar y tirar (ver combat.gd, _me_toca): al invitado se le limpiaba la
	# ficha en su primer turno.


# Le devuelve a un combatiente ENEMIGO los estados que su nodo se llevo de la pelea anterior. Existe
# aparte (y no dentro de _abrir_pelea) por lo mismo que restaurar_estados_de_ficha: hay DOS caminos
# por los que un bicho entra a una pelea -- el arranque y unir_enemigo_al_combate --, y escribirlo
# solo en uno se lo perderia para el que llega a mitad.
func aplicar_estados_a_enemigo(c: Combatant, nodo) -> void:
	if c == null or nodo == null or not ("estados_restantes" in nodo):
		return
	var est: Array = nodo.estados_restantes
	if est.is_empty():
		return
	StatusEffects._TInstancias.aplicar_a(c, est)
	print("[estado] %s entra a la pelea con %d estado(s) de antes" % [c.nombre, est.size()])


func restaurar_imbue_de_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null or pj.imbue.is_empty():
		return
	var d: Dictionary = pj.imbue
	if int(d.get("usos", 0)) <= 0:
		pj.imbue = {}
		return
	c.aplicar_imbue(int(d["elem"]), float(d["pct"]), int(d["usos"]), bool(d["cuerpo"]),
		int(d.get("estado", -1)), float(d.get("prob", 0.0)),
		float(d.get("intensidad", Elementos.INTENSIDAD_IMBUIDO)),
		float(d.get("prob_doble", 0.0)), bool(d.get("destreza", false)),
		# 1.0 por defecto: las fichas guardadas ANTES de que existiera el mitico no llevan la clave,
		# y sin el default entrarian a velocidad 0.
		float(d.get("spd", 1.0)), bool(d.get("prisma", false)), int(d.get("tope", -1)),
		Array(d.get("reparto", [])), int(d.get("extra", -1)), float(d.get("extra_prob", 0.0)))

# NO hay regen PASIVA de maná por el mapa (antes: "lo de un turno" por segundo). Se quito a
# proposito: el jugador se plantaba quieto mirando la barra, y eso no es una decision, es una
# espera. El maná se recupera JUGANDO — pegando y ganando combates (ver combat.gd) —, bebiendo
# pociones de maná (tick_mana_pocion) o descansando en el altar del pueblo.

# Tiquea la cura fuera de combate de TODO EL GRUPO (la llama player.gd cada frame). Cada uno
# gasta SU cola contra SU maximo: el que se bebio la poción se cura aunque no vaya en cabeza.
func tick_heal(delta: float) -> void:
	for p in Game.party:
		if p.heal_left <= 0.0:
			continue
		var maxhp: float = Game.numeros_jugador.player_max_hp(p)
		if p.current_hp < 0.0:
			p.current_hp = maxhp
		var sube: float = minf(p.heal_rate * delta, p.heal_left)
		sube = minf(sube, maxhp - p.current_hp)   # no pasar del maximo
		p.current_hp = minf(maxhp, p.current_hp + sube)
		var antes: float = p.heal_left
		p.heal_left -= maxf(0.0, sube)
		# Los turnos pendientes bajan en la MISMA proporcion que la cura: goteado el 20%, quedan
		# el 80% de los turnos. Asi el ritmo por turno de la cola no cambia al gotear.
		p.heal_turnos *= (p.heal_left / antes) if antes > 0.0 else 0.0
		if p.current_hp >= maxhp - 0.01 or p.heal_left <= 0.01:
			p.heal_left = 0.0
			p.heal_rate = 0.0
			p.heal_turnos = 0.0
		# El chip de "poción en el cuerpo" lleva la cifra que queda, y esa baja sola: hay que rehacer
		# la cache mientras gotea. Se refresca solo cuando cambia el ENTERO que se ve, no en cada
		# frame — el chip pone "✚27" y no hay nada que repintar hasta que sea "✚26".
		# Y SIEMPRE al vaciarse: con 0.4 pendientes la cifra no cambia (0 -> 0) y el "✚0" se quedaba.
		if roundi(p.heal_left) != roundi(antes) or p.heal_left <= 0.0:
			refrescar_cache_estados(p)

# ============================================================
#  EL RELOJ DE LOS ESTADOS FUERA DEL COMBATE
# ------------------------------------------------------------
# Dentro de la pelea los estados van por TURNOS; fuera no hay turnos, asi que hace falta un cambio
# de moneda: un turno son SEG_POR_TURNO_FUERA segundos de mapa. Los turnos que ves en el chip son
# los mismos dentro y fuera -- lo unico que cambia es a que ritmo se gastan.
#
# El tick lo llama player.gd en su _process, junto a las colas de pocion, asi que se congela solo con
# la pausa de los menus y del combate: mirar el inventario no te cura el veneno, y una pelea larga no
# te lo gasta por detras.
const SEG_POR_TURNO_FUERA := 5.0

func tick_estados(delta: float) -> void:
	# (18/11) el reloj del grupo de A oscuras corre por el mapa (ver a_oscuras_seg)
	if a_oscuras_seg > 0.0:
		a_oscuras_seg = maxf(0.0, a_oscuras_seg - delta)
	_oscuras_turnos_pelea = 0
	for p in Game.party:
		# Ni con la lista vacia ni con TODO congelado (buffs que no se gastan andando, ver
		# StatusEffects.corre_fuera): en los dos casos no hay nada que tiquear y el reloj se para.
		# Si no, un personaje con solo Fortaleza encima estaria contando turnos que no bajan nada.
		if not _algo_corre_fuera(p):
			p.estados_reloj = 0.0
			continue
		p.estados_reloj += delta
		if p.estados_reloj < SEG_POR_TURNO_FUERA:
			continue
		p.estados_reloj -= SEG_POR_TURNO_FUERA
		_turno_de_estados_fuera(p)


# ¿Le queda a 'p' algun estado al que le corra el reloj por el mapa?
func _algo_corre_fuera(p: PersonajeData) -> bool:
	for d in p.estados:
		if StatusEffects.corre_fuera(StatusEffects.def(int(d.get("id", -1)))):
			return true
	return false


# UN turno de estados fuera de combate para 'p'. Rehidrata las instancias (una vez, no por frame),
		# cobra el daño, baja las duraciones y vuelve a serializar lo que sigue vivo.
func _turno_de_estados_fuera(p: PersonajeData) -> void:
	var dano: float = 0.0
	var dot_mult: float = 1.0
	var quedan: Array = []
	var expirados: Array = []
	var insts: Array = []
	for d in p.estados:
		insts.append(StatusEffects._TInstancias.instancia_de_dict(d))
	var arde: Dictionary = StatusEffects.brasas_que_arden(insts)
	for inst in insts:
		if inst == null:
			continue   # estado retirado del catalogo: se cae solo
		if not (arde.has(inst.id()) and arde[inst.id()] != inst):   # de las quemaduras, solo arde la mas fuerte
			dano += inst.dot_damage()
		dot_mult *= inst.mult_de("dot_taken_mult")
		# LOS BUFFS NO SE GASTAN ANDANDO: solo corren los estorbos, lo que te cura y los platos
		# (ver StatusEffects.corre_fuera). Un buff se queda ENTERO para el siguiente combate.
		if not StatusEffects.corre_fuera(inst.d):
			quedan.append(StatusEffects._TInstancias.dict_de_instancia(inst))
			continue
		inst.turns -= 1
		if inst.turns <= 0:
			expirados.append(str(inst.d.get("nombre", "?")))
		else:
			quedan.append(StatusEffects._TInstancias.dict_de_instancia(inst))
	p.estados = quedan
	refrescar_cache_estados(p)
	# Lo que aguanta el estomago (plato de Encurtidos), igual que dentro del combate: sobre el DoT ya
	# sumado. Se lee de la lista de ANTES de expirar, que es la que estaba puesta durante el turno.
	dano *= dot_mult
	if dano > 0.0:
		# NO MATA: te deja al borde (1 de vida) y la muerte tiene que venir de un golpe. Es la misma
		# regla que el KO del combate, y evita morir mirando el mapa sin nada que puedas hacer.
		var antes: float = p.current_hp if p.current_hp >= 0.0 else Game.numeros_jugador.player_max_hp(p)
		p.current_hp = maxf(1.0, antes - dano)
		print("[estado] %s sufre %.1f fuera del combate | HP %.1f" % [p.nombre, dano, p.current_hp])
	for nom in expirados:
		print("[estado] %s: se le pasa el %s" % [p.nombre, nom])


# Cuanto le FRENAN los estados que lleva puestos, para la velocidad de movimiento por el mapa
# (Lento, Pegajoso... y tambien Presteza, que acelera). 1.0 = nada.
#
# Con un SUELO: cuatro capas de baba te dejan luchando dentro de un tarro, pero no clavado en un
# pasillo sin poder salir de la pantalla del bicho que te las puso.
#
# Va CACHEADO en la ficha (estados_spd) y no se calcula al leerlo: lo pregunta player.gd en CADA
# frame para montar su velocidad, y rehidratar las instancias ahi seria tirar objetos a la basura
# sesenta veces por segundo. Se recalcula solo cuando los estados cambian, que es cada 5 s como
# mucho.
const ESTADOS_SPEED_MIN := 0.55


# El PEOR del grupo: bajais en fila, asi que la baba del que va detras os frena a todos (mismo
# criterio que el que se queda sin fuelle, ver player.aguante_jug._pj_agotado). Es la que usa el movimiento.
func estados_speed_mult_grupo() -> float:
	var peor: float = 1.0
	for p in Game.party:
		peor = minf(peor, p.estados_spd)
	return peor


# LOS CHIPS de lo que lleva puesto, para la linea del HUD ("" si no lleva nada). Ya calculados
# (ver refrescar_cache_estados): el HUD los pide en cada frame.
func etiqueta_estados(pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.estados_chip if p != null else ""


# LOS CHIPS, uno por estado, ya montados: [etiqueta, tooltip, icono, color]. Es lo mismo que
# etiqueta_estados pero SIN aplastar a un String, para poder pintar cada estado con su color (ver
# scripts/ui/status_chip.gd). Tambien cacheado: lo pide el HUD del mapa.
func chips_estados(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p.estados_chips if p != null else []


# Rehidrata los estados de 'p' UNA vez y de ahi saca las dos cosas que el mapa pregunta a sesenta
# frames por segundo: cuanto le frenan y como se pintan sus chips. Se llama cada vez que `estados`
# cambia (al salir de una pelea y en cada turno del reloj), no al leerlos.
func refrescar_cache_estados(p: PersonajeData) -> void:
	if p == null:
		return
	_sacar_oscuras(p)   # (18/11) A oscuras no se queda en la ficha: pasa al reloj del grupo
	var mult: float = 1.0
	var mochila: float = 0.0
	var partes: PackedStringArray = []
	var chips: Array = []
	# TODO lo que lleva puesto se pinta, sin excepciones: los estados del catalogo, la IMBUICION, las
	# cargas de FOCO y la cura/maná de poción que aun le esta goteando. Si algo te esta afectando por
	# el mapa tiene que verse por el mapa — no vale que solo salga dentro de la pelea, que es donde
	# menos falta hace acordarse.
	if p.foco_cargas > 0:
		# Munición, no estado: no lleva turnos ni caduca (ver PersonajeData.foco_cargas).
		partes.append("🔮×%d" % p.foco_cargas)
		chips.append(["🔮×%d" % p.foco_cargas,
			"Foco arcano: %d carga%s\nCada hechizo de ataque gasta una e inflige más daño.\nNo caduca con el tiempo." % [
				p.foco_cargas, "" if p.foco_cargas == 1 else "s"],
			"🔮", Color(0.55, 0.7, 1.0)])
	# IMBUICION. Aguanta ENTRE combates (se gasta por ataques, no por turnos), asi que por el mapa la
	# llevas puesta y hasta ahora no habia forma de saberlo. El texto sale del MISMO sitio que en la
	# pelea —Combatant.imbue_etiqueta/imbue_resumen— montando un combatiente de usar y tirar: si se
	# escribiera aparte, la ficha del arma envenenada acabaria diciendo dos cosas distintas.
	if not p.imbue.is_empty():
		var c_imb := Combatant.new(p.nombre, 1, Game.ficha.abilities_de(p), 1.0, 1.0, 1.0, 1.0)
		restaurar_imbue_de_ficha(c_imb, p)
		var etq_imb: String = c_imb.imbue_etiqueta()
		if etq_imb != "":
			partes.append(etq_imb)
			chips.append([etq_imb, c_imb.imbue_resumen(), "🗡", Color(0.85, 0.6, 0.95)])
	# POCION EN CAMINO: la cura y el maná no caen de golpe, gotean por segundos (heal_left). Es un
	# efecto activo como cualquier otro y se ve igual: sin esto, la vida sube sola y no sabes por que.
	if p.heal_left > 0.01:
		var e_hp: String = "✚%.0f" % p.heal_left
		partes.append(e_hp)
		chips.append([e_hp, "Poción en el cuerpo\nTe quedan %.0f de vida por recuperar, poco a poco." % p.heal_left,
			"✚", Color(0.5, 0.9, 0.5)])
	if p.mana_heal_left > 0.01:
		var e_mp: String = "🔷%.0f" % p.mana_heal_left
		partes.append(e_mp)
		chips.append([e_mp, "Poción de maná en el cuerpo\nTe quedan %.0f de maná por recuperar, poco a poco." % p.mana_heal_left,
			"🔷", Color(0.4, 0.7, 1.0)])
	var por_id: Dictionary = {}
	var habs: Dictionary = {}
	var drop_mult: float = 1.0
	var drop_doble: float = 0.0
	for d in p.estados:
		var inst = StatusEffects._TInstancias.instancia_de_dict(d)
		if inst == null:
			continue
		mult *= inst.spd_mult()
		mochila += inst.flat_de("mochila_extra")
		# HABILIDADES: el 10% del plato. Se acumula MULTIPLICANDO, igual que lo hace
		# Combatant._hab_mult, para que dos fuentes de la misma stat compongan igual dentro y fuera
		# de la pelea. Solo se apuntan las claves que alguien toca: un diccionario vacio (el caso
		# normal) es lo que le deja a abilities_eff_de devolver las stats crudas sin copiar nada.
		for clave in StatusEffects._TTextosEstado.NOMBRE_HABILIDAD:
			var m: float = inst.hab_mult(str(clave))
			if not is_equal_approx(m, 1.0):
				habs[clave] = float(habs.get(clave, 1.0)) * m
		drop_mult *= inst.mult_de("drop_mult")
		drop_doble += inst.flat_de("drop_doble_flat")
		if not por_id.has(inst.id()):
			por_id[inst.id()] = []
		(por_id[inst.id()] as Array).append(inst)
	# UN chip por estado aunque tenga varias instancias: cuatro capas de Pegajoso son "🕸x4·3t" y no
	# cuatro iconos iguales en fila (mismo formato y mismo codigo que en el combate).
	for id_est in por_id:
		var chip: Array = StatusEffects._TTextosEstado.chip_de_grupo(por_id[id_est])
		partes.append(str(chip[0]))
		chips.append(chip)
	p.estados_spd = maxf(ESTADOS_SPEED_MIN, mult)
	p.estados_chip = " ".join(partes)
	p.estados_chips = chips
	p.estados_mochila = mochila
	p.estados_hab = habs
	p.estados_drop_mult = drop_mult
	p.estados_drop_doble = drop_doble
	# Y LO ULTIMO: recortar la vida al maximo nuevo. Va aqui porque este es el unico sitio por el que
	# pasan TODOS los caminos que cambian estados (comer, el turno del reloj, salir de una pelea,
	# cargar partida, el espejo de red).
	recortar_a_los_maximos(p)


# La vida y el maná no pueden pasarse del maximo de AHORA. Hace falta desde que el plato sube la
# Resistencia: comes, te curas hasta el tope nuevo, y al caducar el maximo baja de golpe — sin esto
# te quedabas con 130/75 y una barra desbordada.
#
# NUNCA MATA: el suelo es 1 de vida. Un plato que caduca es que se te pasa el efecto, no una
# puñalada; morir por no haber vuelto a comer a tiempo seria una trampa, no una decision.
func recortar_a_los_maximos(p: PersonajeData) -> void:
	if p == null:
		return
	# > 0.0 y no >= 0.0: el -1 es "lleno" (ver player_hp/player_mp), una señal y no un numero que
	# recortar, y el 0 es que esta MUERTO. Con >= el suelo de 1 resucitaba a los caidos cada vez que
	# les caducaba un estado.
	if p.current_hp > 0.0:
		p.current_hp = clampf(p.current_hp, 1.0, Game.numeros_jugador.player_max_hp(p))
	if p.current_mp >= 0.0:
		p.current_mp = clampf(p.current_mp, 0.0, Game.numeros_jugador.player_max_mp(p))


# Multiplicador ACUMULADO de una clave del catalogo para los estados que lleva puestos por el MAPA
# (fuera de combate no hay Combatant, asi que los agregadores de alli no valen). Rehidrata al
# vuelo: solo lo llaman caminos ocasionales (beber una poción, el turno del reloj de estados), NUNCA
# algo por frame — para eso estan las caches de refrescar_cache_estados.
func estados_mult_fuera(p: PersonajeData, clave: String) -> float:
	if p == null:
		return 1.0
	var m: float = 1.0
	for d in p.estados:
		var inst = StatusEffects._TInstancias.instancia_de_dict(d)
		if inst != null:
			m *= inst.mult_de(clave)
	return m


# Tiquea el MANÁ de poción fuera de combate de todo el grupo (la llama player.gd). Es la UNICA
# via de recuperar maná fuera de combate (ya no hay regen pasiva), junto al altar del pueblo.
func tick_mana_pocion(delta: float) -> void:
	for p in Game.party:
		if p.mana_heal_left <= 0.0:
			continue
		var maxmp: float = Game.numeros_jugador.player_max_mp(p)
		if p.current_mp < 0.0:
			p.current_mp = maxmp
		var sube: float = minf(p.mana_heal_rate * delta, p.mana_heal_left)
		sube = minf(sube, maxmp - p.current_mp)
		p.current_mp = minf(maxmp, p.current_mp + sube)
		var antes: float = p.mana_heal_left
		p.mana_heal_left -= maxf(0.0, sube)
		p.mana_heal_turnos *= (p.mana_heal_left / antes) if antes > 0.0 else 0.0
		if p.current_mp >= maxmp - 0.01 or p.mana_heal_left <= 0.01:
			p.mana_heal_left = 0.0
			p.mana_heal_rate = 0.0
			p.mana_heal_turnos = 0.0
		# Mismo motivo que en tick_heal: el chip lleva la cifra que queda y se rehace solo cuando
		# cambia el entero que se ve. Y SIEMPRE al vaciarse: va DESPUES de poner a cero, porque antes
		# iba delante y con el maná ya lleno (no sube nada, la cifra no cambia) la cola se vaciaba sin
		# repintar, y el chip "🔷0" se quedaba colgado para siempre.
		if roundi(p.mana_heal_left) != roundi(antes) or p.mana_heal_left <= 0.0:
			refrescar_cache_estados(p)

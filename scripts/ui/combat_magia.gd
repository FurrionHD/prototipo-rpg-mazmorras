# ============================================================
#  combat_magia.gd  (tema de la pantalla de combate: combat.magia)
#  MAGIA en combate: el submenu de hechizos, a quien van, el RECITADO frase a frase (con el examen y el
#  backfire), el disparo, la resolucion (area, dispersa, curas, imbuiciones, estados) y su registro.
#  Tambien los conjuros que llegan de fuera (el canto del mapa, el de quien se une). Lo demas, a _pantalla.
# ============================================================
extends RefCounted
# (22/11) las habilidades y magias montadas con los nodos de su arbol (ver scripts/core/mejoras.gd)
const Mejoras = preload("res://scripts/core/mejoras.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/magia/. LO NUEVO VA EN SU TEMA, no aqui.
const _TCanto = preload("res://scripts/ui/magia/canto.gd")
const _TGestosSdf = preload("res://scripts/fx/gestos_sdf.gd")   # (27/12) el gesto de lanzar por la forma del hechizo
var canto: _TCanto   # el canto
const _TDisparoMagia = preload("res://scripts/ui/magia/disparo_magia.gd")
var disparo_magia: _TDisparoMagia   # el disparo
const _TApoyoMagia = preload("res://scripts/ui/magia/apoyo_magia.gd")
var apoyo_magia: _TApoyoMagia   # apoyo y entrada
const _TGolpesMagia = preload("res://scripts/ui/magia/golpes_magia.gd")
var golpes_magia: _TGolpesMagia   # los golpes del hechizo
const _TTextosMagia = preload("res://scripts/ui/magia/textos_magia.gd")
var textos_magia: _TTextosMagia   # los textos
const _TEstadoMagia = preload("res://scripts/ui/magia/estado_magia.gd")
var estado_magia: _TEstadoMagia   # estados, contragolpe y concentracion
const _TNodosMagia = preload("res://scripts/ui/magia/nodos_magia.gd")
var nodos_magia: _TNodosMagia   # (05/12) lo que hacen los nodos de los arboles de las magias
# <<< FIN DE LOS TEMAS >>>


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	estado_magia = _TEstadoMagia.new(pantalla)
	nodos_magia = _TNodosMagia.new(pantalla)
	textos_magia = _TTextosMagia.new(pantalla)
	golpes_magia = _TGolpesMagia.new(pantalla)
	apoyo_magia = _TApoyoMagia.new(pantalla)
	disparo_magia = _TDisparoMagia.new(pantalla)
	canto = _TCanto.new(pantalla)


# ============================================================
#  MAGIA (KAN-56): submenu de hechizos + recitado por frases + disparo
# ------------------------------------------------------------
# Accion Magia: abre el submenu con los hechizos equipados y su coste de mana.
# ------------------------------------------------------------
#  QUIEN LANZA (10/11, el jefe: "las magias tienen que funcionar igual contra nosotros como contra los enemigos")
# ------------------------------------------------------------
# Lo que RESUELVE un hechizo (area, rebotes, dispersion, cadena, salpicon, tirones, estados...) es el mismo para tus
# hechizos y para los de tu personaje FLORECIDO, que lanza desde el bando de los bichos. Dentro, el que lanza es _lanza()
# (el del turno, o el florecido mientras suelta el suyo: lanzar_de_enemigo) y a quien puede tocar, _rivales() (el bando
# de enfrente del que lanza). Lo que solo es de los tuyos (la excelia, los contadores ocultos, el DPS) no se cuenta
# cuando lanza un enemigo.
var _lanzador: Combatant = null   # el florecido que suelta su hechizo (null = el del turno, _player)
var _punto_lanzador = null        # donde lo apunto (su carga)

func _lanza() -> Combatant:
	return _lanzador if _lanzador != null else _pantalla._player


func _rivales() -> Array[Combatant]:
	if _lanzador != null and _pantalla._enemies.has(_lanzador):
		return _pantalla._aliados_vivos()
	return _pantalla._vivos()


# Tu personaje florecido 'e' suelta 'spell' (de daño o de debilitar) hacia 'punto' (su carga en el mapa; null en la
# fila), con 'obj' como su objetivo principal. Devuelve los TUYOS que ha tocado (para rematarlos).
func lanzar_de_enemigo(e: Combatant, spell: SpellData, punto, obj: Combatant) -> Array:
	_lanzador = e
	_punto_lanzador = punto
	var tocados: Array = _resolver_hechizo(spell, obj)
	_lanzador = null
	_punto_lanzador = null
	return tocados


func _accion_magia() -> void:
	_pantalla.submenus._ocultar_cajas()
	# Reconstruimos el submenu cada vez (el mana cambia -> disponibilidad).
	for c in _pantalla._spell_box.get_children():
		c.queue_free()
	# Ordenados por coste de mana EFECTIVO descendente (los mas caros arriba).
	var spells_ord: Array = _pantalla._player.spells.duplicate()
	spells_ord.sort_custom(func(a, b): return _coste_efectivo(a) > _coste_efectivo(b))
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._spell_box)
	for spell in spells_ord:
		var b := TooltipButton.new()
		var coste: float = _coste_efectivo(spell)
		# A media anchura no cabe el numero de frases; va en el tooltip (descripcion_mecanica).
		b.text = "%s  (%s de maná)" % [spell.nombre, StatusEffects._TTextosEstado.num(coste)]
		# Tooltip: datos DERIVADOS de los campos (resumen) + el sabor de la descripcion.
		# Igual que las habilidades (ver _accion_habilidad): la magia lo tenia todo escrito
		# en SpellData.resumen() y no lo enseñaba nadie.
		# Con el daño REAL entre parentesis: en combate es justo lo que decide si este hechizo
		# remata al bicho que tienes delante o no.
		b.tooltip_text = spell.descripcion_mecanica(spell.dano_mostrado() * Game.ficha.poder_magico(),
			StatsMath.resolve_heal(_pantalla._player, spell))
		if spell.descripcion != "":
			b.tooltip_text += "\n\n" + spell.descripcion
		# El motivo del bloqueo va DELANTE del resumen, no en su lugar: si no te llega el
		# maná es justo cuando quieres mirar lo que hace el hechizo.
		if not _pantalla._player.has_mana(coste):
			b.disabled = true
			b.tooltip_text = "⛔ Maná insuficiente\n\n%s" % b.tooltip_text
		elif spell.imbue_tipo == 1 and _con_arma_vivos().is_empty():
			# Imbuir el ARMA sin llevar arma no tiene sentido: no hay filo que teñir. Las de
			# CUERPO si valen a manos vacias (te imbuyes tu, no el acero).
			# Se mira a TODO el grupo, no a Game.equipped_main (el arma del LIDER): el filo se lo
			# puedes echar a un compañero, asi que solo estorba si NADIE lleva arma.
			b.disabled = true
			b.tooltip_text = "⛔ Nadie del grupo lleva arma que imbuir\n\n%s" % b.tooltip_text
		# Los que caen sobre un ALIADO preguntan antes a quien; el resto van directos al enemigo.
		# EN EL MAPA, el que se apunta sobre un aliado (Vendaje) no pregunta: se elige al apuntar.
		if _va_a_aliado(spell) and not (_pantalla.turno_mapa.hechizos_mapa.usa_huella_hechizo(spell)):
			b.pressed.connect(_elegir_objetivo_aliado.bind(spell))
		else:
			b.pressed.connect(_elegir_hechizo.bind(spell))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._spell_box, spells_ord.size(), _pantalla.turno_jugador._mostrar_acciones)
	_pantalla.submenus._ocultar_log()   # el submenu ocupa el sitio del historial


# ¿Este hechizo cae sobre uno de LOS TUYOS? Los Filos y Mantos (imbuicion) y los BUFF puros
# (Fortaleza). Los de ataque y los DEBUFF van al enemigo y no preguntan nada.
func _va_a_aliado(spell: SpellData) -> bool:
	# Las de CURACION tambien: se echan sobre uno de los tuyos, asi que pasan por el mismo selector
	# que los Filos. Las de grupo (alcance TODOS) NO preguntan -- van a todos y no hay nada que
	# elegir; ver la rama de _curar_con_hechizo.
	return spell != null and (spell.imbue_tipo > 0 or spell.tipo == SpellData.TipoEfecto.BUFF
		or (spell.tipo == SpellData.TipoEfecto.CURACION
			and spell.alcance != SpellData.Alcance.TODOS))


# Los tuyos en pie que llevan ARMA. Solo importa para los FILOS: un filo tiñe el acero, y a quien
# va con las manos vacias no hay nada que teñirle.
func _con_arma_vivos() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in _pantalla._aliados_vivos():
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		if pj != null and pj.equipped_main != null:
			out.append(c)
	return out


# Segundo paso del submenu de magia: A QUIEN se lo echas. Mismo patron que las pociones
# (_elegir_objetivo_objeto): con un solo candidato no se pregunta, va directo.
func _elegir_objetivo_aliado(spell: SpellData) -> void:
	var candidatos: Array[Combatant] = _con_arma_vivos() if spell.imbue_tipo == 1 else _pantalla._aliados_vivos()
	if candidatos.size() <= 1:
		_elegir_hechizo(spell, candidatos[0] if not candidatos.is_empty() else _pantalla._player)
		return
	for c in _pantalla._spell_box.get_children():
		c.queue_free()
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._spell_box)
	for al in candidatos:
		var b := TooltipButton.new()
		var actual: String = al.imbue_etiqueta()
		b.text = "%s%s" % [al.nombre, "   (%s)" % actual if actual != "" else ""]
		b.tooltip_text = "%s lanza %s a %s.%s" % [_pantalla._player.nombre, spell.nombre, al.nombre,
			"\n\nOjo: ya lleva una imbuición puesta y la nueva la sustituye." if actual != "" else ""]
		b.pressed.connect(_elegir_hechizo.bind(spell, al))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._spell_box, candidatos.size(), _accion_magia)
	_pantalla.submenus._ocultar_log()


# EL SET JAULA DE FARADAY (13/11, memoria aberracion-mutante): al LANZAR un hechizo, quien lleva el set obtiene un escudo
# del coste de maná BASE del hechizo (la ficha, sin la Eficiencia ni los estados) x runa_jaula (2,0). Va en la capa del
# escudo de agua de la Marea (para golpes, el daño con el tiempo pasa por debajo; burbuja, tramo de la barra y espejo ya
# hechos). NO SE SUMA: si el que tiene es mayor, se queda ese. Devuelve el escudo nuevo (0 si no cambia nada).
func jaula_faraday(c: Combatant, spell: SpellData) -> float:
	if c == null or spell == null or c.runa_jaula <= 0.0 or not c.is_alive():
		return 0.0
	var nuevo: float = float(spell.coste_mana) * c.runa_jaula
	if nuevo <= c.runa_escudo_agua:
		return 0.0
	c.runa_escudo_agua = nuevo
	c.runa_escudo_max = nuevo
	c.escudo_luz = false   # (06/12) ahora es el de la Jaula
	preload("res://scripts/ui/magia/nodos_mantos.gd").marcar_escudo(c, Elementos.Elemento.RAYO)   # (11/12) la Jaula de Faraday es de RAYO
	c.runa_agua_rota = false
	_pantalla._update_hp()
	_pantalla._log_extra("⚡ %s se cubre con la Jaula de Faraday: un escudo que absorbe %s de daño." % [c.nombre,
		_pantalla._n(nuevo)])
	print("[runas] %s: Jaula de Faraday, escudo %.1f (%s, coste %d)" % [c.nombre, nuevo, spell.nombre, spell.coste_mana])
	return nuevo


# EL SET BOCA DE LAS SIMAS (18/11, la chupasimas): al LANZAR un hechizo, quien lleva el set recupera runa_boca_mana de lo
# que le ha costado (el coste que paga de verdad, con la Eficiencia), sin pasar de su tope por turno (Combatant.boca_mana).
func boca_simas_hechizo(c: Combatant, coste: float) -> float:
	if c == null:
		return 0.0
	var r: float = c.boca_mana(coste)
	if r > 0.0:
		_pantalla._update_hp()
		_pantalla._log_extra("💧 La Boca de las simas le devuelve %s de maná a %s." % [_pantalla._n(r), c.nombre])
	return r


# Coste de maná EFECTIVO tras la mejora Eficiencia del equipo (KAN-95). FLOAT (sin
# redondeo hacia arriba: así CUALQUIER % de Eficiencia se nota). Mínimo 0.5.
func _coste_efectivo(spell: SpellData) -> float:
	# (23/11) ECO ARCANO (arbol del basico del baston): tras un bastonazo que acierta, el siguiente cuesta menos.
	return maxf(0.5, float(spell.coste_mana) * (1.0 - _pantalla._player.mana_reduccion)
		* _pantalla._player.status_mana_coste_mult() * (1.0 - _pantalla._player.fac_eco))


# Empiezas a castear: se COMPRUEBA que te llega el mana, pero NO se cobra todavia, y recitas la
# primera frase en este MISMO turno.
#
# El cobro se hace al SOLTAR el hechizo (_disparar_hechizo) o al FALLAR una frase (_backfire).
# Antes se cobraba aqui, antes de la primera frase, y eso te quitaba el mana por la cara cuando el
# conjuro se caia por algo que no era culpa tuya: si mataban al ultimo enemigo mientras recitabas, o
# si te tumbaban a ti, el mana se habia ido igual. Fallar SI sigue costandolo: eso si es tuyo.
# 'aliado' = a quien va, para los que caen sobre los tuyos (null = al que lanza).
# 'punto' = EN EL MAPA, donde cae (se apunta al elegirlo, ver turno_mapa.hechizos_mapa.apuntar_hechizo). null = aun sin
# apuntar (si el hechizo tiene huella, primero se apunta); false = no hay punto (viene de fuera sin el).
func _elegir_hechizo(spell: SpellData, aliado: Combatant = null, punto: Variant = null) -> void:
	if not _pantalla._espejo:   # (11/12) con tu sol arriba, el Estallido solar con su nodo pasa a ser la Luna de mediodia
		spell = nodos_magia.estallido.cambiar_hechizo(spell, _pantalla._player)
	# EN EL MAPA, el que tiene huella se APUNTA antes de la primera frase: el sitio queda sellado.
	if punto == null and _pantalla.turno_mapa.hechizos_mapa.usa_huella_hechizo(spell):
		_pantalla.turno_mapa.hechizos_mapa.apuntar_hechizo(spell, aliado)
		return
	if nodos_magia.voragine.pedir_salida(spell, aliado, punto, _elegir_hechizo):   # (11/12) DOS POZOS: el pozo de salida
		return
	# ESPEJO: aqui solo se ELIGE. El conjuro entero (mana, frases y disparo) lo lleva el anfitrion;
	# lo que se enruta despues, turno a turno, son las frases (ver _mostrar_test). El destinatario
	# viaja como INDICE en _aliados, igual que ya hacia la pocion. Y el punto, sellado.
	if _pantalla._espejo and spell != null:
		var resp: Dictionary = {"tipo": "magia", "ruta": spell.resource_path,
			"aliado": _pantalla._aliados.find(aliado) if aliado != null else -1}
		if punto is Vector2:
			resp["punto"] = [(punto as Vector2).x, (punto as Vector2).y]
		nodos_magia.voragine.a_la_red(resp)
		_pantalla.espejo.volcado_red._responder_al_anfitrion(resp)
		return
	if not _pantalla._player.has_mana(_coste_efectivo(spell)):
		return
	_pantalla._cast_spell = spell
	_pantalla._cast_index = 0
	_pantalla._cast_aliado = aliado if aliado != null else _pantalla._player
	if punto is Vector2:
		_pantalla._casteos[_pantalla._player]["punto"] = punto
	canto._mostrar_test(0)


# 'aliado_nuevo': a quien va ahora (el suyo huyo y se eligio a otro, ver _pintar_disparo). null = al de siempre.
func _disparar_hechizo(aliado_nuevo: Combatant = null) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER:
		return
	# LO RECOLOCADO al lanzarlo (si se arrastro su huella), antes de que se quite.
	var recolocado = _pantalla.turno_mapa.hechizos_mapa.punto_recolocado()
	_pantalla.turno_mapa.hechizos_mapa.acabar_recolocar()
	# ESPEJO: el objetivo viaja como indice; lo resuelve el anfitrion con el conjuro que ya tiene
	# recitado en la ficha del doble. Y lo recolocado o el aliado nuevo, que el anfitrion recorta a lo que se puede.
	if _pantalla._espejo:
		var resp: Dictionary = {"tipo": "disparar", "obj": _pantalla._target_idx}
		if recolocado is Vector2:
			resp["punto"] = [(recolocado as Vector2).x, (recolocado as Vector2).y]
		if aliado_nuevo != null:
			resp["aliado"] = _pantalla._aliados.find(aliado_nuevo)
		_pantalla.espejo.volcado_red._responder_al_anfitrion(resp)
		return
	disparo_magia.aplicar_reapunte(recolocado, aliado_nuevo)
	var spell := _pantalla._cast_spell
	# ¿ESTE YA ESTABA PAGADO? Lo esta el conjuro que alguien recito en el MAPA y se trajo al unirse a
	# esta pelea: casteo_mapa cobra el maná antes del impacto (ver Game.conjuros.casteo_para_viajar). Cobrarlo
	# otra vez aqui seria pagarlo dos veces, y si no le llegara, encima le tiraria el conjuro por la
	# rama de "se le deshace".
	var ya_pagado: bool = bool((_pantalla._casteos.get(_pantalla._player, {}) as Dictionary).get("pagado", false))
	# AQUI se paga el hechizo (ver _elegir_hechizo): al soltarlo, no al empezar a recitarlo. Se
	# vuelve a comprobar porque entre la eleccion y este momento han pasado turnos y el mana puede
	# haber bajado (otro conjuro, un drenaje futuro). Si no llega, el conjuro se disipa sin daño y
	# sin cobrar: no se puede lanzar lo que no se puede pagar.
	var coste: float = _coste_efectivo(spell)
	if not ya_pagado:
		if not _pantalla._player.has_mana(coste):
			_pantalla._set_log("%s se queda sin maná y el hechizo se le deshace. 💨" % _pantalla._player.nombre)
			estado_magia._log_frases(_pantalla._player)
			estado_magia._limpiar_casteo()
			_pantalla._update_hp()
			_pantalla.turno_jugador._fin_de_eleccion()
			_pantalla.final_pelea._tras_accion_jugador_varios([])
			return
		_pantalla._player.spend_mana(coste)
	_pantalla._player.fac_eco = 0.0   # el Eco arcano se gasta al pagar
	# (13/11) EL SET JAULA DE FARADAY: lanzar (no recitar, no fallar) da el escudo.
	jaula_faraday(_pantalla._player, spell)
	# (18/11) EL SET BOCA DE LAS SIMAS: lanzar devuelve una parte de lo pagado (con su tope por turno).
	boca_simas_hechizo(_pantalla._player, coste)
	# Objetivo PRINCIPAL, capturado una vez, como en el resto de acciones (ver _usar_habilidad).
	# El area y los rebotes salen de el; y el sigue siendo el que cuenta para la Excelia y el DPS.
	var obj: Combatant = _pantalla._objetivo()
	var tocados: Array = _resolver_hechizo(spell, obj)
	Game.desgaste.desgastar_por_magia(Game.estados_mapa.pj_de_combatant(_pantalla._player))   # DURABILIDAD: la varita / el baston
	_pantalla._player.regen_energy(_pantalla.acciones.ATTACK_ENERGY_REGEN)   # lanzar es un turno basico: regenera energia (KAN-57)
	_pantalla.turno_mapa.circulos_magicos.circulo_acaba(_pantalla._player, true)   # el circulo se cierra en un fogonazo
	estado_magia._log_frases(_pantalla._player)
	estado_magia._limpiar_casteo()
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	# Un hechizo de area puede tumbar a varios de golpe: hay que rematarlos a TODOS. El
	# principal va en la lista aunque el hechizo no sea de area (es el primero del area).
	_pantalla.final_pelea._tras_accion_jugador_varios(tocados if not tocados.is_empty() else [obj])


# TODO lo que HACE un hechizo ya soltado: daño (area, dispersion, rebotes), estados, imbuicion,
# log y excelia. Devuelve los enemigos TOCADOS, para rematarlos de una vez.
#
# Esta aparte porque hay DOS sitios que sueltan un hechizo: el turno de disparo de toda la vida
# (_disparar_hechizo) y el conjuro con el que ABRES la pelea desde el mapa (hechizo_de_entrada).
# Lo que va fuera —cobrar el maná, gastar el turno, la energia— es de cada uno; esto es lo comun.
#
# OJO: da por hecho que _player ES QUIEN LANZA. Todo lo de dentro (resolve_spell, el contador de
# Cazador, el log, la excelia) tira de _player, y por eso quien llame desde fuera de un turno tiene
# que dejarlo puesto (lo hace hechizo_de_entrada).
func _resolver_hechizo(spell: SpellData, obj: Combatant) -> Array:
	# Todos los enemigos tocados (area + rebotes): hay que rematarlos AL FINAL, de una vez.
	var tocados: Array = []
	if nodos_magia.estallido.soltar_luna(spell, _lanza()):   # (11/12) la Luna de mediodia no pega: se pone en el cielo
		return tocados
	# EL GESTO DE LANZAR (27/09): los golpes de este conjuro los hace el cuerpo con la floritura de la varita o el
	# conjuro del baston, no con el golpe de su arma. Aqui y al espejo, delante de los golpes.
	if _pantalla._fx != null:
		var forma_l: int = _TGestosSdf.forma_lanzar(spell)   # (27/12) el gesto de su forma (gestos_sdf.gd)
		_pantalla._fx.lanza_hechizo(_pantalla._bloque_de(_lanza()), forma_l)
		_pantalla.espejo.impactos_red._apuntar_lanza_red(_lanza(), forma_l)
	# EN EL MAPA, lo que tape su huella en el sitio que se apunto al empezar: le da a quien este AHI ahora
	# (si se han ido, mala suerte). Sin nadie dentro, se pierde contra el suelo (el mana ya esta pagado).
	var punto = (_pantalla._casteos.get(_lanza(), {}) as Dictionary).get("punto") if _lanzador == null else _punto_lanzador
	# EL IMAN (SpellData.forma_iman, 30/10): si alguien esta en su zona de enganche, va a por el.
	if punto is Vector2:
		punto = _pantalla.turno_mapa.hechizos_mapa.punto_con_iman(spell, _lanza(), punto)
	var en_mapa: bool = punto is Vector2 and _pantalla.turno_mapa.hechizos_mapa.usa_huella_hechizo(spell)
	var reparto_mapa: Array = []
	var con_efecto: bool = false
	if en_mapa:
		reparto_mapa = _pantalla.turno_mapa.hechizos_mapa.reparto_hechizo(spell, _lanza(), punto)
		# SU EFECTO EN EL MAPA (MagiaAire, por el suelo): cada golpe llega cuando el efecto alcanza a su victima.
		if spell.suelo_mapa >= 0:
			var f_ef = apoyo_magia._forma_efecto(spell, punto, reparto_mapa)
			if spell.dispersa and spell.forma_salpicon <= 0.0:
				var eleg: Array = apoyo_magia._bolas_a_los_de_dentro(spell, punto)
				if not eleg.is_empty():   # (10/12) sin nadie dentro se quedan las de la forma (con su numero de bolas)
					f_ef.puntos = eleg
			# Los de apoyo en area (Fortaleza) no pillan enemigos: cuentan los tuyos que haya dentro.
			var hay_alguien: bool = not reparto_mapa.is_empty() or (spell.forma_a_aliados
				and not _pantalla.turno_mapa.hechizos_mapa.aliados_hechizo(spell, _lanza()).is_empty())
			if not hay_alguien:
				# Sin nadie no hay golpes que lo lleven: lo lleva un GOLPE AL AIRE (el gesto de lanzar y su efecto, el del
				# orbe que se apaga), que viaja a los espejos como un golpe. Antes se lanzaba aqui a pelo y solo lo veia
				# quien llevaba la pelea: en multi, la sala (29/10).
				_pantalla.efectos.fijar_suelo(apoyo_magia._tipo_fallo(spell.suelo_mapa), f_ef, (randi() & 0x3FFFFFFF) | 1, 0.0)
				_pantalla.efectos.golpe_al_aire(_lanza())
				_pantalla.efectos.soltar_suelo()
			else:
				_pantalla.efectos.fijar_suelo(nodos_magia.tipo_suelo(spell, f_ef, reparto_mapa), f_ef, (randi() & 0x3FFFFFFF) | 1, 0.0)
				con_efecto = true
		if spell.tipo == SpellData.TipoEfecto.DEBUFF and reparto_mapa.is_empty():
			_pantalla._set_log("💨 %s de %s cae donde no hay nadie." % [spell.nombre, _lanza().nombre])
			return tocados
		if spell.tipo == SpellData.TipoEfecto.ATAQUE and reparto_mapa.is_empty() and nodos_magia.poco.esperar(spell, punto):
			return tocados   # (10/12) RAYO QUE ESPERA: se queda en el cielo hasta tu turno siguiente
		if spell.tipo == SpellData.TipoEfecto.ATAQUE and reparto_mapa.is_empty():
			nodos_magia.tormenta.sin_nadie(spell, punto)   # (13/12) la Supercelula se queda igual
			_pantalla._set_log("💨 %s de %s cae donde no hay nadie y se pierde contra el suelo." % [
				spell.nombre, _lanza().nombre])
			return tocados
		reparto_mapa = nodos_magia.pulso.atraviesa(spell, reparto_mapa, punto)   # (06/12) Atraviesa (Pulso menor)
		reparto_mapa = nodos_magia.poco.helice_abierta(spell, reparto_mapa, punto)   # (10/12) Helice abierta (Pulso arcano)
		if not reparto_mapa.is_empty():
			obj = reparto_mapa[0]["c"]
	# DAÑO solo para hechizos de ATAQUE (los de BUFF/DEBUFF no pegan, solo aplican estado).
	var dano: float = 0.0
	# EL DIBUJO UNICO, antes de resolver nada: es UNA cosa que cae sobre todos, no una por bicho.
	# Se ancla al enemigo del CENTRO de los vivos y se le da un peso alto, que es lo que decide su
	# tamaño (ver CapaHechizos: e["r"] sale del peso). Va como 'solo_dibujo': no es un golpe, es el
	# decorado -- los golpes de verdad van luego, uno por victima, sin pintar.
	if spell.fx_unico and _pantalla._fx != null:
		# DONDE SE ANCLA: si el hechizo cae sobre TODOS, en el enemigo del centro de la fila, que es
		# lo mas parecido a "en medio de todos". Si va a uno solo, encima de ESE -- anclarlo al centro
		# de la fila pondria la voragine sobre un bicho al que no le esta pasando nada.
		var centro: Combatant = obj
		if spell.alcance == SpellData.Alcance.TODOS:
			var vivos_c: Array[Combatant] = _rivales()
			if not vivos_c.is_empty():
				centro = vivos_c[vivos_c.size() / 2]
		if centro != null:
			_pantalla.efectos._fx_golpe(_lanza(), centro, 0.0, false, false, int(spell.elemento),
				spell.fx_estilo if spell.fx_estilo >= 0 else CombatFX.Estilo.ARCANO,
				3.0, true)
	if spell.tipo == SpellData.TipoEfecto.ATAQUE:
		# Foco arcano (Canalización): gasta 1 carga y amplifica el daño del hechizo. Solo
		# los OFENSIVOS gastan carga; el largo la gasta AL DISPARAR (respeta el canto). Se
		# consume UNA vez y multiplica TODOS los golpes (los del area y los de los rebotes).
		var foco: float = _lanza().consumir_foco()
		nodos_magia.empezar(spell, reparto_mapa)
		# 1) AREA: el principal y a quien salpique, cada uno con su multiplicador.
		#    DISPERSA (Tormenta, Andanada): los golpes no van al objetivo fijo, sino repartidos
		#    a vivos al azar; cada bola aplica ahi el alcance del hechizo. Ver _resolver_dispersa.
		var res_area: Array = []
		if spell.dispersa:
			# EN EL MAPA las bolas caen en SUS puntos del circulo apuntado (MagiaAire.puntos_andanada), no al azar.
			# LA TORMENTA (forma_salpicon) no cae en puntos: reparte sus golpes al azar entre los de DENTRO.
			var puntos: Array = []
			var dentro: Array = []
			if en_mapa and spell.forma_salpicon > 0.0:
				dentro = _pantalla.turno_mapa.hechizos_mapa.dentro_del_hechizo(spell, _lanza(), punto)
			elif en_mapa:
				puntos = _bolas_elegidas if not _bolas_elegidas.is_empty() \
					else MagiaAire.bolas_de(_pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, _lanza(), punto))
				_bolas_elegidas = []
			res_area = golpes_magia._resolver_dispersa(spell, foco, puntos, dentro)
			for r in res_area:
				tocados.append(r.c)
		else:
			# DE DONDE SALE cada golpe del area. Si el hechizo reparte DESIGUAL (Brasa, Descarga:
			# mucho al principal y menos a los de al lado), lo que pasa de verdad es que revienta
			# en el principal y de ahi alcanza a sus vecinos -- asi que el efecto de los vecinos
			# sale DEL PRINCIPAL, no de tu mano. Si reparte IGUAL a todos (Rocío, Torrente), si
			# es que has barrido a todo el mundo, y entonces cada ola sale de ti.
			var reparte_igual: bool = spell.alcance == SpellData.Alcance.TODOS or en_mapa
			if spell.engendros > 0 and en_mapa:   # (13/12) Fauces del Vacío: los mordiscos repartidos
				res_area = nodos_magia.fauces.engendros(spell, reparto_mapa, foco)
				for r_e in res_area:
					tocados.append(r_e.c)
			for t in ([] if spell.engendros > 0 and en_mapa else (reparto_mapa if en_mapa else _pantalla.objetivos._objetivos_area(spell, obj))):
				var de: Combatant = null if (reparte_igual or t.c == obj) else obj
				res_area.append(golpes_magia._resolver_golpes_hechizo(spell, t.c, foco, float(t.escala),
					true, de))
				tocados.append(t.c)
			# EL SALPICON DE LO QUE CAE EN UN PUNTO (10/11, revision del daño de hechizos: "la Descarga y el Rayo antes
			# pegaban el 50 % a los de al lado"). En el mapa su huella es un punto, asi que el reparto solo traia al
			# principal y el dano_salpicon de la ficha se perdia. Ahora le cae a los que tenga a SALPICON_MIN px de su
			# cuerpo, y sale DEL PRINCIPAL (revienta en el y de ahi alcanza a sus vecinos).
			if en_mapa and spell.forma == CombatFormas.Tipo.PUNTO and spell.salpica() and not reparto_mapa.is_empty():
				for v in _pantalla.turno_mapa.hechizos_mapa.vecinos_de(obj, nodos_magia.poco.radio_salpicon(spell)):   # (10/12) Impacto ancho
					if tocados.has(v):
						continue
					res_area.append(golpes_magia._resolver_golpes_hechizo(spell, v, foco, spell.dano_salpicon, true, obj))
					tocados.append(v)
		# 2) REBOTES: DESPUES del area, cada uno a un vivo al azar. _vivos() se recalcula en
		# CADA rebote, asi que la cadena nunca cae sobre un cadaver (ni sobre el que acaba de
		# tumbar el rebote anterior).
		var res_reb: Array = []
		# LOS GOLPES QUE SOBRAN (Vorágine, Venablo, Pulso arcano): si el objetivo cae antes de
		# llevarse todos los suyos, el resto salta a otros enemigos en vez de perderse.
		# En un CIRCULO del mapa (la Vorágine) no: ya le cae a cada uno de los de dentro.
		if spell.sobrantes_saltan() and not res_area.is_empty() and not (en_mapa and spell.forma == CombatFormas.Tipo.CIRCULO):
			var fila_m = _pantalla.turno_mapa.hechizos_mapa.fila_del_proyectil(spell, _lanza(), punto) if en_mapa else null
			for r in golpes_magia._saltar_sobrantes(spell, res_area[0], foco, fila_m):
				res_reb.append(r)
				tocados.append(r.c)
		# LOS REBOTES (la cadena de la Descarga, con lo que le cambien los nodos de su arbol): ver nodos_magia.cadena.
		res_reb.append_array(nodos_magia.cadena(spell, obj, foco, tocados, en_mapa))
		if con_efecto:
			_pantalla.efectos.soltar_suelo()
		# EL EMPUJE (Torrente): a los que les entro y siguen en pie, cuando se vea el golpe.
		if en_mapa and not is_zero_approx(spell.forma_tiron):
			var empujados: Array = []
			for t2 in tocados:
				if t2.is_alive() and not empujados.has(t2):
					empujados.append(t2)
					_pantalla.turno_mapa.tirones.pedir_tiron(t2, _lanza(), spell.forma_tiron)
					nodos_magia.poco.resaca(spell, t2)   # (10/12) RESACA (Torrente): al acabar el empujon, vuelve
					var dsp: String = _pantalla.control_golpe.desplazado(t2, spell.forma_tiron, _lanza())
					if dsp != "":
						_pantalla._set_log(dsp)
		# EL POZO (Vorágine): arrastra hacia el centro a los que siguen en pie, mas cuanto mas cerca estan.
		if en_mapa and spell.forma_atrae > 0.0:
			var f_at = _pantalla.turno_mapa.hechizos_mapa.forma_hechizo(spell, _lanza(), punto)
			var atraidos: Array = []
			for t3 in tocados:
				if t3.is_alive() and not atraidos.has(t3):
					atraidos.append(t3)
					var cerca_c: float = 1.0 - _pantalla.turno_mapa.hechizos_mapa.lejania_al_centro(f_at, t3)
					_pantalla.turno_mapa.tirones.pedir_atraccion(t3, _lanza(), f_at.centro,
						spell.forma_atrae * lerpf(0.5, 1.0, cerca_c))
					var dsp2: String = _pantalla.control_golpe.desplazado(t3, spell.forma_atrae * lerpf(0.5, 1.0, cerca_c),
						_lanza())
					if dsp2 != "":
						_pantalla._set_log(dsp2)
		dano = textos_magia._log_hechizo(spell, res_area, res_reb, foco)
		nodos_magia.tras_hechizo(spell, obj, tocados, punto, en_mapa)   # (05/12) lo de sus nodos al acabar
		if _lanzador == null:
			_pantalla.salidas._dps_add("Hechizo: %s" % spell.nombre, dano)   # una entrada por lanzamiento, agregada
	else:
		_pantalla._set_log("✨ %s lanza %s." % [_lanza().nombre, spell.nombre])
		# Los estados de un hechizo sin daño (buff/debuff) se aplican aqui: no hay golpes que
		# los lleven. Los de ATAQUE ya los ha tirado cada golpe con SU elemento.
		if en_mapa and spell.tipo == SpellData.TipoEfecto.DEBUFF:
			# EN EL MAPA, a todos los que pille la huella, cada uno con su tirada (la Debilidad).
			for d_db in reparto_mapa:
				estado_magia._aplicar_estado_hechizo(spell, d_db["c"])
				nodos_magia.debilidad.tras_poner(spell, d_db["c"])   # (10/12) lo de su arbol
				_pantalla.efectos._fx_golpe(_lanza(), d_db["c"], 0.0, false, false, int(spell.elemento),
					CombatFX.Estilo.MALDICION, 1.0, true)
			nodos_magia.debilidad.poner_campo(spell, punto)   # (10/12) el campo de quebranto
		elif en_mapa and spell.forma_a_aliados and (spell.forma_apunte == CombatFormas.Apunte.ALREDEDOR or spell.fort_distancia) \
				and spell.tipo != SpellData.TipoEfecto.CURACION and spell.imbue_tipo == 0:
			# EN EL MAPA, a todos los tuyos que pille el circulo (la Fortaleza; con A DISTANCIA, el del sitio que apuntas).
			var antes_al: Combatant = _pantalla._cast_aliado
			for al_f in nodos_magia.fortaleza.aliados(spell, _lanza(), punto):
				_pantalla._cast_aliado = al_f
				estado_magia._aplicar_estado_hechizo(spell)
				nodos_magia.fortaleza.tras_poner(spell, al_f)   # (10/12) lo de su arbol
				_pantalla.efectos._fx_golpe(_lanza(), al_f, 0.0, false, false, int(spell.elemento),
					CombatFX.Estilo.FORTALECER, 1.0, true)
			_pantalla._cast_aliado = antes_al
			nodos_magia.fortaleza.poner_campo(spell, _lanza())   # (10/12) el campo de fuerza
		else:
			estado_magia._aplicar_estado_hechizo(spell)
	# CURACION: no pega, cura. Va DESPUES del bloque de daño y no dentro, porque un hechizo de
	# curacion nunca entra por ahi (su tipo no es ATAQUE).
	if spell.tipo == SpellData.TipoEfecto.CURACION:
		apoyo_magia._curar_con_hechizo(spell)
	# IMBUICION (KAN-58): el hechizo no pega, tiñe tus GOLPES DE ARMA con su elemento.
	if spell.imbue_tipo > 0 and en_mapa and spell.forma_a_aliados and spell.forma_apunte == CombatFormas.Apunte.ALREDEDOR:
		# EN EL MAPA, A TODOS LOS TUYOS de alrededor (el Manto prismatico, 26/09): a cada uno el suyo.
		var antes_im: Combatant = _pantalla._cast_aliado
		for al_i in _pantalla.turno_mapa.hechizos_mapa.aliados_hechizo(spell, _lanza()):
			_pantalla._cast_aliado = al_i
			apoyo_magia._aplicar_imbuicion(spell)
			_pantalla.efectos._fx_golpe(_lanza(), al_i, 0.0, false, false,
				int(spell.elemento), CombatFX.Estilo.IMBUIR_PRISMA if spell.imbue_prisma
					else (CombatFX.Estilo.IMBUIR_CUERPO if spell.imbue_tipo == 2 else CombatFX.Estilo.IMBUIR_ELEM),
				1.0, true)
		_pantalla._cast_aliado = antes_im
	elif spell.imbue_tipo > 0:
		apoyo_magia._aplicar_imbuicion(spell)
		# EN EL MAPA se ve llegar: el elemento viaja de tu mano al arma de quien lo recibe.
		if en_mapa and _pantalla._cast_aliado != null:
			# El MANTO (imbuicion de CUERPO) le envuelve entero; el Filo va a su arma.
			_pantalla.efectos._fx_golpe(_lanza(), _pantalla._cast_aliado, 0.0, false, false,
				int(spell.elemento), CombatFX.Estilo.IMBUIR_CUERPO if spell.imbue_tipo == 2 else CombatFX.Estilo.IMBUIR_ELEM,
				1.0, true)
	# El efecto por el suelo se suelta aqui tambien (el de una magia sin golpe, como la Debilidad, se fijo arriba).
	if con_efecto:
		_pantalla.efectos.soltar_suelo()
	# Excelia (formula dedicada de Magia): entrena al LANZAR, escalado por el mana
	# gastado (hechizos caros = mas potentes = entrenan mas) x reto del enemigo.
	# (10/11) el hechizo de un ENEMIGO (tu personaje florecido): ni excelia ni contadores de los tuyos
	if _lanzador != null:
		return tocados
	var mana_factor: float = float(spell.coste_mana) / Game.MAGIA_COSTE_REF
	# Reto por-stat (contra TU magia, no tu poder total): asi un cuerpo fuerte con magia baja SI
	# entrena la magia contra bichos de su piso, en vez de quedarse clavado a 0 (ver Game.excelia.reto_stat).
	var pj_lanza: PersonajeData = _pantalla._pj_de_magia(_lanza(), "lanzar " + spell.nombre)   # entrena EL QUE LANZA
	Game.excelia.ganar("magia", Game.excelia.reto_stat(_pantalla._poder_enemigo(obj), "magia", obj.level, pj_lanza),
		Game.GAIN_MAGIA_CAST * mana_factor, Game.recolectar.RETO_MAX_FISICO, pj_lanza)
	Game.contadores.contar_hechizo(pj_lanza)   # contador oculto de Erudito
	Mejoras.sumar_dominio(pj_lanza, spell)   # (22/11) el dominio de esta magia (su arbol)
	# (09/10, logs del 08/10) Solo la de ATAQUE lleva daño y defensa magica del enemigo: una cura salia como
	# "lanza Luz restauradora | dano:0.00 | def. magica de Rey Slime". Las demas dicen que son (la cura, a quien y cuanto,
	# lo escribe _curar_con_hechizo).
	if spell.tipo == SpellData.TipoEfecto.ATAQUE and tocados.is_empty():
		print("[magia] %s lanza %s | NO PILLA A NADIE (no queda nadie en su huella)" % [_lanza().nombre, spell.nombre])
	elif spell.tipo == SpellData.TipoEfecto.ATAQUE:
		print("[magia] %s lanza %s | dano:%.2f (Magia %d) | def. magica de %s: %.2f" % [
			_lanza().nombre, spell.nombre, dano, _lanza().abilities.magia, obj.nombre,
			obj.mdef_value()])
	else:
		print("[magia] %s lanza %s (%s, Magia %d)" % [_lanza().nombre, spell.nombre,
			String(SpellData.TipoEfecto.keys()[spell.tipo]).to_lower(), _lanza().abilities.magia])
	return tocados


# LA FORMA DEL EFECTO de un hechizo en el mapa. Los PROYECTILES (orbe, bola) van de tus pies al primero que
# pillan (hasta el borde de su cuerpo: ahi revientan) o, si no hay nadie, hasta el final de su recorrido; el
# resto, la huella tal cual.
# LA ANDANADA A LOS DE DENTRO (30/10, el jefe: "tiene que dar siempre a los enemigos dentro del area"; antes sus bolas
# caian en puntos al azar del circulo y a veces ninguna daba): cada bola cae sobre uno AL AZAR de los enemigos de dentro
# (lo eligio el, como la Tormenta), un pelo movida para que dos sobre el mismo no salgan una encima de otra. Esos puntos
# los usan el dibujo (Forma.puntos, tambien en el espejo) y los golpes (_resolver_dispersa). Sin nadie dentro, [] (las de
# siempre).
var _bolas_elegidas: Array = []
var _solo_bolas: int = -1   # (10/12) la BOLA REZAGADA: cuantas caen en este lanzamiento (-1 = las de la magia)

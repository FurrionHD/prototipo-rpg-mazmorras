# ============================================================
# MUERTES Y SEGUIMIENTOS: morir un enemigo, reseleccionar y los golpes que siguen a otro
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/combat.gd")
const _THeraldo = preload("res://scripts/ui/magia/nodos_heraldo.gd")   # (13/12) Heraldo del Vacío

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa




# CAE UN ENEMIGO. Ojo: esto NO termina el combate (de eso se encargan quienes llaman, mirando
# si quedan vivos). Lo saca del orden de turnos y de la barra de accion, apaga su bloque y, si
# era tu objetivo, te pasa a otro para que la proxima accion no se lance al vacio.
func _morir_enemigo(e: Combatant) -> void:
	if e == null:
		return
	_pantalla.habilidades.tiro.al_morir(e)   # (03/12) la Presa pasa al mas cercano
	_THeraldo.al_morir(_pantalla, e)   # (13/12) Nadie se queda atrás
	_pantalla.turno_mapa.muros.al_morir(e)   # (14/12) el trozo de muro roto se va; los muros de quien cae, tambien
	_pantalla.enemigos.rarezas.al_morir_capullo(e)   # el capullo suelta a su presa; la Tejedora se lleva sus capullos
	_pantalla._gauge.erase(e)   # fuera del orden de turnos: ya no acumula barra ni puede actuar
	if _pantalla._timeline != null:
		_pantalla._timeline.quitar(e)
	_pantalla.turno_mapa.ataque_enemigo.olvidar_carga(e)   # si cae cargando, su huella roja se va con el
	_pantalla.altas._apagar_bloque(e)
	# (10/10, logs del 09/10: "quedan 0 en pie" cinco veces) Los que caen en el MISMO golpe ya estan a 0 todos cuando se
	# cuenta el primero: tambien cuentan los que aun no se han dado por caidos (siguen en la barra).
	var quedan: int = _pantalla._enemies.filter(func(o: Combatant) -> bool: return o.is_alive() or _pantalla._gauge.has(o)).size()
	print("[combate] %s cae (quedan %d en pie)" % [e.nombre, quedan])
	# Si el que ha caido era tu objetivo, salta al siguiente vivo. _objetivo() ya lo haria
	# solo, pero hay que mover _target_idx para que el borde blanco se pinte donde toca.
	if _pantalla._target_idx >= 0 and _pantalla._target_idx < _pantalla._enemies.size() and _pantalla._enemies[_pantalla._target_idx] == e:
		_reseleccionar()
	# LA COLA: el que esperaba entra en este hueco. Va aqui, en el embudo de todas las muertes, y no
	# delante de cada "¿quedan vivos?": asi, cuando se pregunta, el que entra ya cuenta y la pelea no
	# se da por ganada con gente esperando. El espejo no simula: lo hace quien ejecuta la pelea.
	if not _pantalla._espejo:
		var hueco: int = _pantalla._enemies.find(e)
		_pantalla.pasivas_golpe._revienta(e)   # antes de la cola: su nube con su codigo y sus pies
		_pantalla.pasivas_golpe._reventon_garrapata(e)
		Game.en_pelea.meter_de_la_cola(hueco, _pantalla.pelea)
		# DIVIDIRSE (06/10): el que se divide suelta a los suyos al caer (despues de la cola: si entra uno, ocupa el hueco).
		_pantalla.pasivas_golpe._dividirse(e)
		_pantalla.pasivas_golpe._florecer(e)
		_pantalla.pasivas_mult._tributo(e)
		_pantalla.pasivas_mult._furia_rey(e)
		_pantalla.pasivas_mult._cria_muerta(e)
		_pantalla.pasivas_mult._caza_del_marcado(e)
		if hueco >= 0 and hueco < _pantalla._enemies.size() and _pantalla._enemies[hueco] != e \
				and _pantalla._target_idx == hueco:
			_pantalla.figuras._seleccionar(hueco)   # el nuevo ocupa el sitio de tu objetivo: que se vea marcado


# Pasa el objetivo al siguiente enemigo VIVO (buscando hacia abajo y dando la vuelta desde el
# actual: el de al lado es el candidato mas natural). Si no queda ninguno da igual: el
# llamador esta a punto de terminar el combate.
func _reseleccionar() -> void:
	for i in _pantalla._enemies.size():
		var idx: int = (_pantalla._target_idx + 1 + i) % _pantalla._enemies.size()
		if _pantalla._enemies[idx].is_alive():
			_pantalla.figuras._seleccionar(idx)
			return



# Lo mismo, pero para una accion que ha tocado a VARIOS enemigos (un hechizo de area puede
# tumbar a los 4 de golpe). El remate va SIEMPRE aqui, al final, y nunca en mitad de la
# resolucion: _morir_enemigo mueve _target_idx (_reseleccionar) y te desplazaria el objetivo
# bajo los pies con los golpes a medias. Los cadaveres sin rematar tampoco estorban: _vivos()
# y el salpicon miran is_alive() (los PG), no si la muerte ya esta procesada.
# ATAQUES DE SEGUIMIENTO (estado Escolta): cada vez que uno de los tuyos ATACA, los OTROS aliados
# que lleven Escolta meten un golpe extra al mismo objetivo, a una fraccion del daño.
#
# El golpe usa el atk() del que ESCOLTA (su arma, su critico), no el del que abrio: es su golpe,
# solo que llega detras del de otro.
#
# CORTAFUEGOS: un golpe de seguimiento NO dispara mas seguimientos. Sin la bandera, dos personajes
# con Escolta se rebotarian el uno al otro hasta colgar el juego.
var _en_seguimiento: bool = false

# Lo que pega la SEGUNDA mano al entrar detras, con dos armas. Es el mismo 0.6 que llevan por defecto
# las habilidades en su mano mala (AbilityData.dual_golpe_mult): entrar con dos armas tiene que valer
# mas que con una, pero no el doble.
const DUAL_SEGUIMIENTO_MULT := 0.6

func _disparar_seguimientos(obj: Combatant) -> void:
	if _en_seguimiento or obj == null or not obj.is_alive():
		return
	# Solo si de verdad le ha pegado alguien de los tuyos: una accion que no golpea (Filo emponzoñado, una
	# cura, un buff) no abre ningun hueco, aunque ese enemigo este seleccionado.
	if not _pantalla.final_pelea.golpeados_en_la_accion.has(obj):
		return
	var escoltas: Array = []
	for al in _pantalla._aliados_vivos():
		if al != _pantalla._player and (al.has_status(StatusEffects.Id.ESCOLTA)
				or al.has_status(StatusEffects.Id.OPORTUNISTA)):
			escoltas.append(al)
	if escoltas.is_empty():
		return
	_en_seguimiento = true
	var quien_actuaba: Combatant = _pantalla._player
	for esc in escoltas:
		if not obj.is_alive():
			break
		var pct: float = 0.0
		var inst = null
		# EL OPORTUNISTA (daga) manda sobre la Escolta si lleva los dos y le pilla a tiro: entra a la
		# espalda. En el mapa, fuera de su alcance no entra por el (y si no hay Escolta, no entra).
		var oport = null
		for e in esc.statuses:
			if e.id() == StatusEffects.Id.OPORTUNISTA:
				var alc: float = float(e.d.get("alcance_mapa", 0.0))
				if alc <= 0.0 \
						or _pantalla.turno_mapa.pies_de(esc).distance_to(_pantalla.turno_mapa.pies_de(obj)) <= alc:
					oport = e
		for e in esc.statuses:
			# LA ESCOLTA va enganchada a UNO (Combatant.escoltando_a): detras de los demas no entra.
			if e.id() == StatusEffects.Id.ESCOLTA and (esc.escoltando_a == null or esc.escoltando_a == quien_actuaba):
				# (30/11) ENTRADA FUERTE y REMATAR JUNTOS (su arbol)
				var pct_e: float = float(e.extra("esc_pct", 0.0))
				pct_e = pct_e if pct_e > 0.0 else float(e.d.get("seguimiento_pct", 0.0))
				if float(e.extra("esc_remate")) > 0.0 and obj.statuses.any(func(x): return bool(x.d.get("debuff", false))):
					pct_e *= 1.0 + float(e.extra("esc_remate"))
				pct = maxf(pct, pct_e)
				inst = e
		if oport != null:
			inst = oport
			pct = float(oport.d.get("seguimiento_pct", 0.0))
		if pct <= 0.0:
			continue
		# SU FILA EN EL REGISTRO (07/11): lo que haga el que entra detras no va en la fila del que actuaba.
		var reg_antes: Array = _pantalla.registro.abrir_aparte(esc)
		_disparar_un_seguimiento(esc, obj, pct, inst, oport, quien_actuaba)
		# (30/11) DOBLE ENTRADA (Escolta): detras de una habilidad, otra vez (otra carga)
		if oport == null and inst != null and bool(inst.extra("esc_doble", false)) and _pantalla.final_pelea._tras_habilidad and obj.is_alive() \
				and esc.has_status(StatusEffects.Id.ESCOLTA):
			_disparar_un_seguimiento(esc, obj, pct, inst, oport, quien_actuaba)
		# (30/11) LOS DOS A UNA (Escolta): los dos le pegan mas al recien golpeado, hasta el turno del escolta
		if oport == null and inst != null and float(inst.extra("esc_dos")) > 0.0 and obj.is_alive():
			obj.set_meta(&"dos_a_una", [esc, quien_actuaba, float(inst.extra("esc_dos")), esc.turnos_propios])
		_pantalla.registro.volver_a(reg_antes)
	_pantalla._player = quien_actuaba
	_en_seguimiento = false
	_pantalla.final_pelea._tras_habilidad = false
	_pantalla._update_hp()


# 'verbo' = como se cuenta (la Presa y Ya te tengo: "suelta otra flecha"); vacio = entra detras, como la Escolta.
func _disparar_un_seguimiento(esc: Combatant, obj: Combatant, pct: float, inst, oport,
		quien_actuaba: Combatant, verbo: String = "") -> void:
	# NO ENTRA EL QUE NO PUEDE PEGAR. Este golpe salta FUERA de tu turno, asi que no pasa por
	# ningun tick de estados y se colaba con lo que hiciera falta: aturdido, muerto de miedo o
	# clavado al suelo, entraba igual. Y NO GASTA CARGA, que es lo importante: no ha llegado a
	# entrar, asi que no se le cobra la entrada.
	if not esc.puede_atacar():
		_pantalla._log_extra("%s no llega a entrar detrás." % esc.nombre)
		return
	# SE PAGA UNA CARGA POR ENTRADA. La Escolta se mide en veces que entras, no en turnos: cada
	# entrada gasta una y, cuando se acaban, el estado se va aunque le sobren turnos. Se cobra
	# ANTES de resolver: entrar y fallar tambien es haber entrado. Y es UNA por entrada aunque
	# lleve dos armas y pegue dos veces -- lo que se cobra es meterse en el hueco, no el numero
	# de tajos que quepan.
	if inst != null and inst.gastar_uso():
		esc.quitar_estado(inst.id())
		_pantalla._log_extra("%s se queda sin Respaldo." % esc.nombre)
	# EL OPORTUNISTA APARECE A LA ESPALDA: del otro lado del que acaba de pegar. Se pide antes de sus
	# golpes, que es el orden en que viaja al espejo.
	var crit_extra: float = 0.0
	if oport != null:
		crit_extra = float(oport.d.get("crit_extra", 0.0))
		_pantalla.turno_mapa.deslices.pedir_salto(esc, obj, quien_actuaba)
	# _player es "quien tiene el turno" en todo el motor de golpes, asi que se le presta un
	# momento al escolta para que el golpe salga con SUS numeros, y se devuelve al acabar. TODO
	# lo que lea _player (la imbuicion, la excelia, el mana) tiene que quedar dentro del prestamo.
	_pantalla._player = esc
	var pj_esc: PersonajeData = Game.estados_mapa.pj_de_combatant(esc)
	# CON DOS ARMAS SE ENTRA DOS VECES, una por mano. Antes pegaba un solo golpe con la mano que
	# le hubiera quedado puesta del turno anterior, asi que el dual no se notaba en absoluto.
	# El segundo va al DUAL_SEGUIMIENTO_MULT, igual que la mano mala de cualquier habilidad.
	var manos: int = 2 if esc.hands.size() >= 2 else 1
	var conecto: bool = false
	var imbuido: bool = false
	for i in manos:
		if not obj.is_alive():
			break
		esc.set_active_hand(i)
		# El estilo se lee DESPUES de fijar la mano: en dual, cada golpe se ve con SU arma.
		var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, esc)
		# El del Oportunista es una puñalada, no su basico.
		if oport != null:
			estilo = CombatFX.Estilo.PUNALADA
		var arma: String = esc.current_hand_name()
		# (24/11) ENTRAR LOS DOS (arbol del Oportunista): la segunda mano tambien entra entera.
		var m_mano: float = 1.0 if i == 0 or (oport != null and bool(oport.d.get("dual_entero", false))) \
			else DUAL_SEGUIMIENTO_MULT
		_pantalla.efectos._fx_tanda(i)   # los dos golpes son dos, no uno: cada uno con su tanda
		# (24/11, el jefe) EL SEGUIMIENTO ES UN BASICO al pct: con la linea de daño de su arbol, la defensa que ignora y,
		# tras acertar, sus facultades (el sangrado de la daga...). Lo de antes y lo de despues, como _golpe_basico.
		var mult_antes_s: float = _pantalla.arbol_basico.mult_antes(esc, obj)
		var r := StatsMath.resolve_attack(esc, obj, _pantalla.pasivas_mult.enemigo_defiende(obj, esc), -1.0, crit_extra, _pantalla.arbol_basico.penetra(esc))
		_pantalla.pasivas_mult._aplicar_pasivas(r, esc, obj)
		if r.evaded:
			_pantalla._log_extra("%s %s pero %s lo esquiva. 💨" % [esc.nombre, verbo if verbo != "" else "entra detrás", obj.nombre])
			_pantalla.efectos._fx_golpe(esc, obj, 0.0, false, true, Elementos.Elemento.NINGUNO, estilo)
			continue
		var dmg: float = float(r.damage) * pct * m_mano * esc.mult_arbol_basico * mult_antes_s \
			* _pantalla.arbol_basico.mult_despues(esc, r)
		var elem_dmg: float = float(r.get("dmg_imbue", 0.0))
		var vida_antes_s: float = obj.current_hp
		obj.take_damage(dmg)
		_pantalla.efectos._fx_golpe(esc, obj, dmg, r.crit, false,
			esc.imbue_elemento if elem_dmg > 0.0 else Elementos.Elemento.NINGUNO, estilo)
		_pantalla.efectos.verdadero.de_golpe(esc, obj, dmg, false, 0.0, float(r.get("parte_imbue", 0.0)))   # (13/12)
		_pantalla.pasivas_mult._apuntar_dano(obj, dmg, esc)
		_pantalla.pasivas_golpe._pasiva_al_golpearle(obj, esc, dmg)
		_pantalla.habilidades.tiro.clavar(esc, obj)
		_pantalla.boca_simas_golpe(esc, dmg)
		_pantalla.salidas._dps_add("Seguimiento (%s)" % arma, dmg)
		conecto = true
		# EXCELIA. Es un golpe de verdad y entrena como tal, con el mismo reto y el mismo peso de
		# arma que el basico (ver _accion_atacar).
		var mv: float = esc.motion_value
		Game.excelia.ganar_golpe(_pantalla._reto(obj, pj_esc) * mv, pj_esc, esc)
		var linea: String = "%s %s con %s e inflige %s de daño%s" % [
			esc.nombre, verbo if verbo != "" else "entra detrás", arma, Mod._n(dmg), " 💥" if r.crit else ""]
		if r.crit:
			var agi: float = minf(mv, Game.GAIN_AGILIDAD_CRIT_MV_MAX)
			Game.excelia.ganar("agilidad", _pantalla._reto(obj, pj_esc) * agi, Game.GAIN_AGILIDAD_CRITICO,
				Game.recolectar.RETO_MAX_FISICO, pj_esc)
		# LA IMBUICION, COMPLETA. El daño elemental ya venia dentro de 'damage' -- o sea que
		# entraba gratis --, pero lo demas no estaba: ni se gastaban los amplificadores, ni se
		# tiraban los estados, asi que el veneno del Filo emponzoñado NO PRENDIA NUNCA por aqui.
		if elem_dmg > 0.0:
			_pantalla.magia.textos_magia._gastar_amplificadores(obj, esc.imbue_elemento)
			imbuido = true
		for nom in esc.roll_on_hit(obj):
			linea += "  Causa %s a %s." % [nom, _pantalla._etq(obj)]
		var imb: String = esc.roll_imbue(obj)
		_THeraldo.tras_golpe(_pantalla, esc, obj)   # (13/12) Se lo traga, La grieta crece
		if imb != "":
			linea += "  ⚡ Causa %s a %s." % [imb, _pantalla._etq(obj)]
			imbuido = true
		# (24/11) las facultades del arbol del basico, como en cualquier basico que acierta
		linea += _pantalla.arbol_basico.tras_acierto(esc, obj, dmg, r, vida_antes_s)
		# (24/11) CRITICO EN CADENA (arbol del Oportunista): el que critea le da una entrada mas, hasta su tope.
		if oport != null and r.crit and int(oport.d.get("cadena", 0)) > int(oport.d.get("cadena_hecha", 0)):
			oport.d["cadena_hecha"] = int(oport.d.get("cadena_hecha", 0)) + 1
			oport.usos += 1
			linea += "  (+1 hueco)"
		_pantalla._log_extra(linea)
		# DURABILIDAD: el arma que entra se gasta, como en cualquier golpe.
		Game.desgaste.desgastar_arma(esc.current_hand_slot(), pj_esc)
	# UNA carga de imbuicion por ENTRADA, no por golpe: la misma regla que las habilidades ("una
	# habilidad = un uso, traiga los golpes que traiga"). Solo si de verdad ha entrado algo.
	if conecto and imbuido:
		_pantalla.magia.textos_magia._gastar_imbue()
	# (24/11) SIN DEJAR RASTRO y APROVECHADO (arbol del Oportunista): tras entrar, se esconde y/o recupera energia.
	if conecto and oport != null:
		if int(oport.d.get("oculto", 0)) > 0:
			esc.apply_status(StatusEffects.Id.SIGILO, int(oport.d["oculto"]))
		if float(oport.d.get("energia", 0.0)) > 0.0:
			esc.regen_energy(float(oport.d["energia"]) * esc.max_energy)
	_pantalla._player = quien_actuaba

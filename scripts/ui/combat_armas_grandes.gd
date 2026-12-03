# ============================================================
#  combat_armas_grandes.gd
#  LO QUE HACEN LOS ARBOLES DE LAS TRES ARMAS GRANDES (02/12, cerrados con el jefe; memorias arboles-martillo,
#  arboles-hacha y arboles-mandoble): el MARTILLO rompe y aplasta en area, el HACHA pierde y recupera vida (con el suelo del
#  30 %: AbilityData.SUELO_VIDA) y el MANDOBLE va a rachas con el IMPULSO (Combatant.impulso).
#
#  Va aparte de combat_habilidades.gd (que ya pasa de 2.500 lineas; memoria trocear-archivos-gigantes): este lo crea
#  CombatHabilidades y le llama en cinco momentos de cada habilidad del jugador:
#    antes_de_golpes  -> lo que se paga antes de pegar (Sacrificio, Descargar el impulso, Acierto para la siguiente)
#    mult_golpe       -> el daño de mas de cada golpe (Rabia, Sentencia, Contra el acorazado, Cuantos mas...)
#    al_golpe         -> lo que deja cada golpe que entra (Derribado, Ejecucion, Frenesi, Suelo traicionero...)
#    tras_golpes      -> acabados los golpes (barra atras, Abrir para todos, Segunda onda, zonas del suelo...)
#    tras_usar        -> al cerrar la habilidad, pegue o no (el Impulso y su accion extra, lo de al matar...)
#  y en los turnos (al_empezar_turno). Sin class_name (memoria class-name-nuevo-pide-import): se usa por preload.
# ============================================================
extends RefCounted

var _pantalla   # CombatPantalla
var _hab        # CombatHabilidades

# Lo de la habilidad EN CURSO (lo pone antes_de_golpes).
var _extra_uso: float = 0.0        # Descargar el impulso / Giro que no para
var _llena_racha: bool = false     # esta es la que llena la racha (Rugido de racha, Sin esperar)
var _acierto_puesto: float = 0.0   # la precision de Acierto para la siguiente que lleva este uso (se quita al acabar)
var _n_huella: int = 0             # enemigos de su huella (Cuantos mas, mejor)
var _n_sangrando: int = 0          # de esos, los que ya sangraban (Siega que sigue)
var _impulso_extra: int = 0        # Cargar el impulso, Remolino, Corte que sigue...
var _corte_sigue: bool = false     # Corte que sigue: ya ha tumbado a uno en este uso
var _entraron: Array = []          # a quien le entro algun golpe (lo pone tras_golpes)
var _frenesi_tajo: int = -1         # el ultimo tajo que ya ha cobrado el Frenesi
var prob_segura: bool = false      # Rugido de racha: su primer estado entra seguro (lo mira _tirar_efectos_habilidad)


func _init(pantalla, hab) -> void:
	_pantalla = pantalla
	_hab = hab


# ¿Es ESTA la que llena la racha si 'p' la usa ahora?
static func llenaria_racha(p: Combatant, ab: AbilityData) -> bool:
	return p != null and ab != null and ab.impulso_suma > 0 and p.impulso + ab.impulso_suma >= AbilityData.IMPULSO_LLENO


# SIN ESPERAR (Tajo del verdugo): si esta es la que llena la racha, sale sin cargar.
static func sale_sin_cargar(p: Combatant, ab: AbilityData) -> bool:
	if ab != null and p != null and ab.sigilo_sin_cargar and p.en_sigilo():   # (03/12) DESDE LA SOMBRA (Disparo cargado)
		return true
	return ab != null and ab.racha_sin_cargar and llenaria_racha(p, ab)


# ------------------------------------------------------------------ ANTES DE LOS GOLPES
# 'reparto' = el de la huella en el mapa ([{c, escala}]) o vacio en la fila.
func antes_de_golpes(ab: AbilityData, p: Combatant, reparto: Array) -> Array:
	var out: Array = []
	_extra_uso = 0.0
	_impulso_extra = 0
	_corte_sigue = false
	_frenesi_tajo = -1
	_entraron = []
	_llena_racha = llenaria_racha(p, ab)
	prob_segura = ab.racha_estado_seguro and _llena_racha
	# LOS DE LA HUELLA (en la fila, todos los vivos)
	var quienes: Array = reparto.map(func(o): return o["c"]) if not reparto.is_empty() else _pantalla._vivos()
	_n_huella = quienes.size()
	_n_sangrando = quienes.filter(func(c): return (c as Combatant).has_status(StatusEffects.Id.SANGRADO)).size()
	# SACRIFICIO / PRECIO DE SANGRE / TODO O NADA / SANGRE POR FUERZA: te quitas vida antes de pegar (con la rabia ya arriba).
	if ab.sacrificio > 0.0:
		var q: float = p.quitarse_vida(ab.sacrificio)
		if q > 0.0:
			out.append("%s se abre una herida (-%s de vida)" % [p.nombre, _pantalla._n(q)])
	# DESCARGAR EL IMPULSO / EN LA HOJA: gasta todo el que tenga.
	if ab.descarga_impulso > 0.0 and p.impulso > 0:
		_extra_uso += ab.descarga_impulso * float(p.impulso)
		out.append("%s descarga su impulso (%d: +%d %%)" % [p.nombre, p.impulso, roundi(ab.descarga_impulso * p.impulso * 100.0)])
		p.impulso = 0
	# GIRO QUE NO PARA (Molinete): con impulso.
	if ab.extra_con_impulso > 0.0 and p.impulso >= AbilityData.IMPULSO_GIRO:
		_extra_uso += ab.extra_con_impulso
	# ACIERTO PARA LA SIGUIENTE: lo que guardo el Molinete, a esta (no al basico: el basico no pasa por aqui).
	_acierto_puesto = p.acierto_siguiente
	if _acierto_puesto > 0.0:
		p.precision += _acierto_puesto
		p.acierto_siguiente = 0.0
	return out


# ------------------------------------------------------------------ EL DAÑO DE MAS DE CADA GOLPE
func mult_golpe(ab: AbilityData, p: Combatant, o: Combatant) -> float:
	var m: float = 1.0 + _extra_uso
	# RABIA (hacha): cuanta menos vida te queda.
	if ab.rabia > 0.0:
		m *= 1.0 + ab.rabia * p.rabia_frac()
	# RABIA CONTENIDA (Martillo de guerra): los golpes que encajaste cargando.
	if ab.carga_rabia > 0.0 and p.carga_golpes > 0:
		m *= 1.0 + ab.carga_rabia * float(mini(p.carga_golpes, AbilityData.CARGA_RABIA_TOPE))
	if o == null:
		return m
	# CONTRA EL ACORAZADO (Rompecorazas): por lo que le bloquea su defensa.
	if ab.contra_acorazado > 0.0:
		var bloquea: float = 1.0 - StatsMath.factor_defensa(o.def_value())
		m *= 1.0 + minf(AbilityData.ACORAZADO_TOPE, ab.contra_acorazado * bloquea)
	# CONTRA EL CAIDO (Martillo de guerra): Derribados y Aturdidos.
	if ab.extra_si_caido > 0.0 and (o.has_status(StatusEffects.Id.DERRIBADO) or o.aturdido()):
		m *= 1.0 + ab.extra_si_caido
	# EJECUCION (Hachazo): a jefes y mutantes no los tumba; por debajo del umbral, mas daño.
	if ab.ejecucion > 0.0 and (o.es_jefe or o.mutante) and o.max_hp > 0.0 and o.current_hp < o.max_hp * ab.ejecucion:
		m *= 1.0 + AbilityData.EJECUCION_JEFE
	# CUANTOS MAS, MEJOR (Carniceria) y SIEGA QUE SIGUE (Segar).
	if ab.extra_por_enemigo > 0.0 and _n_huella > 1:
		m *= 1.0 + minf(AbilityData.POR_ENEMIGO_TOPE, ab.extra_por_enemigo * float(_n_huella))
	if ab.extra_por_sangrando > 0.0 and _n_sangrando > 0:
		m *= 1.0 + minf(AbilityData.POR_ENEMIGO_TOPE, ab.extra_por_sangrando * float(_n_sangrando))
	# CONTRA EL QUE SE CURA (Desgarro).
	if ab.extra_si_curado > 0.0 and o.curado_turnos > 0:
		m *= 1.0 + ab.extra_si_curado
	# SENTENCIA (Verdugo): cuanta menos vida le queda, hasta todo por debajo del umbral.
	if ab.sentencia > 0.0 and o.max_hp > 0.0:
		var falta: float = clampf((1.0 - o.current_hp / o.max_hp) / (1.0 - AbilityData.SENTENCIA_UMBRAL), 0.0, 1.0)
		m *= 1.0 + ab.sentencia * falta
	return m


# CORTE QUE SIGUE (Tajo devastador): ¿los que quedan en la linea se lo llevan entero?
func escala_corte(ab: AbilityData, esc: float) -> float:
	return maxf(esc, 1.0) if ab.corte_sigue and _corte_sigue else esc


# ------------------------------------------------------------------ CADA GOLPE QUE ENTRA
# 'principal' = el del centro; 'ya_lento' = como estaba ANTES de los estados de este golpe. Devuelve lineas del log.
func al_golpe(ab: AbilityData, p: Combatant, o: Combatant, principal: bool, ya_lento: bool, vivo_antes: bool, i: int = 0) -> Array:
	var out: Array = []
	# CORTE QUE SIGUE: si este golpe lo ha tumbado, los de detras enteros (y +1 de impulso, una vez).
	if ab.corte_sigue and vivo_antes and not o.is_alive() and not _corte_sigue:
		_corte_sigue = true
		_impulso_extra += 1
		out.append("el corte sigue")
	# FRENESI (Carniceria): cada golpe que das, te cuesta vida.
	# (uno por TAJO, pille a los que pille: con diez dentro no te dejaba en el suelo del 30 % de una)
	if ab.frenesi > 0.0 and i != _frenesi_tajo:
		_frenesi_tajo = i
		p.quitarse_vida(ab.frenesi)
	if not o.is_alive():
		return out
	# EJECUCION (Hachazo): el normal que se queda por debajo, cae.
	if ab.ejecucion > 0.0 and not o.es_jefe and not o.mutante and o.max_hp > 0.0 and o.current_hp < o.max_hp * ab.ejecucion:
		o.take_damage(o.current_hp + 1.0)
		_pantalla._apuntar_dano(o, 0.0, p)
		_hab._bajas_hab += 1
		out.append("%s es ejecutado" % _pantalla._etq(o))
		return out
	# TODOS AL SUELO / APLASTAR: al del centro, al suelo.
	if ab.derriba_principal and principal:
		out.append(_hab._derribar(o))
	# SIN PIE FIRME / CAER SEGADO: al que ya iba Lento, cargas de Derribado.
	if ab.derribo_si_lento > 0 and ya_lento and not o.es_inmune(StatusEffects.Id.DERRIBADO):
		if o.sumar_cargas_control(StatusEffects.Id.DERRIBADO, ab.derribo_si_lento):
			out.append("%s cae Derribado" % _pantalla._etq(o))
		else:
			out.append("%s se tambalea (%s)" % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.DERRIBADO)])
	# ONDA QUE AGRIETA: a todos, menos defensa.
	if ab.rompe_def_todos > 0.0 and not o.es_inmune(StatusEffects.Id.VULNERABLE):
		o.apply_status(StatusEffects.Id.VULNERABLE, ab.rompe_def_todos_turnos, -1.0, 1, false, -1, 1.0 - ab.rompe_def_todos)
		out.append("%s: suelo agrietado (-%d %% de defensa)" % [_pantalla._etq(o), roundi(ab.rompe_def_todos * 100.0)])
	# SUELO TRAICIONERO: hasta su turno no esquiva (StatsMath.resolve_attack mira la marca; la quita CombatEnemigos al empezar
	# su turno).
	if ab.sin_esquiva_hasta_turno and not o.has_meta(&"sin_esquiva"):
		o.set_meta(&"sin_esquiva", true)
		out.append("%s pierde pie" % _pantalla._etq(o))
	return out.filter(func(x): return String(x) != "")


# ------------------------------------------------------------------ ACABADOS LOS GOLPES
# 'entraron' = a quien le entro algun golpe; 'obj' = el principal; 'en_mapa' y 'reparto' los de la huella.
func tras_golpes(ab: AbilityData, p: Combatant, obj: Combatant, entraron: Array, en_mapa: bool, log: Array) -> void:
	_entraron = entraron.duplicate()
	var g: Dictionary = _pantalla._gauge
	var U: float = _pantalla.UMBRAL
	# BARRA ATRAS / ONDA DE CHOQUE / SE LES VA EL TURNO
	if ab.retrasa_tocados > 0.0:
		var n_r: int = 0
		for o in entraron:
			var c: Combatant = o
			if c.is_alive() and g.has(c) and not c.plantado_por_muro() and not c.carne_plantado():
				g[c] = float(g[c]) - U * ab.retrasa_tocados
				n_r += 1
		if n_r > 0:
			log.append("%d enemigo%s pierde%s el paso (-%d %% de barra)" % [n_r, "" if n_r == 1 else "s",
				"" if n_r == 1 else "n", roundi(ab.retrasa_tocados * 100.0)])
	# ABRIR PARA TODOS (Rompecorazas): los pegados al golpeado tiran sus estados, con menos probabilidad.
	if ab.estados_a_pegados > 0.0 and obj != null and entraron.has(obj):
		for e in _pantalla.arbol_basico._enemigos_cerca(obj, AbilityData.PEGADOS_RADIO):
			if e == obj or entraron.has(e) or not (e as Combatant).is_alive():
				continue
			var ap: Array = _hab._tirar_efectos_habilidad(ab, e, false, "objetivo", ab.estados_a_pegados, 1.0)
			if not ap.is_empty():
				log.append("%s: %s" % [_pantalla._etq(e), ", ".join(ap).replace("·", "")])
	# LO QUE PIERDE, LO GANAS (Desgarro): a los que dejo sangrando, cada turno suyo te cura.
	if ab.sangre_cura > 0.0:
		for o in entraron:
			if (o as Combatant).is_alive() and (o as Combatant).has_status(StatusEffects.Id.SANGRADO):
				(o as Combatant).sangre_cura_de[p] = ab.sangre_cura
	# EL IMPULSO DE MAS: Cargar el impulso (si entra), Remolino / Racha de siega (si pilla a 3 o mas).
	if ab.impulso_si_acierta > 0 and not entraron.is_empty():
		_impulso_extra += ab.impulso_si_acierta
	if ab.impulso_si_alcanza and entraron.size() >= AbilityData.IMPULSO_ALCANZA:
		_impulso_extra += 1
	# COMPROMETIDO (Tajo devastador): si al principal no le entra, pierdes barra.
	if ab.fallo_cuesta_barra > 0.0 and obj != null and not entraron.has(obj) and g.has(p):
		g[p] = float(g[p]) - U * ab.fallo_cuesta_barra
		log.append("%s se queda vendido (-%d %% de barra)" % [p.nombre, roundi(ab.fallo_cuesta_barra * 100.0)])
	# SEGUNDA ONDA (Temblor): otro golpe, mas ancho y mas flojo.
	if ab.segunda_onda > 0.0:
		log.append_array(_segunda_onda(ab, p, en_mapa))
	# LAS ZONAS DEL SUELO (Replica, Temblor que sigue): donde cayo, en el mapa.
	if en_mapa and (ab.replica > 0.0 or ab.temblor_sigue_turnos > 0):
		var f = _pantalla.turno_mapa.forma_de(ab, p, _pantalla.turno_mapa.apunte)
		if ab.replica > 0.0:
			_pantalla.turno_mapa.poner_zona_grande(p, ab, f, "replica", 1)
			log.append("el suelo queda a punto de replicar")
		if ab.temblor_sigue_turnos > 0:
			_pantalla.turno_mapa.poner_zona_grande(p, ab, f, "temblor", ab.temblor_sigue_turnos)
			log.append("el suelo sigue temblando")
	elif not en_mapa and ab.replica > 0.0:
		# en la fila no hay sitio: la replica cae en tu siguiente turno a los que se llevaron este golpe
		p.set_meta(&"replica_fila", {"ab": ab, "a": entraron.duplicate()})


# SEGUNDA ONDA: en el mapa, a los del circulo x SEGUNDA_ONDA_RADIO; en la fila, a todos. Devuelve lineas del log.
func _segunda_onda(ab: AbilityData, p: Combatant, en_mapa: bool) -> Array:
	var out: Array = []
	var a_quien: Array = []
	if en_mapa:
		var f = _pantalla.turno_mapa.forma_de(ab, p, _pantalla.turno_mapa.apunte)
		var f2 = CombatFormas.circulo(f.centro, f.radio * AbilityData.SEGUNDA_ONDA_RADIO)
		for e in _pantalla._vivos():
			if f2.toca(_pantalla.turno_mapa.bulto_de(e)):
				a_quien.append(e)
	else:
		a_quien = _pantalla._vivos()
	var total: float = 0.0
	for e in a_quien:
		var r: Dictionary = _hab._resolver_golpe_hab(ab, e, 0, 1, ab.segunda_onda * ab.forma_escala, " (segunda onda)", 1.0)
		print("        " + String(r.linea))
		total += float(r.dmg)
		if not (e as Combatant).is_alive():
			_pantalla._caidos_de_rebote.append(e)   # se remata al final de la accion (puede no ser de los tocados)
	if not a_quien.is_empty():
		out.append("la segunda onda alcanza a %d (%s)" % [a_quien.size(), _pantalla._n(total)])
	return out


# ------------------------------------------------------------------ AL CERRAR LA HABILIDAD (pegue o no)
func tras_usar(ab: AbilityData, p: Combatant, en_mapa: bool) -> Array:
	var out: Array = []
	var g: Dictionary = _pantalla._gauge
	var U: float = _pantalla.UMBRAL
	# ACIERTO PARA LA SIGUIENTE: la precision que llevaba esta, fuera; y la que guarda el Molinete, para la siguiente.
	if _acierto_puesto > 0.0:
		p.precision -= _acierto_puesto
		_acierto_puesto = 0.0
	if ab.acierto_siguiente > 0.0:
		p.acierto_siguiente = ab.acierto_siguiente
		out.append("%s ya ve el hueco de su siguiente golpe" % p.nombre)
	prob_segura = false
	# LO DE AL MATAR (Festin, No se frena, Cabeza fuera)
	if _hab._bajas_hab > 0:
		if ab.cura_al_matar > 0.0:
			p.heal(ab.cura_al_matar * p.max_hp)
			out.append("%s se cobra la pieza (+%s de vida)" % [p.nombre, _pantalla._n(ab.cura_al_matar * p.max_hp)])
		if ab.energia_al_matar > 0.0:
			var en: float = ab.energia_al_matar * ab.coste(1)
			p.regen_energy(en)
			out.append("%s no se frena (+%d de energía)" % [p.nombre, roundi(en)])
		if ab.miedo_al_matar > 0.0:
			out.append_array(_hab._asustar_cerca(p, ab.miedo_al_matar))
	# QUE OS OIGAN (Grito): los compañeros cerca, barra.
	if ab.barra_aliados_cerca > 0.0:
		var oyen: Array = []
		for al in _pantalla._aliados_vivos():
			if al == p or not g.has(al):
				continue
			if _pantalla.tactico and _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p)) > AbilityData.OIDO_RADIO:
				continue
			g[al] = float(g[al]) + U * ab.barra_aliados_cerca
			oyen.append(al.nombre)
		if not oyen.is_empty():
			out.append("%s le oye%s (+%d %% de barra)" % [", ".join(oyen), "" if oyen.size() == 1 else "n",
				roundi(ab.barra_aliados_cerca * 100.0)])
	# LA CARGA SE HA SOLTADO: lo que conto la Rabia contenida, a cero.
	p.carga_golpes = 0
	# EL IMPULSO (mandoble): suma; lleno, accion extra y se vacia.
	if ab.impulso_suma > 0:
		p.impulso_ok = true
		p.impulso += ab.impulso_suma + _impulso_extra
		if p.impulso >= AbilityData.IMPULSO_LLENO:
			p.impulso = 0
			if g.has(p):
				g[p] = maxf(float(g[p]), U)
			out.append("%s va lanzado: ¡acción extra!" % p.nombre)
		else:
			out.append("%s coge impulso (%d/%d)" % [p.nombre, p.impulso, AbilityData.IMPULSO_LLENO])
	_impulso_extra = 0
	return out


# ------------------------------------------------------------------ LOS TURNOS
# Al empezar de verdad un turno suyo (ni aturdido ni cargando): si el anterior no uso ninguna del mandoble, el impulso se va.
func al_empezar_turno(p: Combatant) -> void:
	if p == null:
		return
	if not p.impulso_ok and p.impulso > 0:
		print("[mandoble] %s pierde el impulso (%d)" % [p.nombre, p.impulso])
		p.impulso = 0
	p.impulso_ok = false


# REPLICA EN LA FILA (sin mapa): a los que se llevaron el golpe, al empezar su siguiente turno.
func replica_en_fila(p: Combatant) -> Array:
	var out: Array = []
	if p == null or not p.has_meta(&"replica_fila"):
		return out
	var d: Dictionary = p.get_meta(&"replica_fila")
	p.remove_meta(&"replica_fila")
	var ab: AbilityData = d["ab"]
	for e in d["a"]:
		if is_instance_valid(e) and (e as Combatant).is_alive():
			out.append(golpe_de_zona(p, ab, e, ab.replica, "réplica"))
	return out


# UN GOLPE DE LAS ZONAS (Replica, Temblor que sigue): 'frac' del golpe de la habilidad contra ESE enemigo (con su defensa;
# no se esquiva: es el suelo). Devuelve lo que decir.
func golpe_de_zona(p: Combatant, ab: AbilityData, e: Combatant, frac: float, que: String) -> String:
	var d: float = _hab.dano_de_habilidad_contra(p, ab, e, true) * frac
	if d <= 0.0 or not e.is_alive():
		return ""
	e.take_damage(d)
	_pantalla._apuntar_dano(e, d, p)
	_pantalla.efectos._fx_golpe(p, e, d, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 0.6, true)
	if not e.is_alive():
		_pantalla._morir_enemigo(e)
	return "%s: %s (%s)" % [_pantalla._etq(e), que, _pantalla._n(d)]

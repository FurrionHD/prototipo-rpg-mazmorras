# ============================================================
# CRIAS Y COSTRAS: costra rota, soltar crias, chupar enraizados, infectar, luz que atrae y tentaculos
# (tema de combat_enemigos.gd: combat.enemigos.crias_costras; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# LA COSTRA DE AMBAR ROTA (02/11, el Tocon ambarino, ver MutacionData): suelta UNO al azar de sus bichos, sin pasar de
# costra_tope vivos de los suyos. EN EL MAPA sale de el de un salto, como las crias del Rey (CombatTactico.lanzar_cria).
func costra_rota(e: Combatant) -> void:
	e.costra_rota = false
	if not e.is_alive() or _pantalla._espejo:
		return
	_pantalla._log_extra("🍯 ¡Se le rompe la costra de ámbar a %s!" % _pantalla._etq(e))
	if e.costra_bichos.is_empty():
		return
	var vivos: int = 0
	for c in _pantalla._enemies:
		if c.is_alive() and c.sprite_res != "" and e.costra_bichos.any(func(b): return b.resource_path == c.sprite_res):
			vivos += 1
	if vivos >= e.costra_tope:
		return
	var data: EnemyData = e.costra_bichos[randi() % e.costra_bichos.size()]
	var bicho: Combatant = data.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	if _pantalla.altas._meter_enemigo(bicho, true) < 0:
		return   # no cabe
	# Salta del ambar roto a su lado, hacia los tuyos (sin gota ni grieta: cae por tiempo, como la cria del brotado).
	_pantalla.turno_mapa.crias.lanzar_cria(bicho, data, _pantalla.turno_mapa.pos_de(e),
		_pantalla.turno_mapa.crias.sitio_grieta(e, data))
	_pantalla._update_hp()
	_pantalla._log_extra("🪲 Del ámbar roto sale %s." % data.enemy_name.to_lower())


# EL RACIMO SUELTA UNA CRIA (18/11, la Piña negra, ver MutacionData): al empezar CADA turno suyo, sin gastarlo, una cria
# (cria_data), si tiene menos de crias_tope suyas vivas. Su vida, cria_vida de la de un mutante cria_vida_de de su enemigo
# en este piso (el 35 % de un Apagaluces); Bebe la luz, la de la madre. EN EL MAPA la de abajo del racimo se suelta (su
# gesto 'soltar') y cae a su lado, hacia los tuyos (CombatTactico.lanzar_cria). Al morir se lo cuenta: _pantalla.pasivas_mult._cria_muerta.
func _soltar_cria(e: Combatant) -> void:
	if e.cria_data == null or e.crias_tope <= 0 or not e.is_alive() or _pantalla._espejo:
		return
	var vivas: int = 0
	for c in _pantalla._enemies:
		if c.is_alive() and c.madre_cria == e:
			vivas += 1
	if vivas >= e.crias_tope:
		return
	var data: EnemyData = e.cria_data
	var cria: Combatant = data.crear_combatant(0.5, false, false, &"", _pantalla.altas._piso())
	var vida: float = vida_de_cria(e, _pantalla.altas._piso())
	if vida > 0.0:
		cria.max_hp = vida
		cria.current_hp = vida
	cria.madre_cria = e
	cria.bebe_luz_vel = e.bebe_luz_vel
	cria.bebe_luz_dano = e.bebe_luz_dano
	if e.bebe_luz_vel > 0.0 or e.bebe_luz_dano > 0.0:
		cria.apply_status(StatusEffects.Id.BEBE_LUZ, 999)
	if _pantalla.altas._meter_enemigo(cria, true) < 0:
		return   # no cabe
	_pantalla.efectos.golpe_al_aire(e, &"soltar")
	_pantalla.turno_mapa.crias.lanzar_cria(cria, data, _pantalla.turno_mapa.pos_de(e),
		_pantalla.turno_mapa.crias.sitio_grieta(e, data))
	_pantalla._update_hp()
	_pantalla._log_extra("🍇 Del racimo de %s se suelta una cría." % _pantalla._etq(e))


# La vida de la cria que suelta 'e': cria_vida de la de su mutante cria_vida_de (de su mismo enemigo) en ese piso. -1 = la
# de su ficha. Suelta para la prueba.
static func vida_de_cria(e: Combatant, piso: int) -> float:
	if e.cria_vida_de == &"" or e.sprite_res == "":
		return -1.0
	var ed: EnemyData = load(e.sprite_res) as EnemyData
	if ed == null or ed.mutacion_de(e.cria_vida_de) == null:
		return -1.0
	return ed.crear_combatant(0.5, true, false, e.cria_vida_de, piso).max_hp * e.cria_vida


# CHUPAR A LOS ENRAIZADOS (02/11, el Espantajo, ver MutacionData): a cada uno de los tuyos clavado al suelo le quita
# chupa_enraizados de su vida MAXIMA (sin armadura que valga: no es un golpe) y se cura justo lo que le ha quitado.
func _chupar_enraizados(e: Combatant) -> void:
	if e.chupa_enraizados <= 0.0 or not e.is_alive() or _pantalla._espejo:
		return
	var total: float = 0.0
	var nombres: Array = []
	for al in _pantalla._aliados_vivos():
		if not al.enraizado():
			continue
		var antes: float = al.current_hp
		al.take_damage(minf(al.max_hp * e.chupa_enraizados, al.current_hp), true)
		var quitado: float = antes - al.current_hp
		if quitado <= 0.0:
			continue
		total += quitado
		nombres.append(al.nombre)
		# los hilos violeta de el hasta sus pies (TrentAire.CHUPAR): solo el dibujo, el daño ya va puesto
		_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.TRENT_CHUPAR,
			1.0, true)
		if not al.is_alive():
			_pantalla.altas._caer_aliado(al)
	if total <= 0.0:
		return
	e.heal(total)
	print("[chupar] %s chupa %.2f a %s y se cura" % [e.nombre, total, ", ".join(nombres)])
	_pantalla._log_extra("🖤 %s chupa de las raíces de %s y recupera %s de vida." % [_pantalla._etq(e), ", ".join(nombres), _pantalla._n(total)])
	_pantalla._update_hp()


# LA INFECCION A LOS SUYOS (09/11, el Aventurero florecido): cada enemigo vivo (menos el) a forma_radio de sus pies tira
# infecta_suyos de quedar INFECTADO. Solo en el mapa y en quien lleva la pelea (el estado viaja con los demas).
func _infectar_suyos(e: Combatant, ab: AbilityData) -> void:
	if _pantalla._espejo:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var nombres: Array = []
	for o in _pantalla._vivos():
		if o == e or t.cuerpo_de(o) == null or t.pies_de(o).distance_to(t.pies_de(e)) > ab.forma_radio:
			continue
		if infectar(o, ab.infecta_suyos):
			nombres.append(_pantalla._etq(o))
	if not nombres.is_empty():
		_pantalla._log_extra("🦠 Las esporas de %s se le meten dentro a %s." % [_pantalla._etq(e), ", ".join(nombres)])


# Tira 'prob' de dejar a 'c' INFECTADO (o le renueva los turnos). true si le entra.
func infectar(c: Combatant, prob: float) -> bool:
	if c == null or not c.is_alive() or randf() >= prob:
		return false
	c.apply_status(StatusEffects.Id.INFECTADO)
	return c.has_status(StatusEffects.Id.INFECTADO)   # (los micónidos son inmunes: son el hongo)


# LUZ QUE ATRAE (09/11, la Campana palida y el Aventurero florecido, ver MutacionData): al empezar su turno, a cada uno de
# los tuyos que este a atrae_radio px o menos lo acerca atrae_px hacia el (el tiron de siempre: viaja por red). Los
# enraizados no se mueven (pedir_desliz ya lo mira).
func _luz_que_atrae(e: Combatant) -> void:
	if e.atrae_radio <= 0.0 or not e.is_alive() or _pantalla._espejo:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var nombres: Array = []
	for al in _pantalla._aliados_vivos():
		if t.cuerpo_de(al) == null or t.pies_de(e).distance_to(t.pies_de(al)) > e.atrae_radio:
			continue
		t.deslices.pedir_juntar(al, e, e.atrae_px)
		nombres.append(_pantalla._etq(al))
		# (10/11) las motas de luz que vuelven a su campana (en pixel: TacticoMapa._miconido_pixel, SIMA_ATRAE)
		_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SIMA_ATRAE, 1.0, true)
	if nombres.is_empty():
		return
	print("[luz] %s atrae a %s" % [e.nombre, ", ".join(nombres)])
	# (12/11) el Insomnio de la Polilla insomne: sus ojos, no una luz
	if e.mutacion == &"insomne":
		_pantalla._log_extra("👁 Los ojos de %s tiran de %s." % [_pantalla._etq(e), ", ".join(nombres)])
	else:
		_pantalla._log_extra("☀ La luz de %s atrae a %s." % [_pantalla._etq(e), ", ".join(nombres)])


# TENTACULOS QUE CUELGAN (13/11, el Ojo de la tormenta, ver MutacionData): al empezar su turno, un latigazo automatico a
# todos los tuyos que tenga pegados (hueco <= tentaculos_hueco: el del cuerpo a cuerpo, debajo o al lado). Es su golpe
# MAGICO del elemento de sus tentaculos por tentaculos_mult, resuelto como el corte de viento (se esquiva, lo para la
# Voluntad y la armadura magica). Solo en el mapa (en la fila no hay "debajo") y quien lleva la pelea: el daño y los
# numeros llegan a los espejos por el camino de siempre.
func _tentaculos_que_cuelgan(e: Combatant) -> void:
	if e.tentaculos_hueco <= 0.0 or not e.is_alive() or _pantalla._espejo:
		return
	var t = _pantalla.turno_mapa
	if t.cuerpo_de(e) == null:
		return
	var partes: Array = []
	var esquivan: Array = []
	var tocados: Array = []
	for al in _pantalla._aliados_vivos():
		if t.cuerpo_de(al) == null or t.hueco_entre(al, e) > e.tentaculos_hueco:
			continue
		# El primero lleva su gesto (los tentaculos que restallan); los demas, solo el golpe.
		var d: float = _en.rarezas.golpe_elemental(e, al, e.tentaculos_mult, e.tentaculos_elem, CombatFX.Estilo.ABERRACION_CUELGAN,
			&"tentaculos" if partes.is_empty() and esquivan.is_empty() else &"")
		if d > 0.0:
			partes.append("%s de daño a %s" % [_pantalla._n(d), al.nombre])
			tocados.append(al)
		else:
			esquivan.append(al.nombre)
	if partes.is_empty() and esquivan.is_empty():
		return
	_pantalla._update_hp()
	var linea: String = "⚡ Los tentáculos de %s azotan a quien tiene debajo" % _pantalla._etq(e)
	if not partes.is_empty():
		linea += " e infligen " + ", ".join(partes)
	if not esquivan.is_empty():
		linea += ("; " if not partes.is_empty() else ": ") + ", ".join(esquivan) + (" lo esquiva" if esquivan.size() == 1
			else " lo esquivan")
	_pantalla._log_extra(linea)
	print("[tentaculos] %s: %s" % [e.nombre, linea])
	# Los que caen, caen como con cualquier golpe (CombatEnemigos, los hechizos de enemigo); si no queda nadie, se acaba.
	var alguno_cayo: bool = false
	for al in tocados:
		if not (al as Combatant).is_alive():
			_pantalla.altas._caer_aliado(al)
			alguno_cayo = true
	if alguno_cayo and _pantalla.altas.derrota():
		_pantalla.final_pelea._end(false)

# ============================================================
# REGENERAR Y ADORNOS: el fx sobre el bicho, el orden real y las llamadas
# (tema de combat_enemigos.gd: combat.enemigos.adornos; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const RATA_CAMADA: EnemyData = preload("res://scenes/actors/enemy/rata.tres")
const RATA_ACORAZADA: EnemyData = preload("res://resources/enemigos_invocados/rata_chatarra.tres")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _regenerar(e: Combatant) -> void:
	if e.regen_turno <= 0.0 or not e.is_alive():
		return
	if e.regen_cortada > 0:
		e.regen_cortada -= 1
		_pantalla._set_log("La carne de %s no se cierra: la luz se la ha quemado. ✨" % _pantalla._etq(e))
		return
	if e.current_hp >= e.max_hp:
		return
	var antes: float = e.current_hp
	e.heal(e.max_hp * e.regen_turno)
	_pantalla._update_hp()
	_pantalla._set_log("La carne de %s se cierra (+%d). 🩹" % [_pantalla._etq(e), roundi(e.current_hp - antes)])


func _elem_encima(e: Combatant) -> int:
	if e == null:
		return Elementos.Elemento.NINGUNO
	if e.imbue_usos > 0 and e.imbue_elemento != Elementos.Elemento.NINGUNO:
		return e.imbue_elemento
	return e.elemento_ataque


func _fx_sobre_mi(ab: AbilityData) -> void:
	if ab == null or ab.fx_sobre_mi < 0 or _pantalla._fx == null:
		return
	_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(_pantalla._player, _pantalla._player, 0.0, false, false, _elem_encima(_pantalla._player),
		ab.fx_sobre_mi, 1.3, true)


func _fx_adorno(e: Combatant, ab: AbilityData, obj: Combatant, lista_area = null) -> void:
	if ab == null or ab.dano_mult > 0.0:
		return
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(ab, e)
	if estilo == CombatFX.Estilo.MELEE:
		return   # sin dibujo propio: un empujon de tarjeta sin golpe no se ve, y mejor asi
	# Estas son las que MAS piden sonido: un bramido o un caparazon no hacen ni un punto de daño y
	# aun asi tienen que oirse. Por eso CombatFX dispara el sonido ANTES de descartar los adornos.
	var sfx: String = _pantalla.efectos._clave_sfx(ab)
	var el: int = _elem_encima(e)
	if CombatFX.SOBRE_SI_MISMO.has(estilo):
		_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, el, estilo, 1.3, true, sfx)
		return
	# LAS DE APOYO (objetivo_aliado ALIADO/GRUPO -- Muro de aliados, Grito de aliento, Purificar...)
	# van sobre QUIEN LAS RECIBE, no sobre 'obj'. 'obj' es el enemigo que tengas seleccionado (el que
	# usaría un ataque normal), y una habilidad de apoyo no depende de eso para nada -- se puede
	# lanzar con cualquier enemigo marcado, o ninguno. Sin este gate caía en el 'else' de mas abajo
	# y el adorno (el muro, el grito) se dibujaba encima del ENEMIGO, que es justo el sitio contrario
	# al que dice la propia descripcion de la habilidad. Estas NO pasan por _objetivos_area_aliados
	# porque esa reparte SEGUN LA HUELLA de un area (adyacentes al principal); un apoyo de grupo no
	# tiene "principal" que golpear, va a TODOS por igual.
	if ab.objetivo_aliado == AbilityData.Objetivo.GRUPO:
		# EN EL MAPA, solo los tuyos que pillo su huella (combat_habilidades._aliados_mapa).
		var grupo_ad = _pantalla.habilidades._aliados_mapa
		for al in (grupo_ad if grupo_ad != null else _pantalla._aliados_vivos()):
			_pantalla.efectos._fx_golpe(e, al, 0.0, false, false, el, estilo, 1.0, true, sfx)
		return
	if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
		_pantalla.efectos._fx_golpe(e, _pantalla._hab_objetivo_aliado(), 0.0, false, false, el, estilo, 1.0, true, sfx)
		return
	if obj == null:
		return
	if lista_area != null or ab.es_area():
		for o in (lista_area if lista_area != null else _pantalla.objetivos._objetivos_area_aliados(ab, obj)):
			_pantalla.efectos._fx_golpe(e, o["c"], 0.0, false, false, el, estilo,
				float(o["escala"]), true, sfx)
	else:
		_pantalla.efectos._fx_golpe(e, obj, 0.0, false, false, el, estilo, 1.0, true, sfx)


# ORDEN REAL (07/10, el Rey tirano, ver MutacionData): cada orden_cada turnos suyos, si le caben subditos (los mismos
# huecos que el Brote), saca UNO de su orden_pool sin gastar el turno ni cargar: lo hace y luego actua como siempre. Va
# en su propia tanda de efectos (la gota sale de el y cae donde nace el subdito, con su gesto de brote).
func _orden_real(e: Combatant) -> void:
	if not e.orden_real or e.orden_pool.is_empty() or _pantalla._espejo:
		return
	if e.orden_espera > 0:
		e.orden_espera -= 1
		return
	if not _en.invocar._hay_sitio_para_invocar(e):
		return
	var pick: EnemyData = e.orden_pool[randi() % e.orden_pool.size()]
	var cria: Combatant = _pantalla.altas._invocar_slime(pick)
	if cria == null:
		return
	e.orden_espera = maxi(0, e.orden_cada - 1)
	# EN EL MAPA la escupe en arco DETRAS de los tuyos (09/10, el 16: sitio_cria_acorrala); su "gota" es ella volando.
	_pantalla.turno_mapa.crias.lanzar_cria(cria, pick, _pantalla.turno_mapa.pos_de(e),
		_pantalla.turno_mapa.crias.sitio_cria_acorrala(e, pick), true)
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, e.elemento_ataque,
		CombatFX.Estilo.CRIA_LANZADA, 1.2, true,
		"", AbilityData.Gesto.AUTO, &"brote")
	_pantalla._update_hp()
	_pantalla._log_extra("👑 %s da una orden: ¡un %s se le pone delante!" % [_pantalla._etq(e), pick.enemy_name.to_lower()])


# LA LLAMADA (31/10, los mutantes del rey rata, ver MutacionData): de llamada_min a llamada_max ratas, sin pasar de
# llamada_tope suyas vivas. EN EL MAPA el suelo se raja junto a el (la grieta de los brotes) y cada rata salta fuera
# (CombatTactico.lanzar_cria con de_grieta); van en su propia tanda, despues del chillido. El Rey del desguace las arma:
# mas vida y mas lentas (en la barra y en el mapa).
func _llamada(e: Combatant) -> void:
	var vivas: int = 0
	for c in _pantalla._enemies:
		if c != e and c.is_alive() and c.familia == e.familia:
			vivas += 1
	var n: int = mini(randi_range(e.llamada_min, e.llamada_max), e.llamada_tope - vivas)
	if n <= 0:
		return
	var data: EnemyData = RATA_ACORAZADA if e.camada_acorazada else RATA_CAMADA
	var hoyo: Vector2 = _pantalla.turno_mapa.crias.sitio_grieta(e, data)
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	var salen: int = 0
	for k in n:
		var cria: Combatant = data.crear_combatant(0.2, false, false, &"", _pantalla.altas._piso())
		if e.camada_acorazada:
			cria.max_hp *= e.acorazada_vida
			cria.current_hp = cria.max_hp
			cria.velocidad_mult *= e.acorazada_lenta
			cria.mov_mult = e.acorazada_lenta
		if _pantalla.altas._meter_enemigo(cria, true) < 0:
			break   # no cabe ninguna mas
		salen += 1
		_pantalla.turno_mapa.crias.lanzar_cria(cria, data, hoyo, _pantalla.turno_mapa.crias.sitio_salida_grieta(hoyo, data, k),
			true, Color(0, 0, 0, 0), true)
		_pantalla.efectos._fx_golpe(e, cria, 0.0, false, false, Elementos.Elemento.NINGUNO,
			CombatFX.Estilo.REY_LLAMADA, 1.0, true, "", AbilityData.Gesto.QUIETO, &"")
	if salen <= 0:
		return
	_pantalla._update_hp()
	_pantalla._log_extra("🐀 ¡%s llama a su camada! %s del suelo." % [_pantalla._etq(e),
		"Sale una rata" if salen == 1 else "Salen %d ratas" % salen])

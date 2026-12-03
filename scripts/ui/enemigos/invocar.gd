# ============================================================
# RECULAR, DECRETOS E INVOCACIONES y empezar retrasos y cargas
# (tema de combat_enemigos.gd: combat.enemigos.invocar; llega a el por _en)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _en:
	get: return _pantalla.enemigos


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# A MI ESPALDA (31/10, ver MutacionData): con menos de espalda_vida de su vida, sin nada cargando y con ratas suyas
# vivas, espalda_prob de esconderse. Devuelve la rata que le cubre (la mas cercana a los tuyos) o null. EN EL MAPA lo
# decide CombatTactico al empezar su turno (recula de un salto detras de ella); aqui, si no hay mapa.
func rata_para_recular(e: Combatant) -> Combatant:
	if e.espalda_vida <= 0.0 or e.max_hp <= 0.0 or e.current_hp / e.max_hp >= e.espalda_vida or e.charging != null \
			or e.aturdido() or _pantalla._espejo:
		return null
	var ratas: Array = []
	for c in _pantalla._enemies:
		if c != e and c.is_alive() and c.familia == e.familia:
			ratas.append(c)
	if ratas.is_empty() or randf() >= e.espalda_prob:
		return null
	return _pantalla.turno_mapa.mas_cerca_de_los_tuyos(ratas)


# Su turno, si se esconde: la rata que le cubre actua YA (se le llena la barra) y el se queda detras.
func _a_mi_espalda(e: Combatant) -> bool:
	var rata: Combatant = _pantalla.turno_mapa.cede_de(e)
	if rata == null or not rata.is_alive():
		return false
	_pantalla._gauge[rata] = _pantalla.UMBRAL
	_pantalla._set_log("🐀 %s se esconde detrás de %s: «¡Tú, por tu rey!»" % [_pantalla._etq(e), _pantalla._etq(rata)])
	_pantalla.salidas._pausa_lectura()
	return true


# EL DECRETO (07/10, el Rey tirano): marca a uno de los tuyos (el que mas le pesa de su tabla, este donde este) con el
# estado DECRETO, sin tirada: es una orden a sus subditos (van solo a por el y le pegan decreto_mult). Sin daño.
func _decreto(e: Combatant, ab: AbilityData) -> void:
	e.start_cooldown(ab)
	var marcado: Combatant = null
	var w_mejor: float = -1.0
	for c in _pantalla._aliados_vivos():
		var w: float = _pantalla.objetivos._peso_aggro(c, e)
		if w > w_mejor:
			w_mejor = w
			marcado = c
	if marcado == null:
		_en._no_llega(e, ab)
		_pantalla.salidas._pausa_lectura()
		return
	marcado.apply_status(StatusEffects.Id.DECRETO, ab.decreto_turnos)
	marcado.decreto_mult = ab.decreto_mult
	_pantalla.efectos._fx_golpe(e, marcado, 0.0, false, false, Elementos.Elemento.NINGUNO,
		ab.fx_estilo if ab.fx_estilo >= 0 else CombatFX.Estilo.PASIVA_DESTELLO, 1.0, true, "", AbilityData.Gesto.AUTO,
		ab)
	_pantalla._set_log("👑 %s usa %s: ¡%s queda señalado! Sus súbditos van a por él %d turnos." % [_pantalla._etq(e),
		ab.nombre, marcado.nombre, ab.decreto_turnos])
	_pantalla._update_hp()
	_pantalla.salidas._pausa_lectura()


func _invocacion_lista(e: Combatant) -> AbilityData:
	for ab in e.habilidades:
		if ab.invoca_cantidad > 0 and e.ability_ready(ab) and _hay_sitio_para_invocar(e):
			return ab
	return null


# ¿Cabe invocar mas slimes al lado de 'e'? False si el escudo ya esta al tope (MAX_ENEMIGOS-1 = 3
# slimes vivos aparte del Rey) o si no hay hueco (ni cadaver reutilizable ni sitio para uno nuevo).
func _hay_sitio_para_invocar(e: Combatant) -> bool:
	var escolta_viva: int = 0
	var hay_hueco: bool = _pantalla._enemies.size() < _pantalla.MAX_ENEMIGOS
	for c in _pantalla._enemies:
		if c == e:
			continue
		if not c.is_alive():
			hay_hueco = true   # cadaver: se puede reutilizar su slot
		elif c.es_slime:
			escolta_viva += 1
	return escolta_viva < _pantalla.MAX_ENEMIGOS - 1 and hay_hueco


# EL RETRASO del enemigo (CombatPantalla.RETRASO_HABILIDAD): elige la habilidad y el sitio YA (huella roja en el
# suelo, como sus cargas) y se le echa atras la barra; sale al volver a llegar (_llega_retrasada). Las que no tienen
# huella recuerdan a QUIEN iban: si al llegar ya no le alcanza (se ha ido andando), busca otro o no llega.
var _victima_retraso: Dictionary = {}   # Combatant -> Combatant

func _enemy_begin_retraso(e: Combatant, ab: AbilityData, obj: Combatant = null) -> void:
	e.charging = ab
	if ab.en_vuelo:
		e.apply_status(StatusEffects.Id.EN_VUELO)
	e.charge_left = 0
	e.retrasando = true
	e.start_cooldown(ab)
	if _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
		_pantalla.turno_mapa.ataque_enemigo.guardar_carga_enemigo(e, ab, obj)
	else:
		_victima_retraso[e] = obj
	_pantalla.echar_atras(e)
	print("[habilidad enemigo] %s prepara %s: sale al volver a llegar a la barra" % [e.nombre, ab.nombre])
	_pantalla._set_log("⏳ %s prepara %s. ¡Apártate! Si queda Aturdido, se interrumpe." % [_pantalla._etq(e), ab.nombre])
	_pantalla._update_hp()   # el chip ⏳ en su tarjeta
	_pantalla.salidas._pausa_lectura()


func _llega_retrasada(e: Combatant) -> void:
	var ab: AbilityData = e.charging
	e.retrasando = false
	var victima = _victima_retraso.get(e)
	_victima_retraso.erase(e)
	# DE CARGA: ahora empieza la carga de siempre (con la huella que ya eligio, si la tiene). En LUNA LLENA (el Cazador
	# lunar, 20/11) no espera: sale ya, tras el retraso de todas.
	if ab.carga_turnos > 0 and e.fase_luna == Combatant.FASE_LLENA:
		_pantalla._log_extra("🌕 Con la luna llena, %s no necesita cargar %s." % [_pantalla._etq(e), ab.nombre])
	elif ab.carga_turnos > 0:
		_enemy_begin_charge(e, ab, victima if victima is Combatant else null, true)
		return
	e.charging = null
	e.charge_left = 0
	if victima is Combatant and not _pantalla.turno_mapa.ataque_enemigo.solo_a_si_mismo(ab) 			and not ((victima as Combatant).is_alive() and _pantalla.turno_mapa.llega(e, victima)):
		victima = null   # se le ha ido: a quien tenga a tiro ahora (el sorteo ya mira el alcance)
	_en._enemy_use_ability(e, ab, victima if victima is Combatant else null)


func _enemy_begin_charge(e: Combatant, ab: AbilityData, obj: Combatant = null, tras_retraso: bool = false) -> void:
	e.charging = ab
	if ab.en_vuelo:
		e.apply_status(StatusEffects.Id.EN_VUELO)
	e.charge_left = ab.carga_turnos
	if not tras_retraso:
		e.start_cooldown(ab)   # tras el retraso ya lo arranco al elegirla
	# EN EL MAPA elige YA donde va a caer y lo deja pintado en rojo: tienes la carga para salirte (tras el retraso,
	# el sitio ya esta elegido y pintado desde que la eligio).
	if _pantalla.turno_mapa.formas_golpe.usa_huella(ab) 			and not (tras_retraso and _pantalla.turno_mapa.ataque_enemigo.tiene_carga(e)):
		_pantalla.turno_mapa.ataque_enemigo.guardar_carga_enemigo(e, ab, obj)
	print("[habilidad enemigo] %s empieza a cargar %s (%d turno%s)" % [
		e.nombre, ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	if ab.has_meta(&"hechizo"):
		_pantalla._set_log("🔮 %s empieza a recitar %s (%d turno%s). ¡Prepárate! Si queda Aturdido, se interrumpe." % [
			_pantalla._etq(e), ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	else:
		_pantalla._set_log("⚡ %s se prepara para %s. ¡Prepárate! Si queda Aturdido, se interrumpe." % [_pantalla._etq(e), ab.nombre])
	_pantalla._update_hp()   # pinta YA el chip ⚡ en SU tarjeta (si no, no saldria hasta el proximo refresco)
	_pantalla.salidas._pausa_lectura()


# Ejecuta una habilidad del enemigo: multi-golpe con dano_mult + sus estados (StatusApplication).
# SU EFECTO POR EL SUELO (el surco, el charco, la Marea...), con el COLOR del slime en la semilla (SlimeAire).
# (La Carga acorazada lleva en el nucleo el radio de su PISOTON: la linea no usa nucleo. FieraAire.area.)
func _suelo_de_habilidad(e: Combatant, ab: AbilityData) -> void:
	if ab.suelo_roto < 0 or _pantalla.turno_mapa.tirones.ultima_forma_enemigo == null:
		return
	_pantalla.efectos.fijar_suelo(ab.suelo_roto, _pantalla.turno_mapa.tirones.ultima_forma_enemigo,
		SlimeAire.semilla_con_color(randi(), ab.color_fx if ab.color_fx.a > 0.0 else e.color_visual),
		ab.pisoton_final if ab.pisoton_final > 0.0 else (float(ab.estrellas_fugaces) if ab.estrellas_fugaces > 0
			else ab.forma_nucleo))

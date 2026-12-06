# PRUEBA (06/12): LA BARRIDA HELADA SINCRONIZADA y LOS ESTADOS AL IMPACTO, en una pelea de verdad (sala propia).
#   - el Rocio con la Barrida pide "lluvia y luego viento" (SueloRoto.MAGIA_LLUVIA_VIENTO): sus golpes de AGUA llegan con
#     la lluvia y los de HIELO con el viento, que sale al parar de llover y llega antes al de cerca que al de lejos;
#   - el Congelado que le mete el viento al mojado NO SE VE (estados_vistos) hasta que aterriza su golpe, y la vida no
#     baja antes del golpe;
#   - el que muere se muere cuando su barra de vida TERMINA de bajar, no antes (la regla de todos los golpes).
#   godot --headless --path . res://tools/prueba_sincro_barrida.tscn
extends "res://tools/arbol_magia_comun.gd"

const ROCIO := "res://resources/spells/rocio.tres"
const _TViento := preload("res://scripts/fx/magia_aire/viento_hielo.gd")


func _retrasos(c: Combatant, elem: int) -> Array:
	var bv = combat._bloque_de(c)
	var out: Array = []
	for ev in combat._fx._cola:
		if is_same(ev["bv"], bv) and not bool(ev.get("solo_dibujo", false)) and int(ev.get("elem", -1)) == elem:
			out.append(float(ev.get("retraso_suelo", -1.0)))
	return out


func _correr() -> void:
	if not await _abrir("prueba_sincro_barrida", 3):
		_fin()
		return
	var desde: Vector2 = centro + Vector2(-120, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(220, 0)
	for k in 3:
		_colocar(enes[k], desde + Vector2(50 + 55 * k, 0))
	await _esperar(3)
	_limpiar()
	var sp: SpellData = _montar(ROCIO, ["barrida_helada"])
	sp.prob_estado = 0.0   # que el agua no moje: el mojado lo pongo yo
	var cerca: Combatant = enes[0]
	var medio: Combatant = enes[1]
	var lejos: Combatant = enes[2]
	cerca.apply_status(StatusEffects.Id.MOJADO)
	lejos.current_hp = 1.0   # lo mata el primer golpe que le llegue (la lluvia)
	var bar: ProgressBar = combat._bloque_de(cerca).get("hp")
	var barra_antes: float = bar.value if bar != null else -1.0
	await _soltar(sp, punto, [cerca])
	# lo que hace el turno al acabar la accion (la prueba no pasa por el): las vidas finales en las barras y los caidos
	combat._update_hp()
	if not lejos.is_alive():
		combat.muertes._morir_enemigo(lejos)
	var ef = combat.efectos

	# --- LOS GOLPES Y CUANDO LLEGAN ---
	var agua_c: Array = _retrasos(cerca, Elementos.Elemento.AGUA)
	var hielo_c: Array = _retrasos(cerca, Elementos.Elemento.HIELO)
	var hielo_l: Array = _retrasos(medio, Elementos.Elemento.HIELO)
	print("  agua cerca %s · hielo cerca %s · hielo del medio %s" % [str(agua_c), str(hielo_c), str(hielo_l)])
	_ver(ef._suelo_tipo == SueloRoto.Tipo.MAGIA_LLUVIA_VIENTO, "el Rocio con la Barrida pide lluvia y luego viento (%d)" % ef._suelo_tipo)
	_ver(not agua_c.is_empty() and not hielo_c.is_empty() and float(agua_c[0]) >= 0.0,
		"le llegan los dos golpes, el del agua con la lluvia")
	_ver(not hielo_c.is_empty() and float(hielo_c[0]) >= _TViento.t_espera() and float(hielo_c[0]) > float(agua_c.max()),
		"el del hielo llega con el viento, al parar de llover (%.2f s, la lluvia para a los %.2f)" % [
			float(hielo_c[0]) if not hielo_c.is_empty() else -1.0, _TViento.t_espera()])
	_ver(not hielo_l.is_empty() and float(hielo_l[0]) > float(hielo_c[0]),
		"el viento llega antes al de cerca que al del medio")

	# --- EL ESTADO Y LA VIDA, AL IMPACTO ---
	if not combat._fx.ocupada():
		combat._fx.arrancar_cola()
	# LA MUERTE DEL DE LEJOS, vigilada desde ya: el primer fotograma en que se pinta muerto, como estaba su barra
	var bl: Dictionary = combat._bloque_de(lejos)
	var muerte: Dictionary = {}
	var vigila := func() -> void:
		if muerte.is_empty() and bool(bl.get("muerte_pintada", false)):
			var b2 = bl.get("hp")
			muerte["barra"] = (b2 as ProgressBar).value if b2 is ProgressBar else -1.0
	get_tree().process_frame.connect(vigila)
	await _esperar(2)
	var vistos = t.estados_vistos
	_ver(cerca.has_status(StatusEffects.Id.CONGELADO), "el viento congela al mojado (resuelto)")
	_ver(not vistos.tiene(cerca, StatusEffects.Id.CONGELADO), "pero el Congelado no se ve antes de que le llegue el viento")
	_ver(bar != null and absf(bar.value - barra_antes) < 0.01, "y su barra de vida no ha bajado aun (%.2f, tenia %.2f)" % [
		bar.value if bar != null else -1.0, barra_antes])
	await _esperar_a(func() -> bool: return not combat._fx.barras_fx.impacto_pendiente(combat._bloque_de(cerca)), 6.0)
	await _esperar(2)
	_ver(vistos.tiene(cerca, StatusEffects.Id.CONGELADO), "al llegarle el viento, el Congelado se ve")

	# --- LA MUERTE, CUANDO LA VIDA TERMINA DE BAJAR ---
	await _esperar_a(func() -> bool: return not muerte.is_empty(), 8.0)
	get_tree().process_frame.disconnect(vigila)
	_ver(not muerte.is_empty() and float(muerte["barra"]) <= 0.05,
		"el de lejos (lo mata la lluvia) se muere cuando su vida ha terminado de bajar (%s)" % str(muerte))
	_fin()

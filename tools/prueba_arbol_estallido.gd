# PRUEBA (11/12): EL ARBOL DEL ESTALLIDO SOLAR en una pelea de verdad (sala propia; memoria arboles-magia-estallido-solar).
# La ficha (Sol concentrado, Segundo amanecer = 4 frases, Sol mas grande), Corazon del sol y Amanecer lleno (reparto), el
# SOL QUE SE QUEDA (estalla en tu turno, cura a los tuyos de dentro, Sol que crece), la Quemadura solar (cargas, quema en
# su turno, Lento al ponerse el sol) y la LUNA DE MEDIODIA (cambia el hechizo, eclipse, cobijo, luna sola). Lo comun, en
# arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_estallido.tscn
extends "res://tools/arbol_magia_comun.gd"

const EST := "res://resources/spells/estallido_solar.tres"


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(EST, ids)
	sp.efectos = []   # sin tiradas de Vulnerable: lo que se mira es lo del nodo
	return sp


func _correr() -> void:
	_fichas(EST, 25)
	# --- LA FICHA ---
	var base: SpellData = _montar(EST, [])
	var conc: SpellData = _montar(EST, ["sol_concentrado"])
	_ver(is_equal_approx(conc.forma_radio, 60.0) and conc.forma_caida == [1.4, 0.6], "Sol concentrado: radio 60, borde x0,6")
	_ver(is_equal_approx(_montar(EST, ["sol_concentrado", "corazon_del_sol", "amanecer_lleno", "sol_mas_grande_a"]).forma_radio, 75.0),
		"Sol mas grande: x1,25 (tambien al concentrado: 60 -> 75)")
	var seg: SpellData = _montar(EST, ["segundo_amanecer"])
	_ver(seg.frases.size() == 4 and seg.frases[3] == "Y que no se ponga hasta que yo lo diga", "Segundo amanecer: 4 frases (%s)" % str(seg.frases))
	_ver(seg.sol_turnos == 3 and is_equal_approx(seg.sol_golpe, 0.4) and is_equal_approx(seg.sol_cura, 0.05), "Segundo amanecer: 3 turnos, 40 %, cura 5 %")
	_ver(_montar(EST, ["segundo_amanecer", "quemadura_solar", "sol_que_cura"]).sol_limpia, "Sol que cura: limpia")
	var luna_f: SpellData = load("res://resources/spells/derivadas/luna_de_mediodia.tres")
	_ver(luna_f.frases == ["Que se haga de noche sin que caiga el sol", "Que la sombra se ponga su corona"]
		and luna_f.elemento == Elementos.Elemento.OSCURIDAD, "Luna de mediodia: oscuridad, sus 2 frases")

	if not await _abrir("prueba_arbol_estallido", 4):
		_fin()
		return
	var nodos = combat.magia.nodos_magia
	var est = nodos.estallido
	var desde: Vector2 = centro + Vector2(-140, 0)
	_colocar(quien, desde)
	var punto: Vector2 = desde + Vector2(120, 0)
	_colocar(enes[0], punto)
	_colocar(enes[1], punto + Vector2(30, 0))
	_colocar(enes[2], punto + Vector2(-20, 30))
	_colocar(enes[3], desde + Vector2(0, 420))
	await _esperar(3)

	# --- A: Corazon del sol y Amanecer lleno (el reparto) ---
	var cor: SpellData = _quieta(["sol_concentrado", "corazon_del_sol"])
	var rep: Array = t.hechizos_mapa.reparto_hechizo(cor, quien, punto)
	_ver(rep.size() >= 2 and rep[-1].get("corazon", false) and rep[-1]["c"] == rep[0]["c"], "Corazon del sol: 2.o golpe al del centro")
	var sin_am: Array = t.hechizos_mapa.reparto_hechizo(_quieta([]), quien, punto)
	var con_am: Array = t.hechizos_mapa.reparto_hechizo(_quieta(["sol_concentrado", "sol_abrasador", "amanecer_lleno"]), quien, punto)
	_ver(sin_am.size() >= 3 and float(con_am[0]["escala"]) > float(sin_am[0]["escala"]) * 1.2, "Amanecer lleno: +25 %% con 3 o mas (%.2f -> %.2f)" % [
		float(sin_am[0]["escala"]), float(con_am[0]["escala"])])

	# --- B: EL SOL QUE SE QUEDA ---
	var sol: SpellData = _quieta(["segundo_amanecer", "quemadura_solar"])
	await _soltar(sol, punto, [enes[0]])
	_ver(est._soles.has(quien) and int(est._soles[quien]["turnos"]) == 3, "Segundo amanecer: el sol se queda (3 turnos)")
	_ver(est.sol_arriba(), "sol_arriba (la luna del Cazador se queda llena)")
	# (12/12) EL SOL LLEGA AL JUGADOR: la sala no pinta; el sol se monta en la pantalla con el evento ARBOL_SOL.
	var llego: bool = await _esperar_a(func() -> bool: return est.vista.hay(quien), 8.0)
	_ver(llego and est.vista._cielos[quien]["punto"].distance_to(punto) < 2.0,
		"El sol se monta en la pantalla con su evento (en su sitio)")
	var ir = combat.espejo.impactos_red
	var red_antes: bool = Net.activo
	ir._impactos_red = PackedInt32Array()
	Net.activo = true
	est._dibujo(quien, CombatFX.Estilo.ARBOL_SOL, 1.0, punto)
	Net.activo = red_antes
	_ver(ir._impactos_red.has(est._TVista.cifrar(punto)), "El evento del sol viaja a los jugadores con su sitio")
	ir._impactos_red = PackedInt32Array()
	await _esperar_a(func() -> bool: return not combat._fx.ocupada(), 6.0)
	var hp0: float = enes[0].current_hp
	var aliado: Combatant = quien
	_colocar(aliado, punto + Vector2(0, 40))
	aliado.current_hp = aliado.max_hp * 0.5
	await _esperar(1)
	est.empieza_turno(quien)
	_ver(enes[0].current_hp < hp0, "El sol estalla al empezar tu turno (%.1f)" % (hp0 - enes[0].current_hp))
	_ver(aliado.current_hp > aliado.max_hp * 0.5, "El sol cura a los tuyos de dentro (%.1f)" % (aliado.current_hp - aliado.max_hp * 0.5))
	_ver(est._cargas(enes[0]) == 1, "Quemadura solar: una carga por turno dentro (%d)" % est._cargas(enes[0]))
	var hp1: float = enes[0].current_hp
	t.charcos.charcos_turno_enemigo(enes[0])
	_ver(enes[0].current_hp < hp1, "Quemadura solar: le quema en su turno (%.1f)" % (hp1 - enes[0].current_hp))
	_ver(est.mult(sol, enes[0]) > 1.07, "Quemadura solar: +8 %% de luz por carga (x%.2f)" % est.mult(sol, enes[0]))

	# --- LUNA DE MEDIODIA: con el sol arriba el hechizo cambia; eclipse ---
	var con_luna: SpellData = _quieta(["segundo_amanecer", "quemadura_solar", "luna_de_mediodia"])
	var cambiado: SpellData = est.cambiar_hechizo(con_luna, quien)
	_ver(est.es_luna(cambiado) and cambiado.longitud() == 2, "Con tu sol arriba, el Estallido pasa a ser la Luna de mediodia (2 frases)")
	_ver(not est.es_luna(est.cambiar_hechizo(sol, quien)), "Sin el nodo, sigue siendo el Estallido")
	_ver(absi(cambiado.coste_mana - int(round(con_luna.coste_mana * 0.5))) <= 1, "La luna cuesta la mitad que tu Estallido (%d de %d)" % [cambiado.coste_mana, con_luna.coste_mana])
	est._soles[quien]["spell"] = con_luna
	await _soltar(cambiado, punto, [enes[0]])
	_ver(int(est._soles[quien]["luna"]) == 3 and int(est._soles[quien]["turnos"]) == 3, "La luna delante del sol: ECLIPSE 3 turnos")
	var tapa: bool = await _esperar_a(func() -> bool: return est.vista.hay(quien) and not est.vista._cielos[quien]["vis"].solo_luna \
		and est.vista._cielos[quien]["vis"]._luna_t0 >= 0.0, 8.0)
	_ver(tapa, "La luna sale de la mano y tapa al sol en la pantalla (evento ARBOL_LUNA)")
	_ver(is_equal_approx(float(StatsMath.esquiva_extra_campo.call(aliado)), 0.15), "Cobijo de la luna: tus aliados de dentro esquivan +15 %")
	_ver(is_equal_approx(float(StatsMath.esquiva_extra_campo.call(enes[0])), 0.0), "Cobijo: a los enemigos no")
	var hp2: float = enes[1].current_hp
	var halos0: int = est.vista.halos_pintados
	est.empieza_turno(quien)
	var halo: bool = await _esperar_a(func() -> bool: return est.vista.halos_pintados > halos0, 8.0)
	_ver(halo, "Los halos del eclipse se pintan en la pantalla (evento ARBOL_HALO)")
	_ver(enes[1].current_hp < hp2, "Eclipse: luz y oscuridad a los de dentro (%.1f)" % (hp2 - enes[1].current_hp))
	# Se acaba el sol antes que la luna: queda la luna SOLA.
	est._soles[quien]["turnos"] = 0
	est._soles[quien]["luna"] = 2
	var hp3: float = enes[1].current_hp
	est.empieza_turno(quien)
	_ver(enes[1].current_hp < hp3, "Luna sola: golpe de noche (%.1f)" % (hp3 - enes[1].current_hp))
	est.empieza_turno(quien)
	_ver(not est._soles.has(quien), "Al acabarse la luna, se va todo")
	var se_fue: bool = await _esperar_a(func() -> bool: return not est.vista.hay(quien), 8.0)
	_ver(se_fue, "Y en la pantalla tambien se apaga (evento ARBOL_CIELO)")
	_fin()

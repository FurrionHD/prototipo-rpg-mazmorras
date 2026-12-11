# PRUEBA (11/12): EL ARBOL DE LA VORAGINE DE SOMBRA en una pelea de verdad (sala propia; memoria arboles-magia-voragine).
# La ficha (Pozo estrecho, Dos pozos = 4 frases, Remolino ancho, Mas vueltas, Sin fuerza, Silencio), Se traga los escudos,
# Sin fuerza, Ni el nombre y Escupe (golpes de mas), DOS POZOS (el segundo clic y salir por el otro) y el POZO QUE SE
# QUEDA (vuelve a tirar en tu turno y se cierra). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_voragine.tscn
extends "res://tools/arbol_magia_comun.gd"

const VOR := "res://resources/spells/voragine_sombra.tres"


func _quieta(ids: Array) -> SpellData:
	var sp: SpellData = _montar(VOR, ids)
	sp.efectos = []   # sin tiradas de Debil: lo que se mira es lo del nodo
	return sp


func _poner(punto: Vector2, desde: Vector2) -> void:
	_colocar(quien, desde)
	_colocar(enes[0], punto)
	_colocar(enes[1], punto + Vector2(30, 0))
	_colocar(enes[2], punto + Vector2(-20, 30))
	_colocar(enes[3], desde + Vector2(0, 420))
	for e in enes:
		(e as Combatant).current_hp = (e as Combatant).max_hp
	await _esperar(3)


func _correr() -> void:
	_fichas(VOR, 25)
	# --- LA FICHA ---
	var est: SpellData = _montar(VOR, ["pozo_estrecho"])
	_ver(is_equal_approx(est.forma_radio, 60.0) and est.forma_caida == [0.4, 0.25], "Pozo estrecho: radio 60, borde x0,25")
	var dos: SpellData = _montar(VOR, ["dos_pozos"])
	_ver(dos.frases.size() == 4 and dos.dos_pozos, "Dos pozos: 4 frases (%s)" % str(dos.frases))
	var rem: SpellData = _montar(VOR, ["dos_pozos", "remolino_ancho"])
	_ver(is_equal_approx(rem.forma_radio, 140.0) and is_equal_approx(rem.forma_atrae, 90.0), "Remolino ancho: radio 140, tira 90")
	_ver(_montar(VOR, ["pozo_estrecho", "sin_fuerza_a", "mas_vueltas"]).hits == 4, "Mas vueltas: 4 golpes")
	var sinf: SpellData = _montar(VOR, ["pozo_estrecho", "sin_fuerza_a"])
	_ver(is_equal_approx(sinf.prob_estado, 0.75) and is_equal_approx(sinf.vor_debil, 0.30), "Sin fuerza: 75 %, -30 %")
	_ver(is_equal_approx(_montar(VOR, ["pozo_estrecho", "silencio_a"]).silencio_prob, 1.0), "Silencio: siempre")

	if not await _abrir("prueba_arbol_voragine", 4):
		_fin()
		return
	var vor = combat.magia.nodos_magia.voragine
	var desde: Vector2 = centro + Vector2(-140, 0)
	var punto: Vector2 = desde + Vector2(120, 0)
	await _poner(punto, desde)

	# --- SE TRAGA LOS ESCUDOS ---
	var traga: SpellData = _quieta(["pozo_estrecho", "sin_fuerza_a", "mas_vueltas", "se_traga_los_escudos_a"])
	enes[0].runa_escudo_agua = 50.0
	var queda: float = vor.traga_escudos(traga, enes[0], 10.0)
	_ver(is_zero_approx(queda) and is_equal_approx(enes[0].runa_escudo_agua, 30.0), "Se traga los escudos: 10 de daño se llevan 20 de escudo (%.1f)" % enes[0].runa_escudo_agua)
	enes[0].runa_escudo_agua = 4.0
	queda = vor.traga_escudos(traga, enes[0], 10.0)
	_ver(is_equal_approx(queda, 8.0) and is_zero_approx(enes[0].runa_escudo_agua), "Se traga los escudos: lo que sobra pasa a la vida (%.1f)" % queda)
	_ver(is_equal_approx(vor.traga_escudos(_quieta([]), enes[0], 10.0), 10.0), "Sin el nodo, el daño entero")

	# --- SIN FUERZA ---
	enes[1].apply_status(StatusEffects.Id.DEBIL)
	vor.tras_golpe(sinf, enes[1])
	var inst = enes[1].get_status(StatusEffects.Id.DEBIL)
	_ver(inst != null and is_equal_approx(float(inst.extras.get("m_atk_mult", 1.0)), 0.70), "Sin fuerza: su Debil quita un 30 % del Ataque")
	_limpiar()

	# --- SILENCIO y MAS VUELTAS (golpes) ---
	var base_g: Array = await _soltar(_quieta([]), punto, [enes[1]])
	_ver(base_g[0] == 3, "La de siempre: 3 golpes (%d)" % base_g[0])
	var sil: Array = await _soltar(_quieta(["pozo_estrecho", "silencio_a"]), punto, [enes[0]])
	_ver(enes[0].has_status(StatusEffects.Id.SILENCIO), "Silencio: los de dentro, sin magias (%d golpes)" % sil[0])
	_limpiar()
	var vueltas: Array = await _soltar(_quieta(["pozo_estrecho", "sin_fuerza_a", "mas_vueltas"]), punto, [enes[0]])
	_ver(vueltas[0] == 4, "Mas vueltas: 4 golpes (%d)" % vueltas[0])

	# --- NI EL NOMBRE: si se traga a uno, otra vuelta a los demas ---
	await _poner(punto, desde)
	enes[0].current_hp = 1.0
	var ni: Array = await _soltar(_quieta(["pozo_estrecho", "sin_fuerza_a", "ni_el_nombre"]), punto, [enes[0], enes[1]])
	_ver(not enes[0].is_alive() and ni[1] == 4, "Ni el nombre: cae uno y los demas se llevan otra vuelta (%d golpes)" % ni[1])
	if not enes[0].is_alive():
		enes[0].current_hp = enes[0].max_hp   # vuelve para lo que queda
	enes[0].current_hp = enes[0].max_hp

	# --- ESCUPE: un golpe mas al cerrarse y los despide ---
	await _poner(punto, desde)
	var esc: Array = await _soltar(_quieta(["pozo_estrecho", "sin_fuerza_a", "mas_vueltas", "escupe_a"]), punto, [enes[1]])
	_ver(esc[0] == 5, "Escupe: un golpe mas al cerrarse (%d golpes)" % esc[0])
	var lejos: bool = await _esperar_a(func() -> bool: return t.pies_de(enes[1]).distance_to(punto) > 45.0 and t._tirones.is_empty(), 10.0)
	_ver(lejos, "Escupe: sale despedido del pozo (%.0f del centro)" % t.pies_de(enes[1]).distance_to(punto))

	# --- DOS POZOS: el segundo clic ---
	await _poner(punto, desde)
	var salida: Vector2 = desde + Vector2(40, -110)
	combat._player = quien
	var vuelto: Array = []
	_ver(vor.pedir_salida(dos, null, punto, func(sp, al, pt) -> void: vuelto.append(pt)), "Dos pozos: pide el pozo de salida")
	_ver(t._apuntando != null, "Dos pozos: se apunta el segundo sitio")
	t.hechizos_mapa.confirmar_sitio(salida)
	_ver(vuelto.size() == 1 and vor._salidas.get(quien) == salida, "Dos pozos: guarda la salida y sigue con el conjuro")
	_ver(not vor.pedir_salida(dos, null, punto, func(_a, _b, _c) -> void: pass), "Dos pozos: no la vuelve a pedir")
	var resp: Dictionary = {}
	vor.a_la_red(resp)
	_ver(resp.get("salida", []).size() == 2, "Dos pozos: la salida viaja en la peticion del espejo")
	# Salir por el otro pozo
	await _soltar(_quieta(["dos_pozos"]), punto, [enes[1]])
	var salio: bool = await _esperar_a(func() -> bool: return t.pies_de(enes[1]).distance_to(salida) < 50.0, 10.0)
	_ver(salio, "Dos pozos: sale por el pozo de salida (%.0f de la salida)" % t.pies_de(enes[1]).distance_to(salida))
	_ver(not vor._salidas.has(quien), "Dos pozos: la salida se gasta al lanzarlo")
	# (12/12) El pozo de salida LLEGA al jugador: va en el paquete de la red como un suelo de Voragine.
	var ir = combat.espejo.impactos_red
	var red_antes: bool = Net.activo
	ir._impactos_red = PackedInt32Array()
	Net.activo = true
	vor._pintar_salida(dos, quien, salida)
	Net.activo = red_antes
	var llega: bool = false
	var d: PackedInt32Array = ir._impactos_red
	for j in d.size():
		if d[j] == ir.MARCA_SUELO and j + 14 < d.size():
			var su: Array = ir._leer_suelo(d, j)
			if int(su[0]) == SueloRoto.Tipo.MAGIA_VORAGINE and SueloRoto.origen_de(su[1]).distance_to(salida) < 2.0:
				llega = true
			break
	ir._impactos_red = PackedInt32Array()
	_ver(llega, "Dos pozos: el pozo de salida viaja a los jugadores (suelo de Voragine en la red)")

	# --- POZO QUE SE QUEDA ---
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 6.0)
	await _poner(punto, desde)
	vor._salidas[quien] = salida
	await _soltar(_quieta(["dos_pozos", "pozo_que_se_queda"]), punto, [enes[1]])
	_ver(vor._pozos.has(quien) and int(vor._pozos[quien]["turnos"]) == 2, "Pozo que se queda: sigue abierto (2 turnos)")
	await _esperar_a(func() -> bool: return t._tirones.is_empty(), 10.0)
	await _poner(punto, desde)
	var hp0: float = enes[1].current_hp
	vor.empieza_turno(quien)
	_ver(enes[1].current_hp < hp0, "Pozo que se queda: vuelve a tirar y pega en tu turno (%.1f)" % (hp0 - enes[1].current_hp))
	_ver(vor._pozos.has(quien), "Pozo que se queda: aun le queda un turno")
	vor.empieza_turno(quien)
	_ver(not vor._pozos.has(quien), "Pozo que se queda: al acabar se cierra")
	_fin()

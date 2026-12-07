# PRUEBA (06/12): EL ESCUDO DE LUZ FUERA DE LA PELEA (paso 4 de la Luz restauradora). Sale de la pelea en la ficha, vuelve
# a la siguiente, la Luz lanzada en el mapa lo pone (con su tope), viaja en el codigo de la imbuicion (lo que va por red)
# y se ve en el cuerpo del mapa (halo y alas), que se quita mientras pinta la pelea.
#   godot --headless --path . res://tools/prueba_escudo_luz_mapa.tscn
extends "res://tools/arbol_magia_comun.gd"

const LUZ := "res://resources/spells/luz_restauradora.tres"
const _TLuzFicha = preload("res://scripts/core/game/escudo_luz_ficha.gd")
const _MagiaMapa = preload("res://scripts/core/game/magia_mapa.gd")


func _correr() -> void:
	if not await _abrir("prueba_escudo_luz_mapa", 1):
		_fin()
		return
	await _esperar(3)
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(quien)
	_ver(pj != null, "el combatiente tiene ficha")
	if pj == null:
		_fin()
		return
	var sp: SpellData = _montar(LUZ, ["amparo", "escudo_de_luz"])

	# --- SALE DE LA PELEA Y VUELVE ---
	quien.runa_escudo_agua = quien.max_hp * 0.2
	quien.runa_escudo_max = quien.max_hp * 0.3
	quien.escudo_luz = true
	Game.estados_mapa.guardar_estados_en_ficha(quien, pj)
	_ver(is_equal_approx(pj.escudo_luz, quien.max_hp * 0.2), "al cerrar la pelea se apunta en la ficha (%.0f)" % pj.escudo_luz)
	var nuevo: Combatant = Game.ficha.crear_player_combatant(pj)
	_ver(nuevo.escudo_luz and is_equal_approx(nuevo.runa_escudo_agua, pj.escudo_luz),
		"en la siguiente pelea vuelve, como escudo de luz (%.0f)" % nuevo.runa_escudo_agua)
	_ver(_TLuzFicha.nivel(ImbueVisual.de_ficha(pj)) == 5, "viaja en el codigo de la imbuicion: 0,2 de 0,3 = 5 de 7")
	_ver(_TLuzFicha.sin_escudo(ImbueVisual.de_ficha(pj)) == 0, "sin imbuicion, el aura sigue en nada")

	# --- SE VE EN EL MAPA (y no en la pelea, que lo pinta ella) ---
	# (un cuerpo FUERA de la pelea: los de la pelea los repinta ella cada fotograma)
	var cu := Node2D.new()
	cu.global_position = centro + Vector2(0, 200)
	get_tree().current_scene.add_child(cu)
	var m := MunecoJugador.new()
	cu.add_child(m)
	m.montar(pj)
	await _esperar(2)
	m.poner_imbue(ImbueVisual.de_ficha(pj))
	await _esperar(3)
	var halo = CapaPixel.hijo_de(cu, "EscudoLuzMapa")
	_ver(halo != null, "en el mapa lleva el halo y las alas")
	_ver(halo != null and is_equal_approx(halo.fuerza, 5.0 / 7.0), "las alas, del tamaño de lo que queda (5 de 7)")
	m.poner_imbue_pelea(0)
	await _esperar(2)
	_ver(CapaPixel.hijo_de(cu, "EscudoLuzMapa") == null, "en la pelea se quita el del mapa (no sale dos veces)")
	m.poner_imbue_pelea(-1)
	await _esperar(1)
	m.poner_imbue(0)
	await _esperar(1)
	var roto = CapaPixel.hijo_de(cu, "EscudoLuzMapaRoto")
	_ver(CapaPixel.hijo_de(cu, "EscudoLuzMapa") == null and roto != null, "al gastarse se deshace en plumas")

	# --- AL ACABARSE O CAER, NADA ---
	quien.runa_escudo_agua = 0.0
	Game.estados_mapa.guardar_estados_en_ficha(quien, pj)
	_ver(pj.escudo_luz == 0.0 and ImbueVisual.de_ficha(pj) == 0, "gastado en la pelea, sale sin escudo")

	# --- LA LUZ LANZADA EN EL MAPA: LA DECIDE LA SALA (magia_mapa.gd; sin sala, Net.ficha.hacer la corre aqui mismo) ---
	# El personaje la SABE con esos nodos (los ha cogido): es lo unico que la sala deja lanzar.
	if not pj.hechizos_aprendidos.has(load(LUZ)):
		pj.hechizos_aprendidos.append(load(LUZ))
	pj.nodos_elegidos[LUZ] = ["amparo", "escudo_de_luz"]
	var ruta: String = String(Mejoras.montar(load(LUZ), ["amparo", "escudo_de_luz"]).resource_path)   # (la de _montar es una copia sin ruta)
	var uid: String = String(pj.uid)
	pj.current_hp = -1.0   # vida llena: toda la cura sobra
	var maxhp: float = nuevo.max_hp
	var tope: float = maxhp * sp.cura_escudo_tope
	_ver(await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta, [uid], [], false]) is Dictionary
		and pj.escudo_luz == 0.0, "SIN PAGAR no sale (hay que recitarla entera: la sala cobra el mana)")
	pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
	var mp0: float = Game.numeros_jugador.player_mp(pj)
	var rec0: float = pj.recitado_exp
	_ver(await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta]) == true and pj.conjuro_pagado == ruta,
		"recitada entera: la sala cobra el mana y la apunta pagada")
	_ver(pj.recitado_exp > rec0, "y cuenta sus frases recitadas ella (%.1f -> %.1f)" % [rec0, pj.recitado_exp])
	_ver(is_equal_approx(Game.numeros_jugador.player_mp(pj), mp0 - Game.numeros_jugador.coste_mana_efectivo(sp, pj)),
		"le cuesta lo suyo de mana (%.1f -> %.1f)" % [mp0, Game.numeros_jugador.player_mp(pj)])
	var r = await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta, [uid], [], false])
	_ver(r is Dictionary and bool(r.get("ok", false)) and pj.conjuro_pagado == "", "sale, y gasta lo pagado")
	_ver(pj.escudo_luz > 0.0 and pj.escudo_luz <= tope + 0.01,
		"con la vida llena, lo que sobra es escudo (%.0f de %.0f)" % [pj.escudo_luz, tope])
	for _r in 6:
		pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
		await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta])
		await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta, [uid], [], false])
	_ver(is_equal_approx(pj.escudo_luz, tope), "por muchas veces que se lance, no pasa del tope (%.0f de %.0f)" % [pj.escudo_luz, tope])
	# Una con nodos que NO ha cogido no vale (la ruta montada la puede inventar cualquiera).
	var otra: String = String(Mejoras.montar(load(LUZ), ["circulo_ancho", "luz_que_se_queda"]).resource_path)
	pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
	_ver(otra.contains("#") and await Net.ficha.hacer("magia_mapa.recitar", [uid, otra]) != true,
		"con nodos que no ha cogido, la sala no la deja recitar")
	# Sin el nodo: la Luz pelada no deja escudo.
	pj.nodos_elegidos[LUZ] = []
	pj.escudo_luz = 0.0
	pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
	var pelada: String = String(load(LUZ).resource_path)
	await Net.ficha.hacer("magia_mapa.recitar", [uid, pelada])
	await Net.ficha.hacer("magia_mapa.apoyo", [uid, pelada, [uid], [], false])
	_ver(pj.escudo_luz == 0.0, "sin el nodo, la Luz no deja escudo")
	# Se DISIPA sin llegar a una pelea: la sala devuelve el mana (solo una vez). Con el mana lleno de verdad (devolver no pasa
	# del maximo) y la pelada, que si le llega.
	pj.current_mp = -1.0
	await Net.ficha.hacer("magia_mapa.recitar", [uid, pelada])
	var mp1: float = Game.numeros_jugador.player_mp(pj)
	var vuelve = await Net.ficha.hacer("magia_mapa.devolver", [uid, pelada])
	var vuelve2 = await Net.ficha.hacer("magia_mapa.devolver", [uid, pelada])
	_ver(float(vuelve) > 0.0 and float(vuelve2) == 0.0 and Game.numeros_jugador.player_mp(pj) > mp1,
		"si se disipa, la sala devuelve el mana una vez (%.1f, la segunda %.1f)" % [float(vuelve), float(vuelve2)])
	# Lo que trae a una pelea diciendo "pagado": solo si la sala lo tiene pagado.
	_ver(not _MagiaMapa.cobrar_al_entrar(pj, {"ruta": pelada, "pagado": true}), "trae una 'pagada' que no ha pagado: no entra")
	pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
	await Net.ficha.hacer("magia_mapa.recitar", [uid, pelada])
	_ver(_MagiaMapa.cobrar_al_entrar(pj, {"ruta": pelada, "pagado": true}) and pj.conjuro_pagado == "",
		"la pagada de verdad entra, y se gasta")
	# Un MANTO lanzado en el mapa: la imbuicion tambien la pone la sala.
	var manto: SpellData = load("res://resources/spells/manto_marea.tres")
	if not pj.hechizos_aprendidos.has(manto):
		pj.hechizos_aprendidos.append(manto)
	pj.imbue = {}
	pj.current_mp = 5000.0
	var ruta_m: String = String(Mejoras.para_combate(pj, manto).resource_path)
	await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta_m])
	var rm = await Net.ficha.hacer("magia_mapa.apoyo", [uid, ruta_m, [uid], [], false])
	_ver(rm is Dictionary and bool(rm.get("ok", false)) and not pj.imbue.is_empty() and bool(pj.imbue.get("cuerpo", false)),
		"un Manto en el mapa: la sala le pone la imbuicion (%s)" % str(pj.imbue.get("elem", "-")))
	_ver(ImbueVisual.de_ficha(pj) != 0, "y se ve (el aura, por el codigo de la imbuicion)")
	# Fallar una frase: el mana y el daño los pone la sala.
	pj.current_mp = 5000.0   # (los nodos altos cuestan x2,5 por nivel: el de prueba es de nivel bajo)
	pj.current_hp = -1.0
	var f = await Net.ficha.hacer("magia_mapa.fallar", [uid, pelada, 1])
	_ver(f is Array and float(f[0]) > 0.0 and Game.numeros_jugador.player_hp(pj) < maxhp,
		"una frase mal: la sala le quita mana y vida (%.1f)" % (float(f[0]) if f is Array and not (f as Array).is_empty() else -1.0))
	_fin()

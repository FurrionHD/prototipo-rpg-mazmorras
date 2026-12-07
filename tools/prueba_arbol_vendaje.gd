# PRUEBA (05/12): EL ARBOL DEL VENDAJE DE LUZ en una pelea de verdad (sala propia). Cura a uno de los tuyos con la vida a
# medias y mira lo que cambia cada nodo: Venda gruesa cura mas, Primeros auxilios mas si te curas a ti, Cura que dura deja
# el 70 % y una Regeneracion, Al limite pone Baluarte al que estaba casi muerto, Cierra la herida le quita el veneno, Venda
# firme le da Fortaleza, Venda que salta cura tambien al herido de al lado. Y la ficha de cada nodo.
#   godot --headless --path . res://tools/prueba_arbol_vendaje.tscn
extends "res://tools/arbol_magia_comun.gd"

const VENDAJE := "res://resources/spells/vendaje_de_luz.tres"


# Cura a 'a' con 'sp' (lo lanza 'quien') dejandolo antes en 'frac' de una vida de 1000. Devuelve lo que le sube al instante.
func _curar(sp: SpellData, a: Combatant, frac: float) -> float:
	a.max_hp = 1000.0
	a.current_hp = 1000.0 * frac
	var antes: float = a.current_hp
	combat._player = quien
	combat._cast_aliado = a
	combat.magia.apoyo_magia._curar_con_hechizo(sp)
	return a.current_hp - antes


func _correr() -> void:
	_fichas(VENDAJE, 25)
	if not await _abrir("prueba_arbol_vendaje", 1):
		_fin()
		return
	var otro: Combatant = combat._aliados[1] if combat._aliados.size() > 1 else null
	_colocar(quien, centro + Vector2(-120, 0))
	if otro != null:
		_colocar(otro, centro + Vector2(-60, 0))
	await _esperar(3)
	for c in combat._aliados:
		c.statuses.clear()

	var base: SpellData = _montar(VENDAJE, [])
	var h0: float = _curar(base, quien, 0.4)
	var h1: float = _curar(_montar(VENDAJE, ["venda_gruesa"]), quien, 0.4)
	_ver(h1 - h0 > 25.0, "Venda gruesa: cura mas (%.0f -> %.0f de 1000)" % [h0, h1])
	if otro != null:
		var prim: SpellData = _montar(VENDAJE, ["venda_gruesa", "primeros_auxilios"])
		var nm = combat.magia.nodos_magia
		_ver(is_equal_approx(nm.cura_mult(prim, quien), 1.25) and is_equal_approx(nm.cura_mult(prim, otro), 1.0),
			"Primeros auxilios: a ti un 25 por ciento mas, a otro lo de siempre")
	else:
		_ver(false, "hace falta un compañero para Primeros auxilios y Venda que salta")

	# CURA QUE DURA: el 70 % al instante y el resto con la Regeneracion
	var dura: SpellData = _montar(VENDAJE, ["cura_que_dura"])
	quien.statuses.clear()
	var hd: float = _curar(dura, quien, 0.4)
	var entera: float = _curar(base, quien, 0.4) * dura.dano_base / base.dano_base   # (aprox: la parte de % es la misma)
	quien.statuses.clear()
	hd = _curar(dura, quien, 0.4)
	_ver(quien.has_status(StatusEffects.Id.REGENERACION), "Cura que dura: deja Regeneracion")
	_ver(hd < entera * 0.85, "Cura que dura: al instante, menos (%.0f de unos %.0f)" % [hd, entera])

	# AL LIMITE: casi muerto, Baluarte; con vida de sobra, no
	var limite: SpellData = _montar(VENDAJE, ["cura_que_dura", "al_limite"])
	quien.statuses.clear()
	_curar(limite, quien, 0.2)
	_ver(quien.has_status(StatusEffects.Id.BALUARTE), "Al limite: al que estaba por debajo del 30 %, Baluarte")
	quien.statuses.clear()
	_curar(limite, quien, 0.6)
	_ver(not quien.has_status(StatusEffects.Id.BALUARTE), "Al limite: con vida de sobra, sin Baluarte")

	# CIERRA LA HERIDA: le quita el veneno
	quien.statuses.clear()
	quien.apply_status(StatusEffects.Id.VENENO)
	_curar(_montar(VENDAJE, ["cura_que_dura", "cierra_la_herida"]), quien, 0.5)
	_ver(not quien.has_status(StatusEffects.Id.VENENO), "Cierra la herida: le quita el veneno")

	# VENDA FIRME: Fortaleza
	quien.statuses.clear()
	_curar(_montar(VENDAJE, ["cura_que_dura", "al_limite", "venda_firme"]), quien, 0.5)
	_ver(quien.has_status(StatusEffects.Id.FORTALEZA), "Venda firme: le da Fortaleza")

	# VENDA QUE SALTA: el herido de al lado tambien sube
	if otro != null:
		otro.max_hp = 1000.0
		otro.current_hp = 300.0
		var hp_otro: float = otro.current_hp
		_curar(_montar(VENDAJE, ["venda_gruesa", "brazo_largo", "venda_que_salta"]), quien, 0.5)
		_ver(otro.current_hp > hp_otro + 10.0, "Venda que salta: el de al lado tambien se cura (%.0f -> %.0f)" % [hp_otro, otro.current_hp])
	_fin()

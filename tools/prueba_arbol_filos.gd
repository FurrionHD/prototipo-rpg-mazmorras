# PRUEBA (10/12): LOS ARBOLES DE LOS TRES FILOS (memoria arboles-magia-filos). Paso 1: lo comun. El +1 % por nivel (con Filo
# hondo, nivel 16 = (45 + 15) x 1,2 = 72 %), el Filo para el grupo (8 usos, una frase mas, mas mana) y, en una pelea de verdad,
# que el del grupo les llega a los tuyos de cerca y no al de lejos, con su %. Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_filos.tscn
extends "res://tools/arbol_magia_comun.gd"

const FILOS := {"filo_ardiente": "Que ardan las armas de todos los que luchan a mi lado",
	"filo_fulgurante": "Que la tormenta despierte en cada acero a mi lado", "filo_torrente": "Que el río corra por todas nuestras armas"}


func _ruta(k: String) -> String:
	return "res://resources/spells/%s.tres" % k


# Los ids del camino A hasta el nivel 'hasta' (el del Nv4 de A y el del Nv5 cambian por Filo: se toman de la ficha).
func _camino_a(k: String, hasta: int) -> Array:
	var sp: SpellData = load(_ruta(k))
	var ids: Array = ["filo_hondo", "agarra_mejor_a"]
	for n in sp.arbol:
		if int(n.nivel_min) == 4 and String(n.id).ends_with("_a") and ids.size() < 3:
			ids.append(String(n.id))
	ids.append("alcance_largo_a")
	for nv in range(6, hasta + 1):
		ids.append("linea_%d" % nv)
	return ids


func _correr() -> void:
	for k in FILOS:
		_fichas(_ruta(k), 25)
		var base: SpellData = _montar(_ruta(k), [])
		_ver(is_equal_approx(base.imbue_pct, 0.30), "%s: de base, 30 %%" % base.nombre)
		var hondo: SpellData = _montar(_ruta(k), ["filo_hondo"])
		_ver(is_equal_approx(hondo.imbue_pct * hondo.filo_mult, (0.45 + 0.01) * 1.2),
			"%s: Filo hondo en el nivel 2 = (45 + 1) x 1,2 (%.3f)" % [base.nombre, hondo.imbue_pct * hondo.filo_mult])
		var n16: SpellData = _montar(_ruta(k), _camino_a(k, 16))
		var p16: float = n16.imbue_pct * (n16.filo_mult / (1.25 if n16.filo_sangre > 0.0 else 1.0))
		_ver(absf(p16 - 0.72) < 0.001, "%s: en el nivel 16, (45 + 15) x 1,2 = 72 %% (%.3f)" % [base.nombre, p16])
		var grupo: SpellData = _montar(_ruta(k), ["filo_para_el_grupo"])
		_ver(grupo.imbue_usos == 8 and grupo.longitud() == base.longitud() + 1 and grupo.frases[-1] == FILOS[k],
			"%s: para el grupo, 8 usos y la frase nueva (%s)" % [base.nombre, grupo.frases[-1]])
		_ver(grupo.coste_mana > _montar(_ruta(k), ["filo_hondo"]).coste_mana,
			"%s: para el grupo cuesta mas (%d frente a %d)" % [base.nombre, grupo.coste_mana, _montar(_ruta(k), ["filo_hondo"]).coste_mana])

	if not await _abrir("prueba_arbol_filos", 1):
		_fin()
		return
	if combat._aliados.size() < 2:
		print("  (la pelea solo tiene un personaje de los tuyos: el Filo para el grupo no se comprueba en ella)")
		_fin()
		return
	var cerca: Combatant = combat._aliados[1]
	var lejos: Combatant = combat._aliados[2] if combat._aliados.size() > 2 else null
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(cerca, desde + Vector2(40, 0))
	if lejos != null:
		_colocar(lejos, desde + Vector2(0, 200))
	await _esperar(3)
	var grupo2: SpellData = _montar(_ruta("filo_ardiente"), ["filo_para_el_grupo"])
	combat._player = quien
	combat._cast_aliado = quien
	combat.magia.apoyo_magia._aplicar_imbuicion(grupo2)
	_ver(quien.imbue_usos == 8 and cerca.imbue_usos == 8, "Filo para el grupo: a ti y al de al lado (%d y %d usos)" % [quien.imbue_usos, cerca.imbue_usos])
	if lejos != null:
		_ver(lejos.imbue_usos == 0, "Filo para el grupo: al de lejos no (%d)" % lejos.imbue_usos)
	_ver(is_equal_approx(cerca.imbue_pct, grupo2.imbue_pct * grupo2.filo_mult), "Filo para el grupo: con su %% (%.3f)" % cerca.imbue_pct)
	var hondo2: SpellData = _montar(_ruta("filo_ardiente"), ["filo_hondo"])
	combat._casteos[quien] = {"spell": hondo2, "aliado": cerca}   # (el elegido vive en el conjuro que se recita)
	combat.magia.apoyo_magia._aplicar_imbuicion(hondo2)
	combat._casteos.erase(quien)
	_ver(is_equal_approx(cerca.imbue_pct, hondo2.imbue_pct * 1.2), "Filo hondo: al ponerlo lleva su x1,2 (%.3f)" % cerca.imbue_pct)
	_fin()

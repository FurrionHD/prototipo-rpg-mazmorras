# PRUEBA (10/12): EL ARBOL DE FORTALEZA en una pelea de verdad (memoria arboles-magia-fortaleza). El +1 % por nivel (nivel
# 16: +40 %, con Mas fuerza +50 %), a quien le llega y con cuanta fuerza, Dura mas, Sin miedo (quita el Miedo y no entra),
# la Oracion corta (-33 % de turnos), Aguante, A distancia (a los del sitio, no a ti) y el CAMPO (dentro la recibes, al acabar tu turno
# fuera la pierdes, dentro recuperas aliento). Lo comun, en arbol_magia_comun.gd.
#   godot --headless --path . res://tools/prueba_arbol_fortaleza.tscn
extends "res://tools/arbol_magia_comun.gd"

const FORT := "res://resources/spells/fortaleza.tres"


func _linea(hasta: int) -> Array:
	var ids: Array = []
	for nv in range(6, hasta + 1):
		ids.append("linea_%d" % nv)
	return ids


func _mult(c: Combatant) -> float:
	return c.status_atk_mult()


func _lanzar(sp: SpellData, punto: Vector2) -> void:
	for c in combat._aliados:
		(c as Combatant).quitar_estado(StatusEffects.Id.FORTALEZA)
	await _soltar(sp, punto, [quien])


func _correr() -> void:
	_fichas(FORT, 25)
	var base: SpellData = _montar(FORT, [])
	_ver(is_equal_approx(base.fort_fuerza, 0.25), "De base, +25 %")
	var n16: SpellData = _montar(FORT, ["circulo_ancho_a", "dura_mas_a", "a_distancia", "aguante_a"] + _linea(16))
	var n16f: SpellData = _montar(FORT, ["circulo_ancho_a", "mas_fuerza_a", "a_distancia", "aguante_a"] + _linea(16))
	_ver(absf(n16.fort_fuerza - 0.40) < 0.001 and absf(n16f.fort_fuerza - 0.50) < 0.001,
		"En el nivel 16: +40 %%, con Mas fuerza +50 %% (%.2f y %.2f)" % [n16.fort_fuerza, n16f.fort_fuerza])

	if not await _abrir("prueba_arbol_fortaleza", 1):
		_fin()
		return
	if combat._aliados.size() < 3:
		print("  (hacen falta tres de los tuyos: no se comprueba en la pelea)")
		_fin()
		return
	var cerca: Combatant = combat._aliados[1]
	var lejos: Combatant = combat._aliados[2]
	var desde: Vector2 = centro + Vector2(-100, 0)
	_colocar(quien, desde)
	_colocar(cerca, desde + Vector2(35, 0))
	_colocar(lejos, desde + Vector2(0, 220))
	_colocar(enes[0], desde + Vector2(300, 0))
	await _esperar(3)
	var f = combat.magia.nodos_magia.fortaleza
	combat._player = quien

	# --- A QUIEN Y CON CUANTO ---
	await _lanzar(base, desde)
	_ver(quien.has_status(StatusEffects.Id.FORTALEZA) and cerca.has_status(StatusEffects.Id.FORTALEZA)
		and not lejos.has_status(StatusEffects.Id.FORTALEZA), "A ti y al de al lado, no al de lejos")
	_ver(absf(_mult(cerca) - 1.25) < 0.001, "Con +25 %% (x%.3f)" % _mult(cerca))
	var fuerte: SpellData = _montar(FORT, ["circulo_ancho_a", "mas_fuerza_a"])
	await _lanzar(fuerte, desde)
	_ver(absf(_mult(cerca) - 1.37) < 0.001, "Mas fuerza en el nivel 3: +35 + 2 = +37 %% (x%.3f)" % _mult(cerca))
	await _lanzar(_montar(FORT, ["circulo_ancho_a", "dura_mas_a"]), desde)
	_ver(int(cerca.get_status(StatusEffects.Id.FORTALEZA).turns) == 4, "Dura mas: 4 turnos")
	# SIN MIEDO
	quien.apply_status(StatusEffects.Id.MIEDO)
	await _lanzar(_montar(FORT, ["circulo_ancho_a", "dura_mas_a", "a_distancia", "sin_miedo_a"]), desde)
	_ver(not quien.has_status(StatusEffects.Id.MIEDO) and quien.es_inmune(StatusEffects.Id.MIEDO), "Sin miedo: se lo quita y no le entra")
	# ORACION CORTA (en vez de Furia propia): una frase, la nueva, y -33 % de turnos (con Dura mas, 4 -> 3)
	var corta: SpellData = _montar(FORT, ["circulo_ancho_a", "dura_mas_a", "a_distancia", "oracion_corta_a"])
	_ver(corta.frases.size() == 1 and corta.frases[0] == "Fuerza de los antiguos, colmad nuestros músculos",
		"Oracion corta: una frase, la nueva (%s)" % str(corta.frases))
	await _lanzar(corta, desde)
	_ver(int(cerca.get_status(StatusEffects.Id.FORTALEZA).turns) == 3, "Oracion corta: con Dura mas, 4 -> 3 turnos (%d)" % int(cerca.get_status(StatusEffects.Id.FORTALEZA).turns))
	# AGUANTE
	if cerca.max_energy > 0.0:
		cerca.current_energy = 0.0
		await _lanzar(_montar(FORT, ["circulo_ancho_a", "dura_mas_a", "a_distancia", "aguante_a"]), desde)
		_ver(absf(cerca.current_energy - cerca.max_energy * 0.10) < 0.5, "Aguante: un 10 %% de su energia (%.1f)" % cerca.current_energy)
	# A DISTANCIA: al del sitio, no a ti
	await _lanzar(_montar(FORT, ["circulo_ancho_a", "dura_mas_a", "a_distancia"]), desde + Vector2(0, 220))
	_ver(lejos.has_status(StatusEffects.Id.FORTALEZA) and not quien.has_status(StatusEffects.Id.FORTALEZA),
		"A distancia: al de alrededor del sitio, no a ti")

	# --- EL CAMPO ---
	var campo: SpellData = _montar(FORT, ["campo_de_fuerza", "aguante_b"])
	await _lanzar(campo, desde)
	var hay_campo: bool = t._charcos.values().any(func(ch): return String((ch as Dictionary).get("grande", "")) == "campo_fuerza")
	_ver(hay_campo and cerca.has_status(StatusEffects.Id.FORTALEZA), "Campo de fuerza: se queda en el suelo y el de dentro la tiene")
	if cerca.max_energy > 0.0:
		cerca.current_energy = 0.0
		f.fin_turno(cerca)
		_ver(absf(cerca.current_energy - cerca.max_energy * 0.05) < 0.5, "Aguante del campo: al acabar su turno dentro, un 5 %% (%.1f)" % cerca.current_energy)
	_colocar(cerca, desde + Vector2(0, -200))
	await _esperar(2)
	f.fin_turno(cerca)
	_ver(not cerca.has_status(StatusEffects.Id.FORTALEZA), "Campo de fuerza: si acaba su turno fuera, la pierde")
	_colocar(cerca, desde + Vector2(35, 0))
	await _esperar(2)
	f.empieza_turno(cerca)
	_ver(cerca.has_status(StatusEffects.Id.FORTALEZA), "Campo de fuerza: al volver y empezar su turno dentro, la recibe")
	_fin()

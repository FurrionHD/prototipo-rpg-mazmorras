# ============================================================
# LO QUE SUBEN POR NIVEL LAS MAGIAS QUE NO HACEN DAÑO (10/12, el jefe: "si subimos demasiado el porcentaje nos pasamos; mas
# como las curas, 1 o 2 %"; "si pon 1 % estara bien"). Mejoras sube dano_base por nivel, y estas no tienen: sin esto, subir
# de nivel solo les subia el mana. Como formula_cura.subir_por_nivel (las curas, +2 % de vida por nivel): un poco SUMADO por
# cada nivel del arbol por encima del 1.
#   LOS FILOS: +1 % al daño de elemento que añaden (imbue_pct).
#   FORTALEZA: +1 % al ataque que da (fort_fuerza).
#   DEBILIDAD: +1 % al ataque que quita la Debil (deb_fuerza); sus PUAS, x1,4 por nivel como las magias de daño.
#   LAS HABILIDADES DE BUFF DE LAS ARMAS (las que no hacen daño): +1 % a su efecto (abajo; memoria buffs-armas-suben-por-nivel).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TFormulaCura = preload("res://scripts/items/magia/formula_cura.gd")
const FILO_POR_NIVEL := 0.01
const FORTALEZA_POR_NIVEL := 0.01   # (10/12) +1 % de ataque por nivel (25 % -> 40 % en el 16)
const DEBILIDAD_POR_NIVEL := 0.01   # (10/12) la Debil quita +1 % de ataque por nivel (-20 % -> -35 % en el 16)


static func subir(copia: Resource, nodos: Array) -> void:
	var extra: float = float(_TFormulaCura.nivel_de(nodos) - 1)
	if extra <= 0.0:
		return
	if copia is AbilityData:
		_subir_habilidad(copia as AbilityData, extra, nodos)
		return
	if not (copia is SpellData):
		return
	if copia.imbue_tipo > 0 and copia.imbue_pct > 0.0:
		copia.imbue_pct += FILO_POR_NIVEL * extra
	if es_fortaleza(copia):
		copia.fort_fuerza += FORTALEZA_POR_NIVEL * extra
	if es_debilidad(copia):
		copia.deb_fuerza += DEBILIDAD_POR_NIVEL * extra
		copia.deb_puas_dano *= pow(1.4, extra)   # las PUAS hacen daño: suben como las magias de daño (Mejoras.PASO_NIVEL)


static func es_debilidad(sp: SpellData) -> bool:
	return sp.tipo == SpellData.TipoEfecto.DEBUFF and not sp.efectos.is_empty() and sp.efectos[0] != null \
		and int(sp.efectos[0].estado) == StatusEffects.Id.DEBIL


static func es_fortaleza(sp: SpellData) -> bool:
	return sp.tipo == SpellData.TipoEfecto.BUFF and not sp.efectos.is_empty() and sp.efectos[0] != null \
		and int(sp.efectos[0].estado) == StatusEffects.Id.FORTALEZA


# LAS HABILIDADES DE BUFF DE LAS ARMAS (10/12, el jefe: "las habilidades de buff de las armas tambien mejoran su porcentaje
# por nivel? porque si no hay que hacerlo"; aprobado: "menos lo de los turnos lo demas si"). Solo las que NO hacen daño
# (las de daño ya suben por el presupuesto). +1 % por nivel:
#   - al estado que dan a los tuyos (o a si mismas) si sube ataque, defensa o velocidad (Grito de aliento, Sed de sangre,
#     Muro de aliados, Cobertura, Voz de mando);
#   - a lo que pega la ESCOLTA (75 %) y al CONTRAATAQUE de las posturas (Postura de rodela 75 %, En guardia 100 %).
# Regla general, no una lista: una habilidad de buff nueva sube sola.
const HABILIDAD_POR_NIVEL := 0.01
const _STATS_BUFF := ["atk_mult", "def_mult", "spd_mult"]


static func _subir_habilidad(ab: AbilityData, extra: float, nodos: Array) -> void:
	if ab.dano_mult > 0.0:
		return
	# Lo que ya pone algun nodo en efectos_mult_de no se toca. (11/12) La Escolta y la contra de las posturas son parte de tu
	# basico: sus nodos les dan un valor fijo y aqui suben el +1 % como las demas (antes x1,4 por nivel: 116 veces el basico).
	var ya: Dictionary = {}
	for n in nodos:
		if n != null:
			for k in (n.cambios as Dictionary):
				ya[String(k)] = true
	var suma: float = HABILIDAD_POR_NIVEL * extra
	ab.por_nivel = suma   # (Provocacion, Muro, Buey y Carne: habilidad_por_nivel.gd)
	var mults: Dictionary = ab.efectos_mult_de.duplicate()   # (la copia comparte el diccionario con la ficha)
	for a in ab.efectos:
		if a == null:
			continue
		var d: Dictionary = StatusEffects.def(int(a.estado))
		if bool(d.get("debuff", false)):
			continue   # (lo que ponen al enemigo, como el Miedo de Sed de sangre, no)
		for k in _STATS_BUFF:
			if float(d.get(k, 1.0)) > 1.0:
				var m: float = float(mults.get(int(a.estado), a.mult))
				if m <= 0.0:
					m = float(d[k])
				mults[int(a.estado)] = m + suma
				break
		if int(a.estado) == StatusEffects.Id.ESCOLTA:
			ab.esc_pct = (ab.esc_pct if ab.esc_pct > 0.0 else float(d.get("seguimiento_pct", 0.0))) + suma
	if not ya.has("efectos_mult_de"):
		ab.efectos_mult_de = mults
	if ab.postura_contraataque:
		ab.contra_mult += suma

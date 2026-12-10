# ============================================================
# LO QUE SUBEN POR NIVEL LAS MAGIAS QUE NO HACEN DAÑO (10/12, el jefe: "si subimos demasiado el porcentaje nos pasamos; mas
# como las curas, 1 o 2 %"; "si pon 1 % estara bien"). Mejoras sube dano_base por nivel, y estas no tienen: sin esto, subir
# de nivel solo les subia el mana. Como formula_cura.subir_por_nivel (las curas, +2 % de vida por nivel): un poco SUMADO por
# cada nivel del arbol por encima del 1.
#   LOS FILOS: +1 % al daño de elemento que añaden (imbue_pct).
#   FORTALEZA: +1 % al ataque que da (fort_fuerza).
#   DEBILIDAD: +1 % al ataque que quita la Debil (deb_fuerza); sus PUAS, x1,4 por nivel como las magias de daño.
# (Fortaleza y Debilidad, al programarlas; luego las habilidades de buff de las armas: memoria buffs-armas-suben-por-nivel.)
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TFormulaCura = preload("res://scripts/items/magia/formula_cura.gd")
const FILO_POR_NIVEL := 0.01
const FORTALEZA_POR_NIVEL := 0.01   # (10/12) +1 % de ataque por nivel (25 % -> 40 % en el 16)
const DEBILIDAD_POR_NIVEL := 0.01   # (10/12) la Debil quita +1 % de ataque por nivel (-20 % -> -35 % en el 16)


static func subir(copia: Resource, nodos: Array) -> void:
	if not (copia is SpellData):
		return
	var extra: float = float(_TFormulaCura.nivel_de(nodos) - 1)
	if extra <= 0.0:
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

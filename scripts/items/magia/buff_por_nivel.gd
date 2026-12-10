# ============================================================
# LO QUE SUBEN POR NIVEL LAS MAGIAS QUE NO HACEN DAÑO (10/12, el jefe: "si subimos demasiado el porcentaje nos pasamos; mas
# como las curas, 1 o 2 %"; "si pon 1 % estara bien"). Mejoras sube dano_base por nivel, y estas no tienen: sin esto, subir
# de nivel solo les subia el mana. Como formula_cura.subir_por_nivel (las curas, +2 % de vida por nivel): un poco SUMADO por
# cada nivel del arbol por encima del 1.
#   LOS FILOS: +1 % al daño de elemento que añaden (imbue_pct).
# (Fortaleza y Debilidad, al programarlas; luego las habilidades de buff de las armas: memoria buffs-armas-suben-por-nivel.)
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TFormulaCura = preload("res://scripts/items/magia/formula_cura.gd")
const FILO_POR_NIVEL := 0.01


static func subir(copia: Resource, nodos: Array) -> void:
	if not (copia is SpellData):
		return
	var extra: float = float(_TFormulaCura.nivel_de(nodos) - 1)
	if extra <= 0.0:
		return
	if copia.imbue_tipo > 0 and copia.imbue_pct > 0.0:
		copia.imbue_pct += FILO_POR_NIVEL * extra

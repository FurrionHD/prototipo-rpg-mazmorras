# ============================================================
# LA MEDIDA DE LAS CURAS (05/12, memoria arboles-magia-vendaje: "medir la cura del Vendaje / nuestra vida / golpe enemigo,
# pisos 1-36, antes de montar su arbol"). Con SIM_CURAS=1 en el entorno, al empezar cada pelea escribe, por
# cada uno de los tuyos: su vida maxima, lo que le cura el Vendaje de luz (el % de su vida + la parte magica, la de
# StatsMath.resolve_heal) y el golpe de un enemigo de ese piso contra su defensa. No cambia la pelea.
#   SIM_CURAS=1 python tools/simulador.py --pisos-hasta 36 --grupos solo_mago,solo_guerrero --escenarios uno --veces 1 --tanda curas
# ============================================================
extends RefCounted

const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")
const VENDAJE := "res://resources/spells/vendaje_de_luz.tres"


static func medir(piso: int, aliados: Array, enemigos: Array) -> void:
	var sp: SpellData = load(VENDAJE)
	var golpe: float = 0.0
	for e in enemigos:
		golpe = maxf(golpe, float(e.atk()))
	# (06/12) LO CURA EL QUE MAS MAGIA TIENE (el mago del grupo): asi se ve cuanto le cura a cada arquetipo.
	var cura: Combatant = aliados[0]
	for a in aliados:
		if float(a.hab("magia")) > float(cura.hab("magia")):
			cura = a
	for a in aliados:
		var c: Combatant = a
		var magica: float = StatsMath.resolve_heal(cura, sp)
		# (06/12) la formula nueva: % de la magia + el de la Magia del que cura (formula_cura.gd) + la parte en numero
		var pct: float = c.max_hp * (sp.cura_pct + _TFormulaCura.pct_magia(cura))
		var g: float = StatsMath.damage(golpe, c.def_value()) * (1.0 - clampf(c.armor_reduction, 0.0, StatsMath.ARMOR_REDUCTION_MAX))
		print("[cura] piso %d %s nivel %d vida %.1f magia %.1f cura %.1f (pct %.1f + magica %.1f) = %.1f %% de su vida; golpe %.1f = %.1f %%" % [
			piso, c.nombre, int(c.level), c.max_hp, float(c.hab("magia")), pct + magica, pct, magica,
			100.0 * (pct + magica) / maxf(1.0, c.max_hp), g, 100.0 * g / maxf(1.0, c.max_hp)])

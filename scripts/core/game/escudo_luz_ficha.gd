# ============================================================
# EL ESCUDO DE LUZ FUERA DE LA PELEA (Luz restauradora, nodo Escudo de luz; paso 4, 06/12).
# Su decision: el escudo SALE de la pelea y se puede PONER con la Luz en el mapa; dura HASTA QUE SE GASTE (no caduca).
#   - Al cerrar la pelea (o huir) lo que quede de escudo se apunta en la ficha (pj.escudo_luz / escudo_luz_max).
#   - Al abrir la siguiente vuelve al combatiente en la capa del escudo de agua, con su marca (escudo_luz).
#   - Lanzada la Luz en el mapa, lo que sobra de la cura se suma, con el mismo tope que en la pelea.
#   - Se VE en el mapa (halo y alas): viaja en el codigo de la imbuicion (bits), ver escudo_luz_mapa.gd.
# Como la imbuicion, aguanta la sesion pero no el guardado. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const SHIFT := 21            # bits 21-23 del codigo de ImbueVisual (el prismatico es el 20)
const MASCARA := 7 << SHIFT


# Al salir de la pelea: lo que le quede, o nada.
static func guardar(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	if c.escudo_luz and c.is_alive() and c.runa_escudo_agua > 0.0:
		pj.escudo_luz = c.runa_escudo_agua
		pj.escudo_luz_max = maxf(c.runa_escudo_max, c.runa_escudo_agua)
	else:
		pj.escudo_luz = 0.0
		pj.escudo_luz_max = 0.0


# Al entrar en la pelea. Si ya trae un escudo mayor (no deberia: los demas nacen en la pelea), se queda ese.
static func restaurar(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null or pj.escudo_luz <= 0.0 or c.runa_escudo_agua >= pj.escudo_luz:
		return
	c.runa_escudo_agua = pj.escudo_luz
	c.runa_escudo_max = maxf(pj.escudo_luz_max, pj.escudo_luz)
	c.escudo_luz = true
	preload("res://scripts/ui/magia/nodos_mantos.gd").marcar_escudo(c, Elementos.Elemento.LUZ)
	c.runa_agua_rota = false


# La Luz lanzada en el mapa: 'sobra' = lo que pasa de su vida maxima. Misma regla que nodos_luz.escudo (suma, con tope).
static func poner_desde_mapa(spell: SpellData, pj: PersonajeData, max_hp: float, sobra: float) -> void:
	if spell == null or pj == null or spell.cura_escudo_tope <= 0.0 or sobra <= 0.0:
		return
	var tope: float = max_hp * spell.cura_escudo_tope
	var nuevo: float = minf(pj.escudo_luz + sobra, tope)
	if nuevo <= pj.escudo_luz + 0.01:
		return
	pj.escudo_luz = nuevo
	pj.escudo_luz_max = tope
	print("[apoyo] a %s le sobra luz: escudo de %.0f (tope %.0f)" % [pj.nombre, nuevo, tope])


# Sus bits en el codigo de ImbueVisual: 0 = sin escudo, 1..7 = cuanto le queda (en septimos del tope).
static func bits(pj: PersonajeData) -> int:
	if pj == null or pj.escudo_luz <= 0.0:
		return 0
	var n: int = clampi(ceili(pj.escudo_luz / maxf(pj.escudo_luz_max, 0.001) * 7.0), 1, 7)
	return n << SHIFT


static func nivel(cod: int) -> int:
	return (cod & MASCARA) >> SHIFT


static func sin_escudo(cod: int) -> int:
	return cod & ~MASCARA

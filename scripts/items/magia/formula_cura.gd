# ============================================================
# LA FORMULA DE LAS CURAS (06/12, el jefe). Lo que cura una magia de cura a alguien es:
#   vida max del curado x (% base de la magia + 2 % por cada nivel de la magia + hasta un 15 % por la Magia del que la lanza)
#   + la parte en numero (StatsMath.resolve_heal), que sube al ritmo de nuestra vida y no x10 por nivel.
# Asi subirle el nivel a la cura se nota, invertir en Magia se nota, y al tanque le sirve porque el % va con SU vida.
# La de area (Luz restauradora) usa lo mismo: SpellData.cura_de reparte TODO entre los que alcanza.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const PCT_POR_NIVEL := 0.02    # cada nivel de la magia por encima del 1: +2 % de la vida del curado
const PCT_MAGIA_MAX := 0.15    # con la Magia a tope de su nivel (999): +15 % de la vida del curado
const MAGIA_TOPE := 999.0


# EL NIVEL DE LA MAGIA montada: el mas alto de los nodos que lleva (sin nodos, el 1).
static func nivel_de(nodos: Array) -> int:
	var nv: int = 1
	for n in nodos:
		if n != null:
			nv = maxi(nv, int(n.nivel_min))
	return nv


# Al montar una CURA con sus nodos: su % base sube un 2 % por cada nivel por encima del 1 (lo llama Mejoras).
static func subir_por_nivel(copia: Resource, nodos: Array) -> void:
	if not (copia is SpellData) or copia.tipo != SpellData.TipoEfecto.CURACION:
		return
	copia.cura_pct += PCT_POR_NIVEL * float(nivel_de(nodos) - 1)


# EL % QUE DA LA MAGIA del que lanza la cura: hasta un 15 % de la vida del curado, segun su Magia (0-999).
static func pct_magia(lanzador) -> float:
	if lanzador == null:
		return 0.0
	return PCT_MAGIA_MAX * clampf(float(lanzador.hab("magia")) / MAGIA_TOPE, 0.0, 1.0)


# LA PARTE EN NUMERO, SUAVIZADA (06/12): la de StatsMath.resolve_heal subia ~x10 por nivel y nuestra vida ~x3 (medido en el
# simulador: el mago curaba el 69 % de su vida en el piso 1 y el 1300 % en el 36). Por encima de lo de un mago del piso 1
# (MULT_REF: su Magia, su baston y su base juntos) cuenta solo la RAIZ: asi sube al ritmo de la vida. Por debajo, igual.
const MULT_REF := 2.5
const SUAVIZADO := 0.5


static func suavizar(mult: float) -> float:
	if mult <= MULT_REF:
		return mult
	return MULT_REF * pow(mult / MULT_REF, SUAVIZADO)


# La frase de los textos de la magia: de donde sale el % de la Magia (sin numeros a mano).
static func frase_magia() -> String:
	return "más hasta un %d %% según la Magia del que la lanza" % roundi(PCT_MAGIA_MAX * 100.0)

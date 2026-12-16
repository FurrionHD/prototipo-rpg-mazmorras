# ============================================================
#  municion_taller.gd
#  FABRICAR MUNICION en el carpintero (16/12/2026, el jefe): la flecha NO tiene estado; el estado solo cuenta en el
#  lingote, por las unidades que da (dañado 1, normal 2, intacto 3, puro 4). Cada TANDA gasta Forge.LINGOTE_UDS_POR_TANDA
#  unidades y 1 tablon. Se pueden mezclar estados, como en la forja.
#    - Lo que SOBRA vuelve siempre, con el estado de sus unidades (1 = dañado, 2 = normal).
#    - La CARPINTERIA puede salvar un lingote por tanda, con SU estado (el peor de los que queden gastados). Entonces no
#      vuelve ademas el sobrante: seria ganar material.
#  Lo llama materiales_taller.fabricar_municion (y por ahi la sala).
# ============================================================
extends RefCounted

const ORDEN := [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.INTACTO,
	MaterialItem.Calidad.PURO]   # de peor a mejor


# La seleccion {calidad: cuantos} sin nada raro: calidades de verdad, cantidades positivas y lo que hay en casa.
static func limpiar(lingote: MaterialData, sel: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for cal in ORDEN:
		var n: int = mini(int(sel.get(cal, 0)), Game.mejora.items_calidad_en_hogar(lingote, int(cal)))
		if n > 0:
			out[int(cal)] = n
	return out


# Las tandas que salen de esta seleccion, contando los tablones que hay.
static func tandas_de(lingote: MaterialData, sel: Dictionary) -> int:
	return mini(Game.forja.uds_seleccion(sel) / Forge.LINGOTE_UDS_POR_TANDA,
		Game.materiales_taller.tablones_para_municion(lingote) / Forge.TABLON_POR_TANDA)


# Las unidades que sobran, como piezas: [calidad, ...]
static func piezas_de_sobra(uds: int) -> Array:
	match uds:
		0: return []
		1: return [MaterialItem.Calidad.DANADO]
		2: return [MaterialItem.Calidad.NORMAL]
		_: return [MaterialItem.Calidad.INTACTO] + piezas_de_sobra(uds - 3)


# Hace todas las tandas que de la seleccion. Devuelve cuantas ha hecho. 'prob' < 0 = la de la Carpinteria (las pruebas la fijan).
static func fabricar(lingote: MaterialData, sel_pedida: Dictionary, arma: int, prob: float = -1.0) -> int:
	var mt = Game.materiales_taller
	var destino: MunicionData = mt.municion_de(lingote, arma)
	if destino == null:
		return 0
	var sel: Dictionary = limpiar(lingote, sel_pedida)
	var n: int = tandas_de(lingote, sel)
	if n <= 0:
		return 0
	var necesita: int = n * Forge.LINGOTE_UDS_POR_TANDA
	var gasto: Dictionary = Game.forja.recortar_seleccion(sel, necesita)
	var sobra: int = Game.forja.uds_seleccion(gasto) - necesita
	for cal in gasto:
		mt._consumir_items_calidad(lingote, int(cal), int(gasto[cal]))
	if prob < 0.0:
		prob = Forge.prob_subir_calidad(mt.carpinteria_activa())
	var quedan: Dictionary = gasto.duplicate()
	var salvados: int = 0
	for _k in n:
		mt._gastar_tablon_municion(lingote)
		Game.carpinteria_exp += Game.desarrollos._puntos_oficio("carpinteria", lingote.tier)
		if randf() < prob:
			for cal in ORDEN:
				if int(quedan.get(cal, 0)) > 0:
					quedan[cal] = int(quedan[cal]) - 1
					Game.baul.anadir_de(lingote, int(cal))
					salvados += 1
					break
	if salvados == 0:
		for cal in piezas_de_sobra(sobra):
			Game.baul.anadir_de(lingote, int(cal))
	var salen: int = n * int(Forge.MUNICION_POR_TANDA.get(arma, 10))
	Game.baul.anadir_de(destino, MaterialItem.Calidad.NORMAL, salen)
	mt.descubrir(destino)
	print("[carpintero] %d tanda(s) con %s de %s -> %d x %s (%d lingote(s) salvados, sobran %d uds)" % [
		n, str(gasto), lingote.nombre, salen, destino.nombre, salvados, 0 if salvados > 0 else sobra])
	return n

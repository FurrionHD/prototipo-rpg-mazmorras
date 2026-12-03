# ============================================================
# FORJAR armas, armaduras, mochilas y herramientas
# ============================================================
extends Node


# --- FORJAR ---
# Unidades que aporta una seleccion {calidad: cantidad}: dice si LLEGAS al coste.
func uds_seleccion(dict: Dictionary) -> int:
	return Game.mejora._uds_de_seleccion(dict)

# Score de calidad MEDIO de lo que metes (ponderado por unidades). Es lo que tira la rareza:
# 0 = todo dañado, 0.5 = normal, 1 = intacto, 1.5 = lingote PURO. Al forjar SI se mezclan
# calidades (a diferencia de fundir): meter un puro entre normales sube la media.
func score_seleccion(dicts: Array) -> float:
	var suma: float = 0.0
	var uds: float = 0.0
	for d in dicts:
		for cal in d:
			var u: float = float(Game.mejora._uds_calidad(int(cal)) * int(d[cal]))
			suma += Game.botica._score_calidad(int(cal)) * u
			uds += u
	return 0.0 if uds <= 0.0 else suma / uds

# El score con el que se va a tirar DE VERDAD: la calidad media de lo que se GASTA (de todos los
# ingredientes) + lo que aporta tu Herreria + lo que aporta el METAL (el acero ya viene medio
# hecho). La UI pinta ESTE, no el otro: lo que ves es lo que se tira. `selecciones` va en paralelo
# a ingredientes_forja(base, metal).
# ¿Esta pieza es un arma MAGICA (baston/varita)? Mismo criterio que Forge.coste (MIX_ARMA_MAGICA).
# Las forja el CARPINTERO con su habilidad Carpinteria, no el herrero con Herreria.
func _es_arma_magica(base: Resource) -> bool:
	return base is WandData or (base is WeaponData and (base as WeaponData).es_magica)

# ¿La forja el CARPINTERO? Las magicas y las de distancia (arco y ballesta: son de madera).
func es_de_carpintero(base: Resource) -> bool:
	return Forge.es_de_carpintero(base)

# El FACTOR de oficio que empuja la rareza/devolucion al forjar ESTA pieza: Carpinteria si la hace el
# carpintero, Herreria en el resto. Asi el mismo forjar() sirve para el herrero y el carpintero.
func _oficio_forja_activo(base: Resource) -> float:
	if es_de_carpintero(base):
		return Game.materiales_taller.carpinteria_activa()
	return Game.materiales_taller.peleteria_activa() if es_armadura_cosida(base) else Game.materiales_taller.herreria_activa()

# LA ARMADURA DE CUERO se cose en la PELETERIA y la empuja la Peleteria, no la Herreria (decision del
# usuario, 16/09/2026): no se golpea metal, se cose piel. Lleva hebillas en vez de chapa (Forge.coste).
# La de TELA (08/10/2026) igual: se cose en la peleteria, con hebillas y tela.
func es_armadura_cosida(base: Resource) -> bool:
	return base is ArmorData and int((base as ArmorData).tipo) in [ArmorData.Tipo.CUERO, ArmorData.Tipo.TELA]

func es_armadura_tela(base: Resource) -> bool:
	return base is ArmorData and int((base as ArmorData).tipo) == ArmorData.Tipo.TELA

func score_forja(base: Resource, metal: MaterialData, selecciones: Array) -> float:
	return Forge.score_final(score_material_forja(base, metal, selecciones),
		Forge.bonus_herreria(_oficio_forja_activo(base)), Forge.bonus_metal(metal))


# El score SOLO del material que se va a gastar (sin oficio ni metal), 0..1.5. Lo pinta el menu:
# hay que sacarlo de aqui y no restandoselo al score final, porque score_final ya no es una suma
# (el metal se capa en el techo del recolectado).
func score_material_forja(base: Resource, metal: MaterialData, selecciones: Array) -> float:
	var ings: Array = Game.materiales_taller.ingredientes_forja(base, metal)
	var recortadas: Array = []
	for i in mini(ings.size(), selecciones.size()):
		recortadas.append(recortar_seleccion(selecciones[i], int(ings[i]["uds"])))
	return score_seleccion(recortadas)


# Lo que se va a GASTAR de verdad de una seleccion que cubre `necesita` unidades. Si te pasas,
# el sobrante NO se quema: se devuelve al baul. Lo que se descarta es lo PEOR que hayas metido
# (mientras el resto siga cubriendo el coste), asi que pasarse nunca te perjudica: te quedas el
# material bueno Y forjas con la mejor media de calidad posible.
func recortar_seleccion(sel: Dictionary, necesita: int) -> Dictionary:
	var out: Dictionary = sel.duplicate()
	var uds: int = Game.mejora._uds_de_seleccion(out)
	# De peor a mejor: dañado, normal, intacto, puro.
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]:
		var n: int = int(out.get(cal, 0))
		var u: int = Game.mejora._uds_calidad(int(cal))
		while n > 0 and uds - u >= necesita:
			n -= 1
			uds -= u
		if n <= 0:
			out.erase(cal)
		else:
			out[cal] = n
	return out


# Parte lo que se va a gastar (Array paralelo a los ingredientes, {calidad: cantidad} con el TOTAL
# de la tanda) en `n` LOTES, uno por pieza, para saber CON QUE CALIDAD sale cada una. Cada lote se
# llena de mejor a peor tirando de un fondo comun, asi que las PRIMERAS piezas se llevan lo bueno.
#
# Existe porque la calidad se resolvia como una media de todo lo que metias: con intactos para 3
# armaduras y mezcla para otras 4, las 7 salian con la media aguada y las 3 buenas pagaban el
# material malo de las otras. Repartiendo en lotes, cada pieza tira con SU material.
#
# Reparte UNIDADES, no piezas de material: un tablon intacto son 3 unidades y un mango cuesta 1, asi
# que ese tablon da para tres mangos. Repartiendo piezas enteras, la primera se quedaba el tablon
# entero y las otras dos salian sin madera ninguna.
#
# Los lotes son SOLO para la calidad: lo que se consume del baul sigue saliendo del total
# (recortar_seleccion / gasto_crafteo), como siempre.
# `uds_por_ingrediente` va en paralelo (lo que cuesta UNA pieza de cada ingrediente).
func lotes_de_seleccion(seleccion: Array, uds_por_ingrediente: Array, n: int) -> Array:
	var lotes: Array = []
	if n <= 0:
		return lotes
	# Fondo comun en UNIDADES, del que van tirando las piezas una detras de otra.
	var fondo: Array = []
	for d in seleccion:
		var uds_cal: Dictionary = {}
		for cal in (d as Dictionary):
			uds_cal[cal] = int(d[cal]) * Game.mejora._uds_calidad(int(cal))
		fondo.append(uds_cal)
	for _k in range(n):
		var lote: Array = []
		for i in fondo.size():
			var necesita: int = int(uds_por_ingrediente[i]) if i < uds_por_ingrediente.size() else 0
			lote.append(_coger_del_fondo(fondo[i], necesita))
		lotes.append(lote)
	return lotes


# Saca del `fondo` (que se MODIFICA) `necesita` unidades, de mejor a peor. Los dos van en UNIDADES:
# {calidad: unidades}.
func _coger_del_fondo(fondo: Dictionary, necesita: int) -> Dictionary:
	var out: Dictionary = {}
	var restante: int = necesita
	for cal in Game.botica.CAL_MEJOR_A_PEOR:
		if restante <= 0:
			break
		var hay: int = int(fondo.get(cal, 0))
		if hay <= 0:
			continue
		var usar: int = mini(restante, hay)
		out[cal] = usar
		fondo[cal] = hay - usar
		restante -= usar
	return out


# La calidad media de un lote {calidad: UNIDADES} (o de una lista de ellos, un lote de varios
# ingredientes): 0 = todo dañado, 0.5 = normal, 1 = intacto, 1.5 = puro. Hermana de
# score_seleccion, pero contando unidades ya repartidas en vez de piezas de material.
func score_uds(lote) -> float:
	var suma: float = 0.0
	var uds: float = 0.0
	var dicts: Array = lote if lote is Array else [lote]
	for d in dicts:
		for cal in (d as Dictionary):
			var u: float = float(int(d[cal]))
			suma += Game.botica._score_calidad(int(cal)) * u
			uds += u
	return 0.0 if uds <= 0.0 else suma / uds


# El METAL que pide esta pieza: la CHAPA si es armadura, el LINGOTE si es arma. La UI le pide
# a Game el material concreto en vez de decidirlo ella.
func metal_de_forja(base: Resource, idx: int) -> MaterialData:
	# CONOCIDOS: el indice viene de los botones del menu, y el menu solo pinta los que conoces.
	var lista: Array = Game.materiales_taller.metales_conocidos_de(base)
	if lista.is_empty():
		return null
	return lista[clampi(idx, 0, lista.size() - 1)]


# ¿Cubren estas selecciones el coste de forjar `base`? (y no piden mas de lo que hay en el baul)
# Si algun ingrediente no existe a la altura del metal (material null), esta pieza no se forja:
# es lo que frena la armadura T2/T3 (no hay cuero que no sea el de rata). Ver ingredientes_forja.
func forja_valida(base: Resource, metal: MaterialData, selecciones: Array) -> bool:
	if base == null or metal == null:
		return false
	var ings: Array = Game.materiales_taller.ingredientes_forja(base, metal)
	if selecciones.size() != ings.size():
		return false
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		if mat == null:
			return false
		if not _sel_disponible(mat, selecciones[i]):
			return false
		if uds_seleccion(selecciones[i]) < int(ings[i]["uds"]):
			return false
	return true

# ¿Tienes en el baul lo que dice la seleccion? (la UI ya lo acota, pero la math no se fia)
func _sel_disponible(mat: MaterialData, dict: Dictionary) -> bool:
	for cal in dict:
		if int(dict[cal]) > Game.mejora.items_calidad_en_hogar(mat, int(cal)):
			return false
	return true


# ¿Para CUANTAS piezas llega esta seleccion? Hermana de pociones_de_seleccion: el minimo, por
# ingrediente, de (unidades elegidas / unidades que cuesta una pieza). Es el tope de la tanda.
func piezas_de_seleccion_forja(base: Resource, metal: MaterialData, selecciones: Array) -> int:
	if base == null or metal == null:
		return 0
	var ings: Array = Game.materiales_taller.ingredientes_forja(base, metal)
	if ings.is_empty() or selecciones.size() != ings.size():
		return 0
	var n: int = -1
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		if mat == null or not _sel_disponible(mat, selecciones[i]):
			return 0
		var uds: int = int(ings[i]["uds"])
		if uds <= 0:
			continue
		var cabe: int = uds_seleccion(selecciones[i]) / uds
		n = cabe if n < 0 else mini(n, cabe)
	return maxi(0, n)


# FORJA una pieza: el METAL (lingote si es arma, chapa si es armadura) fija el tier, y la
# calidad media de lo que metes (mas tu Herreria) tira la rareza. Solo se gasta lo NECESARIO:
# si te pasas de unidades, el sobrante se queda en el baul (ver recortar_seleccion). Devuelve
# el item nuevo, ya en el baul; null si la seleccion no llega.
func forjar(base: Resource, metal: MaterialData, selecciones: Array) -> Resource:
	var items: Array = forjar_tanda(base, metal, selecciones, 1)
	return null if items.is_empty() else items[0] as Resource


# FORJA hasta `n` piezas de una tacada. Cada una tira SU rareza con SU lote de material (ver
# lotes_de_seleccion): con material para 3 piezas buenas y 4 mezcladas salen 3 buenas y 4 mezcladas,
# no 7 medianias. Devuelve los items creados, ya en el baul (vacio si la seleccion no llega ni a una).
func forjar_tanda(base: Resource, metal: MaterialData, selecciones: Array, n: int) -> Array:
	var piezas: int = mini(maxi(0, n), piezas_de_seleccion_forja(base, metal, selecciones))
	if piezas < 1:
		return []
	var ings: Array = Game.materiales_taller.ingredientes_forja(base, metal)
	var uds_pieza: Array = []
	var nombres: PackedStringArray = []
	for ing in ings:
		uds_pieza.append(int(ing["uds"]))
		nombres.append((ing["material"] as MaterialData).nombre)
	var tier: int = Forge.tier_de_metal(metal)
	# La HERRERIA hace dos cosas: empuja la rareza (ya va dentro de score_forja) y tira por
	# devolverte material de cada ingrediente.
	var prob_dev: float = Forge.prob_devolver_forja(_oficio_forja_activo(base))
	# Lo que se GASTA de verdad, por ingrediente: el total de la tanda recortado a lo justo, igual
	# que cuando se forjaba de una en una. Los lotes de abajo solo reparten CALIDAD, no consumo.
	var gastos: Array = []
	for i in ings.size():
		gastos.append(recortar_seleccion(selecciones[i], int(ings[i]["uds"]) * piezas))
	var herr: float = Forge.bonus_herreria(_oficio_forja_activo(base))
	var bono_metal: float = Forge.bonus_metal(metal)
	var out: Array = []
	var devueltos: int = 0
	var rarezas: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds_pieza, piezas):
		# La rareza de ESTA pieza, con la calidad de las unidades que le han tocado.
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), herr, bono_metal))
		out.append(Game.crear_item(base, tier, rareza, {}))
		rarezas.append(Upgrades.rareza_nombre(rareza))
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		var gasto: Dictionary = gastos[i]
		Game.botica._consumir_seleccion_material(mat, gasto)
		# Aprovechamiento: lo que sobra del ultimo trozo puede volver al baul (ver Forge).
		_tirar_devolucion(mat, gasto, int(ings[i]["uds"]) * piezas)
		# Y encima, la Herreria puede rescatar una pieza entera de lo que se ha gastado, POR pieza
		# forjada. Se devuelve la PEOR de las calidades que metiste: el recorte ya guardo las buenas.
		var peor: int = _peor_calidad_de(gasto)
		if peor >= 0:
			for _p in range(piezas):
				if randf() < prob_dev:
					Game.baul.anadir_de(mat, peor)
					devueltos += 1
	# El arma magica entrena CARPINTERIA; el resto, Herreria (misma tirada, distinto oficio). Los
	# puntos van POR PIEZA: forjar tres de golpe entrena como forjarlas de una en una.
	if es_armadura_cosida(base):
		Game.peleteria_exp += Game.desarrollos._puntos_oficio("peleteria", tier) * float(piezas)
		print("[peletero] Coses %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Peleteria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(Game.peleteria_exp, 0.1)])
	elif es_de_carpintero(base):
		Game.carpinteria_exp += Game.desarrollos._puntos_oficio("carpinteria", tier) * float(piezas)
		print("[carpintero] Forjas %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Carpinteria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(Game.carpinteria_exp, 0.1)])
	else:
		Game.herreria_exp += Game.desarrollos._puntos_oficio("herreria", tier) * float(piezas)
		print("[herrero] Forjas %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Herreria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(Game.herreria_exp, 0.1)])
	return out


# La PEOR calidad de una seleccion {calidad: cantidad}, o -1 si esta vacia. Mismo orden que usa
# recortar_seleccion (dañado < normal < intacto < puro): el enum no vale para comparar.
func _peor_calidad_de(dict: Dictionary) -> int:
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]:
		if int(dict.get(cal, 0)) > 0:
			return int(cal)
	return -1


# Tira por devolver al baul UNA pieza del material, segun las unidades que hayan SOBRADO del
# gasto (un lingote intacto vale 3 uds; si la pieza pedia 4, gastas 2 lingotes = 6 y sobran 2).
# Devuelve la PEOR calidad de las que gastaste: el recorte ya te guardo las buenas.
# Lo que SOBRA del recorte (unidades gastadas de mas, por meter piezas indivisibles) vuelve al
# baul como material DAÑADO, sin tirada: 1 unidad sobrante = 1 dañado. Antes era una PROBABILIDAD
# de recuperar una pieza; ahora es deterministico y no se desperdicia nada. El dañado (1 ud) es la
# "chatarra" del recorte: te lo devuelven, pero como material de descarte, no de primera.
func _tirar_devolucion(mat: MaterialData, gasto: Dictionary, necesita: int) -> void:
	var sobra: int = Game.mejora._uds_de_seleccion(gasto) - necesita
	if mat == null or sobra <= 0:
		return
	Game.baul.anadir_de(mat, MaterialItem.Calidad.DANADO, sobra)
	print("[recorte] Sobran %d uds de %s: vuelven como %d dañado(s)" % [sobra, mat.nombre, sobra])


# --- FABRICAR una MOCHILA (peletero) ---
# Misma idea que la forja, pero con las piezas de la mochila: las HEBILLAS ponen el metal (y con
# el, el TIER) y las CORREAS + el CUERO CURTIDO ponen la tela. La RAREZA se tira con la calidad
# media de todo lo que metes (mas la Peleteria, cuando exista): es lo unico que diferencia una
# mochila de otra, asi que aqui la tirada importa mas que en ningun sitio.
const MOCHILA_BASE := "res://resources/backpacks/mochila_basica.tres"

func mochila_base() -> BackpackData:
	return load(MOCHILA_BASE) as BackpackData

func score_mochila(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> float:
	return Forge.score_final(score_seleccion([sel_heb, sel_cor, sel_cue]),
		Forge.bonus_herreria(Game.materiales_taller.peleteria_activa()), Forge.bonus_metal(hebillas))

# La CORREA y el CUERO que pide una mochila salen del TIER de sus hebillas: la cadena entera de una
# mochila T2 es de T2. Devuelven null si a ese tier todavia no le existe la pieza, y entonces esa
# mochila no se puede coser (mismo freno que la armadura sin cuero a la altura del metal).
func correa_de_mochila(hebillas: MaterialData) -> MaterialData:
	return Game.materiales_taller.correa_de_tier(Forge.tier_de_metal(hebillas))

func cuero_de_mochila(hebillas: MaterialData) -> MaterialData:
	return Game.materiales_taller.cuero_de_tier(Forge.tier_de_metal(hebillas))


func mochila_valida(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> bool:
	if hebillas == null:
		return false
	var cor: MaterialData = correa_de_mochila(hebillas)
	var cue: MaterialData = cuero_de_mochila(hebillas)
	if cor == null or cue == null:
		return false   # a ese tier aun no le existe su correa (o su curtido)
	if not _sel_disponible(hebillas, sel_heb) or not _sel_disponible(cor, sel_cor) \
			or not _sel_disponible(cue, sel_cue):
		return false
	return uds_seleccion(sel_heb) >= int(Game.mejora.MOCHILA_COSTE["hebillas"]) \
		and uds_seleccion(sel_cor) >= int(Game.mejora.MOCHILA_COSTE["correa"]) \
		and uds_seleccion(sel_cue) >= int(Game.mejora.MOCHILA_COSTE["cuero"])

func fabricar_mochila(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> Resource:
	var out: Array = fabricar_mochila_tanda(hebillas, sel_heb, sel_cor, sel_cue, 1)
	return null if out.is_empty() else out[0] as Resource


# ¿Para CUANTAS piezas llegan estas selecciones en una receta de coste FIJO (mochila, herramienta)?
# Hermana de piezas_de_seleccion_forja, pero con los materiales y el coste dados a mano: estas dos
# recetas no salen de Forge.coste (ver HERRAMIENTA_COSTE / MOCHILA_COSTE).
func piezas_de_coste(mats: Array, selecciones: Array, uds: Array) -> int:
	var n: int = -1
	for i in mats.size():
		var mat: MaterialData = mats[i]
		if mat == null or not _sel_disponible(mat, selecciones[i]):
			return 0
		var cuesta: int = int(uds[i])
		if cuesta <= 0:
			continue
		var cabe: int = uds_seleccion(selecciones[i]) / cuesta
		n = cabe if n < 0 else mini(n, cabe)
	return maxi(0, n)


# COSE hasta `n` mochilas de una tacada. Como forjar_tanda: el consumo sale del total recortado y
# cada mochila tira SU rareza con el lote de calidad que le toca (ver lotes_de_seleccion).
func fabricar_mochila_tanda(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary,
		sel_cue: Dictionary, n: int) -> Array:
	if hebillas == null:
		return []
	var cor: MaterialData = correa_de_mochila(hebillas)
	var cue: MaterialData = cuero_de_mochila(hebillas)
	if cor == null or cue == null:
		return []   # a ese tier aun no le existe su correa (o su curtido)
	var mats: Array = [hebillas, cor, cue]
	var sels: Array = [sel_heb, sel_cor, sel_cue]
	var uds: Array = [int(Game.mejora.MOCHILA_COSTE["hebillas"]), int(Game.mejora.MOCHILA_COSTE["correa"]),
		int(Game.mejora.MOCHILA_COSTE["cuero"])]
	var piezas: int = mini(maxi(0, n), piezas_de_coste(mats, sels, uds))
	if piezas < 1:
		return []
	var tier: int = Forge.tier_de_metal(hebillas)
	var bono: float = Forge.bonus_herreria(Game.materiales_taller.peleteria_activa())
	var bono_metal: float = Forge.bonus_metal(hebillas)
	var gastos: Array = []
	for i in mats.size():
		gastos.append(recortar_seleccion(sels[i], int(uds[i]) * piezas))
	var out: Array = []
	var rarezas: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds, piezas):
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), bono, bono_metal))
		out.append(Game.crear_item(mochila_base(), tier, rareza, {}))
		rarezas.append(Upgrades.rareza_nombre(rareza))
	for i in mats.size():
		Game.botica._consumir_seleccion_material(mats[i], gastos[i])
		_tirar_devolucion(mats[i], gastos[i], int(uds[i]) * piezas)
	Game.peleteria_exp += Game.desarrollos._puntos_oficio("peleteria", tier) * float(piezas)
	print("[peletero] Coses %d mochila(s) con %s -> T%d %s.  Peleteria %s" % [
		piezas, hebillas.nombre, tier, ", ".join(rarezas), snappedf(Game.peleteria_exp, 0.1)])
	return out


# --- FORJAR una HERRAMIENTA (herrero) ---
# Hermana de la mochila: coste FIJO escrito aqui y no derivado de Forge.coste, que deduce la receta
# de la CLASE y a una herramienta la tomaria por un arma (le pediria cuero y le sacaria la receta de
# un valor_base de 40).
#
# LA EXCEPCION DEL SUB-TIER. Es lo unico del juego que se fabrica con la banda honda del metal
# (cobre veteado / profundo, ver lingotes_herramienta): en armas y armaduras el sub-tier solo sirve
# para gatear mejoras. Aqui la banda no cambia el TIER —eso lo sigue poniendo el metal— sino cuantos
# golpes te ahorra cada escalon de rareza (Upgrades.TOOL_GOLPES_MENOS). Asi el sub-tier deja de ser
# material muerto que se acumula en el almacen y pasa a decidir algo.
const HERRAMIENTA_BASE := {
	ToolData.Tipo.PICO: "res://resources/tools/pico_basico.tres",
	ToolData.Tipo.HOZ: "res://resources/tools/hoz_basica.tres",
	ToolData.Tipo.HACHA: "res://resources/tools/hacha_basica.tres",
	ToolData.Tipo.CANA: "res://resources/tools/cana_basica.tres",
	ToolData.Tipo.LAMPARA: "res://resources/tools/farolillo_basico.tres",
	ToolData.Tipo.CUCHILLO: "res://resources/tools/cuchillo_basico.tres",
}
const LAMPARA_COSTE := {"metal": 4, "tablon": 2}

# El coste de ESTE tipo de herramienta. La clave sigue llamandose "tablon" para no tocar a los
# ocho sitios que la leen; lo que cambia es QUE material es (ver complemento_de_herramienta).
func coste_herramienta(tipo: int) -> Dictionary:
	return LAMPARA_COSTE if tipo == ToolData.Tipo.LAMPARA else Game.mejora.HERRAMIENTA_COSTE

func herramienta_base(tipo: int) -> ToolData:
	var ruta: String = str(HERRAMIENTA_BASE.get(tipo, ""))
	return load(ruta) as ToolData if ruta != "" else null

# El MANGO va A JUEGO con la cabeza: mismo tier Y MISMA BANDA que el metal. Una herramienta de
# cobre en bruto se monta con tablon comun, una de cobre veteado con tablon de veta y una de cobre
# profundo con tablon anillado. No se elige: lo pide la receta, igual que la correa de una mochila
# sale del tier de sus hebillas.
#
# Antes esto devolvia siempre la banda BASE, y era arbitrario: la madera tiene exactamente la misma
# escalera de tres bandas que el metal (comun/veta/anillado, duro/ferreo/petrificado), asi que
# clavarla a la base tiraba a la basura la mitad de la progresion de la carpinteria.
#
# La escalera cuadra 1:1 en los tres tiers, asi que la pareja SIEMPRE existe; si algun dia se mete
# un metal sin su madera, esto devuelve null y herramienta_valida lo corta con un aviso, que es el
# mismo freno que ya tienen la armadura sin cuero y la mochila sin correa.
# LA SEGUNDA PIEZA de la herramienta, que no es la misma para todas:
#   pico / hoz / hacha / caña -> TABLON, y a juego con la cabeza (mismo tier Y misma banda).
#   farolillo                 -> HEBILLAS del mismo tier.
#
# El farolillo no lleva mango: lleva armazon y un asa. Y las hebillas NO tienen sub-tier a
# proposito (ver hebillas_forja), asi que emparejan solo por tier -- lo cual encaja: la banda
# del metal ya decide la potencia de la luz, no hace falta que la pida dos veces.
func complemento_de_herramienta(tipo: int, lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	if tipo == ToolData.Tipo.LAMPARA:
		for h in Game.materiales_taller.hebillas_forja():
			var hd: MaterialData = h as MaterialData
			if hd != null and int(hd.tier) == Forge.tier_de_metal(lingote):
				return hd
		return null
	return tablon_de_herramienta(lingote)


func tablon_de_herramienta(lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	for m in Game.materiales_taller.tablones_forja():
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == Forge.tier_de_metal(lingote) \
				and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# El empujon del metal cuenta AQUI con la veta (bonus_metal_veta): la herramienta es lo unico que se
# fabrica con sub-tier, asi que forjar con cobre profundo tiene que notarse tambien en la tirada, no
# solo en los golpes que ahorra.
func score_herramienta(lingote: MaterialData, sel_met: Dictionary, sel_tab: Dictionary) -> float:
	return Forge.score_final(score_seleccion([sel_met, sel_tab]),
		Forge.bonus_herreria(Game.materiales_taller.herreria_activa()), Forge.bonus_metal_veta(lingote))

func herramienta_valida(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> bool:
	if lingote == null:
		return false
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if tab == null:
		return false   # a ese tier aun no le existe su tablon (o sus hebillas)
	if not _sel_disponible(lingote, sel_met) or not _sel_disponible(tab, sel_tab):
		return false
	var c: Dictionary = coste_herramienta(tipo)
	return uds_seleccion(sel_met) >= int(c["metal"]) \
		and uds_seleccion(sel_tab) >= int(c["tablon"])

func fabricar_herramienta(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> Resource:
	var out: Array = fabricar_herramienta_tanda(tipo, lingote, sel_met, sel_tab, 1)
	return null if out.is_empty() else out[0] as Resource


# ¿Para cuantas herramientas llega lo elegido? (ver piezas_de_coste)
func piezas_de_seleccion_herramienta(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> int:
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if lingote == null or tab == null:
		return 0
	var c: Dictionary = coste_herramienta(tipo)
	return piezas_de_coste([lingote, tab], [sel_met, sel_tab],
		[int(c["metal"]), int(c["tablon"])])


# FORJA hasta `n` herramientas de una tacada. Como forjar_tanda: el consumo sale del total recortado
# y cada una tira SU rareza con el lote de calidad que le toca.
func fabricar_herramienta_tanda(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary, n: int) -> Array:
	var base: ToolData = herramienta_base(tipo)
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if base == null or lingote == null or tab == null:
		return []
	var mats: Array = [lingote, tab]
	var sels: Array = [sel_met, sel_tab]
	var cst: Dictionary = coste_herramienta(tipo)
	var uds: Array = [int(cst["metal"]), int(cst["tablon"])]
	var piezas: int = mini(maxi(0, n), piezas_de_coste(mats, sels, uds))
	if piezas < 1:
		return []
	var tier: int = Forge.tier_de_metal(lingote)
	# La BANDA es el sub-tier del mineral del que salio este lingote (su mejora_min).
	var banda: int = int(lingote.mejora_min)
	var bono: float = Forge.bonus_herreria(Game.materiales_taller.herreria_activa())
	# Aqui SI cuenta la veta, que es lo unico que se fabrica con ella (ver Forge.bonus_metal_veta).
	var bono_metal: float = Forge.bonus_metal_veta(lingote)
	var gastos: Array = []
	for i in mats.size():
		gastos.append(recortar_seleccion(sels[i], int(uds[i]) * piezas))
	var out: Array = []
	var detalle: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds, piezas):
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), bono, bono_metal))
		var t: Resource = Game.crear_item(base, tier, rareza, {}, true, banda)
		# La plantilla es la herramienta DE SERIE ("Hacha desafilada", "pesa mas de lo que corta"), y
		# su nombre y su descripcion describen justo lo contrario de lo que acabas de forjar: sin
		# esto, una prístina de cobre profundo se anunciaba como "Hacha desafilada · T1 Pristino". La
		# copia estrena nombre neutro (el tier, la rareza y la veta ya los pone la ficha) y se queda
		# sin el sabor de la de serie, que sigue siendo suyo.
		t.set("nombre", base.tipo_texto())
		t.set("descripcion", "")
		out.append(t)
		var mods: Dictionary = Game.utiles.tool_mods(t as ToolData)
		detalle.append("%s (afinidad +%.0f, -%d %s)" % [Upgrades.rareza_nombre(rareza),
			float(mods["afinidad"]), int(mods["golpes_menos"]),
			base.unidad_golpes(int(mods["golpes_menos"]))])
	for i in mats.size():
		Game.botica._consumir_seleccion_material(mats[i], gastos[i])
		_tirar_devolucion(mats[i], gastos[i], int(uds[i]) * piezas)
	Game.herreria_exp += Game.desarrollos._puntos_oficio("herreria", tier) * float(piezas)
	print("[herrero] Forjas %d x %s con %s -> T%d (banda %d): %s.  Herreria %s" % [
		piezas, base.tipo_texto().to_lower(), lingote.nombre, tier, banda,
		", ".join(detalle), snappedf(Game.herreria_exp, 0.1)])
	return out

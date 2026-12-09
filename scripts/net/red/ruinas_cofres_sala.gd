# ============================================================
# EL COFRE DE LAS RUINAS: LAS CUENTAS DE LA SALA (fase 6d, 09/12; el jefe: "una tirada de dados como en el wow").
#   - CUANTOS COFRES, por los jugadores que hay en el piso cuando entra el primero (TABLA; mas de 4 = la de 4).
#   - Cada cofre lo abre UNO y se lo lleva todo; cada uno abre como mucho uno por apertura.
#   - Dentro: CRISTALES (4-6) de la categoria del guardian (el que manda la camada de la sala del cofre), normales o
#     intactos, y un BOTIN DE LAS RUINAS DE SU PISO (botin_ruinas_p<1..12>: no se baja del 12): un saco sellado que va
#     en la bolsa (pesa y se pierde al caer) y en el pueblo lo abres tu desde la bolsa (net_ruinas_botin + ui/ruinas_gacha).
#   - LA PIEZA (09/12, el jefe: "de epico a pristino", "segun avanzas de piso"): de su tier, con RAREZA_PROPIA por el
#     puesto del piso en su tier (1o..6o: el 1, el 7 y el 13 son el 1o); en el 5o y el 6o puede salir del TIER SIGUIENTE
#     (SIGUIENTE: su probabilidad y sus rarezas, mas bajas), si existe (hasta el T3, el acero: en el 11 y el 12 sale acero).
# Los numeros, en balance/constantes.csv. Sin class_name: por preload.
# ============================================================
extends RefCounted

const TABLA := {   # jugadores -> [[cofres, prob], ...]
	1: [[1, 1.0]],
	2: [[1, 0.5], [2, 0.5]],
	3: [[1, 0.25], [2, 0.5], [3, 0.25]],
	4: [[2, 0.25], [3, 0.5], [4, 0.25]],
}
const CRISTALES := Vector2i(4, 6)
const INTACTO := 0.5          # de cada cristal: intacto o normal
const PARTE := [0.4, 0.2, 0.4]   # la pieza: arma, secundaria, armadura
const ARMADURAS := ["cuero", "hierro", "hierro_completo", "placas", "tela"]
const PIEZAS := ["botas", "casco", "manos", "pantalones", "pecho"]
const RUTA_BOTIN := "res://resources/materials/botin_ruinas_p%d.tres"
const PISO_MAX_BOTIN := 12   # (09/12) no se baja del 12: la bajada al 13 la tapa el derrumbe (tope_piso)
const TIER_MAX := 3   # el acero: no hay metal T4
# Por el puesto del piso en su tier (1o..6o), % de [epico, legendario, mitico, obra maestra, pristino].
const RAREZA_PROPIA := [
	[55, 28, 12, 4, 1],
	[50, 30, 13, 5, 2],
	[45, 31, 15, 6, 3],
	[40, 32, 17, 7, 4],
	[35, 33, 18, 9, 5],
	[30, 33, 20, 11, 6],
]
# El tier siguiente en el 5o y el 6o: [probabilidad, rareza desde, % de cada rareza desde esa].
const SIGUIENTE := {
	4: [0.25, Upgrades.Rareza.POCO_COMUN, [35, 35, 20, 8, 2]],   # poco comun .. mitico
	5: [0.40, Upgrades.Rareza.RARO, [35, 35, 20, 8, 2]],         # raro .. obra maestra
}


static func cuantos(rng: RandomNumberGenerator, jugadores: int) -> int:
	var t: Array = TABLA[clampi(jugadores, 1, 4)]
	var x: float = rng.randf()
	for par in t:
		x -= float(par[1])
		if x < 0.0:
			return int(par[0])
	return int(t[-1][0])


static func tier_del_piso(p: int) -> int:
	return clampi(1 + (p - 1) / 6, 1, 3)


# La categoria de los cristales: la del guardian [data, mutacion] (si la ruina no se poblo, un mutante del piso).
static func categoria(guardian: Array, suelo) -> int:
	var data: EnemyData = guardian[0] if guardian.size() >= 2 else null
	var mut: StringName = StringName(guardian[1]) if guardian.size() >= 2 and guardian[1] != null else &""
	if data == null and suelo != null and suelo.get("poblacion") != null:
		data = suelo.poblacion.elegir_enemigo()
	if data == null:
		return 1
	return data.categoria_cristal(1.0, true, mut)


# Lo que lleva un cofre: [categoria, normales, intactos, piso del botin].
static func contenido(rng: RandomNumberGenerator, cat: int, piso: int) -> Array:
	var n: int = rng.randi_range(CRISTALES.x, CRISTALES.y)
	var intactos: int = 0
	for _j in n:
		if rng.randf() < INTACTO:
			intactos += 1
	return [maxi(cat, 1), n - intactos, intactos, clampi(piso, 1, PISO_MAX_BOTIN)]


static func botin_de(piso: int) -> MaterialData:
	return load(RUTA_BOTIN % clampi(piso, 1, PISO_MAX_BOTIN)) as MaterialData


# El piso de un saco (por su id: botin_ruinas_p<N>); 0 si no lo es.
static func piso_de(d: MaterialData) -> int:
	if d == null or not String(d.id).begins_with("botin_ruinas_p"):
		return 0
	return int(String(d.id).trim_prefix("botin_ruinas_p"))


# Todas las plantillas que pueden salir de un botin (las mismas para el carrete de la animacion).
static func bases() -> Array:
	var out: Array = [Array(CatalogoEquipo.ARMAS), Array(CatalogoEquipo.SECUNDARIAS), []]
	for a in ARMADURAS:
		for p in PIEZAS:
			out[2].append("res://resources/armor/%s_%s.tres" % [a, p])
	return out


# La pieza de un botin del piso p: [ruta de la plantilla, rareza, tier].
static func pieza(rng: RandomNumberGenerator, piso: int) -> Array:
	var grupos: Array = bases()
	var x: float = rng.randf()
	var g: int = 0 if x < PARTE[0] else (1 if x < PARTE[0] + PARTE[1] else 2)
	var lista: Array = grupos[g]
	var rt: Array = rareza_y_tier(rng, piso)
	return [String(lista[rng.randi_range(0, lista.size() - 1)]), rt[0], rt[1]]


static func rareza_y_tier(rng: RandomNumberGenerator, piso: int) -> Array:
	piso = clampi(piso, 1, PISO_MAX_BOTIN)
	var puesto: int = (piso - 1) % 6
	var tier: int = tier_del_piso(piso)
	if SIGUIENTE.has(puesto) and tier < TIER_MAX and rng.randf() < float(SIGUIENTE[puesto][0]):
		return [int(SIGUIENTE[puesto][1]) + _tirar(rng, SIGUIENTE[puesto][2]), tier + 1]
	return [Upgrades.Rareza.EPICO + _tirar(rng, RAREZA_PROPIA[puesto]), tier]


static func _tirar(rng: RandomNumberGenerator, pesos: Array) -> int:
	var total: float = 0.0
	for w in pesos:
		total += float(w)
	var x: float = rng.randf() * total
	for i in pesos.size():
		x -= float(pesos[i])
		if x < 0.0:
			return i
	return pesos.size() - 1

# ============================================================
# LA COSECHA (hoz) SIN PANTALLA (barrida del servidor, minijuegos, 07/12): como modelo_mineria.gd, a pasos fijos y con la
# semilla de quien manda, para que la sala la REPITA con las pulsaciones del jugador. La pantalla es scripts/ui/harvest.gd.
# Va por el INSTANTE en que pulsas: el marcador baja por el tallo y hay que pulsar en la raya de corte (que cae al azar).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const DT := 1.0 / 120.0
const INICIAL_PULSADO := true   # empieza con la tecla del arranque aun pulsada: hay que soltar y volver a pulsar
const AGITACION := 1.15         # fallar agita la planta: lo que queda va mas rapido
const DESTROZO_ROTO := 5
enum Golpe { FALLO, LIMPIO, SUCIO, SE_PASA }

var material: MaterialData = null
var cortes: int = 3
var nucleo: float = 0.06
var borde: float = 0.13
var vel: float = 0.7
var corte_actual: int = 0
var limpios: int = 0
var destrozo: int = 0
var marker: float = 0.0
var linea: float = 0.5
var acabado: bool = false
var _prev: bool = INICIAL_PULSADO
var _rng := RandomNumberGenerator.new()


# Lo que antes hacia recolectar.start_herboristeria: la Destreza estrecha menos el corte; la hoz y el piso, el resto.
static func params(m: MaterialData, piso: int, h: ToolData) -> Dictionary:
	var R = Game.recolectar
	var tm: Dictionary = Game.utiles.tool_mods(h)
	var d: float = R._reto_recoleccion(R._exigencia_material(m, piso), Game.excelia.stat_consolidado_eff("destreza"),
		R.HERB_DESTREZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = R._reto_recoleccion(R._exigencia_material(m, piso), float(Game.excelia.stat_total("destreza")),
		R.HERB_DESTREZA_FLOOR, float(tm["afinidad"]))
	var nuc: float = clampf(R.HERB_BASE_NUCLEO / d, 0.015, 0.14)
	var v: float = minf(R.HERB_BASE_VEL * clampf(d, R.RECOLECCION_VEL_RETO_MIN, R.RECOLECCION_VEL_RETO_MAX)
		+ 0.05 * float(piso - 1), R.HERB_VEL_MAX)
	var c: int = maxi(2, clampi(2 + floori(d), 2, 8) - int(tm["golpes_menos"]))
	return {"d": d, "d_reto": d_reto, "nucleo": nuc, "borde": nuc * R.HERB_BORDE_MULT, "vel": v, "cortes": c}


# Lo que se cobra (la DESTREZA), en proporcion a los cortes limpios.
static func pagar(prm: Dictionary, progreso: float, logrado: bool) -> void:
	var R = Game.recolectar
	Game.excelia.ganar_recoleccion("destreza", Game.excelia.curva_reto(float(prm["d_reto"]), R.HERB_PIVOTE, R.HERB_SLOPE,
		R.HERB_RETO_MAX), R.GAIN_DESTREZA_PLANTA, R.RETO_MAX, progreso, logrado)


func setup(m: MaterialData, prm: Dictionary, semilla: int) -> void:
	material = m
	cortes = maxi(1, int(prm.get("cortes", 3)))
	nucleo = float(prm.get("nucleo", 0.06))
	borde = float(prm.get("borde", 0.13))
	vel = float(prm.get("vel", 0.7))
	_rng.seed = semilla
	_nuevo_tallo()


func paso(pulsado: bool) -> int:
	if acabado:
		return -1
	var edge: bool = pulsado and not _prev
	_prev = pulsado
	marker += vel * DT
	if marker >= 1.0:
		_fallo()   # ha cruzado entero sin pulsar: el tallo se pierde
		_siguiente()
		return Golpe.SE_PASA
	if not edge:
		return -1
	var dd: float = absf(marker - linea)
	var tipo: int = Golpe.FALLO
	if dd <= nucleo:
		limpios += 1
		tipo = Golpe.LIMPIO
	elif dd <= borde:
		destrozo += 1
		tipo = Golpe.SUCIO
	else:
		_fallo()
	_siguiente()
	return tipo


func _fallo() -> void:
	destrozo += 2
	vel *= AGITACION


func _siguiente() -> void:
	corte_actual += 1
	if destrozo >= DESTROZO_ROTO or corte_actual >= cortes:
		acabado = true
		return
	_nuevo_tallo()


func _nuevo_tallo() -> void:
	marker = 0.0
	linea = _rng.randf_range(0.25, 0.85)   # nunca pegada al borde: siempre da tiempo a reaccionar


func calidad() -> int:
	if destrozo >= DESTROZO_ROTO:
		return MaterialItem.Calidad.ROTO
	if destrozo == 0:
		return MaterialItem.Calidad.INTACTO
	return MaterialItem.Calidad.NORMAL if destrozo <= 2 else MaterialItem.Calidad.DANADO


func progreso_frac() -> float:
	return clampf(float(limpios) / float(maxi(1, cortes)), 0.0, 1.0)

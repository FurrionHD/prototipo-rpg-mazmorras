# ============================================================
# LA LUCHA DE LA PESCA SIN PANTALLA (barrida del servidor, minijuegos, 07/12): como modelo_mineria.gd, a pasos fijos y con la
# semilla de quien manda, para que la sala la REPITA. La pantalla es scripts/ui/fishing.gd. Tu LINEA sube mientras aguantas
# y cae al soltar (con inercia); el PEZ arrastra el tramo verde (tiron -> parada -> tiron, a destinos al azar); con la linea
# dentro del tramo la tension sube, fuera baja: llena, lo sacas; vacia, se escapa. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const DT := 1.0 / 120.0
const INICIAL_PULSADO := false   # arranca al SOLTAR el espacio del tiron
const ROCE := 0.86
const VEL_LINEA_REL := 1.25
const TENSION_INICIAL := 0.45
const PAUSA_MIN := 0.75
const PAUSA_MAX := 1.40
const PAUSA_MINIMA := 0.75       # lo que tienes GARANTIZADO para alcanzarlo, con el peor pez

var material: MaterialData = null
var alto_tramo: float = 0.22
var vel_pez: float = 0.5
var erratico: float = 1.0
var sube: float = 0.42
var baja: float = 0.30
var gravedad: float = 1.5
var empuje: float = 3.1
var y: float = 0.5               # tu linea (0 abajo .. 1 arriba)
var v: float = 0.0
var pez_y: float = 0.5
var pez_destino: float = 0.5
var t_destino: float = 0.0
var tension: float = TENSION_INICIAL
var dentro: bool = false
var acabado: bool = false
var logrado: bool = false
var _rng := RandomNumberGenerator.new()


# Lo que antes hacia recolectar.start_pesca: la Resistencia frente a la especie; la caña y el piso, el resto.
static func params(data: MaterialData, piso: int, c: ToolData) -> Dictionary:
	var R = Game.recolectar
	var tm: Dictionary = Game.utiles.tool_mods(c)
	var d: float = R._reto_recoleccion(R._exigencia_material(data, piso), Game.excelia.stat_consolidado_eff("resistencia"),
		R.PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = R._reto_recoleccion(R._exigencia_material(data, piso), float(Game.excelia.stat_total("resistencia")),
		R.PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))
	return {"d": d, "d_reto": d_reto,
		"tramo": clampf(R.PESCA_BASE_TRAMO / d, R.PESCA_TRAMO_MIN, R.PESCA_TRAMO_MAX),
		"vel": minf(R.PESCA_BASE_VEL * clampf(d, R.RECOLECCION_VEL_RETO_MIN, R.RECOLECCION_VEL_RETO_MAX)
			+ 0.03 * float(piso - 1), R.PESCA_VEL_MAX),
		"erratico": minf(R.PESCA_BASE_ERRATICO * d, R.PESCA_ERRATICO_MAX),
		"sube": maxf(R.PESCA_SUBE_BASE / d, R.PESCA_SUBE_MIN), "baja": minf(R.PESCA_BAJA_BASE * d, R.PESCA_BAJA_MAX)}


# Lo que se cobra (la RESISTENCIA): aunque se escape, en proporcion a la tension que llegaste a hacer.
static func pagar(prm: Dictionary, prog: float, lo_saco: bool) -> void:
	var R = Game.recolectar
	Game.excelia.ganar_recoleccion("resistencia", Game.excelia.curva_reto(float(prm["d_reto"]), R.PESCA_PIVOTE, R.PESCA_SLOPE,
		R.PESCA_RETO_MAX), R.GAIN_RESISTENCIA_PESCA, R.RETO_MAX_FISICO, prog, lo_saco)


func setup(m: MaterialData, prm: Dictionary, semilla: int) -> void:
	material = m
	alto_tramo = float(prm.get("tramo", 0.22))
	vel_pez = float(prm.get("vel", 0.5))
	erratico = float(prm.get("erratico", 1.0))
	sube = float(prm.get("sube", 0.42))
	baja = float(prm.get("baja", 0.30))
	var k: float = -60.0 * log(ROCE)   # rozamiento por segundo: velocidad tope = aceleracion / k
	gravedad = vel_pez * VEL_LINEA_REL * k
	empuje = gravedad * 2.0
	_rng.seed = semilla


func paso(pulsado: bool) -> int:
	if acabado:
		return -1
	# TU LINEA: topes DUROS con la velocidad a cero (rebotar seria un regalo).
	v += (empuje - gravedad if pulsado else -gravedad) * DT
	v *= pow(ROCE, DT * 60.0)
	y += v * DT
	if y <= 0.0:
		y = 0.0
		v = maxf(v, 0.0)
	elif y >= 1.0:
		y = 1.0
		v = minf(v, 0.0)
	# EL PEZ: tiron -> parada -> tiron. En la parada es tu turno.
	var media: float = alto_tramo * 0.5
	if t_destino > 0.0:
		t_destino -= DT
	else:
		pez_y = clampf(move_toward(pez_y, pez_destino, vel_pez * DT), media, 1.0 - media)
		if absf(pez_y - pez_destino) < 0.001:
			t_destino = maxf(PAUSA_MINIMA, _rng.randf_range(PAUSA_MIN, PAUSA_MAX) / maxf(0.3, erratico))
			pez_destino = clampf(_rng.randf(), media, 1.0 - media)
	# LA TENSION
	dentro = absf(pez_y - y) <= media
	tension = clampf(tension + (sube if dentro else -baja) * DT, 0.0, 1.0)
	if tension >= 1.0 or tension <= 0.0:
		acabado = true
		logrado = tension >= 1.0
	return -1


# (la pesca no tiene calidad: o lo sacas o se escapa; las pantallas comunes la piden)
func calidad() -> int:
	return 0 if logrado else MaterialItem.Calidad.ROTO


func progreso_frac() -> float:
	return clampf(tension, 0.0, 1.0)

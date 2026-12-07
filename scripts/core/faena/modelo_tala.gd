# ============================================================
# LA TALA (hacha) SIN PANTALLA (barrida del servidor, minijuegos, 07/12): como modelo_mineria.gd, a pasos fijos, para que la
# sala la REPITA con las pulsaciones del jugador. La pantalla es scripts/ui/talado.gd. No tiene azar: la ventana baja por el
# tronco a su compas y hay que pulsar cuando lo cruza; cada acierto acelera el compas y cada fallo encoge la ventana.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const DT := 1.0 / 120.0
const INICIAL_PULSADO := true
const TRONCO := 0.5
const ASTILLAS_ROTO := 3
const TEMPO_SUBE := 1.08
const VENTANA_ENCOGE := 0.78
const VENTANA_MIN := 0.03
enum Golpe { FALLO, LIMPIO, SE_PASA }

var material: MaterialData = null
var hachazos: int = 4
var ancho: float = 0.20
var vel: float = 0.7
var pos: float = 0.0
var progreso: int = 0
var astillas: int = 0
var acabado: bool = false
var _resuelto: bool = false   # ¿ya has dado (o fallado) el hachazo de esta vuelta?
var _prev: bool = INICIAL_PULSADO


# Lo que antes hacia recolectar.start_talado: la Agilidad ensancha la ventana y frena el tempo; el hacha, ademas, quita hachazos.
static func params(m: MaterialData, piso: int, a: ToolData) -> Dictionary:
	var R = Game.recolectar
	var tm: Dictionary = Game.utiles.tool_mods(a)
	var d: float = R._reto_recoleccion(R._exigencia_material(m, piso), Game.excelia.stat_consolidado_eff("agilidad"),
		R.TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))
	var d_reto: float = R._reto_recoleccion(R._exigencia_material(m, piso), float(Game.excelia.stat_total("agilidad")),
		R.TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))
	var an: float = clampf(R.TALA_BASE_VENTANA / d, 0.05, 0.26)
	var t: float = minf(R.TALA_BASE_TEMPO * clampf(d, R.RECOLECCION_VEL_RETO_MIN, R.RECOLECCION_VEL_RETO_MAX)
		+ 0.05 * float(piso - 1), R.TALA_TEMPO_MAX)
	var h: int = maxi(2, clampi(roundi(R.TALA_HACHAZOS_BASE * d), 2, 9) - int(tm["golpes_menos"]))
	return {"d": d, "d_reto": d_reto, "ancho": an, "vel": t, "hachazos": h}


# Lo que se cobra (la AGILIDAD), segun lo que hiciste aunque el tronco se raje.
static func pagar(prm: Dictionary, prog: float, logrado: bool) -> void:
	var R = Game.recolectar
	Game.excelia.ganar_recoleccion("agilidad", Game.excelia.curva_reto(float(prm["d_reto"]), R.TALA_PIVOTE, R.TALA_SLOPE,
		R.TALA_RETO_MAX), R.GAIN_AGILIDAD_TALA, R.RETO_MAX_FISICO, prog, logrado)


func setup(m: MaterialData, prm: Dictionary, _semilla: int) -> void:
	material = m
	hachazos = maxi(1, int(prm.get("hachazos", 4)))
	ancho = float(prm.get("ancho", 0.2))
	vel = float(prm.get("vel", 0.7))
	_nueva_vuelta()


func paso(pulsado: bool) -> int:
	if acabado:
		return -1
	var edge: bool = pulsado and not _prev
	_prev = pulsado
	pos += vel * DT
	var tipo: int = -1
	if not _resuelto and pos > TRONCO:
		_fallar()   # la ventana ha rebasado el tronco sin pulsar: se te va el compas
		tipo = Golpe.SE_PASA
	if pos >= 1.0:
		_nueva_vuelta()
	if edge and not _resuelto and not acabado:
		if pos <= TRONCO and pos + ancho >= TRONCO:
			_resuelto = true
			progreso += 1
			vel *= TEMPO_SUBE   # le has cogido el ritmo: el compas se acelera
			if progreso >= hachazos:
				acabado = true
			tipo = Golpe.LIMPIO
		else:
			_fallar()
			tipo = Golpe.FALLO
	return tipo


func _fallar() -> void:
	_resuelto = true
	astillas += 1
	ancho = maxf(VENTANA_MIN, ancho * VENTANA_ENCOGE)   # cada astilla encoge la ventana
	if astillas >= ASTILLAS_ROTO:
		acabado = true


func _nueva_vuelta() -> void:
	pos = -ancho   # entra por fuera: la ves venir
	_resuelto = false


func calidad() -> int:
	if astillas >= ASTILLAS_ROTO:
		return MaterialItem.Calidad.ROTO
	if astillas == 0:
		return MaterialItem.Calidad.INTACTO
	return MaterialItem.Calidad.NORMAL if astillas == 1 else MaterialItem.Calidad.DANADO


func progreso_frac() -> float:
	return clampf(float(progreso) / float(maxi(1, hachazos)), 0.0, 1.0)

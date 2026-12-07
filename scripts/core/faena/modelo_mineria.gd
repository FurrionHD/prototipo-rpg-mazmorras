# ============================================================
# LA MINERIA SIN PANTALLA (barrida del servidor, minijuegos, 07/12; memoria barrida-servidor-plan). DECIDIDO POR EL JEFE:
# los minijuegos los REPITE LA SALA: ella da la SEMILLA y los parametros (de su ficha: Fuerza, pico, piso), el jugador juega
# y manda solo sus PULSACIONES (en que paso pulsa y en cual suelta), y la sala corre ESTO MISMO con ellas y saca la calidad.
# Por eso va a PASOS FIJOS (DT) y con su propio azar: mismas pulsaciones + misma semilla = mismo resultado, aqui y alli.
# La pantalla (scripts/ui/mining.gd) solo lo dibuja; la sala lo repite en scripts/core/faena/faena_sala.gd.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const DT := 1.0 / 120.0        # un paso del minijuego (la pantalla mete los que quepan en cada fotograma)
const INICIAL_PULSADO := false # empieza al SOLTAR la tecla del arranque
const GOLPES_MARGEN := 4       # golpes que aguanta la veta por encima de los necesarios
const GRIETAS_ROTO := 3
const MARGEN_FRANJA := 0.12    # cuanto se mueve la franja alrededor de donde la pone la dificultad
enum Golpe { FLOJO, LIMPIO, BRUTO }

var material: MaterialData = null
var golpes_necesarios: int = 3
var opt_ini: float = 0.5       # la franja buena EN ESTE GOLPE (0..1)
var opt_base: float = 0.5
var opt_ancho: float = 0.22
var carga_vel: float = 1.0
var carga: float = 0.0
var cargando: bool = false
var progreso: float = 0.0
var grietas: int = 0
var golpes: int = 0
var acabado: bool = false
var _rng := RandomNumberGenerator.new()


# LO QUE ARMA EL MINIJUEGO (lo calcula quien manda: la sala con su ficha puesta, o este juego sin sala). Lo que antes hacia
# recolectar.start_mineria: la Fuerza ensancha la franja y la baja; el pico y la profundidad cambian carga y golpes.
static func params(m: MaterialData, piso: int, p: ToolData) -> Dictionary:
	var R = Game.recolectar
	var tm: Dictionary = Game.utiles.tool_mods(p)
	var d: float = R._reto_recoleccion(R._exigencia_material(m, piso), Game.excelia.stat_consolidado_eff("fuerza"),
		R.MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = R._reto_recoleccion(R._exigencia_material(m, piso), float(Game.excelia.stat_total("fuerza")),
		R.MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))
	var ancho: float = clampf(R.MINERIA_BASE_VENTANA / d, 0.06, 0.30)
	var ini: float = clampf(0.45 * d, 0.15, 1.0 - ancho - 0.05)
	var vel: float = R.MINERIA_BASE_CARGA * clampf(d, R.RECOLECCION_VEL_RETO_MIN, R.RECOLECCION_VEL_RETO_MAX) \
		+ 0.06 * float(piso - 1)
	vel = clampf(vel, R.MINERIA_CARGA_MIN, R.MINERIA_CARGA_MAX)   # el techo AL FINAL, con el piso ya dentro
	var g: int = maxi(2, clampi(roundi(R.MINERIA_GOLPES_BASE * d), 2, 8) - int(tm["golpes_menos"]))
	return {"d": d, "d_reto": d_reto, "ancho": ancho, "ini": ini, "carga": vel, "golpes": g}


# Lo que se cobra (la FUERZA): se entrena aunque la pieza salga rota, en proporcion a lo que llego a ceder.
static func pagar(prm: Dictionary, prog: float, logrado: bool) -> void:
	var R = Game.recolectar
	Game.excelia.ganar_recoleccion("fuerza", Game.excelia.curva_reto(float(prm["d_reto"]), R.MINERIA_PIVOTE, R.MINERIA_SLOPE,
		R.MINERIA_RETO_MAX), R.GAIN_FUERZA_MINERIA, R.RETO_MAX_FISICO, prog, logrado)


func setup(m: MaterialData, prm: Dictionary, semilla: int) -> void:
	material = m
	golpes_necesarios = maxi(1, int(prm.get("golpes", 3)))
	opt_base = float(prm.get("ini", 0.5))
	opt_ancho = float(prm.get("ancho", 0.22))
	carga_vel = float(prm.get("carga", 1.0))
	_rng.seed = semilla
	_sortear_franja()


# UN PASO con la tecla como este ('pulsado'). Devuelve el golpe que ha dado en este paso (Golpe) o -1.
func paso(pulsado: bool) -> int:
	if acabado:
		return -1
	if pulsado:
		cargando = true
		carga += carga_vel * DT
		if carga >= 1.0:
			carga = 1.0   # cargar hasta reventar es una decision, y se paga: golpe bruto forzado
			return _golpear()
	elif cargando:
		return _golpear()   # has soltado: ahi va el golpe
	return -1


func _golpear() -> int:
	cargando = false
	golpes += 1
	var tipo: int = Golpe.LIMPIO
	if carga < opt_ini:
		tipo = Golpe.FLOJO   # rebota: no avanza
	elif carga <= opt_ini + opt_ancho:
		progreso += 1.0
	else:
		progreso += 1.0
		grietas += 1
		tipo = Golpe.BRUTO
	carga = 0.0
	_sortear_franja()
	if progreso >= float(golpes_necesarios):
		acabado = true   # (va PRIMERO: el golpe que la abre cuenta aunque sea el ultimo)
	elif grietas >= GRIETAS_ROTO or golpes >= golpes_necesarios + GOLPES_MARGEN:
		grietas = GRIETAS_ROTO   # se derrumba: escombro
		acabado = true
	return tipo


func _sortear_franja() -> void:
	opt_ini = clampf(opt_base + _rng.randf_range(-MARGEN_FRANJA, MARGEN_FRANJA), 0.05, 1.0 - opt_ancho - 0.02)


func calidad() -> int:
	if grietas >= GRIETAS_ROTO:
		return MaterialItem.Calidad.ROTO
	if grietas == 0:
		return MaterialItem.Calidad.INTACTO
	return MaterialItem.Calidad.NORMAL if grietas == 1 else MaterialItem.Calidad.DANADO


func progreso_frac() -> float:
	return clampf(progreso / float(maxi(1, golpes_necesarios)), 0.0, 1.0)

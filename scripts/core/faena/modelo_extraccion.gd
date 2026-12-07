# ============================================================
# LA EXTRACCION (cuchillo, cristal de un cuerpo) SIN PANTALLA (barrida del servidor, minijuegos, 07/12): como
# modelo_mineria.gd, a pasos fijos y con la semilla de quien manda, para que la sala la REPITA. La pantalla es
# scripts/ui/extraction.gd. El marcador va y viene; hay que pulsar con el dentro de la zona (que salta al azar tras cada
# pulsacion). Cada acierto lo acelera; el cuchillo perdona algun fallo. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Cuerpo := preload("res://scripts/core/game/botin_cuerpo.gd")
const DT := 1.0 / 120.0
const INICIAL_PULSADO := true
const VEL_MAX := 1.4
enum Golpe { FALLO, ACIERTO, SALVADO }

var categoria: int = 1
var presses: int = 3
var zona: float = 0.13
var vel: float = 0.8
var paso_vel: float = 0.15
var perdones: int = 0
var hechas: int = 0
var fallos: int = 0
var salvados: int = 0
var marker: float = 0.0
var dir: float = 1.0
var zona_ini: float = 0.0
var acabado: bool = false
var _prev: bool = INICIAL_PULSADO
var _rng := RandomNumberGenerator.new()
var material: MaterialData = null   # (no tiene: es un cristal; lo piden las pantallas comunes)


# Lo que antes hacia recolectar.start_extraction, con el CUERPO de verdad: su categoria y sus golpes, la Destreza y el
# cuchillo de quien extrae. Tambien lo que paga (reto) y lo que el cuchillo suma al botin (drop_mult).
static func params(corpse: Node) -> Dictionary:
	var R = Game.recolectar
	var cat: int = _Cuerpo.categoria(corpse)
	var eff: int = int(round(Game.excelia.stat_consolidado_eff("destreza")))
	var tm: Dictionary = Game.utiles.tool_mods(Game.utiles.cuchillo())
	var req: float = maxf(1.0, R._extraction_req(cat))
	var dif: float = req / (float(eff) * R.RECOLECCION_STAT_PESO + R.EXTRACTION_DESTREZA_FLOOR)
	var d_zona: float = R._reto_recoleccion(req, float(eff), R.EXTRACTION_DESTREZA_FLOOR, float(tm["afinidad"]))
	var ajuste: int = (floori(dif) - 1) if dif >= 1.0 else -(floori(1.0 / dif) - 1)
	return {"categoria": cat, "presses": maxi(R.EXTRACTION_HITS_MIN, int(corpse.data.extraction_hits) + ajuste),
		"zona": clampf(R.EXTRACTION_BASE_ZONE / d_zona, 0.05, 0.35),
		"vel": minf(R.EXTRACTION_BASE_MARKER * clampf(dif, R.RECOLECCION_VEL_RETO_MIN, R.RECOLECCION_VEL_RETO_MAX),
			R.EXTRACTION_MARKER_MAX),
		"paso": 0.15, "perdona": int(tm["perdona"]), "d": dif, "d_zona": d_zona,
		"d_reto": req / (float(Game.excelia.stat_total("destreza")) * R.RECOLECCION_STAT_PESO + R.EXTRACTION_DESTREZA_FLOOR),
		"drop_mult": Upgrades.cuchillo_drop_mult(float(tm["afinidad"]), req)}


# Lo que se cobra (la DESTREZA): entera si sale el cristal; si se rompe, en proporcion a lo que clavaste.
static func pagar(prm: Dictionary, prog: float, logrado: bool) -> void:
	var R = Game.recolectar
	var reto: float = Game.excelia.curva_reto(float(prm["d_reto"]), R.EXTRACTION_DESTREZA_PIVOTE,
		R.EXTRACTION_DESTREZA_SLOPE, R.EXTRACTION_DESTREZA_RETO_MAX)
	if logrado:
		Game.excelia.ganar_recoleccion("destreza", reto, R.GAIN_DESTREZA_MINIJUEGO)
	else:
		Game.excelia.ganar_recoleccion("destreza", reto, R.GAIN_DESTREZA_MINIJUEGO, R.RETO_MAX, prog, false)


func setup(_m, prm: Dictionary, semilla: int) -> void:
	categoria = int(prm.get("categoria", 1))
	presses = maxi(1, int(prm.get("presses", 3)))
	zona = float(prm.get("zona", 0.13))
	vel = float(prm.get("vel", 0.8))
	paso_vel = float(prm.get("paso", 0.15))
	perdones = maxi(0, int(prm.get("perdona", 0)))
	_rng.seed = semilla
	_nueva_zona()


func paso(pulsado: bool) -> int:
	if acabado:
		return -1
	var edge: bool = pulsado and not _prev
	_prev = pulsado
	marker += dir * vel * DT
	if marker >= 1.0:
		marker = 1.0
		dir = -1.0
	elif marker <= 0.0:
		marker = 0.0
		dir = 1.0
	if not edge:
		return -1
	hechas += 1
	var tipo: int = Golpe.FALLO
	if marker >= zona_ini and marker <= zona_ini + zona:
		vel = minf(vel + paso_vel, VEL_MAX)   # acierto: acelera, con techo
		tipo = Golpe.ACIERTO
	elif perdones > 0:
		perdones -= 1
		salvados += 1
		tipo = Golpe.SALVADO
	else:
		fallos += 1
	_nueva_zona()
	if fallos >= mini(3, presses) or hechas >= presses:
		acabado = true
	return tipo


func _nueva_zona() -> void:
	zona_ini = _rng.randf() * (1.0 - zona)


# Por NUMERO de fallos: 0 intacto, 1 normal, 2 dañado, y roto a min(3, pulsaciones).
func calidad() -> int:
	if fallos >= mini(3, presses):
		return Cristal.Calidad.ROTO
	if fallos == 0:
		return Cristal.Calidad.INTACTO
	return Cristal.Calidad.NORMAL if fallos == 1 else Cristal.Calidad.DANADO


func progreso_frac() -> float:
	return clampf(float(hechas - fallos) / float(maxi(1, presses)), 0.0, 1.0)

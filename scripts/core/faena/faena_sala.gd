# ============================================================
# LOS MINIJUEGOS LOS REPITE LA SALA (barrida del servidor, 07/12; memoria barrida-servidor-plan). Dos acciones de la ficha
# (acciones_ficha.gd), que corren en la sala con su ficha y su cartera puestas:
#   faena.empezar(tipo, celda, piso)  -> {semilla, prm}: mira que la veta sea suya (la ha pedido y se la han dado), saca los
#                                       parametros de SU ficha (Fuerza, pico, piso) y apunta la partida.
#   faena.acabar(cambios)             -> {calidad, progreso}: repite el minijuego con sus pulsaciones (el modelo, a pasos
#                                       fijos y con la misma semilla), y con lo que salga le da la pieza y la excelia.
# Tambien mira que no se juegue mas deprisa que el reloj: los pasos jugados no pueden durar mas que lo que ha pasado.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Mineria := preload("res://scripts/core/faena/modelo_mineria.gd")
const _Botin := preload("res://scripts/core/game/cartera_ops_botin.gd")

const HOLGURA_MS := 750          # lo que puede adelantarse el reloj del jugador al de la sala
const TOPE_PASOS := 120 * 600    # diez minutos de minijuego, como mucho

static var _partidas: Dictionary = {}   # identidad -> la partida que esta jugando


static func _quien() -> JugadorData:
	return Net.cartera.jd_actual


static func empezar(tipo: String, celda: Vector2i, piso: int) -> Dictionary:
	var jd: JugadorData = _quien()
	var peer: int = Net.cartera.peticionario
	if jd == null or peer == 0 or tipo != "picar":
		return {}
	if int(Net.recoleccion._vetas_ocupadas.get(Net.recoleccion._sitio(piso, celda), 0)) != peer:
		return {}   # no te la han dado
	var nodo: Node = _nodo(celda, piso)
	if nodo == null or not nodo.es_veta():
		return {}
	var prm: Dictionary = _Mineria.params(nodo.material_data, piso, Game.utiles.pico())
	var semilla: int = randi()
	_partidas[jd.id] = {"tipo": tipo, "celda": celda, "piso": piso, "prm": prm, "semilla": semilla,
		"t0": Time.get_ticks_msec()}
	return {"semilla": semilla, "prm": prm}


static func acabar(cambios: Array) -> Dictionary:
	var jd: JugadorData = _quien()
	if jd == null or not _partidas.has(jd.id):
		return {}
	var pa: Dictionary = _partidas[jd.id]
	_partidas.erase(jd.id)
	var nodo: Node = _nodo(pa["celda"], int(pa["piso"]))
	if nodo == null:
		return {}
	for c in cambios:
		if not (c is int) or int(c) < 0:
			return {}
	var mo = _Mineria.new()
	mo.setup(nodo.material_data, pa["prm"], int(pa["semilla"]))
	var pasos: int = mo.repetir(cambios, TOPE_PASOS)
	var jugado_ms: int = int(float(pasos) * _Mineria.DT * 1000.0)
	if not mo.acabado or jugado_ms > Time.get_ticks_msec() - int(pa["t0"]) + HOLGURA_MS:
		print("[faena] %s: partida que no cuadra (%s, %d ms jugados)" % [jd.id, "sin acabar" if not mo.acabado else "demasiado deprisa", jugado_ms])
		return {}
	var item := MaterialItem.crear(nodo.material_data, mo.calidad() as MaterialItem.Calidad)
	if not item.se_pierde():
		_Botin.embolsar_recogido(item, _Botin._pasiva(_Botin.pasiva_de(nodo)))
	var R = Game.recolectar
	Net.recoleccion._registrar_agotado(pa["celda"], int(pa["piso"]), R.RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0)
	# La FUERZA se entrena aunque la pieza salga rota, en proporcion a lo que llego a ceder (ver ganar_recoleccion).
	Game.excelia.ganar_recoleccion("fuerza", Game.excelia.curva_reto(float(pa["prm"]["d_reto"]), R.MINERIA_PIVOTE,
		R.MINERIA_SLOPE, R.MINERIA_RETO_MAX), R.GAIN_FUERZA_MINERIA, R.RETO_MAX_FISICO, mo.progreso_frac(), not item.se_pierde())
	return {"calidad": int(item.calidad), "progreso": mo.progreso_frac()}


# Abandona a medias (o se le cae la pantalla): se olvida la partida. La veta la suelta el agotado de siempre.
static func cancelar() -> bool:
	var jd: JugadorData = _quien()
	if jd != null:
		_partidas.erase(jd.id)
	return true


static func _nodo(celda: Vector2i, piso: int) -> Node:
	var pv: PisoVivo = Net.recoleccion._piso_vivo_de(piso)
	for n in (pv.nodos(&"recolectable") if pv != null else []):
		if is_instance_valid(n) and n.celda == celda and not n.agotado and n.material_data != null:
			return n
	return null

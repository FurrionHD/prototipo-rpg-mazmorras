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
const _Cosecha := preload("res://scripts/core/faena/modelo_cosecha.gd")
const _Tala := preload("res://scripts/core/faena/modelo_tala.gd")
const MODELOS := {"picar": _Mineria, "segar": _Cosecha, "talar": _Tala}
const _Botin := preload("res://scripts/core/game/cartera_ops_botin.gd")

const HOLGURA_MS := 750          # lo que puede adelantarse el reloj del jugador al de la sala
const TOPE_PASOS := 120 * 600    # diez minutos de minijuego, como mucho

static var _partidas: Dictionary = {}   # identidad -> la partida que esta jugando


static func _quien() -> JugadorData:
	return Net.cartera.jd_actual


static func empezar(tipo: String, celda: Vector2i, piso: int) -> Dictionary:
	var jd: JugadorData = _quien()
	var peer: int = Net.cartera.peticionario
	if jd == null or peer == 0 or not MODELOS.has(tipo):
		return {}
	if int(Net.recoleccion._vetas_ocupadas.get(Net.recoleccion._sitio(piso, celda), 0)) != peer:
		return {}   # no te la han dado
	var nodo: Node = _nodo(celda, piso)
	if nodo == null or tipo != tipo_de(nodo):
		return {}
	var prm: Dictionary = MODELOS[tipo].params(nodo.material_data, piso, herramienta(tipo))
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
	var M = MODELOS[String(pa["tipo"])]
	var mo = M.new()
	mo.setup(nodo.material_data, pa["prm"], int(pa["semilla"]))
	var pasos: int = _repetir(mo, cambios)
	var jugado_ms: int = int(float(pasos) * M.DT * 1000.0)
	if not mo.acabado or jugado_ms > Time.get_ticks_msec() - int(pa["t0"]) + HOLGURA_MS:
		print("[faena] %s: partida que no cuadra (%s, %d ms jugados)" % [jd.id, "sin acabar" if not mo.acabado else "demasiado deprisa", jugado_ms])
		return {}
	var item := MaterialItem.crear(nodo.material_data, mo.calidad() as MaterialItem.Calidad)
	if not item.se_pierde():
		_Botin.embolsar_recogido(item, _Botin._pasiva(_Botin.pasiva_de(nodo)))
	var R = Game.recolectar
	Net.recoleccion._registrar_agotado(pa["celda"], int(pa["piso"]), R.RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0)
	M.pagar(pa["prm"], mo.progreso_frac(), not item.se_pierde())   # la excelia de su oficio, aqui (ya no la pone su juego)
	return {"calidad": int(item.calidad), "progreso": mo.progreso_frac()}


# Abandona a medias (o se le cae la pantalla): se olvida la partida. La veta la suelta el agotado de siempre.
static func cancelar() -> bool:
	var jd: JugadorData = _quien()
	if jd != null:
		_partidas.erase(jd.id)
	return true


# Que minijuego es este recolectable, y con que herramienta (la puesta en SU ficha).
static func tipo_de(nodo: Node) -> String:
	return "picar" if nodo.es_veta() else ("talar" if nodo.es_madera() else "segar")


static func herramienta(tipo: String) -> ToolData:
	match tipo:
		"picar": return Game.utiles.pico()
		"talar": return Game.utiles.hacha()
	return Game.utiles.hoz()


# LA REPETICION: 'cambios' son los pasos en que la tecla CAMBIA, desde como empieza (INICIAL_PULSADO). Los pasos jugados.
static func _repetir(mo, cambios: Array) -> int:
	var pulsado: bool = mo.INICIAL_PULSADO
	var k: int = 0
	var n: int = 0
	while n < TOPE_PASOS and not mo.acabado:
		while k < cambios.size() and int(cambios[k]) <= n:
			pulsado = not pulsado
			k += 1
		mo.paso(pulsado)
		n += 1
	return n


static func _nodo(celda: Vector2i, piso: int) -> Node:
	var pv: PisoVivo = Net.recoleccion._piso_vivo_de(piso)
	for n in (pv.nodos(&"recolectable") if pv != null else []):
		if is_instance_valid(n) and n.celda == celda and not n.agotado and n.material_data != null:
			return n
	return null

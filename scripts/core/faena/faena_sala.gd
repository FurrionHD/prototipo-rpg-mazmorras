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
const _Extraccion := preload("res://scripts/core/faena/modelo_extraccion.gd")
const _Pesca := preload("res://scripts/core/faena/modelo_pesca.gd")
const _Cuerpo := preload("res://scripts/core/game/botin_cuerpo.gd")
const MODELOS := {"picar": _Mineria, "segar": _Cosecha, "talar": _Tala, "extraer": _Extraccion, "pescar": _Pesca}
const _Botin := preload("res://scripts/core/game/cartera_ops_botin.gd")

const HOLGURA_MS := 750          # lo que puede adelantarse el reloj del jugador al de la sala
const TOPE_PASOS := 120 * 600    # diez minutos de minijuego, como mucho

static var _partidas: Dictionary = {}   # identidad -> la partida que esta jugando


static func _quien() -> JugadorData:
	return Net.cartera.jd_actual


# 'donde': la celda del recolectable (Vector2i) o, al extraer, el net_id del cuerpo. 'dev': el panel de desarrollo
# (forzar botin), que solo vale si el juego lo trae (botin_cuerpo.limpiar).
static func empezar(tipo: String, donde: Variant, piso: int, dev: bool = false) -> Dictionary:
	var jd: JugadorData = _quien()
	var peer: int = Net.cartera.peticionario
	if jd == null or peer == 0 or not MODELOS.has(tipo):
		return {}
	var prm: Dictionary
	var pez: MaterialData = null
	if tipo == "pescar":
		pez = _pez(donde, peer)
		var lugar: String = _Botin._lugar(peer)
		if pez == null or not lugar.begins_with("piso:"):
			return {}
		prm = _Pesca.params(pez, int(lugar.trim_prefix("piso:")), Game.utiles.cana())
	elif tipo == "extraer":
		var cuerpo = _cuerpo(donde, peer)
		if cuerpo == null:
			return {}
		prm = _Extraccion.params(cuerpo)
	else:
		if not (donde is Vector2i) or int(Net.recoleccion._vetas_ocupadas.get(Net.recoleccion._sitio(piso, donde), 0)) != peer:
			return {}   # no te la han dado
		var nodo: Node = _nodo(donde, piso)
		if nodo == null or tipo != tipo_de(nodo):
			return {}
		prm = MODELOS[tipo].params(nodo.material_data, piso, herramienta(tipo))
	var semilla: int = randi()
	_partidas[jd.id] = {"tipo": tipo, "donde": donde, "piso": piso, "prm": prm, "semilla": semilla, "dev": dev,
		"pez": pez, "t0": Time.get_ticks_msec()}
	return {"semilla": semilla, "prm": prm}


static func acabar(cambios: Array) -> Dictionary:
	var jd: JugadorData = _quien()
	if jd == null or not _partidas.has(jd.id):
		return {}
	var pa: Dictionary = _partidas[jd.id]
	_partidas.erase(jd.id)
	var tipo: String = String(pa["tipo"])
	var nodo = null
	match tipo:
		"extraer": nodo = _cuerpo(pa["donde"], Net.cartera.peticionario)
		"pescar": nodo = pa["pez"] if _pez(pa["donde"], Net.cartera.peticionario) != null else null
		_: nodo = _nodo(pa["donde"], int(pa["piso"]))
	if nodo == null:
		return {}
	for c in cambios:
		if not (c is int) or int(c) < 0:
			return {}
	var M = MODELOS[tipo]
	var mo = M.new()
	mo.setup(nodo if nodo is MaterialData else nodo.get("material_data"), pa["prm"], int(pa["semilla"]))
	var pasos: int = _repetir(mo, cambios)
	var jugado_ms: int = int(float(pasos) * M.DT * 1000.0)
	if not mo.acabado or jugado_ms > Time.get_ticks_msec() - int(pa["t0"]) + HOLGURA_MS:
		print("[faena] %s: partida que no cuadra (%s, %d ms jugados)" % [jd.id, "sin acabar" if not mo.acabado else "demasiado deprisa", jugado_ms])
		return {}
	if tipo == "extraer":
		return _dar_cristal(nodo, pa, mo)
	if tipo == "pescar":
		return _dar_pez(pa, mo)
	var item := MaterialItem.crear(nodo.material_data, mo.calidad() as MaterialItem.Calidad)
	if not item.se_pierde():
		_Botin.embolsar_recogido(item, _Botin._pasiva(_Botin.pasiva_de(nodo)))
	var R = Game.recolectar
	Net.recoleccion._registrar_agotado(pa["donde"], int(pa["piso"]), R.RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0)
	M.pagar(pa["prm"], mo.progreso_frac(), not item.se_pierde())   # la excelia de su oficio, aqui (ya no la pone su juego)
	return {"calidad": int(item.calidad), "progreso": mo.progreso_frac()}


# EL CRISTAL (y lo demas del cuerpo): lo de la op "extraer", pero con la calidad de la repeticion y los MODS (cuchillo,
# suerte, joyero) de SU ficha, no los que dijera su juego.
static func _dar_cristal(cuerpo, pa: Dictionary, mo) -> Dictionary:
	var mods: Dictionary = _Cuerpo.mods(float(pa["prm"]["drop_mult"]))
	mods["dev"] = bool(pa.get("dev", false))
	var id: int = int(pa["donde"])
	var reg: Dictionary = Net.enemigos._enemigos.get(id, {})
	var n: int = _Cuerpo.extraer(cuerpo, mo.calidad(), _Cuerpo.limpiar(mods, _Botin._pasiva("reco_extraccion")),
		String(reg.get("lugar", "")))
	Net.extraccion._consumir_cadaver(id)
	_Extraccion.pagar(pa["prm"], mo.progreso_frac(), mo.calidad() != Cristal.Calidad.ROTO)
	return {"calidad": mo.calidad(), "progreso": mo.progreso_frac(), "cristales": n}


# EL PEZ: si lo saca, el cobro de siempre (op "pescar": a la bolsa, fuera del banco, el cebo); si se escapa, nada (su juego
# lo devuelve al agua: Net.pesca.resolver_pesca). La Resistencia, en los dos casos.
static func _dar_pez(pa: Dictionary, mo) -> Dictionary:
	var agotado: bool = false
	if mo.logrado:
		var r: Dictionary = _Botin.pescar([int(pa["donde"]), ""])
		if not bool(r.get("ok", false)):
			return {}
		agotado = bool(r.get("res", false))
	_Pesca.pagar(pa["prm"], mo.progreso_frac(), mo.logrado)
	return {"logrado": mo.logrado, "progreso": mo.progreso_frac(), "cebo_agotado": agotado}


# El pez que 'peer' tiene ENGANCHADO (por su nonce) en el charco de donde esta, o null.
static func _pez(nonce: Variant, peer: int) -> MaterialData:
	var charco: Node = Net.pesca._charco_de(_Botin._lugar(peer)) if nonce is int else null
	var i: int = charco.pesca_red._idx_por_nonce(nonce) if charco != null else -1
	if i < 0 or int(charco._peces[i].get("de", 0)) != peer:
		return null
	return charco._peces[i]["data"] as MaterialData


# El cuerpo que 'peer' tiene permiso para extraer (y que aun no se ha extraido), o null.
static func _cuerpo(id: Variant, peer: int):
	if not (id is int) or int(Net.extraccion._extrayendo.get(id, 0)) != peer:
		return null
	var c = (Net.enemigos._enemigos.get(id, {}) as Dictionary).get("nodo")
	if not is_instance_valid(c) or c.extracted or c.data == null:
		return null
	return c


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

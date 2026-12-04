# ============================================================
#  vida_sala.gd  (sin class_name: lo usa net_ficha.gd por preload)
#  LA VIDA Y EL MANA FUERA DE LA PELEA, COMPROBADOS POR LA SALA (SALA DUENA, 04/12). Los mueve el juego del jugador (el veneno
#  que muerde andando, la pocion que gotea), pero SUBIR solo pueden por algo que la sala conoce:
#   - lo que ya tenias pendiente: vida + goteo por entrar. Beber y comer son acciones suyas (acciones_ficha), asi que el goteo
#     lo ha puesto ella;
#   - la MAGIA de curar del mapa: segun el mana que hayas gastado;
#   - que te cure OTRO (su hechizo pasa por la sala, net_jugadores._rel_apoyo).
#  En el PUEBLO, lo que sea: alli esta el altar. Lo que pase de ahi se recorta y se le corrige.
# ============================================================
extends RefCounted

const CURA_POR_MANA := 0.10      # por punto de mana gastado, esta parte de tu vida maxima (el Vendaje: 6 de mana, ~7 % + magia)
const DE_OTRO := 1.0             # lo que te puede curar el hechizo de un compañero, en vidas tuyas
const HOLGURA := 0.04            # el redondeo y el ratito entre que se mira y llega: lo que se puede pasar EN TOTAL...
const HOLGURA_VUELVE := 0.04 / 60.0   # ...y lo que se recupera por segundo (no en cada aviso: a pellizcos te curabas entero)

static var _vale: Dictionary = {}   # uid -> [vida que aun puede subir, mana que puede volver (un canto que se corta)]


static var _pasado: Dictionary = {}   # uid + campo -> [lo que ya ha usado de la holgura (parte de su tope), cuando]


static func te_cura_otro(pj: PersonajeData) -> void:
	var v: Array = _vale.get(String(pj.uid), [0.0, 0.0])
	_vale[String(pj.uid)] = [maxf(float(v[0]), Game.numeros_jugador.player_max_hp(pj) * DE_OTRO), v[1]]


# LOS PLATOS Y BREBAJES los pone la sala al comerlos (consumo.comer_plato): uno que ella no te haya dado, o al que le queden mas
# turnos que los que ella sabe, se cae. true = ha quitado alguno.
static func platos(pj: PersonajeData, d: Dictionary) -> bool:
	if not d.has("estados"):
		return false
	var suyos: Dictionary = {}
	for e in pj.estados:
		suyos[int(e.get("id", -1))] = int(e.get("turns", 0))
	var buenos: Array = []
	for e in d["estados"]:
		var id: int = int((e as Dictionary).get("id", -1))
		if not bool(StatusEffects.def(id).get("tiempo_real", false)) or int(suyos.get(id, -1)) >= int(e.get("turns", 0)):
			buenos.append(e)
	var corto: bool = buenos.size() != (d["estados"] as Array).size()
	d["estados"] = buenos
	return corto


# Recorta en 'd' (los campos vivos que manda su juego) lo que no puede ser. Corre con su ficha puesta. true = ha recortado.
static func recortar(pj: PersonajeData, d: Dictionary, en_pueblo: bool) -> bool:
	if en_pueblo:
		_vale.erase(String(pj.uid))
		return false
	var v: Array = _vale.get(String(pj.uid), [0.0, 0.0])
	var tope_hp: float = Game.numeros_jugador.player_max_hp(pj)
	var tope_mp: float = Game.numeros_jugador.player_max_mp(pj)
	# el mana primero: gastarlo es lo que deja curar
	var mp: Array = _subida(pj, d, "current_mp", "mana_heal_left", tope_mp, float(v[1]))
	var gastado: float = maxf(0.0, -float(mp[1]))
	v = [float(v[0]) + gastado * CURA_POR_MANA * tope_hp, float(mp[2]) + gastado]
	var hp: Array = _subida(pj, d, "current_hp", "heal_left", tope_hp, float(v[0]))
	_vale[String(pj.uid)] = [minf(float(hp[2]), tope_hp * 2.0), minf(float(v[1]), tope_mp)]
	return bool(mp[0]) or bool(hp[0])


# [si ha recortado, cuanto ha subido (o bajado), lo que queda de vale]
static func _subida(pj: PersonajeData, d: Dictionary, campo: String, goteo: String, tope: float, vale: float) -> Array:
	var tenia: float = float(pj.get(campo))
	tenia = (tope if tenia < 0.0 else tenia) + maxf(0.0, float(pj.get(goteo)))
	var ahora: float = float(d.get(campo, pj.get(campo)))
	ahora = tope if ahora < 0.0 else minf(ahora, tope)
	var gota: float = maxf(0.0, float(d.get(goteo, pj.get(goteo))))
	var sube: float = ahora + gota - tenia
	var clave: String = String(pj.uid) + campo
	var ahora_s: float = Time.get_ticks_msec() / 1000.0
	var us: Array = _pasado.get(clave, [0.0, ahora_s])
	var usado: float = maxf(0.0, float(us[0]) - (ahora_s - float(us[1])) * HOLGURA_VUELVE)
	if sube <= vale + tope * (HOLGURA - usado):
		_pasado[clave] = [usado + maxf(0.0, sube - vale) / maxf(tope, 1.0), ahora_s]
		return [false, sube, maxf(0.0, vale - maxf(0.0, sube))]
	var total: float = tenia + vale
	d[campo] = minf(ahora, total)
	d[goteo] = maxf(0.0, total - float(d[campo]))
	return [true, vale, 0.0]

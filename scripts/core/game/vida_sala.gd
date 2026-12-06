# ============================================================
#  vida_sala.gd  (sin class_name: lo usa net_ficha.gd por preload)
#  LA VIDA Y EL MANA FUERA DE LA PELEA, COMPROBADOS POR LA SALA (SALA DUENA, 04/12). Los mueve el juego del jugador (el veneno
#  que muerde andando, la pocion que gotea), pero SUBIR solo pueden por algo que la sala conoce:
#   - lo que ya tenias pendiente: vida + goteo por entrar. Beber y comer son acciones suyas (acciones_ficha), asi que el goteo
#     lo ha puesto ella;
#   (06/12) La MAGIA del mapa (la tuya y la de otro) ya no pasa por aqui: la calcula y la apunta la sala (magia_mapa.gd), y
#   el mana tambien lo cobra y lo devuelve ella. Antes se fiaba de "he gastado X de mana, dejame curar".
#  En el PUEBLO, lo que sea: alli esta el altar. Lo que pase de ahi se recorta y se le corrige.
# ============================================================
extends RefCounted

const HOLGURA := 0.04            # el redondeo y el ratito entre que se mira y llega: lo que se puede pasar EN TOTAL...
const HOLGURA_VUELVE := 0.04 / 60.0   # ...y lo que se recupera por segundo (no en cada aviso: a pellizcos te curabas entero)



static var _pasado: Dictionary = {}   # uid + campo -> [lo que ya ha usado de la holgura (parte de su tope), cuando]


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
		return false
	# Sin vale: subir solo por el goteo que ya tenias (pociones, platos: los pone la sala) y la holgura del redondeo.
	var mp: Array = _subida(pj, d, "current_mp", "mana_heal_left", Game.numeros_jugador.player_max_mp(pj), 0.0)
	var hp: Array = _subida(pj, d, "current_hp", "heal_left", Game.numeros_jugador.player_max_hp(pj), 0.0)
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

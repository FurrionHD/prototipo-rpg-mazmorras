# ============================================================
# LA LIBRETA DEL MAPA LA HACE LA SALA (posicion como los competitivos, PASO 6, 07/12; memoria posicion-competitiva-plan).
# Antes su juego decia que zonas habia pisado y que habia visto en ellas (net_mapa._pedir_fusion_mapa) y la sala se lo creia.
# Ahora apunta las zonas por donde anda su SOMBRA (net_mover._andar, una vez por lote) y captura ella la libreta de ese piso
# (scripts/core/game/mapa_captura.gd) con su piso vivo: al pisar una zona nueva y cada CAPTURA_CADA_MS. Al subir al pueblo
# con vida se funde ESTO, no lo que traiga; si cae, se tira (como en su juego). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Captura := preload("res://scripts/core/game/mapa_captura.gd")
const CAPTURA_CADA_MS := 10000   # (lo que cambia sin pisar zona nueva: vetas picadas, plantas que salen)

var _de: Dictionary = {}   # peer -> {"vistas": {piso: {zona: true}}, "trabajo": {piso: snap}, "t": {piso: ms}}


# Un lote de su sombra en 'suelo' (su DungeonFloor de la sala), piso 'numero'.
func paso(peer: int, suelo: Node, numero: int, pos: Vector2) -> void:
	if suelo == null or suelo.get("gen") == null or (suelo.has_method("_es_arena") and suelo._es_arena()):
		return   # (la arena no va a la libreta)
	var z: int = suelo.gen.zona_en(Vector2i((pos / DungeonGenerator.CELDA).floor()))
	if z < 0:
		return
	var d: Dictionary = _de.get_or_add(peer, {"vistas": {}, "trabajo": {}, "t": {}})
	var vistas: Dictionary = (d["vistas"] as Dictionary).get_or_add(numero, {})
	var ahora: int = Time.get_ticks_msec()
	if vistas.has(z) and ahora - int((d["t"] as Dictionary).get(numero, 0)) < CAPTURA_CADA_MS:
		return
	vistas[z] = true
	d["t"][numero] = ahora
	var snap: Dictionary = _Captura.capturar(suelo, numero, vistas)
	if not snap.is_empty():
		d["trabajo"][numero] = snap


# Al subir al pueblo con vida: [trabajo, vistas] de esta bajada (y se empieza otra), o vacio si no ha pisado nada.
func sacar(peer: int) -> Array:
	var d: Dictionary = _de.get(peer, {})
	_de.erase(peer)
	if d.is_empty():
		return []
	return [d["trabajo"], d["vistas"]]


# Si cae (o se va), lo de esta bajada no se apunta.
func olvidar(peer: int) -> void:
	_de.erase(peer)

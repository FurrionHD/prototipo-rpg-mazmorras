# ============================================================
# LO ULTIMO QUE DECIDIA SU JUEGO AL ANDAR, EN LA SALA (07/12, "todo al servidor"; memoria posicion-competitiva-plan).
#   - EL GOLPE: al golpear no se anda. Lo marcaba su juego en cada paso; si mentia, atacaba andando. Ahora, cuando a la sala
#     le llega un golpe suyo (pedir pelea, unirse), le DEBE los pasos de un golpe: los que su juego no marque, se frenan.
#   - EL RUIDO DE MOVERSE (reloj_pisos.tick_alboroto: correr sube, sigilo baja): lo cuenta la sala con el modo de cada paso
#     de su sombra. Su juego ya no lo manda.
#   - LA ZONA DE SU PELEA: el salto al salir de una pelea solo vale dentro de ella. La calcula la sala con SU pelea (la
#     arena y sus bichos), no con la que anuncie su juego; sin zona, el salto no vale.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Mover := preload("res://scripts/core/mover/modelo_mover.gd")
const GOLPE_PASOS := 40          # player.DUR_GOLPE (0,67 s) a 60 de fisica (el corto: al que juega limpio no se le frena de mas)
const GOLPE_RECIENTE_MS := 800   # si su juego ya marco golpe hace tan poco, ese es el golpe
const ZONA_MARGEN := 4.0         # celdas alrededor de su pelea (como net_mover.ZONA_MARGEN)


# --- EL GOLPE ------------------------------------------------------------------------------------
static func golpe_pedido(s: Dictionary) -> void:
	if s.is_empty() or Time.get_ticks_msec() - int(s.get("golpe_ms", -100000)) < GOLPE_RECIENTE_MS:
		return
	s["golpe_deuda"] = GOLPE_PASOS


# ¿Este paso va golpeando? 'marca': lo que dice su juego.
static func golpeando(s: Dictionary, marca: bool) -> bool:
	var deuda: int = int(s.get("golpe_deuda", 0))
	if marca:
		s["golpe_ms"] = Time.get_ticks_msec()
		s["golpe_deuda"] = maxi(0, deuda - 1)
		return true
	if deuda > 0:
		s["golpe_deuda"] = deuda - 1
		s["golpe_forzado"] = int(s.get("golpe_forzado", 0)) + 1
		return true
	return false


# --- EL RUIDO DE MOVERSE -------------------------------------------------------------------------
static func ruido_paso(s: Dictionary, modo: int, dt: float) -> void:
	var r: float = Game.reloj_pisos.ALBOROTO_ANDAR
	if modo == _Mover.Modo.CORRER:
		r = Game.reloj_pisos.ALBOROTO_CORRER
	elif modo == _Mover.Modo.SIGILO:
		r = Game.reloj_pisos.ALBOROTO_SIGILO
	s["ruido"] = float(s.get("ruido", 0.0)) + r * dt


static func ruido_lote(s: Dictionary, peer: int, lugar: String) -> void:
	var r: float = float(s.get("ruido", 0.0))
	s["ruido"] = 0.0
	if r != 0.0 and lugar.begins_with("piso:"):
		# (17/12) entre los que esten en el piso: dos corriendo juntos no lo llenan el doble de rapido
		Game.reloj_pisos.sumar_alboroto(r / float(maxi(1, Net.peers_en(lugar).size())), peer, lugar)


# --- LA ZONA DE SU PELEA (px), con lo que sabe la sala; vacia si no la hay -------------------------
static func zona_pelea(peer: int) -> Rect2:
	var pe = Net.peleas._pe_de_peer(peer)
	if pe == null:
		return Rect2()
	var c: float = float(DungeonGenerator.CELDA)
	var r := Rect2()
	var hay := false
	var rect = (pe.zona as Dictionary).get("rect") if pe.zona is Dictionary else null
	if rect is Rect2i and (rect as Rect2i).has_area():
		r = Rect2(Vector2((rect as Rect2i).position) * c, Vector2((rect as Rect2i).size) * c)
		hay = true
	var puntos: Array = []
	for e in pe.enemigos:
		if is_instance_valid(e):
			puntos.append((e as Node2D).global_position)
	var av = Net._avatares.get(peer)
	if av != null and is_instance_valid(av):
		puntos.append((av as Node2D).global_position)
	for p in puntos:
		if not hay:
			r = Rect2(p, Vector2.ZERO)
			hay = true
		else:
			r = r.expand(p)
	return r.grow(ZONA_MARGEN * c) if hay else Rect2()

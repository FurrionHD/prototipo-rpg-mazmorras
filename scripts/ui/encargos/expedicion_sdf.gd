# ============================================================
#  expedicion_sdf.gd  --  (29/12) LA EXPEDICION CON LOS PERSONAJES NUEVOS (capas SDF): el primero arranca el papel de
#  un tiron, se gira con el y lo lee, con sus gestos horneados (arrancar, girarse, leer). El papel va en su mano (capa
#  'objetos'), asi que del dibujo de anim_expedicion.gd solo quedan las virutas del tiron.
#  Con los muñecos viejos no hace nada y anim_expedicion.gd sigue como siempre.
# ============================================================
extends RefCounted

const T_TIRA := 0.52        # en que parte del gesto 'arrancar' esta el tiron
const SUR := 0
const NORTE := 4


static func nuevo(mu: MunecoJugador) -> bool:
	return mu != null and JugadorSprites.CapasSdf.config_del_muneco(mu) != ""


# El gesto del que arranca el papel en el instante t. Tiempos de anim_expedicion.gd.
static func gesto_lider(mu: MunecoJugador, t: float, llegan: float, arranca: float, se_vuelve: float) -> void:
	if t < se_vuelve:
		var u: float = remap(t, llegan, arranca, 0.0, T_TIRA) if t < arranca else remap(t, arranca, se_vuelve, T_TIRA, 1.0)
		mu.fijar("arrancar_%d" % NORTE, int(clampf(u, 0.0, 1.0) * 11.0))
	elif t < se_vuelve + 0.4:
		mu.fijar("girarse_%d" % NORTE, int((t - se_vuelve) / 0.4 * 7.99))
	else:
		mu.animar("leer_%d" % SUR)


# Las virutas del tiron (el papel ya no vuela suelto: lo lleva en la mano).
static func virutas(lienzo: Node2D, d: float, clavado: Vector2) -> void:
	if d < 0.0 or d > 0.75:
		return
	for k in 5:
		var v := Vector2(-14.0 + 9.0 * k, -26.0 - 7.0 * ((k * 3) % 4))
		var q: Vector2 = clavado + Vector2(7, 2) + v * d + Vector2(0, 70.0 * d * d)
		lienzo.draw_rect(Rect2(q.round(), Vector2(1 + k % 2, 1)), Color(0.93, 0.84, 0.65))

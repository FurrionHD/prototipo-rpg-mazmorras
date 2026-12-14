# ============================================================
#  muros_gesto.gd -- LOS MUROS ESPERAN AL PUÑO (14/12/2026, «alzar los muros» del Señor del laberinto)
# ============================================================
#  La Encerrona y los Pasillos cortan el paso desde que los lanza, pero se VEN brotar cuando su gesto 'mino_alzar' llega al
#  marco en que el puño queda en alto. Se mira en el sprite de los enemigos de ESTA pantalla (no viaja nada): vale igual en la
#  sala y en el jugador, y al ritmo que vaya la pelea. Si el gesto no llega (te unes a medias, un muro sin gesto), salen a los
#  TOPE s.
extends RefCounted

const ANIM := "mino_alzar"
const MARCO := 4            # el 5o de 8: el puño arriba
const TOPE := 1.4           # sin ver el gesto
const TOPE_GESTO := 3.0     # viendolo (nunca se quedan escondidos para siempre)


# ¿Sigue esperando un muro que lleva 't' segundos puesto? (t, ya con el x2 de la pelea)
static func espera(pantalla, tm, t: float) -> bool:
	if t >= TOPE_GESTO:
		return false
	var alzando: bool = false
	for e in pantalla._enemies:
		var cu = tm.cuerpo_de(e)
		var spr = cu.get("_sprite") if cu != null else null
		if not (spr is AnimatedSprite2D) or not String(spr.animation).begins_with(ANIM):
			continue
		if spr.frame >= MARCO:
			return false
		alzando = true
	return alzando or t < TOPE

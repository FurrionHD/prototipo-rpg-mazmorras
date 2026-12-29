# ============================================================
#  envainar_sdf.gd  --  (29/12) GUARDAR EL ARMA CON SU GESTO (los personajes nuevos): al envainar, en vez de cambiar de
#  golpe a la pose sin arma, hace 'envainar' (horneado) y luego sigue. Con los muñecos viejos no hace nada (no lo tienen).
#  El estado va en el muñeco (meta), asi lo usan igual el jugador local y el de la red.
# ============================================================
extends RefCounted

const META := &"envainar_hasta"   # hasta cuando (ms) manda el gesto


static func empezar(m: MunecoJugador, facing: Vector2) -> void:
	if m == null or JugadorSprites.CapasSdf.config_del_muneco(m) == "" or m._capas.is_empty():
		return
	var sf: SpriteFrames = (m._capas[0]["nodo"] as AnimatedSprite2D).sprite_frames
	var nombre := "envainar_%d" % SpriteLienzo.dir8(facing)
	if not SpriteLienzo.asegurar_anim(sf, nombre):
		return
	var dura: float = float(sf.get_frame_count(nombre)) / maxf(1.0, sf.get_animation_speed(nombre))
	m.set_meta(META, Time.get_ticks_msec() + int(dura * 1000.0))
	m.reanimar(nombre)


static func cortar(m: MunecoJugador) -> void:
	if m != null and m.has_meta(META):
		m.remove_meta(META)


# true = lo esta haciendo (que nadie le cambie la animacion).
static func mandando(m: MunecoJugador) -> bool:
	if m == null or not m.has_meta(META):
		return false
	if Time.get_ticks_msec() >= int(m.get_meta(META)):
		m.remove_meta(META)
		return false
	return true

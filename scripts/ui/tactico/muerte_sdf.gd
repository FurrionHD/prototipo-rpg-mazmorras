# ============================================================
#  muerte_sdf.gd  --  (29/12) CAER EN LA PELEA CON LOS PERSONAJES NUEVOS: si su arma tiene 'muerte_arma' horneada
#  (personaje_muerte_arma.py: se le abren las manos, el arma cae por delante y se queda tumbada a su lado), esa; si no,
#  la 'muerte' de siempre. Con los muñecos viejos, la de siempre.
# ============================================================
extends RefCounted


static func nombre(m: MunecoJugador, dir: int = 4) -> String:
	var de_siempre: String = "muerte_%d" % dir
	if m == null or JugadorSprites.CapasSdf.config_del_muneco(m) == "" or m._capas.is_empty():
		return de_siempre
	var cuerpo = m._capas[0]["nodo"]
	if not (cuerpo is AnimatedSprite2D):
		return de_siempre
	var con_arma: String = "muerte_arma_%d" % dir
	return con_arma if SpriteLienzo.asegurar_anim((cuerpo as AnimatedSprite2D).sprite_frames, con_arma) else de_siempre

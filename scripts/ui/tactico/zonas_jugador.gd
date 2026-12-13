# ============================================================
# LAS ZONAS DEL JUGADOR, QUE LLEGUEN A SU PANTALLA (13/12, prueba_magias_llegan: "mira con las otras si ya funcionan bien de
# base"). La pelea la lleva la sala, que no pinta: cada zona viaja como una huella con (de quien, CLASE) por clave. Todas las
# del jugador iban con la misma clase (CLASE_SAVIA): la segunda borraba a la primera de su pantalla, y al secarse una se
# llevaba el dibujo de la otra. Ahora cada una coge SU hueco.
#
#   clase(tm, p)   el hueco de una zona nueva de 'p' (por turnos: uno recien soltado tarda en volver a usarse)
#   marcar(...)    lo que va CAMBIANDO en una zona (las marcas de carga de un campo, sus puas): viaja en 'tramos', que el
#                  circulo no usa para nada mas. Cada pantalla lo pone en su dibujo con vestir().
#
# Todo static (se usa por preload). Sin class_name.
# ============================================================
extends RefCounted

const PRIMERA := 19   # detras de las estrellas (charcos.gd)
const CUANTAS := 24


static func clase(tm, p: Combatant) -> int:
	var usadas: Dictionary = {}
	for ch in tm._charcos.values():
		if ch["dueno"] == p:
			usadas[int(ch["clase"])] = true
	var sig: int = int(tm.charcos.siguiente_zona.get(p, 0))
	for k in CUANTAS:
		var c: int = PRIMERA + (sig + k) % CUANTAS
		if not usadas.has(c):
			tm.charcos.siguiente_zona[p] = (sig + k + 1) % CUANTAS
			return c
	return PRIMERA + sig % CUANTAS   # (24 zonas a la vez de uno solo: la mas vieja deja de verse)


# 'n' marcas encendidas de 'tope'; 'puas' = ademas, salen las puas del suelo (una vez).
static func marcar(tm, clave: String, n: int, tope: int, puas: bool = false) -> void:
	var ch: Dictionary = tm._charcos.get(clave, {})
	if ch.is_empty():
		return
	var veces: int = ((int(ch["f"].tramos) >> 10) + (1 if puas else 0)) & 7
	ch["f"].tramos = clampi(n, 0, 31) | (clampi(tope, 0, 31) << 5) | (veces << 10)
	var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
	tm.huellas_red._anotar_huella_red(ch["dueno"], int(ch["clase"]), ch["f"], queda)
	tm.charcos_vista._charco_visible(clave, ch["f"], queda, ch["dueno"])


# Lo que dice la huella 'f', en su dibujo 'vis' (en todas las pantallas: charcos_vista._charco_visible).
static func vestir(vis, f) -> void:
	if not (vis is Node) or not is_instance_valid(vis) or not ("cargas_max" in vis):
		return
	var t: int = maxi(int(f.tramos), 0)
	vis.cargas = t & 31
	vis.cargas_max = (t >> 5) & 31
	var veces: int = t >> 10
	if int(vis.get_meta(&"puas_vistas", 0)) != veces:
		vis.set_meta(&"puas_vistas", veces)
		vis.puas()


# ¿HAY ALGUIEN HACIENDO ALGO en esta pantalla? Un ataque viendose, tu apuntando, recitando o andando (la nube de la Supercelula
# se aparta mientras tanto: nube_queda.gd).
static func ocupado(pantalla) -> bool:
	var tm = pantalla.turno_mapa
	if tm == null:
		return false
	if tm._apuntando != null or (pantalla._fx != null and pantalla._fx.ocupada()):
		return true
	var ahora: int = Time.get_ticks_msec()
	for c in pantalla._aliados + pantalla._enemies:
		var cu: Node2D = tm.cuerpo_de(c)
		if cu == null:
			continue
		var antes: Vector2 = cu.get_meta(&"nube_pos", cu.global_position)
		if antes.distance_to(cu.global_position) > 0.6:
			cu.set_meta(&"nube_ms", ahora)
		cu.set_meta(&"nube_pos", cu.global_position)
		if ahora - int(cu.get_meta(&"nube_ms", -10000)) < 250:
			return true
	return false

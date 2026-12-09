# ============================================================
# LAS OPERACIONES DE LA BOLSA DE LAS RUINAS (fase 6d, 09/12), SOLO DE LA SALA (cartera_ops.SOLO_SALA): las pide
# net_ruinas cuando te concede un cofre o te deja abrir un botin, nunca tu juego por su cuenta.
#   cofre_ruinas        [categoria, normales, intactos, piso]  los cristales y el saco sellado de ese piso, a tu bolsa
#   abrir_botin_ruinas  [piso]                                 un saco de ese piso fuera de tu bolsa (luego, la pieza)
# Sin class_name: por preload.
# ============================================================
extends RefCounted

const _R := preload("res://scripts/core/game/cartera_datos.gd")
const _Sala := preload("res://scripts/net/red/ruinas_cofres_sala.gd")


static func cofre(a: Array) -> Dictionary:
	if a.size() < 4:
		return _R.no("datos")
	var cat: int = clampi(int(a[0]), 1, 10)
	for par in [[Cristal.Calidad.NORMAL, int(a[1])], [Cristal.Calidad.INTACTO, int(a[2])]]:
		if int(par[1]) <= 0:
			continue
		var c := Cristal.new()
		c.categoria = cat
		c.calidad = par[0]
		Game.al_suelo.embolsar(c, int(par[1]))
	Game.al_suelo.embolsar(MaterialItem.crear(_Sala.botin_de(int(a[3]))), 1)
	return _R.si()


static func abrir_botin(a: Array) -> Dictionary:
	var d: MaterialData = _Sala.botin_de(int(a[0])) if a.size() > 0 else null
	if d == null or Game.bolsa.cantidad(d) <= 0:
		return _R.no("no_tienes")
	for cal in MaterialItem.Calidad.values():
		if Game.bolsa.quitar_de(d, cal, 1) > 0:
			return _R.si(_Sala.piso_de(d))
	return _R.no("no_tienes")

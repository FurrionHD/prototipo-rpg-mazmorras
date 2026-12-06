# ============================================================
#  meditacion.gd  (sin class_name: lo usa acciones_ficha.gd por preload)
#  MEDITAR EN LA TORRE (el gacha), entero y en un sitio: cupo, precio, tiradas, garantizados, bolsa e historial. Salio del menu
#  (ui/maestro/meditar.gd) el 04/12 (SALA DUENA): lo ejecuta LA SALA con la ficha del que medita; el menu solo enseña lo que
#  ha salido. Antes el azar lo tiraba su juego.
# ============================================================
extends RefCounted

const _Libros := preload("res://scripts/core/libros.gd")


# {"tiradas": [{"item", "spell", "pity"}], "pedidas", "msg"}. Con cupo (el banner del novato, 30 para TODO el mundo) se dan las
# que queden y se cobran esas, no las que pidio.
static func meditar(pj: PersonajeData, i_banner: int, cuantas: int) -> Dictionary:
	var out: Dictionary = {"tiradas": [], "pedidas": cuantas, "msg": ""}
	if pj == null or not (cuantas in [1, 10]) or i_banner < 0 or Game.gacha.banner(i_banner).is_empty() \
			or Game.encargos_grupo.esta_de_encargo(pj):
		out["msg"] = "No se puede meditar ahora."
		return out
	var cupo: int = int(Game.gacha.banner(i_banner).get("cupo", 0))
	var ya: int = Game.tiradas_novato
	var k: int = cuantas if cupo <= 0 else mini(cuantas, maxi(0, cupo - ya))
	if k <= 0:
		out["msg"] = "Este rito ya se ha agotado en este mundo."
		return out
	if not Game.tienda.gastar(Game.gacha.gacha_precio_tanda(i_banner, ya, k)):
		out["msg"] = "No te llega."
		return out
	if cupo > 0:
		Game.tiradas_novato += k
		Net.hogar._difundir_tiradas_novato()
	var pool: Array = Game.gacha.pool_banner(grimorios(), i_banner)
	var libros: Array = tochos()
	var rng := RandomNumberGenerator.new()   # sin semilla fija: aqui se quiere azar de verdad
	preload("res://scripts/core/semilla_pruebas.gd").azar_rng(rng, 2)   # (06/12) fija en las pruebas
	for n in k:
		# EL NUMERO DE TIRADA DEL MUNDO de esta: de el salen el garantizado de bienvenida (la primera) y el de despedida (la
		# que cierra el cupo).
		var garantiza: int = Game.gacha.gacha_garantia_suelta(i_banner, Game.tiradas_novato - (k - 1 - n))
		var t: Dictionary = Game.gacha.tirar_meditacion(pj, rng, pool, libros, i_banner, garantiza)
		var c: ConsumableData = t.get("item")
		if c == null:
			continue
		Game.consumo.add_consumable(c, 1)
		Game.gacha.gacha_apuntar(pj, c, int(t.get("pity", -1)))
		out["tiradas"].append(t)
	return out


static func grimorios() -> Array:
	var out: Array = []
	for ruta in _Libros.GRIMORIOS:
		var c: ConsumableData = load(ruta) as ConsumableData
		if c != null and c.spell != null:
			out.append(c.spell)
	return out


static func tochos() -> Array:
	var out: Array = []
	for ruta in _Libros.TOCHOS:
		var c: ConsumableData = load(ruta) as ConsumableData
		if c != null:
			out.append(c)
	return out

# ============================================================
#  cartera_cuenta.gd  (sin class_name: lo usan net_cartera.gd y cartera_jd.gd por preload)
#  LA CARTERA COMO UNA CUENTA: clave -> [cuantos, que es]. Dinero, materiales, cristales, carbon y pociones, todo contado
#  igual, para poder RESTAR dos carteras ("que ha cambiado") y SUMAR el cambio a otra sin pisarla.  (SALA DUENA, 04/12)
#
#  POR QUE: mandar la cartera ENTERA de un lado a otro borraba lo que entraba mientras tanto (minas un cristal, la sala
#  contesta a una compra con su copia de antes y el cristal desaparece). Las diferencias se suman en cualquier orden.
#
#  Claves: "$" dinero · las de Monton.clave_de ("m|..." y "c|...") · "p|<ruta>" pociones. En que saco cae un material
#  (bolsa o carbonera) lo dice su tipo, asi que no hace falta apuntarlo.
# ============================================================
extends RefCounted

const DINERO := "$"


# La cuenta de lo que lleva Game ahora.
static func de_game() -> Dictionary:
	var p: Dictionary = {}
	for c in Game.consumables:
		if c != null and c.resource_path != "":
			p[c.resource_path] = int(Game.consumables[c])
	return contar(Game.money, [Game.bolsa.montones(), Game.cristales.montones(), Game.carbonera.montones()], p)


# La de una ficha (las listas valen contadas o de un objeto por unidad).
static func de_jd(jd: JugadorData) -> Dictionary:
	return contar(jd.dinero, [jd.materiales, jd.crystals, jd.carbon], jd.consumibles)


static func contar(dinero: int, listas: Array, pociones: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if dinero != 0:
		out[DINERO] = [dinero, {}]
	for lista in listas:
		for it in lista:
			var k: String = Monton.clave_de(it)
			if k == "":
				continue
			var n: int = maxi(1, int(it.n))
			if out.has(k):
				out[k][0] += n
			else:
				var d: Dictionary = Net.suelo._item_a_dict(it)
				d.erase("n")
				out[k] = [n, d]
	for ruta in pociones:
		if int(pociones[ruta]) > 0:
			out["p|" + String(ruta)] = [int(pociones[ruta]), {"t": "con", "ruta": String(ruta)}]
	return out


# a + b*signo, sin las claves que quedan a cero.
static func sumar(a: Dictionary, b: Dictionary, signo: int = 1) -> Dictionary:
	var out: Dictionary = a.duplicate(true)
	for k in b:
		var n: int = int(b[k][0]) * signo + (int(out[k][0]) if out.has(k) else 0)
		if n == 0:
			out.erase(k)
		else:
			out[k] = [n, b[k][1]]
	return out


static func restar(a: Dictionary, b: Dictionary) -> Dictionary:
	return sumar(a, b, -1)


# Deja Game con ESA cuenta, tocando solo lo que cambia (los montones que no cambian siguen siendo los mismos objetos:
# un menu abierto no pierde lo elegido). Lo negativo se queda en cero: nadie debe cosas.
static func a_game(objetivo: Dictionary) -> void:
	var cambio: Dictionary = restar(objetivo, de_game())
	for k in cambio:
		var n: int = int(cambio[k][0])
		if k == DINERO:
			Game.money = maxi(0, Game.money + n)
			continue
		var it: Resource = Net.suelo._item_de_dict(cambio[k][1])
		if it is ConsumableData:
			var q: int = int(Game.consumables.get(it, 0)) + n
			if q > 0:
				Game.consumables[it] = q
			else:
				Game.consumables.erase(it)
				Game.consumo._soltar_cebo_si_era(it)
		elif it != null:
			var saco: Monton = Game.cristales if it is Cristal else Game.bolsa
			if it is MaterialItem and int((it as MaterialItem).data.tipo) == MaterialData.Tipo.COMBUSTIBLE:
				saco = Game.carbonera
			if n > 0:
				saco.anadir(it, n)
			else:
				saco.quitar(it, -n)


# Para saber si ha cambiado sin contar entera (se mira varias veces por segundo).
static func sello() -> Array:
	return [Game.money, Game.bolsa, Game.bolsa.version, Game.cristales, Game.cristales.version, Game.carbonera,
		Game.carbonera.version, Game.consumables.hash()]


# "+3 m|cobre|2|0, -50 $": para el registro de la sala.
static func texto(d: Dictionary) -> String:
	var p: PackedStringArray = []
	for k in d:
		p.append("%+d %s" % [int(d[k][0]), String(k).get_file()])
	return ", ".join(p)

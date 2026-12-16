# ============================================================
# SOLTAR AL SUELO Y RECOGER
# ============================================================
extends Node


# ============================================================
#  SOLTAR items de la bolsa al SUELO (se pueden recoger con F)
# ============================================================

# Suelta `cantidad` unidades EQUIVALENTES a `modelo` (mismo tipo/categoria/calidad) de la
# bolsa, dejandolas en el suelo junto al jugador. Devuelve cuantas solto.
const _Equipo := preload("res://scripts/core/game/suelo_equipo.gd")
const SOLTAR_DELANTE := 30.0   # px por delante de los pies
# delante = true: cae DELANTE de ti, a donde miras (la ruedita de cristales: es para cebar a un enemigo).
func soltar_item(modelo: Resource, cantidad: int, delante: bool = false) -> int:
	if modelo == null or cantidad <= 0:
		return 0
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode == null:
		return 0
	return soltar_desde(modelo, cantidad, _centro(pnode, delante), 6.0 if delante else 18.0)


# Donde cae: a tus pies, o DELANTE de ti, a donde miras.
func _centro(pnode: Node2D, delante: bool) -> Vector2:
	if not delante:
		return pnode.global_position
	var mira: Vector2 = pnode.get("_facing") if pnode.get("_facing") is Vector2 else Vector2.DOWN
	return pnode.global_position + mira.normalized() * SOLTAR_DELANTE


# LO QUE USAN LOS MENUS (04/12, SALA DUENA): lo saca de mi bolsa y lo planta la SALA. Devuelve cuantos solto.
func soltar_por_sala(modelo: Resource, cantidad: int, delante: bool = false) -> int:
	if not Net.activo:
		return soltar_item(modelo, cantidad, delante)
	var pnode := get_tree().get_first_node_in_group("player") as Node2D
	if pnode == null or modelo == null or cantidad <= 0:
		return 0
	var r: Dictionary = await Net.cartera.pedir("soltar",
		[Net.suelo._item_a_dict(modelo), cantidad, _centro(pnode, delante), delante])
	return int(r["res"]) if bool(r.get("ok", false)) else 0


# De la bolsa de Game (en la sala, la del jugador montada) al suelo, alrededor de 'centro'.
# UN SOLO MONTON EN EL SUELO (optimizacion 1A, 16/10): soltar 40 de cobre eran 40 nodos y, en multi, 40 viajes al host;
# ahora es un drop con su cantidad (DropPickup.cantidad, el "x40" que pinta). Los CRISTALES no: siguen cayendo de uno en
# uno, porque son cebo -- el slime se come UNO (ComerCristales) y un monton entero se lo tragaria de golpe.
func soltar_desde(modelo: Resource, cantidad: int, centro: Vector2, disp: float, lugar: String = "") -> int:
	var de_uno: bool = modelo is Cristal
	var soltados: int = 0
	while soltados < cantidad:
		var item: Resource = _sacar_de_bolsa(modelo)
		if item == null:
			break
		var n: int = 1
		if not de_uno:
			while soltados + n < cantidad and _sacar_de_bolsa(modelo) != null:
				n += 1
		# Pequeño desvio para que no queden todos apilados en el mismo pixel.
		Net.suelo.solicitar_soltar(item, centro + Vector2(randf_range(-disp, disp), randf_range(-disp, disp)), n, lugar)
		soltados += n
	if soltados > 0:
		print("[bolsa] Sueltas %d x %s al suelo" % [soltados, _nombre_item(modelo)])
	return soltados


# Planta en el SUELO 'item' (n unidades iguales en un solo monton) en 'pos'. Sin sacarlo de ninguna bolsa: lo
# usa lo que sale de una pelea (las flechas que se recuperan). En multi lo reparte Net, como todo el suelo.
# 'lugar': el sitio donde cae, si no es el de esta maquina (en la sala: el piso de quien lo suelta, ver Net.suelo).
func soltar_en_suelo(item: Resource, pos: Vector2, n: int = 1, lugar: String = "") -> void:
	if item == null or n <= 0:
		return
	Net.suelo.solicitar_soltar(item, pos, n, lugar)


# Mete un item recogido del suelo en la bolsa, con su descubrimiento, su log y su aviso del
# HUD. Lo comparten la recogida local (player.gd, tecla F) y la concedida por red (Net): como
# solo corre en el proceso de QUIEN recoge, el aviso sale solo en su pantalla.
# n = cuantas iguales (un monton del suelo, DropPickup.cantidad): entran de golpe, sin un objeto por unidad.
# El n que traiga el propio item NO cuenta: manda el del monton del suelo.
func embolsar(item: Resource, n: int = 1) -> void:
	n = maxi(1, n)
	if _Equipo.se_suelta(item):   # sin sala: un arma o armadura del suelo, a tu equipo
		_Equipo.dar(0, _Equipo.a_dict(item))
	elif item is MaterialItem:
		var m := item as MaterialItem
		m.n = n
		# POR EL EMBUDO, no a 'materiales' a pelo: el COMBUSTIBLE va a la carbonera. Ahora que el
		# carbon se puede soltar para pasarselo a un compañero, recogerlo por aqui lo metia en la
		# bolsa -donde pesa, se guarda en el almacen y el farolillo no lo encuentra-, o sea que darle
		# carbon a alguien se lo convertia en otra cosa.
		Game.bolsa_pesca.guardar_material(m)
		Game.materiales_taller.descubrir(m.data)
		print("Recoges: ", n, " x ", m.nombre(), " (", m.calidad_texto(), "). Total materiales: ",
			Game.bolsa.total())
		Game.recolectar._aviso_recogida(m.nombre(), n, m.calidad_texto())
	elif item is Cristal:
		var c := item as Cristal
		Game.cristales.anadir(c, n)
		print("Recoges: ", n, " x Cristal Cat ", c.categoria, " (", c.calidad_texto(),
			"). Total cristales: ", Game.cristales.total())
		Game.recolectar._aviso_recogida("Cristal T%d" % c.categoria, n, c.calidad_texto())
	elif item is ConsumableData:
		# Por el mismo embudo que las compra la tienda: es un contador, no una lista.
		var cd := item as ConsumableData
		# Si era un libro ya leido, add_consumable lo ha vendido y YA ha avisado el: aqui no se vuelve
		# a avisar, o saldrian dos carteles seguidos diciendo cosas distintas del mismo objeto.
		if Game.consumo.add_consumable(cd, n) > 0:
			return
		print("Recoges: ", n, " x ", cd.nombre, ". Total consumibles: ", Game.consumo.consumibles_total())
		Game.recolectar._aviso_recogida(cd.nombre, n, "")


# Saca de la bolsa UNA unidad equivalente al modelo (y la devuelve). null si no queda.
func _sacar_de_bolsa(modelo: Resource) -> Resource:
	if modelo is Cristal:
		var c: Resource = Game.cristales.sacar_uno(modelo)
		if c != null:
			return c
	elif modelo is MaterialItem:
		var mm := modelo as MaterialItem
		var m: Resource = Game.bolsa.sacar_uno(mm)
		if m != null:
			return m
		# Y LA CARBONERA, que es otro saco. El carbon vive fuera de 'materiales' (no pesa, no va al
		# almacen: ver la nota de Game.carbon), asi que mirando solo ahi arriba soltar un carbon
		# devolvia 0 EN SILENCIO -- no habia ningun filtro que lo prohibiera, simplemente no se le
		# buscaba donde esta. Al recogerlo, guardar_material() ya lo devuelve solo a la carbonera.
		var c2: Resource = Game.carbonera.sacar_uno(mm)
		if c2 != null:
			return c2
	elif modelo is ConsumableData:
		# LAS POCIONES NO SON ITEMS: la bolsa las lleva como un contador por .tres
		# (Game.consumables), asi que aqui no hay nada que "sacar" de un array -- se resta una y se
		# devuelve el PROPIO recurso, que es lo unico que hace falta para saber que hay en el suelo.
		# Como el .tres es compartido, el pickup no puede guardar estado por unidad; tampoco lo
		# necesita.
		var cd := modelo as ConsumableData
		# Si era el ultimo cebo puesto, quitar_consumible ya lo saca del anzuelo.
		if Game.consumo.quitar_consumible(cd, 1) <= 0:
			return null
		return cd
	return null


# Nombre legible de un item de bolsa (para logs / UI).
func _nombre_item(item: Resource) -> String:
	if item is Cristal:
		var c := item as Cristal
		return "Cristal de categoría %d (%s)" % [c.categoria, c.calidad_texto()]
	if item is MaterialItem:
		var m := item as MaterialItem
		return m.con_estado(m.nombre())
	if item is ConsumableData:
		return (item as ConsumableData).nombre
	return "?"

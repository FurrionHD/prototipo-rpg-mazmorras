# ============================================================
#  cartera_ops.gd  (sin class_name: lo usa net_cartera.gd por preload)
#  LAS OPERACIONES DE LA CARTERA QUE DECIDE LA SALA (SALA DUENA, tanda 1, 04/12).
#
#  Cada una: COMPRUEBA lo que llega (tipos, rangos, que exista, que este a la venta) y llama a la funcion de siempre
#  (Game.tienda...). En la sala corre con la cartera del jugador montada en Game (ver net_cartera.ejecutar_para); sin
#  red, sobre la tuya. Nada de lo que llega se da por bueno: el cliente solo dice QUE quiere, nunca CUANTO cuesta.
#
#  Devuelven SIEMPRE {"ok": bool, "msg": String, "res": Variant}. msg cuando no se pudo:
#    "op_desconocida" · "datos" (llego algo mal formado) · "no_a_la_venta" · "sin_dinero" · "no_tienes" · "nada"
#    · "sin_bote" (no hay tanto en la hucha)
#
#  AÑADIR UNA: su nombre en OPS, su linea en ejecutar() y su funcion _op_<nombre>. Y su prueba en tools/unitarias/test_cartera_ops.gd.
# ============================================================
extends RefCounted

const _Catalogo := preload("res://scripts/core/game/catalogo_tienda.gd")

const OPS: Array[String] = ["comprar_consumible", "comprar_lote", "comprar_comida", "vender_material",
	"vender_consumible", "vender_cristales", "depositar_bote", "retirar_bote", "gastar_consumible", "sacar_municion"]
# LAS QUE SOLO PIDE LA SALA al resolver tu turno (cargar municion: ver
# peticiones_red.aplicar_accion_remota), nunca el cliente por su cuenta (net_cartera._pedir_op las rechaza).
const SOLO_SALA: Array[String] = ["sacar_municion"]


static func ejecutar(op: String, args: Array) -> Dictionary:
	match op:
		"comprar_consumible": return _op_comprar_consumible(args)
		"comprar_lote": return _op_comprar_lote(args)
		"comprar_comida": return _op_comprar_comida(args)
		"vender_material": return _op_vender_material(args)
		"vender_consumible": return _op_vender_consumible(args)
		"vender_cristales": return _op_vender_cristales(args)
		"depositar_bote": return _op_depositar_bote(args)
		"retirar_bote": return _op_retirar_bote(args)
		"gastar_consumible": return _op_gastar_consumible(args)
		"sacar_municion": return _op_sacar_municion(args)
	return _no("op_desconocida")


# ============================================================
#  LAS OPERACIONES
# ============================================================

# [ruta de la pocion o el cebo, cuantas]
static func _op_comprar_consumible(a: Array) -> Dictionary:
	var base: Resource = _recurso(a, 0)
	var n: int = _entero(a, 1, 1, _Catalogo.TOPE_PUNADO)
	if base == null or n <= 0:
		return _no("datos")
	if not _Catalogo.consumible_en_venta(base):
		return _no("no_a_la_venta")
	if not Game.tienda.comprar_consumible(base as ConsumableData, n):
		return _no("sin_dinero")
	return _si(Game.tienda.precio_compra(base) * n)


# LA CESTA DE LA TIENDA: [[ruta, cuantas], ...]. O ENTERA o nada (Game.tienda.comprar_lote mira el total antes).
# Por ahora SOLO pociones: el equipo va al baul, que es de la tanda 2 (hasta entonces la cesta con equipo va por el
# camino viejo, ver tienda_comprar._lote_a_sala).
const TOPE_CESTA := 32

static func _op_comprar_lote(a: Array) -> Dictionary:
	if a.size() != 1 or not (a[0] is Array) or (a[0] as Array).is_empty() or (a[0] as Array).size() > TOPE_CESTA:
		return _no("datos")
	var entradas: Array = []
	for e in a[0]:
		if not (e is Array):
			return _no("datos")
		var base: Resource = _recurso(e, 0)
		var n: int = _entero(e, 1, 1, _Catalogo.TOPE_PUNADO)
		if base == null or n <= 0:
			return _no("datos")
		if not _Catalogo.consumible_en_venta(base):
			return _no("no_a_la_venta")
		entradas.append({"base": base, "tier": 1, "n": n})
	var cobrado: int = Game.tienda.comprar_lote(entradas)
	return _si(cobrado) if cobrado > 0 else _no("sin_dinero")


# [ruta de la comida, cuantas, puesto del mercadillo]
static func _op_comprar_comida(a: Array) -> Dictionary:
	var base: Resource = _recurso(a, 0)
	var n: int = _entero(a, 1, 1, _Catalogo.TOPE_PUNADO)
	var puesto: int = _entero(a, 2, 0, 999)
	if base == null or n <= 0 or puesto < 0:
		return _no("datos")
	if not _Catalogo.comida_en_venta(base, puesto):
		return _no("no_a_la_venta")
	if not Game.tienda.comprar_material(base as MaterialData, n):
		return _no("sin_dinero")
	return _si(Game.tienda.precio_comida(base as MaterialData) * n)


# [el material como lo manda la red (Net.suelo._item_a_dict), cuantos]. De la BOLSA (lo del baul del hogar va por el hogar).
static func _op_vender_material(a: Array) -> Dictionary:
	if a.size() < 2 or not (a[0] is Dictionary):
		return _no("datos")
	var modelo: Resource = Net.suelo._item_de_dict(a[0])
	var n: int = _entero(a, 1, 1, 9999)
	if not (modelo is MaterialItem) or n <= 0:
		return _no("datos")
	var cobrado: int = Game.tienda.vender_item(modelo, n, false)
	return _si(cobrado) if cobrado > 0 else _no("no_tienes")


# [ruta de la pocion, cuantas]
static func _op_vender_consumible(a: Array) -> Dictionary:
	var c: Resource = _recurso(a, 0)
	var n: int = _entero(a, 1, 1, 9999)
	if not (c is ConsumableData) or n <= 0:
		return _no("datos")
	var cobrado: int = Game.tienda.vender_consumible(c as ConsumableData, n)
	return _si(cobrado) if cobrado > 0 else _no("no_tienes")


# []
static func _op_vender_cristales(_a: Array) -> Dictionary:
	var cobrado: int = Game.tienda.vender_todos_cristales()
	return _si(cobrado) if cobrado > 0 else _no("nada")


# EL BOTE DEL HOGAR (la hucha): es del MUNDO (Game.bote_dinero, uno para todos) y el dinero, tuyo. Antes tu bolsillo
# cambiaba en TU maquina y el bote en la sala, por dos caminos: ahora las dos cosas las hace la sala, juntas.
const TOPE_BOTE := 1000000000

# [cuanto]
static func _op_depositar_bote(a: Array) -> Dictionary:
	var n: int = _entero(a, 0, 1, TOPE_BOTE)
	if n <= 0:
		return _no("datos")
	if not Game.tienda.gastar(n):
		return _no("sin_dinero")
	Game.bote_dinero += n
	Net.hogar._difundir_bote()
	return _si(n)


# [cuanto]
static func _op_retirar_bote(a: Array) -> Dictionary:
	var n: int = _entero(a, 0, 1, TOPE_BOTE)
	if n <= 0:
		return _no("datos")
	if Game.bote_dinero < n:
		return _no("sin_bote")
	Game.bote_dinero -= n
	Game.tienda.ingresar(n)
	Net.hogar._difundir_bote()
	return _si(n)


# GASTAR UNO: beber o untar en la pelea (lo pide la sala) y usar algo fuera de ella (net_cartera.gastar). [ruta]
static func _op_gastar_consumible(a: Array) -> Dictionary:
	var c: Resource = _recurso(a, 0)
	if not (c is ConsumableData):
		return _no("datos")
	return _si() if Game.consumo.gastar_consumible(c as ConsumableData) else _no("no_tienes")


# EN LA PELEA: cargar municion de la bolsa, la mejor primero. [ruta, cuantas] -> res = las calidades sacadas (las
# calcula la sala con TU bolsa: antes las mandaba el cliente y la sala se las creia).
static func _op_sacar_municion(a: Array) -> Dictionary:
	var md: Resource = _recurso(a, 0)
	var n: int = _entero(a, 1, 1, 999)
	if not (md is MunicionData) or n <= 0:
		return _no("datos")
	var cals: Array = Game.consumo.sacar_municion_de_bolsa(md as MunicionData, n)
	return _si(cals) if not cals.is_empty() else _no("no_tienes")


# ============================================================
#  COMPROBAR LO QUE LLEGA
# ============================================================

# Un recurso del juego por su ruta: solo de res://resources/ (nada de rutas raras) y que exista.
static func _recurso(a: Array, i: int) -> Resource:
	if i >= a.size() or not (a[i] is String):
		return null
	var ruta: String = a[i]
	if not ruta.begins_with("res://resources/") or ".." in ruta or not ResourceLoader.exists(ruta):
		return null
	return load(ruta)


# Un entero dentro de [lo, hi]; -1 si falta, no es numero o se sale.
static func _entero(a: Array, i: int, lo: int, hi: int) -> int:
	if i >= a.size() or not (a[i] is int or a[i] is float):
		return -1
	var v: float = float(a[i])
	if v != floorf(v) or v < lo or v > hi:
		return -1
	return int(v)


static func _si(res: Variant = null) -> Dictionary:
	return {"ok": true, "msg": "", "res": res}


static func _no(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg, "res": null}

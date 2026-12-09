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

const _R := preload("res://scripts/core/game/cartera_datos.gd")
const _Botin := preload("res://scripts/core/game/cartera_ops_botin.gd")
const _Baul := preload("res://scripts/core/game/cartera_ops_baul.gd")
const _Ruinas := preload("res://scripts/core/game/cartera_ops_ruinas.gd")   # (09/12) el cofre y el botin de las ruinas
const _Catalogo := preload("res://scripts/core/game/catalogo_tienda.gd")

const OPS: Array[String] = ["comprar_consumible", "comprar_lote", "comprar_comida", "vender_material",
	"vender_consumible", "vender_cristales", "depositar_bote", "retirar_bote", "gastar_consumible", "sacar_municion",
	"extraer", "recolectar", "pescar", "soltar", "embolsar", "prender", "perder_botin", "devolver_municion",
	"meter_cofre", "sacar_cofre", "baul_guardar", "baul_recoger", "baul_mover", "baul_vender", "ficha",
	"cofre_ruinas", "abrir_botin_ruinas"]
# LAS QUE SOLO PIDE LA SALA al resolver tu turno (cargar municion: ver
# peticiones_red.aplicar_accion_remota), nunca el cliente por su cuenta (net_cartera._pedir_op las rechaza).
# (07/12) "recolectar" tambien: decia la CALIDAD el jugador; ahora la saca la sala repitiendo el minijuego (scripts/core/faena/).
const SOLO_SALA: Array[String] = ["sacar_municion", "embolsar", "perder_botin", "devolver_municion", "recolectar", "extraer", "pescar",
	"cofre_ruinas", "abrir_botin_ruinas"]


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
		"extraer": return _Botin.extraer(args)
		"recolectar": return _Botin.recolectar(args)
		"pescar": return _Botin.pescar(args)
		"soltar": return _Botin.soltar(args)
		"embolsar": return _Botin.embolsar(args)
		"prender": return _Botin.prender(args)
		"perder_botin": return _Botin.perder_botin(args)
		"devolver_municion": return _Botin.devolver_municion(args)
		"meter_cofre": return _Botin.meter_cofre(args)
		"sacar_cofre": return _Botin.sacar_cofre(args)
		"ficha":   # una accion sobre su ficha: forjar, equipar, aprender... (net_ficha.gd)
			if args.size() != 2 or not (args[0] is String) or not (args[1] is Array) or Net.cartera.jd_actual == null:
				return _R.no("datos")
			return Net.ficha.ejecutar(Net.cartera.jd_actual, args[0], args[1])
		"baul_guardar": return _Baul.guardar(args)
		"baul_recoger": return _Baul.recoger(args)
		"baul_mover": return _Baul.mover(args)
		"baul_vender": return _Baul.vender(args)
		"cofre_ruinas": return _Ruinas.cofre(args)
		"abrir_botin_ruinas": return _Ruinas.abrir_botin(args)
	return _R.no("op_desconocida")


# ============================================================
#  LAS OPERACIONES
# ============================================================

# [ruta de la pocion o el cebo, cuantas]
static func _op_comprar_consumible(a: Array) -> Dictionary:
	var base: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, _Catalogo.TOPE_PUNADO)
	if base == null or n <= 0:
		return _R.no("datos")
	if not _Catalogo.consumible_en_venta(base):
		return _R.no("no_a_la_venta")
	if not Game.tienda.comprar_consumible(base as ConsumableData, n):
		return _R.no("sin_dinero")
	return _R.si(Game.tienda.precio_compra(base) * n)


# LA CESTA DE LA TIENDA: [[ruta, cuantas], ...]. O ENTERA o nada (Game.tienda.comprar_lote mira el total antes).
# Por ahora SOLO pociones: el equipo va al baul, que es de la tanda 2 (hasta entonces la cesta con equipo va por el
# camino viejo, ver tienda_comprar._lote_a_sala).
const TOPE_CESTA := 32

static func _op_comprar_lote(a: Array) -> Dictionary:
	if a.size() != 1 or not (a[0] is Array) or (a[0] as Array).is_empty() or (a[0] as Array).size() > TOPE_CESTA:
		return _R.no("datos")
	var entradas: Array = []
	for e in a[0]:
		if not (e is Array):
			return _R.no("datos")
		var base: Resource = _R.recurso(e, 0)
		var n: int = _R.entero(e, 1, 1, _Catalogo.TOPE_PUNADO)
		if base == null or n <= 0:
			return _R.no("datos")
		if not _Catalogo.consumible_en_venta(base):
			return _R.no("no_a_la_venta")
		entradas.append({"base": base, "tier": 1, "n": n})
	var cobrado: int = Game.tienda.comprar_lote(entradas)
	return _R.si(cobrado) if cobrado > 0 else _R.no("sin_dinero")


# [ruta de la comida, cuantas, puesto del mercadillo]
static func _op_comprar_comida(a: Array) -> Dictionary:
	var base: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, _Catalogo.TOPE_PUNADO)
	var puesto: int = _R.entero(a, 2, 0, 999)
	if base == null or n <= 0 or puesto < 0:
		return _R.no("datos")
	if not _Catalogo.comida_en_venta(base, puesto):
		return _R.no("no_a_la_venta")
	if not Game.tienda.comprar_material(base as MaterialData, n):
		return _R.no("sin_dinero")
	return _R.si(Game.tienda.precio_comida(base as MaterialData) * n)


# [el material como lo manda la red (Net.suelo._item_a_dict), cuantos]. De la BOLSA (lo del baul del hogar va por el hogar).
static func _op_vender_material(a: Array) -> Dictionary:
	if a.size() < 2 or not (a[0] is Dictionary):
		return _R.no("datos")
	var modelo: Resource = Net.suelo._item_de_dict(a[0])
	var n: int = _R.entero(a, 1, 1, 9999)
	if not (modelo is MaterialItem) or n <= 0:
		return _R.no("datos")
	var cobrado: int = Game.tienda.vender_item(modelo, n, false)
	return _R.si(cobrado) if cobrado > 0 else _R.no("no_tienes")


# [ruta de la pocion, cuantas]
static func _op_vender_consumible(a: Array) -> Dictionary:
	var c: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, 9999)
	if not (c is ConsumableData) or n <= 0:
		return _R.no("datos")
	var cobrado: int = Game.tienda.vender_consumible(c as ConsumableData, n)
	return _R.si(cobrado) if cobrado > 0 else _R.no("no_tienes")


# []
static func _op_vender_cristales(_a: Array) -> Dictionary:
	var cobrado: int = Game.tienda.vender_todos_cristales()
	return _R.si(cobrado) if cobrado > 0 else _R.no("nada")


# EL BOTE DEL HOGAR (la hucha): es del MUNDO (Game.bote_dinero, uno para todos) y el dinero, tuyo. Antes tu bolsillo
# cambiaba en TU maquina y el bote en la sala, por dos caminos: ahora las dos cosas las hace la sala, juntas.
const TOPE_BOTE := 1000000000

# [cuanto]
static func _op_depositar_bote(a: Array) -> Dictionary:
	var n: int = _R.entero(a, 0, 1, TOPE_BOTE)
	if n <= 0:
		return _R.no("datos")
	if not Game.tienda.gastar(n):
		return _R.no("sin_dinero")
	Game.bote_dinero += n
	Net.hogar._difundir_bote()
	return _R.si(n)


# [cuanto]
static func _op_retirar_bote(a: Array) -> Dictionary:
	var n: int = _R.entero(a, 0, 1, TOPE_BOTE)
	if n <= 0:
		return _R.no("datos")
	if Game.bote_dinero < n:
		return _R.no("sin_bote")
	Game.bote_dinero -= n
	Game.tienda.ingresar(n)
	Net.hogar._difundir_bote()
	return _R.si(n)


# GASTAR UNO: beber o untar en la pelea (lo pide la sala) y usar algo fuera de ella (net_cartera.gastar). [ruta]
static func _op_gastar_consumible(a: Array) -> Dictionary:
	var c: Resource = _R.recurso(a, 0)
	if not (c is ConsumableData):
		return _R.no("datos")
	if not Game.consumo.gastar_consumible(c as ConsumableData):
		return _R.no("no_tienes")
	if (c as ConsumableData).es_vuelta_pueblo():   # (pasada 07/12) la sala ve la piedra: puede volver (y ofrecerla)
		preload("res://scripts/net/red/vuelta_sala.gd").piedra(Net.cartera.peticionario, (c as ConsumableData).piso_max_vuelta)
	return _R.si()


# EN LA PELEA: cargar municion de la bolsa, la mejor primero. [ruta, cuantas] -> res = las calidades sacadas (las
# calcula la sala con TU bolsa: antes las mandaba el cliente y la sala se las creia).
static func _op_sacar_municion(a: Array) -> Dictionary:
	var md: Resource = _R.recurso(a, 0)
	var n: int = _R.entero(a, 1, 1, 999)
	if not (md is MunicionData) or n <= 0:
		return _R.no("datos")
	var cals: Array = Game.consumo.sacar_municion_de_bolsa(md as MunicionData, n)
	return _R.si(cals) if not cals.is_empty() else _R.no("no_tienes")

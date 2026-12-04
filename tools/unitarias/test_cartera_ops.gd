extends "res://tools/unitarias/caso.gd"
# LA CARTERA QUE DECIDE LA SALA (SALA DUENA, tanda 1, 04/12): que cada operacion compruebe lo que le llega (nada se da
# por bueno), que cobre lo justo, que si no puede no toque nada, y que montar/desmontar en la sala deje la cartera del
# jugador EXACTA y el Game de la sala vacio.

const _Ops := preload("res://scripts/core/game/cartera_ops.gd")
const _Cartera := preload("res://scripts/core/game/cartera_jd.gd")
const _Cuenta := preload("res://scripts/core/game/cartera_cuenta.gd")
const POCION := "res://resources/consumables/pocion_menor.tres"
const POCION_T2 := "res://resources/consumables/pocion_media.tres"

var _guardada := JugadorData.new()


func _empezar(nombre_test: String) -> void:
	super(nombre_test)
	_Cartera.a_jd(_guardada)          # lo que hubiera, para dejarlo igual al acabar
	_Cartera.de_jd(JugadorData.new())  # y empezar cada caso con la cartera vacia


func _pocion() -> ConsumableData:
	return load(POCION)


func _cuantas(ruta: String) -> int:
	return int(Game.consumables.get(load(ruta), 0))


func test_comprar_pocion_cobra_lo_justo() -> void:
	Game.money = 1000
	var precio: int = Game.tienda.precio_compra(_pocion())
	var r: Dictionary = _Ops.ejecutar("comprar_consumible", [POCION, 3])
	cierto(bool(r["ok"]), "se compra")
	igual(Game.money, 1000 - precio * 3, "cobra 3 veces su precio")
	igual(_cuantas(POCION), 3, "y te llevas 3")
	igual(int(r["res"]), precio * 3, "dice lo cobrado")
	_Cartera.de_jd(_guardada)


func test_sin_dinero_no_toca_nada() -> void:
	Game.money = 0
	var r: Dictionary = _Ops.ejecutar("comprar_consumible", [POCION, 1])
	igual(String(r["msg"]), "sin_dinero")
	igual(Game.money, 0)
	igual(_cuantas(POCION), 0, "no te llevas nada")
	_Cartera.de_jd(_guardada)


func test_lo_que_no_esta_a_la_venta() -> void:
	Game.money = 99999
	igual(String(_Ops.ejecutar("comprar_consumible", [POCION_T2, 1])["msg"]), "no_a_la_venta",
		"la T2 con el Rey Slime vivo")
	igual(Game.money, 99999, "y no cobra")
	_Cartera.de_jd(_guardada)


func test_datos_mal_formados() -> void:
	Game.money = 99999
	for malos in [[], [POCION], [POCION, 0], [POCION, -2], [POCION, 100], [POCION, 1.5], [POCION, "3"],
			["user://trampa.tres", 1], ["res://resources/../project.godot", 1], [12, 1], [null, 1]]:
		igual(String(_Ops.ejecutar("comprar_consumible", malos)["msg"]), "datos", "rechaza %s" % str(malos))
	igual(String(_Ops.ejecutar("inventada", [])["msg"]), "op_desconocida")
	igual(Game.money, 99999, "nada de eso cobra")
	_Cartera.de_jd(_guardada)


func test_vender_pocion_y_cristales() -> void:
	Game.money = 1000
	_Ops.ejecutar("comprar_consumible", [POCION, 2])
	var antes: int = Game.money
	var r: Dictionary = _Ops.ejecutar("vender_consumible", [POCION, 5])
	cierto(bool(r["ok"]), "vende las que tiene")
	igual(_cuantas(POCION), 0, "vende solo las 2 que tenia")
	igual(Game.money, antes + Game.tienda.precio_venta_consumible(_pocion()) * 2)
	igual(String(_Ops.ejecutar("vender_consumible", [POCION, 1])["msg"]), "no_tienes")
	igual(String(_Ops.ejecutar("vender_cristales", [])["msg"]), "nada", "sin cristales no hay nada que vender")
	_Cartera.de_jd(_guardada)


# LA CARTERA DE IDA Y VUELTA por la red tiene que llegar igual: si alguien añade un campo a la cartera y se olvida
# de uno de los cuatro pasos (a_jd, de_jd, a_red, de_red), aqui se nota.
func test_ida_y_vuelta_por_la_red() -> void:
	Game.money = 4321
	Game.consumo.add_consumable(_pocion(), 4)
	Game.lampara_llama = 12.5
	Game.lampara_llama_total = 40.0
	var jd := JugadorData.new()
	_Cartera.a_jd(jd)
	var d: Dictionary = Net.unzip_dict(Net.zip(_Cartera.a_red(jd)))
	_Cartera.de_jd(JugadorData.new())
	_Cuenta.a_game(d["cuenta"])
	igual(Game.money, 4321)
	igual(_cuantas(POCION), 4)
	_Cartera.de_jd(_guardada)


# LAS DIFERENCIAS SE SUMAN: lo que me da la sala y lo que entra aqui a la vez no se pisan.
func test_las_diferencias_no_se_pisan() -> void:
	Game.money = 100
	Game.cristales.anadir_cristal(1, 2, 3)
	var base: Dictionary = _Cuenta.de_game()
	Game.cristales.anadir_cristal(1, 2, 2)      # entra aqui mientras...
	var mio: Dictionary = _Cuenta.restar(_Cuenta.de_game(), base)
	var sala: Dictionary = _Cuenta.sumar(base, {"$": [-40, {}]})   # ...la sala me cobra 40
	_Cuenta.a_game(_Cuenta.sumar(sala, mio))
	igual(Game.money, 60)
	igual(Game.cristales.total(), 5)
	cierto(_Cuenta.restar(_Cuenta.de_game(), _Cuenta.de_game()).is_empty(), "restarse a si misma no deja nada")
	_Cuenta.a_game(_Cuenta.sumar(_Cuenta.de_game(), {"$": [-999, {}]}))
	igual(Game.money, 0, "nadie queda a deber")
	_Cartera.de_jd(_guardada)


# EN LA SALA: la operacion se hace sobre la cartera DEL JUGADOR; si sale bien se guarda en su JugadorData, si no,
# su JugadorData queda igual; y el Game de la sala se queda vacio (no es de nadie).
func test_en_la_sala_sobre_el_jugador() -> void:
	var jd := JugadorData.new()
	jd.id = "prueba"
	jd.dinero = 500
	var precio: int = Game.tienda.precio_compra(_pocion())
	var r: Dictionary = Net.cartera.ejecutar_para(jd, "comprar_consumible", [POCION, 2])
	cierto(bool(r["ok"]))
	igual(jd.dinero, 500 - precio * 2, "se cobra al jugador")
	igual(int(jd.consumibles.get(POCION, 0)), 2, "y las pociones van a su ficha")
	igual(Game.money, 0, "el Game de la sala se queda vacio")
	igual(_cuantas(POCION), 0)
	var no: Dictionary = Net.cartera.ejecutar_para(jd, "comprar_consumible", [POCION, 99])
	cierto(not bool(no["ok"]), "99 no le llegan")
	igual(jd.dinero, 500 - precio * 2, "y su ficha queda como estaba")
	igual(int(jd.consumibles.get(POCION, 0)), 2)
	_Cartera.de_jd(_guardada)


# LA MUNICION QUE VUELVE DE UNA PELEA va a la ficha de su dueño en la sala, este conectado o no, y sale del lote (si no,
# su juego la sumaria otra vez).
func test_la_municion_vuelve_a_su_ficha() -> void:
	var md: MunicionData = null
	for f in DirAccess.get_files_at("res://resources/materials"):
		var r: Resource = load("res://resources/materials/" + f.trim_suffix(".remap")) if f.get_basename().get_extension() != "uid" else null
		if r is MunicionData:
			md = r
			break
	if not cierto(md != null, "hay municion en el juego"):
		return
	var jd := JugadorData.new()
	jd.id = "arquero"
	Game.grupo.jugadores_mundo["arquero"] = jd
	var lote: Array = [{"uid": "x", "municion": [[IdsRed.de(md), 0], [IdsRed.de(md), 0], [IdsRed.de(md), 2]]}]
	Net.cartera.devolver_municion("arquero", lote)
	var n: int = 0
	for it in jd.materiales:
		n += int(it.n)
	igual(n, 3, "las 3 estan en su ficha")
	cierto(not (lote[0] as Dictionary).has("municion"), "y ya no van en el lote")
	igual(Game.bolsa.total(), 0, "ni se quedan en el Game de la sala")
	Game.grupo.jugadores_mundo.erase("arquero")
	_Cartera.de_jd(_guardada)

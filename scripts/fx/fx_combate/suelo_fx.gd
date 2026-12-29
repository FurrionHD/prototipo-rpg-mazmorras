# ============================================================
# EL SUELO: lento del suelo, pedir suelo y suelo de viento
# (tema de combat_fx.gd; llega a la capa por _fx)
# ============================================================
extends RefCounted


const _TVacio = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const _TEfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")   # (27/12) el suelo roto con el elemento del arma
var _fx   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_fx = capa


# Cuantas veces mas despacio va la magia que hay por el suelo (1 si no es de las lentas). Ver arrancar_cola.
func _lento_del_suelo() -> float:
	if _fx._suelo.is_empty():
		return 1.0
	var t: int = int(_fx._suelo.get("tipo", -1))
	if t == SueloRoto.Tipo.MAGIA_LLUVIA_VIENTO:
		return MagiaAire.lento(MagiaAire.Modo.LLUVIA)
	if t >= SueloRoto.Tipo.MAGIA_SOL:
		return MagiaMayor.lento(t - SueloRoto.Tipo.MAGIA_SOL)
	if t >= SueloRoto.Tipo.MAGIA_ALIENTO:
		return MagiaAire.lento(t - SueloRoto.Tipo.MAGIA_ALIENTO)
	return 1.0


# Lo que va de una tanda a la siguiente. Los engendros de Fauces del Vacío (13/12) muerden uno tras otro a su paso; los demas, el
# de siempre estirado por su lentitud.
func paso_del_suelo(paso: float) -> float:
	if int(_fx._suelo.get("tipo", -1)) == SueloRoto.Tipo.MAGIA_ECLIPSE:
		return load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").paso_golpes()
	return paso * _lento_del_suelo()


var ultimo: Node2D = null   # el suelo que se esta lanzando ahora mismo (solo durante suelo_lanzado)


func pedir_suelo(padre: Node, forma: RefCounted, tipo: int, semilla: int, nucleo: float) -> void:
	var se: Dictionary = _TEfectosSdf.leer_suelo(tipo)   # (27/12) personajes nuevos: el elemento del arma, dentro del tipo
	tipo = int(se["tipo"])
	var v: Dictionary = _TVacio.leer(tipo)   # (13/12) un ataque con el Vacío puesto: la realidad rota en vez de su efecto
	_fx._suelo = {"padre": padre, "forma": forma, "tipo": int(v["tipo"]), "vacio": v, "semilla": semilla, "nucleo": nucleo,
		"elem": int(se["elem"])}


# EL FILO DE AIRE (05/11): al suelo pedido se le pega su COPIA DE VIENTO, el mismo efecto con la forma alargada, tenido y
# detras del de verdad. Sale a la vez que el (en _lanzar_suelo).
func pedir_suelo_viento(forma: RefCounted) -> void:
	if not _fx._suelo.is_empty() and forma != null:
		_fx._suelo["viento"] = forma


func _lanzar_suelo(espera: float) -> void:
	var s: Dictionary = _fx._suelo
	_fx._suelo = {}
	if s.is_empty() or not is_instance_valid(s["padre"]):
		return
	# Los del aire (estelas del mandoble) van al ritmo de la pelea, como sus golpes y el muñeco.
	BarridoAire.ritmo = _fx.escala_tiempo
	if s.has("viento"):
		CapaPixel.tinte = CapaPixel.TINTE_VIENTO
		var sv: Node2D = SueloRoto.lanzar(s["padre"], s["viento"], int(s["tipo"]), int(s["semilla"]) + 7, 0.0, espera)
		CapaPixel.tinte = Color.WHITE
		if sv != null:
			sv.z_index -= 1
	# (08/12) Lo que ha salido, para quien escucha suelo_lanzado (el rastro de una embestida sigue a su cuerpo).
	var v: Dictionary = s["vacio"]
	if not v.has("arma") or not _TVacio.suelo(s["padre"], s["forma"], int(s["tipo"]), int(v["arma"]), int(s["semilla"]), espera,
			_fx.escala_tiempo, int(v["veces"])):
		ultimo = SueloRoto.lanzar(s["padre"], s["forma"], int(s["tipo"]), int(s["semilla"]), float(s["nucleo"]), espera)
		_TEfectosSdf.poner_suelo(ultimo, int(s.get("elem", 0)), s["forma"] != null and int(s["forma"].tipo) == CombatFormas.Tipo.LINEA)
	_fx.suelo_lanzado.emit(int(s["tipo"]), espera)
	ultimo = null

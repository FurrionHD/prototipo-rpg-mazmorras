# ============================================================
#  net_ficha.gd  (hijo de Net: Net.ficha; sin class_name, net.gd lo carga por preload)
#  TU FICHA LA LLEVA LA SALA (SALA DUENA, tandas 2 a 4, 04/12): equipo, personajes, arboles, hechizos, nivel, gacha.
#
#  - LAS ACCIONES (forjar, equipar, aprender, subir de nivel...): el menu pide `await Net.ficha.hacer("forja.forjar_tanda", [...])`
#    y recibe lo mismo que le daria la funcion. Por dentro la sala se pone su ficha, la ejecuta y devuelve lo que ha cambiado
#    (ficha_dif.gd), que este juego aplica sobre los mismos objetos. TODO O NADA: si a medias falta material, se deshace.
#    Viaja como una operacion mas de la cartera (net_cartera.gd): numero unico, una a la vez, registro.
#  - LO VIVO (vida, excelia, estados, desgaste): lo cambia el juego mientras juegas y se le manda a la sala como diferencia
#    (declarar). Solo eso: si en la diferencia viene algo que no puede cambiar el por su cuenta, no se acepta y la sala le
#    manda su ficha de verdad (_corrige).
#
#  Sustituye a "cada 60 s te mando mi jugador entero" (_mi_estado): la sala siempre tiene la buena.
# ============================================================
extends Node

const Canal := preload("res://scripts/net/net_canales.gd")
const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
const _Montar := preload("res://scripts/core/game/ficha_montar.gd")
const _Acciones := preload("res://scripts/core/game/acciones_ficha.gd")
const _Avisos := preload("res://scripts/ui/cartera_avisos.gd")

const DECLARA_CADA := 10.0   # lo vivo, por si se corta de golpe; ademas va delante de cada accion, pelea y guardado

# En el CLIENTE, cuando la sala le cambia la ficha.
signal cambiada

# --- CLIENTE ---
var _base: Dictionary = {}     # mi ficha como la tiene la sala
var _n: int = 0
var _t: float = 0.0
var ultimo: Dictionary = {}    # la ultima respuesta, para decir por que no se pudo (motivo())
# EL PANEL DE DESARROLLO toca la ficha a mano: con esto puesto, la sala de un build de desarrollo lo acepta.
var trampas := false

# --- SALA ---
var _acuse: Dictionary = {}    # identidad -> [sesion, ultima diferencia]
var _falto := false
var en_accion := false         # hay una ficha puesta ahora mismo


# ============================================================
#  EL CLIENTE
# ============================================================

# Pide una accion (ver acciones_ficha.gd) y devuelve lo que devuelve su funcion; si no se pudo, su valor de "no".
func hacer(fn: String, args: Array = []) -> Variant:
	if not _Acciones.ACCIONES.has(fn):
		push_error("[ficha] accion desconocida: %s" % fn)
		return null
	if not Net.cartera._hay_sala():
		if Net.activo and not Net.es_host and Net.mundo_compartido:
			ultimo = {"ok": false, "msg": "sin_jugador"}
			return _no(fn)
		ultimo = {"ok": true, "msg": ""}
		return await _Acciones.llamar(fn, args)   # sin red: la funcion de siempre, aqui
	var red: Array = [fn, _Dif.a_red(args)]
	var r: Dictionary
	if bool(_Acciones.ACCIONES[fn][0]):
		r = await Net.cartera.pedir_baul("ficha", red)
	else:
		r = await Net.cartera.pedir("ficha", red)
	ultimo = r
	return _Dif.de_red(r["res"], _Dif.piezas()) if bool(r.get("ok", false)) else _no(fn)


# Lo que devuelve una accion que no se hizo. Las que contestan con un texto ("" = bien), el motivo.
func _no(fn: String) -> Variant:
	var v: Variant = _Acciones.falla(fn)
	return _Avisos.texto(ultimo) if v is String else v


# Por que no salio la ultima ("" si salio): para los menus que solo reciben un no.
func motivo() -> String:
	return "" if bool(ultimo.get("ok", true)) else _Avisos.texto(ultimo)


func empezar() -> void:
	_base = _Dif.foto()


# Mi ficha ha cambiado de golpe y la sala ya lo sabe (salgo de la arena): de aqui se parte.
func rebase() -> void:
	_base = _Dif.foto()


func _process(delta: float) -> void:
	_t += delta
	if _t >= DECLARA_CADA:
		_t = 0.0
		declarar()


# Le cuento lo vivo que ha cambiado. Barato si no hay nada: una foto y una comparacion.
func declarar() -> void:
	if not Net.cartera._hay_sala() or _base.is_empty():
		return
	var ahora: Dictionary = _Dif.foto()
	var dif: Dictionary = _Dif.restar(_base, ahora)
	if dif.is_empty():
		return
	_base = ahora
	_n += 1
	_declaro.rpc_id(1, Net.cartera._sesion, _n, Net.zip(dif), trampas)


# Lo que una accion ha cambiado en mi ficha (lo llama net_cartera con la respuesta, antes de soltarla).
func recibir(dif: Dictionary) -> void:
	if dif.is_empty():
		return
	declarar()   # lo mio de este rato, por delante: si no, se quedaria dentro de la foto sin contarse
	_Dif.aplicar(dif)
	_base = _Dif.foto()
	if (dif.get("g", {}) as Dictionary).has("party") or (dif.get("g", {}) as Dictionary).has("plantilla"):
		Net.hogar.marcar_hogar_sucio()
	cambiada.emit()


# LA SALA ME CORRIGE: esta es mi ficha de verdad.
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _corrige(z: Array) -> void:
	var buena: Dictionary = Net.unzip_dict(z)
	if buena.is_empty():
		return
	push_warning("[ficha] la sala me corrige la ficha")
	_Dif.aplicar(_Dif.restar(_Dif.foto(), buena))
	_base = _Dif.foto()
	cambiada.emit()


# ============================================================
#  LA SALA
# ============================================================

# La operacion "ficha" de la cartera: con el dinero y la bolsa ya puestos (net_cartera.con_cartera), se pone la ficha.
func ejecutar(jd: JugadorData, fn: String, args_red: Array) -> Dictionary:
	if not _Acciones.ACCIONES.has(fn):
		return {"ok": false, "msg": "op_desconocida", "res": null}
	var baul: bool = bool(_Acciones.ACCIONES[fn][0])
	if baul and not Net.hogar.abrir_taller_host_ya():
		return {"ok": false, "msg": "ocupado", "res": null}
	var en_casa: Dictionary = Net.hogar._conteo_almacen() if baul else {}
	var puesto: Dictionary = _Montar.montar(jd)
	en_accion = true
	_falto = false
	var antes: Dictionary = _Dif.foto()
	var args: Array = _Dif.de_red(args_red, _Dif.piezas())
	var r: Dictionary = {"ok": false, "msg": "datos", "res": null}
	if _Acciones.vale(fn, args):
		var res: Variant = _Acciones.llamar(fn, args)
		for pj in Game.plantilla:   # (el que acaba de contratar ya es suyo)
			pj.dueno = jd.id
		var dif: Dictionary = _Dif.restar(antes, _Dif.foto())
		if _falto:   # TODO O NADA
			_Dif.aplicar(_Dif.restar(_Dif.foto(), antes))
			if baul:
				var d: Dictionary = Net.hogar._delta(Net.hogar._conteo_almacen(), en_casa)
				Net.hogar._aplicar_delta_local(d["quitar"], d["poner"])
			r["msg"] = "falta_material"
		else:
			r = {"ok": true, "msg": "", "res": _Dif.a_red(res), "dif": dif}
	_Montar.desmontar(jd, puesto)
	en_accion = false
	if baul:
		Net.hogar.cerrar_taller()
	return r


# Los arreglos de las fichas de antes, en la SALA y antes de mandarsela (los hacia su juego al adoptarla, y entonces la sala no
# se enteraba): el farolillo perdido y la metalurgia fundida en la herreria.
func poner_al_dia(jd: JugadorData) -> JugadorData:
	var puesto: Dictionary = _Montar.montar(jd)
	for pj in Game.plantilla:
		pj.asegurar_stats()   # (una ficha de antes de la Voluntad no trae su clave)
	if not Game.plantilla.is_empty():
		Game.bolsa_pesca._migrar_metalurgia()
		Game.objetos._devolver_farolillo_perdido()
	_Montar.desmontar(jd, puesto)
	return jd


# La llama quien gasta material del taller cuando no habia tanto: la accion entera se deshace. Sin sala no pasa (el menu
# no deja elegir de mas).
func falto_material() -> void:
	_falto = true


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _declaro(sesion: String, n: int, z: Array, con_trampas: bool) -> void:
	if not Net.es_host:
		return
	var peer := multiplayer.get_remote_sender_id()
	var jd: JugadorData = Net.cartera._jd_de(peer)
	var dif: Dictionary = Net.unzip_dict(z)
	if jd == null or dif.is_empty():
		return
	var ac: Array = _acuse.get(jd.id, ["", 0])
	if String(ac[0]) == sesion and n <= int(ac[1]):
		return
	_acuse[jd.id] = [sesion, n]
	var no: PackedStringArray = []
	if not (con_trampas and OS.is_debug_build()):
		var par: Array = _Dif.solo_vivo(dif)
		dif = par[0]
		no = par[1]
	var puesto: Dictionary = _Montar.montar(jd)
	_Dif.aplicar(dif)
	var buena: Dictionary = _Dif.foto() if not no.is_empty() else {}
	_Montar.desmontar(jd, puesto)
	if not no.is_empty():
		print("[ficha] %s RECHAZADO %s" % [jd.id, ", ".join(no).left(200)])
		_corrige.rpc_id(peer, Net.zip(buena))

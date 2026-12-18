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
const _MagiaMapa := preload("res://scripts/core/game/magia_mapa.gd")
const _Vida := preload("res://scripts/core/game/vida_sala.gd")
const _Avisos := preload("res://scripts/ui/cartera_avisos.gd")
const _Reloj := preload("res://scripts/core/game/reloj_sala.gd")
const _OndaAltar := preload("res://scripts/net/red/altar_onda_sala.gd")

const DECLARA_CADA := 10.0   # lo vivo, por si se corta de golpe; ademas va delante de cada accion, pelea y guardado

# En el CLIENTE, cuando la sala le cambia la ficha.
signal cambiada

# --- CLIENTE ---
var _base: Dictionary = {}     # mi ficha como la tiene la sala
var _n: int = 0
var _t: float = 0.0
var ultimo: Dictionary = {}    # la ultima respuesta, para decir por que no se pudo (motivo())
# EL PANEL DE DESARROLLO (el boton de la consola): darse dinero, equipo, nivel... para probar, TAMBIEN EN EL JUEGO EXPORTADO (el
# jefe, 04/12). EL UNICO INTERRUPTOR: con false no sale el boton (hud.gd) y la sala no acepta ninguna trampa. Apagarlo el dia
# que se saque para todo el mundo.
const PANEL_DESARROLLO := true
# Este juego ha abierto el panel: lo que mande va marcado como trampa.
var trampas := false

# --- SALA ---
var _acuse: Dictionary = {}    # identidad -> [sesion, ultima diferencia]
var _falto := false
var reloj = _Reloj.new()      # (07/12) en la sala: el reloj del mapa de cada jugador (reloj_sala.gd)
var onda_altar = _OndaAltar.new()   # (18/12) en la sala: la onda que cura al acercarse al altar (altar_onda_sala.gd)
var en_accion := false         # hay una ficha puesta ahora mismo


# ============================================================
#  EL CLIENTE
# ============================================================

func _ready() -> void:
	# Las pruebas y los visores montan a los personajes a mano (res://tools/...).
	trampas = PANEL_DESARROLLO and Array(OS.get_cmdline_args()).any(func(a): return "res://tools/" in String(a))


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


# La sala ya le ha apuntado a este lo que acaba de vivir en una pelea (vivido): lo que no es vivo no hay que contarselo.
func ya_lo_sabe(pj: PersonajeData, solo: Array = []) -> void:
	var d = (_base.get("j", {}) as Dictionary).get(String(pj.uid))
	if d is Dictionary:
		for c in _Dif.campos():
			if not _Dif.VIVO.has(c) and (solo.is_empty() or solo.has(c)):
				d[c] = _Dif.a_red(pj.get(c))


func _process(delta: float) -> void:
	if Net.es_host and Net.soy_sala:
		reloj.tick(delta)
		onda_altar.tick(delta)
	_t += delta
	if _t >= DECLARA_CADA:
		_t = 0.0
		declarar()


# Le cuento lo vivo que ha cambiado. Barato si no hay nada: una foto y una comparacion.
func declarar() -> void:
	if not Net.cartera._hay_sala() or _base.is_empty():
		return
	var ahora: Dictionary = _Dif.foto()
	var dif: Dictionary = _Dif.sin_predicho(_Dif.restar(_base, ahora))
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
	_Reloj.tras_recibir()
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
			if fn == "excelia.subir_nivel" and bool(res):
				onda_altar.subida(jd.id, Game.player_level)   # (18/12) la subida la ven todos los del pueblo
			elif fn == "excelia.actualizar_estado":
				onda_altar.runas(jd.id)   # (18/12) y al actualizar, las runas encendiendose
	_Montar.desmontar(jd, puesto)
	en_accion = false
	if baul:
		Net.hogar.cerrar_taller()
	_MagiaMapa.repartir_pendientes(jd)   # (06/12) lo que una magia del mapa le hace a OTROS jugadores, ya sin su ficha puesta
	return r


# LO QUE SE GANA FUERA DE LA PELEA (minijuegos, huir, andar a oscuras, magia en el mapa) lo suma el juego del jugador, y la sala
# le pone un TOPE POR TIEMPO: lo de una pelea o un encargo se lo apunta ella misma (vivido, en_la_ficha) y no pasa por aqui. El
# minijuego que mas da ronda 25 puntos y dura varios segundos: 4 por segundo, guardando hasta 120, no le quita nada a nadie.
const CUPO_SEG := 4.0
const CUPO_MAX := 120.0
var _cupo: Dictionary = {}   # uid -> [lo que le queda, cuando se miro]

# Recorta 'dif' (la declaracion de un jugador, ya solo con lo vivo). Corre con su ficha puesta. Devuelve si ha recortado algo.
func _limitar(dif: Dictionary, peer: int) -> bool:
	var corto := false
	for uid in dif.get("j", {}):
		var pj: PersonajeData = _Dif.pj_de(uid)
		var d: Dictionary = dif["j"][uid]
		if pj == null:
			continue
		corto = _Vida.recortar(pj, d, _en_pueblo(peer)) or corto
		corto = _Vida.platos(pj, d) or corto
		# (07/12) la experiencia ya no la declara su juego (ficha_dif.VIVO): fuera su cupo
	return corto


func _en_pueblo(peer: int) -> bool:
	return not String(Net._peers.get(peer, {}).get("lugar", "pueblo")).begins_with("piso:")


# LA SALA CAMBIA LA FICHA DE ALGUIEN POR SU CUENTA (lo que ha vivido en una pelea, lo que trae de un encargo) y, si esta
# conectado, le manda lo que ha cambiado. 'hacer' corre con su ficha puesta en Game.
func en_la_ficha(identidad: String, hacer: Callable, aviso: String = "") -> void:
	var jd: JugadorData = Net.cartera._ficha(identidad)
	if jd == null:
		return
	var puesto: Dictionary = _Montar.montar(jd)
	en_accion = true
	var antes: Dictionary = _Dif.foto()
	hacer.call()
	var dif: Dictionary = _Dif.restar(antes, _Dif.foto())
	_Montar.desmontar(jd, puesto)
	en_accion = false
	var peer: int = Net.peer_de_identidad(identidad)
	if peer > 1 and not dif.is_empty():
		_empuja.rpc_id(peer, Net.zip(dif), aviso)


@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _empuja(z: Array, aviso: String) -> void:
	recibir(Net.unzip_dict(z))
	if aviso != "":
		Net._aviso_esquina(aviso)


# LO VIVIDO EN UNA PELEA, a su ficha de la sala. A su juego le llega ademas con el desgaste, como siempre (por eso no se empuja:
# seria lo mismo dos veces).
func vivido(identidad: String, lote: Array) -> void:
	var jd: JugadorData = Net.cartera._ficha(identidad)
	if jd == null:
		return
	for d in lote:
		for pj in jd.personajes:
			if String((pj as PersonajeData).uid) == String((d as Dictionary).get("uid", "")):
				var sin_cds: Dictionary = (d as Dictionary).duplicate()
				sin_cds.erase("cds")   # (van con el personaje de su juego, no con la ficha)
				Net.partida.aplicar_desgaste(pj, sin_cds)


# CON QUE PELEA CADA UNO: la sala monta a sus personajes con SU ficha (nivel, stats, equipo, nodos, hechizos...) y de la que le
# manda su juego solo coge lo vivo y lo que va con el cuerpo. Uno que la sala no conozca no entra.
const _CON_EL_CUERPO: Array[String] = ["uid", "cuerpo", "aguante", "overload", "cds", "sin_fuelle", "imagen_huella"]

func las_de_la_sala(peer: int, fichas: Array) -> Array:
	var jd: JugadorData = Net.cartera._jd_de(peer)
	if jd == null:
		return fichas if not Net.mundo_compartido else []
	var out: Array = []
	var puesto: Dictionary = _Montar.montar(jd)
	for f in fichas:
		for pj in jd.personajes.duplicate():
			if String((pj as PersonajeData).uid) != String((f as Dictionary).get("uid", "")):
				continue
			var buena: Dictionary = Net.partida.ficha_a_dict(pj)
			_Vida.recortar(pj, f, _en_pueblo(peer))   # la vida con la que entra, tambien comprobada
			_Vida.platos(pj, f)
			for k in f:
				if _Dif.VIVO.has(k) or _CON_EL_CUERPO.has(k):
					buena[k] = f[k]
			var ag: Array = Net.mover.aguante_de(peer, String(pj.uid))   # (07/12, paso 6) el aguante, el de la sala
			if not ag.is_empty():
				buena["aguante"] = [ag[0], ag[1]]
				buena["sin_fuelle"] = ag[2]
			# EL CONJURO QUE TRAE (cargado o a medias en el mapa), si es uno de los que sabe.
			var cast = f.get("casteo", {})
			var ruta: String = String((cast as Dictionary).get("ruta", "")) if cast is Dictionary else ""
			# (06/12) Y si dice que viene PAGADO, que la sala lo tenga apuntado (magia_mapa.recitar): se gasta al entrar.
			# (06/12) La suya CON SUS NODOS (antes se comparaba con la pelada: una con nodos no entraba nunca).
			if _MagiaMapa._suya(pj, ruta) != null and _MagiaMapa.cobrar_al_entrar(pj, cast):
				buena["casteo"] = cast
			out.append(buena)
			break
	_Montar.desmontar(jd, puesto)
	return out


# (06/12) LA MAGIA DE OTRO EN MI: la sala ya me ha puesto la vida (en_la_ficha); aqui solo el dibujo y el aviso.
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _pinta_apoyo(lanzador: String, nombre_magia: String, filas: Array, texto: String) -> void:
	_MagiaMapa.pintar(lanzador, nombre_magia, filas, texto)


# (18/12) LA ONDA DEL ALTAR: la decide la sala (red/altar_onda_sala.gd) y ya ha curado al grupo de 'quien' con su ficha;
# aqui solo se ve y se oye. La herida del Vacio ya NO se cierra al volver al pueblo: solo aqui (y al caer).
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _onda_altar(quien: int, herida: bool) -> void:
	preload("res://scripts/town/altar_onda.gd").ver(get_tree(), quien == multiplayer.get_unique_id(), herida)


# (18/12) OTRO HA ACTUALIZADO SU ESTADO en el altar: aqui se ven encenderse las runas (scripts/town/runas_encender.gd).
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _runas_altar() -> void:
	preload("res://scripts/town/runas_encender.gd").ver(get_tree())


# (18/12) LA SUBIDA DE NIVEL DE OTRO, en el pueblo (scripts/town/subida_mundo.gd). La del que sube se la lanza su altar.
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _subida(quien: int, nivel: int) -> void:
	if quien == multiplayer.get_unique_id():
		return
	var actor = Net._avatares.get(quien)
	if actor is Node2D and is_instance_valid(actor):
		preload("res://scripts/town/subida_mundo.gd").ver(get_tree(), actor, nivel, false)


# CAE EN LA MAZMORRA: despierta entero en el pueblo (Game.muerte.morir_jugador hace lo mismo en su juego).
func ha_caido(peer: int) -> void:
	Net.mover.mapa.olvidar(peer)   # (07/12) lo que vio en esta bajada no se apunta (como en su juego)
	var jd: JugadorData = Net.cartera._jd_de(peer)
	for pj in (jd.equipo if jd != null else []):
		pj.current_hp = -1.0
		pj.herida_vacio = 0.0
		pj.current_mp = -1.0
		pj.stamina = -1.0
		pj.escudo_luz = 0.0   # (06/12) lo que su juego borra al caer (bolsa_pesca.limpiar_curas_pendientes), aqui la sala
		pj.escudo_luz_max = 0.0
		pj.conjuro_pagado = ""
		# (07/12) y lo que ya no declara su juego (ficha_dif.VIVO): curas de pocion, estados, foco e imbuicion
		pj.heal_left = 0.0
		pj.heal_rate = 0.0
		pj.heal_turnos = 0.0
		pj.mana_heal_left = 0.0
		pj.mana_heal_rate = 0.0
		pj.mana_heal_turnos = 0.0
		pj.foco_cargas = 0
		pj.imbue = {}
		pj.estados = []
		pj.estados_reloj = 0.0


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
	if not (con_trampas and PANEL_DESARROLLO):
		var par: Array = _Dif.solo_vivo(dif)
		dif = par[0]
		no = par[1]
	var puesto: Dictionary = _Montar.montar(jd)
	if not (con_trampas and PANEL_DESARROLLO) and _limitar(dif, peer):
		no.append("mas progreso del que cabe en ese rato")
	_Dif.aplicar(dif)
	var buena: Dictionary = _Dif.foto() if not no.is_empty() else {}
	_Montar.desmontar(jd, puesto)
	if not no.is_empty():
		print("[ficha] %s RECHAZADO %s" % [jd.id, ", ".join(no).left(200)])
		_corrige.rpc_id(peer, Net.zip(buena))

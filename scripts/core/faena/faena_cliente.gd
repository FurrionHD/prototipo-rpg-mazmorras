# ============================================================
# LOS MINIJUEGOS, DESDE ESTE JUEGO (barrida del servidor, 07/12): con sala, la partida (semilla y parametros) la da ELLA y al
# acabar se le mandan las pulsaciones (faena_sala.gd, que la repite y da la pieza y la excelia). Sin sala (las pruebas sin
# red) o en la ARENA (lo que planta su spawner no existe en la sala) se arma aqui, con el mismo modelo, y se cobra como antes.
# Lo usa recolectar.gd. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Sala := preload("res://scripts/core/faena/faena_sala.gd")


static func con_sala() -> bool:
	return Net.cartera._hay_sala() and not Game.arena_mapa.es_arena()


# {semilla, prm}, o vacio si la sala no la da (no es tuya, ya no esta...).
static func empezar(tipo: String, nodo, m: MaterialData, herramienta: ToolData) -> Dictionary:
	if not con_sala():
		return {"semilla": randi(), "prm": _Sala.MODELOS[tipo].params(m, Game.current_floor, herramienta)}
	var r = await Net.ficha.hacer("faena.empezar", [tipo, nodo.celda, Game.current_floor])
	if r is Dictionary and (r as Dictionary).has("prm") and (r as Dictionary).has("semilla"):
		return r
	Net._toast("No se ha podido empezar: la sala no te la da.")
	return {}


# La extraccion de un cuerpo: con sala, por su net_id (y el panel de desarrollo, si fuerza botin); sin ella, aqui.
static func empezar_extraccion(corpse: Node) -> Dictionary:
	if not (con_sala() and corpse.has_meta("net_id")):
		return {"semilla": randi(), "prm": _Sala.MODELOS["extraer"].params(corpse)}
	var r = await Net.ficha.hacer("faena.empezar", ["extraer", int(corpse.get_meta("net_id")), 0, Game.recolectar.dev_force_drop])
	if r is Dictionary and (r as Dictionary).has("prm") and (r as Dictionary).has("semilla"):
		return r
	Net._toast("No se ha podido empezar: la sala no te la da.")
	Net.extraccion.soltar_extraccion(int(corpse.get_meta("net_id")))
	return {}


static func acabar(cambios: Array) -> Dictionary:
	var r = await Net.ficha.hacer("faena.acabar", [cambios])
	return r if r is Dictionary else {}


static func cancelar() -> void:
	Net.ficha.hacer("faena.cancelar", [])


# El final CON SALA de los tres (recolectar._on_*_finished): cerrar la pantalla, y mandarle las pulsaciones; la pieza y la
# excelia llegan con su respuesta. A medias ('item' nulo) se le dice que se olvide.
static func acabar_con_sala(nodo, item: MaterialItem, ex) -> void:
	Game.recolectar._cerrar_recoleccion(nodo, item == null)
	if item == null or ex == null:
		cancelar()
		return
	var r: Dictionary = await acabar(ex.cambios())
	if r.is_empty():
		Net._toast("La sala no ha dado por buena la faena.")

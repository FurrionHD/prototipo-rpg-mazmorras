# ============================================================
#  cartera_jd.gd  (sin class_name: lo usan net_cartera.gd y las pruebas por preload)
#  LA CARTERA (dinero + bolsa) DE UN JUGADOR: pasarla entre su JugadorData, Game y la red.  (SALA DUENA, tanda 1, 04/12)
#
#  QUE ES "LA CARTERA": lo de la tanda 1 de la sala duena, todo lo que se gasta y se gana a diario:
#    dinero · bolsa (materiales) · cristales · carbonera · pociones · cebo puesto · llama de la lampara · materiales vistos · libro de pesca
#  (la llama va con el carbon: cebar la lampara gasta un trozo de la carbonera, ver utiles.gastar_llama)
#
#  COMO DECIDE LA SALA (decision del jefe 04/12: TODO es de la sala y el cliente ESPERA): la sala MONTA la cartera del
#  jugador en su Game (que en la sala no es de nadie: Game.grupo.sin_jugador), ejecuta la MISMA funcion de siempre
#  (Game.tienda.comprar_consumible...) y la DESMONTA otra vez a su JugadorData. Asi la cuenta vive en UN sitio (no hay
#  una copia "de la sala" de cada compra que se pueda desviar) y lo que hace la sala es exactamente lo que hacia el solo.
#  Montar/desmontar es atomico: la sala es un solo hilo y aqui no hay ningun await.
#
#  Es la misma cuenta que partidas._mi_jugador_data / _adoptar_jugador, solo de estos campos: si se añade algo a la
#  cartera, va en a_jd, de_jd, a_red/pintar y conservar (test_cartera_ops lo comprueba ida y vuelta).
# ============================================================
extends RefCounted

const _Cuenta := preload("res://scripts/core/game/cartera_cuenta.gd")


# Game -> JugadorData (lo que hace partidas._mi_jugador_data con estos campos).
static func a_jd(jd: JugadorData) -> void:
	jd.dinero = Game.money
	jd.crystals = Game.cristales.a_lista()
	jd.materiales = Game.bolsa.a_lista()
	jd.carbon = Game.carbonera.a_lista()
	jd.lampara_llama = Game.lampara_llama
	jd.lampara_llama_total = Game.lampara_llama_total
	jd.consumibles = {}
	for c in Game.consumables:
		if c != null and c.resource_path != "":
			jd.consumibles[c.resource_path] = int(Game.consumables[c])
	jd.cebo = Game.cebo_activo.resource_path if Game.cebo_activo != null else ""
	jd.materiales_vistos = Game.materiales_vistos.duplicate()
	jd.registro_pesca = Game.registro_pesca.duplicate(true)


# JugadorData -> Game (lo que hace partidas._adoptar_jugador con estos campos).
static func de_jd(jd: JugadorData) -> void:
	Game.money = jd.dinero
	Game.cristales.vaciar()
	Game.cristales.anadir_lista(jd.crystals)
	Game.bolsa.vaciar()
	Game.bolsa.anadir_lista(jd.materiales)
	Game.carbonera.vaciar()
	Game.carbonera.anadir_lista(jd.carbon)
	Game.lampara_llama = jd.lampara_llama
	Game.lampara_llama_total = jd.lampara_llama_total
	Game.consumables.clear()
	for ruta in jd.consumibles:
		var c: Resource = load(ruta)
		if c != null:
			Game.consumables[c] = int(jd.consumibles[ruta])
	Game.consumo._cargar_cebo(jd.cebo)
	Game.materiales_vistos = jd.materiales_vistos.duplicate()
	Game.registro_pesca = jd.registro_pesca.duplicate(true)


# LA FOTO PARA LA RED: la cuenta entera (cartera_cuenta.gd) y lo que solo crece (materiales vistos, libro de pesca). El
# CEBO puesto y la LLAMA de la lampara no van: son del jugador (los gasta su reloj) y la sala los lee de _mi_estado.
static func a_red(jd: JugadorData) -> Dictionary:
	return {"cuenta": _Cuenta.de_jd(jd), "vistos": jd.materiales_vistos.duplicate(),
		"pesca": jd.registro_pesca.duplicate(true)}


# LA SALA SE QUEDA CON SU CARTERA cuando llega el estado de un jugador (_mi_estado): de ahi solo vale lo demas.
static func conservar(suya: JugadorData, nueva: JugadorData) -> void:
	nueva.dinero = suya.dinero
	nueva.crystals = suya.crystals
	nueva.materiales = suya.materiales
	nueva.carbon = suya.carbon
	nueva.consumibles = suya.consumibles
	nueva.registro_pesca = suya.registro_pesca
	nueva.materiales_vistos.merge(suya.materiales_vistos)

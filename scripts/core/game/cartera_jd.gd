# ============================================================
#  cartera_jd.gd  (sin class_name: lo usan net_cartera.gd y las pruebas por preload)
#  LA CARTERA (dinero + bolsa) DE UN JUGADOR: pasarla entre su JugadorData, Game y la red.  (SALA DUENA, tanda 1, 04/12)
#
#  QUE ES "LA CARTERA": lo de la tanda 1 de la sala duena, todo lo que se gasta y se gana a diario:
#    dinero · bolsa (materiales) · cristales · carbonera · pociones · cebo puesto · llama de la lampara · materiales vistos
#  (la llama va con el carbon: cebar la lampara gasta un trozo de la carbonera, ver utiles.gastar_llama)
#
#  COMO DECIDE LA SALA (decision del jefe 04/12: TODO es de la sala y el cliente ESPERA): la sala MONTA la cartera del
#  jugador en su Game (que en la sala no es de nadie: Game.grupo.sin_jugador), ejecuta la MISMA funcion de siempre
#  (Game.tienda.comprar_consumible...) y la DESMONTA otra vez a su JugadorData. Asi la cuenta vive en UN sitio (no hay
#  una copia "de la sala" de cada compra que se pueda desviar) y lo que hace la sala es exactamente lo que hacia el solo.
#  Montar/desmontar es atomico: la sala es un solo hilo y aqui no hay ningun await.
#
#  Es la misma cuenta que partidas._mi_jugador_data / _adoptar_jugador, solo de estos campos: si se añade algo a la
#  cartera, va en las TRES (a_jd, de_jd y a_red/de_red), y la prueba test_cartera_jd lo comprueba ida y vuelta.
# ============================================================
extends RefCounted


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


# LA FOTO PARA LA RED: lo que la sala le contesta al cliente tras cada peticion (la cartera ENTERA, no un trozo: asi el
# cliente nunca se queda con una cuenta suya a medias). Pesa poco: montones contados, no un objeto por unidad.
static func a_red(jd: JugadorData) -> Dictionary:
	return {
		"dinero": jd.dinero,
		"cristales": _lista_a_red(jd.crystals),
		"bolsa": _lista_a_red(jd.materiales),
		"carbon": _lista_a_red(jd.carbon),
		"llama": [jd.lampara_llama, jd.lampara_llama_total],
		"pociones": jd.consumibles.duplicate(),
		"cebo": jd.cebo,
		"vistos": jd.materiales_vistos.duplicate(),
	}


static func de_red(d: Dictionary, jd: JugadorData) -> void:
	jd.dinero = int(d.get("dinero", 0))
	jd.crystals = _lista_de_red(d.get("cristales", []))
	jd.materiales = _lista_de_red(d.get("bolsa", []))
	jd.carbon = _lista_de_red(d.get("carbon", []))
	var llama: Array = d.get("llama", [0.0, 0.0])
	jd.lampara_llama = float(llama[0]) if llama.size() > 0 else 0.0
	jd.lampara_llama_total = float(llama[1]) if llama.size() > 1 else 0.0
	jd.consumibles = (d.get("pociones", {}) as Dictionary).duplicate()
	jd.cebo = str(d.get("cebo", ""))
	jd.materiales_vistos = (d.get("vistos", {}) as Dictionary).duplicate()


# EN EL CLIENTE: lo que dice la sala pasa a ser mi cartera (Game), entera.
static func aplicar_red(d: Dictionary) -> void:
	var jd := JugadorData.new()
	de_red(d, jd)
	de_jd(jd)


static func _lista_a_red(lista: Array) -> Array:
	var out: Array = []
	for it in lista:
		var m: Dictionary = Net.suelo._item_a_dict(it)
		if not m.is_empty():
			out.append(m)
	return out


static func _lista_de_red(lista: Array) -> Array:
	var out: Array = []
	for m in lista:
		if m is Dictionary:
			var it: Resource = Net.suelo._item_de_dict(m)
			if it != null:
				out.append(it)
	return out

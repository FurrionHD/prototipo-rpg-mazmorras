extends "res://tools/unitarias/caso.gd"
# LA FICHA COMO DIFERENCIAS y ponersela a la sala (SALA DUENA, 04/12: ficha_dif.gd, ficha_montar.gd). Sin red: lo que se resta
# y se aplica, lo que el jugador puede cambiar por su cuenta y lo que no, y que ponerse y quitarse a uno no deje rastro.

const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
const _Montar := preload("res://scripts/core/game/ficha_montar.gd")
const ESPADA := "res://resources/weapons/espada_larga.tres"


func _partida() -> PersonajeData:
	Game.partidas.nueva_partida("Prueba")
	return Game.grupo.lider()


func _red(v: Variant) -> Variant:
	return Net.unzip(Net.zip(v))


func test_sin_cambios_no_hay_nada_que_mandar() -> void:
	_partida()
	Game.objetos.crear_item(load(ESPADA), 1, 0, {})
	var a: Dictionary = _Dif.foto()
	cierto(_Dif.restar(a, _Dif.foto()).is_empty(), "dos fotos seguidas son iguales")
	cierto(_Dif.restar(a, _red(a)).is_empty(), "y por la red llega igual")


func test_una_pieza_nueva_equipada_y_mejorada() -> void:
	var pj: PersonajeData = _partida()
	var antes: Dictionary = _Dif.foto()
	var it: Resource = Game.objetos.crear_item(load(ESPADA), 2, 3, {})
	Game.ficha.equipar_arma(it, pj)
	Game.objetos.item_meta[it]["mejoras"][Upgrades.AGUDEZA] = 2
	pj.level = 4
	var despues: Dictionary = _Dif.foto()
	var dif: Dictionary = _red(_Dif.restar(antes, despues))
	_Dif.aplicar(_Dif.restar(despues, antes))   # lo deshago...
	cierto(_Dif.restar(antes, _Dif.foto()).is_empty(), "deshacer deja la ficha como estaba: %s" % str(_Dif.restar(antes, _Dif.foto())).left(200))
	_Dif.aplicar(dif)                           # ...y lo aplico como si llegara de la sala
	cierto(_Dif.restar(despues, _Dif.foto()).is_empty(), "y aplicarla la deja como alli: %s" % str(_Dif.restar(despues, _Dif.foto())).left(200))
	igual(pj.level, 4)
	cierto(is_same(pj.equip_meta["main"], Game.objetos.item_meta.get(pj.equipped_main)), "la ranura y la pieza comparten meta")


func test_lo_que_puede_cambiar_el_jugador() -> void:
	var pj: PersonajeData = _partida()
	var it: Resource = Game.objetos.crear_item(load(ESPADA), 1, 0, {})
	var antes: Dictionary = _Dif.foto()
	pj.current_hp = 12.0
	pj.level = 30
	Game.objetos.item_meta[it]["durabilidad"] = 0.4
	Game.objetos.item_meta[it]["tier"] = 9
	var par: Array = _Dif.solo_vivo(_Dif.restar(antes, _Dif.foto()))
	var uid: String = String(pj.uid)
	igual((par[0]["j"][uid] as Dictionary).keys(), ["current_hp"], "la vida si, el nivel no")
	igual(float(par[0]["p"][_Dif.id_de(it)]["durabilidad"]), 0.4, "que se gaste si")
	cierto(not (par[0]["p"][_Dif.id_de(it)] as Dictionary).has("tier"), "cambiarle el tier no")
	igual((par[1] as PackedStringArray).size(), 2, "y dice lo que rechaza: %s" % str(par[1]))
	# gastar solo baja: un 1.0 (reparar) no cuela
	_Dif.aplicar({"p": {_Dif.id_de(it): {"durabilidad": 1.0, "@baja": true}}})
	igual(float(Game.objetos.item_meta[it]["durabilidad"]), 0.4)
	cierto(_Dif.solo_vivo({"p": {"x": _Dif.foto()["p"][_Dif.id_de(it)]}})[0].is_empty(), "ni sacarse una pieza de la manga")


# PONERSE Y QUITARSE A UN JUGADOR: Game queda como estaba, y lo hecho, en su ficha.
func test_montar_y_desmontar() -> void:
	var pj: PersonajeData = _partida()
	Game.ficha.equipar_arma(Game.objetos.crear_item(load(ESPADA), 1, 2, {}), pj)
	Game.objetos.crear_item(load("res://resources/armor/cuero_casco.tres"), 1, 0, {})
	var jd: JugadorData = Net.partida.jd_de_dict(Net.partida.jd_a_dict(Game.partidas.mi_jugador_data()), false)
	jd.id = "otro"
	var suya: Dictionary = _Dif.foto()
	_partida()   # otra partida puesta en Game: la de la "sala"
	var de_la_sala: Dictionary = _Dif.foto()
	var puesto: Dictionary = _Montar.montar(jd)
	var dif: Dictionary = _Dif.restar(suya, _Dif.foto())
	(dif.get("j", {}) as Dictionary).clear()   # (dueno y similares)
	cierto(not dif.has("-p"), "puesta, tiene sus piezas: %s" % str(dif).left(200))
	var nueva: Resource = Game.objetos.crear_item(load(ESPADA), 2, 5, {})
	var id: String = _Dif.id_de(nueva)
	_Montar.desmontar(jd, puesto)
	cierto(_Dif.restar(de_la_sala, _Dif.foto()).is_empty(), "al quitarsela, Game queda como estaba")
	cierto(jd.baul.has(nueva) and nueva.has_meta(Game.objetos.META_AJENA) and not Game.objetos.item_meta.has(nueva), "y la pieza nueva es suya")
	puesto = _Montar.montar(jd)
	cierto(_Dif.piezas().has(id), "vuelve a ponersela con todo")
	_Montar.desmontar(jd, puesto)

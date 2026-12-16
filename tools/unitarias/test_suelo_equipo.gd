extends "res://tools/unitarias/caso.gd"
# (16/12, tanda 4) SOLTAR ARMAS Y ARMADURAS (core/game/suelo_equipo.gd): como viajan, lo que no se suelta y que el tope del
# suelo no se las lleve. Con sala y con dos jugadores: prueba_escalera_pueblo y prueba_town_dos_jugadores.

const _Equipo := preload("res://scripts/core/game/suelo_equipo.gd")
const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
const _Acciones := preload("res://scripts/core/game/acciones_ficha.gd")
const ESPADA := "res://resources/weapons/espada_larga.tres"


func test_viaja_entera() -> void:
	Game.partidas.nueva_partida("Prueba")
	var it: Resource = Game.objetos.crear_item(load(ESPADA), 2, 4, {Upgrades.AGUDEZA: 3})
	_Dif.id_de(it)
	Game.desgaste.meta_de(it)["durabilidad"] = 0.4
	var era: Dictionary = Game.escaparate.serializar_equipo(it)
	var d: Dictionary = Net.unzip(Net.zip(IdsRed.a_red(Net.suelo._item_a_dict(it))))
	var n: int = Game.owned_weapons.size()
	var vista: Resource = Net.suelo._item_de_dict(IdsRed.de_red(d))
	igual(Game.escaparate.serializar_equipo(vista), era, "la del suelo es la misma")
	igual(Game.owned_weapons.size(), n, "y verla en el suelo no te la da")


func test_lo_que_no_se_puede_pedir() -> void:
	Game.partidas.nueva_partida("Prueba")
	var it: Resource = Game.objetos.crear_item(load(ESPADA), 1, 0, {})
	cierto(_Acciones.vale("suelo_equipo.soltar", [it, Vector2(-40, -9)]), "una mia si")
	cierto(not _Acciones.vale("suelo_equipo.soltar", [load(ESPADA), Vector2.ZERO]), "la plantilla no")
	cierto(not _Acciones.vale("suelo_equipo.soltar", [it]), "sin sitio no")
	Game.ficha.equipar_arma(it, Game.grupo.lider())
	cierto(not _Equipo.soltar(it, Vector2.ZERO), "lo puesto no")
	cierto(Game.owned_weapons.has(it), "y sigue siendo mia")


func test_el_tope_del_suelo_no_se_lleva_equipo() -> void:
	var antes: Dictionary = Net.suelo._suelo
	Net.suelo._suelo = {1: {"d": {"t": "eq", "e": {}}, "pos": Vector2.ZERO, "lugar": "prueba"}}
	for i in Net.suelo.SUELO_TOPE_POR_LUGAR:
		Net.suelo._suelo[i + 2] = {"d": {"t": "mat"}, "pos": Vector2.ZERO, "lugar": "prueba"}
	Net.suelo._hacer_hueco_en("prueba")
	cierto(Net.suelo._suelo.has(1), "el arma, la mas vieja, se queda")
	igual(Net.suelo._suelo.size(), Net.suelo.SUELO_TOPE_POR_LUGAR - 1, "y se van dos materiales")
	Net.suelo._suelo = antes

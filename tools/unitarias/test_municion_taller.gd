# FABRICAR MUNICION por unidades (16/12): una tanda = 2 unidades; lo que sobra vuelve con su estado; la Carpinteria salva
# un lingote con SU estado, y entonces no vuelve ademas el sobrante. Y lo que no tiene estado no lo dice.
extends "res://tools/unitarias/caso.gd"

const _Taller = preload("res://scripts/core/game/municion_taller.gd")
const D := MaterialItem.Calidad.DANADO
const N := MaterialItem.Calidad.NORMAL
const I := MaterialItem.Calidad.INTACTO
const P := MaterialItem.Calidad.PURO
var _l: MaterialData = load("res://resources/materials/lingote_cobre.tres")
var _f: MaterialData = load("res://resources/materials/flecha_cobre.tres")


# Pone en casa `hay`, fabrica con todo y dice lo que queda: {tandas, flechas, lingotes: {cal: n}, tablones gastados}
func _hacer(hay: Dictionary, prob: float, tablones: int = 20) -> Dictionary:
	Game.baul.vaciar()
	Game.bolsa.vaciar()
	for cal in hay:
		Game.baul.anadir_de(_l, int(cal), int(hay[cal]))
	var tab: MaterialData = Game.materiales_taller.tablon_para_municion(_l)
	Game.baul.anadir_de(tab, N, tablones)
	var n: int = _Taller.fabricar(_l, hay, WeaponData.Tipo.ARCO, prob)
	var quedan: Dictionary = {}
	for cal in [D, N, I, P]:
		if Game.baul.cantidad(_l, int(cal)) > 0:
			quedan[int(cal)] = Game.baul.cantidad(_l, int(cal))
	var r := {"tandas": n, "flechas": Game.baul.cantidad(_f), "lingotes": quedan,
		"tablones": tablones - Game.baul.cantidad(tab)}
	Game.baul.vaciar()
	return r


func test_unidades_y_sobra() -> void:
	for c in [[{D: 2}, 1, {}], [{N: 1}, 1, {}], [{I: 1}, 1, {D: 1}], [{P: 1}, 2, {}], [{D: 1}, 0, {D: 1}],
			[{I: 2}, 3, {}], [{D: 1, N: 1}, 1, {}], [{I: 1, N: 1}, 2, {D: 1}]]:
		var r: Dictionary = _hacer(c[0], 0.0)
		igual(r["tandas"], c[1], "tandas de %s" % str(c[0]))
		igual(r["flechas"], int(c[1]) * 10, "flechas de %s" % str(c[0]))
		igual(r["tablones"], c[1], "un tablon por tanda")
		if c[0] != {D: 1, N: 1}:
			igual(r["lingotes"], c[2], "vuelve de %s" % str(c[0]))


func test_puro_para_una_tanda_devuelve_normal() -> void:
	var r: Dictionary = _hacer({P: 1}, 0.0, 1)   # un solo tablon: una tanda
	igual(r["tandas"], 1)
	igual(r["lingotes"], {N: 1}, "sobran 2 unidades = un normal")


func test_la_carpinteria_salva_el_mismo_estado() -> void:
	igual(_hacer({N: 1}, 1.0)["lingotes"], {N: 1}, "gaste un normal, vuelve un normal")
	igual(_hacer({I: 1}, 1.0)["lingotes"], {I: 1}, "un intacto, y sin el sobrante encima")
	igual(_hacer({D: 2}, 1.0)["lingotes"], {D: 1}, "de dos dañados se salva uno")


func test_seleccion_tramposa() -> void:
	Game.baul.vaciar()
	igual(_Taller.fabricar(_l, {N: 50, P: -3}, WeaponData.Tipo.ARCO, 0.0), 0, "sin lingotes no sale nada")


func test_sin_estado_no_lo_dice() -> void:
	igual(MaterialItem.crear(_f, I).calidad_texto(), "")
	igual(MaterialItem.crear(_f).con_estado("Flecha"), "Flecha")
	igual(MaterialItem.crear(_l, I).con_estado("Lingote"), "Lingote (Intacto)")
	for id in ["runa_rata", "tomate", "gobio_palido"]:
		var ruta: String = "res://resources/materials/%s.tres" % id
		if ResourceLoader.exists(ruta):
			cierto((load(ruta) as MaterialData).sin_estado(), id)
	cierto(not (load("res://resources/materials/puerro_gruta.tres") as MaterialData).sin_estado(), "el puerro si tiene")
	igual(preload("res://scripts/ui/taller/ninguno.gd").frase("Flecha de cobre"), "Ninguna flecha de cobre todavía.")

extends "res://tools/unitarias/caso.gd"
# ESTADOS CON NOMBRE PROPIO (26/11, el jefe: como el "Bait" de HSR). Un estado lleva dentro lo de los nodos de quien lo puso
# (Instance.extras) y su ficha lo cuenta. DOS AUTORES (el jefe: "que se sumen, apuntando a los dos, pero que cada uno se lleve
# solo su parte"): uno solo, lo de todos una vez y lo personal (Ojo de duelista, Caza...) de cada uno.

const Mejoras = preload("res://scripts/core/mejoras.gd")
const SENALAR := "res://resources/abilities/senalar_el_hueco.tres"


func _c(n: String) -> Combatant:
	return Combatant.new(n, 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)


func _de(ruta: String, nodos: Array) -> AbilityData:
	var base: AbilityData = load(ruta)
	return Mejoras.montar_sin_nombre(base, (base.arbol as Array).filter(func(n): return nodos.has(String(n.id)))) as AbilityData


func test_dos_autores_cada_uno_lo_suyo() -> void:
	var a := _c("Ana")
	var b := _c("Bea")
	var e := _c("bicho")
	var ojo: AbilityData = _de(SENALAR, ["marca_honda", "ojo_duelista"])
	var caza: AbilityData = _de(SENALAR, ["marca_larga", "a_por_el", "sin_fallo", "caza"])
	e.apply_status(StatusEffects.Id.HUECO_SENALADO, 3)
	var h = e.get_status(StatusEffects.Id.HUECO_SENALADO)
	h.sumar_autor(a, ojo, ojo.extras_de_estado(StatusEffects.Id.HUECO_SENALADO))
	e.apply_status(StatusEffects.Id.HUECO_SENALADO, 3)
	h = e.get_status(StatusEffects.Id.HUECO_SENALADO)
	h.sumar_autor(b, caza, caza.extras_de_estado(StatusEffects.Id.HUECO_SENALADO))
	igual(e.statuses.filter(func(s): return s.id() == StatusEffects.Id.HUECO_SENALADO).size(), 1, "uno solo")
	igual(h.autores.size(), 2, "con los dos apuntados")
	cerca(StatsMath.critico_espada(a, e), 0.15, 0.0001, "el Ojo, para Ana")
	cerca(StatsMath.critico_espada(b, e), 0.0, 0.0001, "y para Bea no")
	cierto(bool(h.de_autor(b, "caza", false)) and not bool(h.de_autor(a, "caza", false)), "la Caza, solo de Bea")
	cerca(e.status_dmg_taken_mult(), 1.25, 0.0001, "y el daño recibido, una vez")
	var ficha: String = h.resumen(e)
	print(ficha)
	cierto(ficha.contains("Se lo han puesto Ana y Bea"), "la ficha dice quien se lo puso")
	cierto(ficha.contains("Ana tiene +15 %") and ficha.contains("Si cae, Bea vuelve"), "y lo de cada uno con su nombre")
	h.sumar_autor(a, caza, caza.extras_de_estado(StatusEffects.Id.HUECO_SENALADO))
	igual(h.autores.size(), 2, "si Ana lo vuelve a poner, se cambia lo suyo (no se apunta dos veces)")
	cerca(StatsMath.critico_espada(a, e), 0.0, 0.0001, "y su Ojo ya no esta (ahora lleva el otro camino)")


func test_nervio_tocado_la_fuerza_mas_fuerte() -> void:
	var a := _c("Ana")
	var b := _c("Bea")
	var e := _c("bicho")
	var r := "res://resources/abilities/punzada_al_nervio.tres"
	var brazo: AbilityData = _de(r, ["nervio_brazo"])
	var pierna: AbilityData = _de(r, ["nervio_pierna"])
	e.apply_status(StatusEffects.Id.NERVIO_TOCADO, 3)
	var n = e.get_status(StatusEffects.Id.NERVIO_TOCADO)
	n.sumar_autor(a, brazo, brazo.extras_de_estado(StatusEffects.Id.NERVIO_TOCADO))
	n.sumar_autor(b, pierna, pierna.extras_de_estado(StatusEffects.Id.NERVIO_TOCADO))
	cerca(e.status_atk_mult(), 0.65, 0.0001, "el brazo de Ana: ataque x0,65")
	cerca(e.status_spd_mult(), 0.60, 0.0001, "y la pierna de Bea: velocidad x0,60")

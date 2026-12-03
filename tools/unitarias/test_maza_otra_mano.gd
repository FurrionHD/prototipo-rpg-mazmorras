extends "res://tools/unitarias/caso.gd"
# LA MAZA SEGUN LA OTRA MANO (02/12, el jefe): el APLASTAMIENTO (maza + escudo) sale solo con escudo MEDIANO o GRANDE; con la
# rodela, con otra maza o con la mano libre, no. Las otras 5 de la maza salen siempre.

const MAZA := "res://resources/weapons/maza_peq.tres"
const SIEMPRE := ["golpe_demoledor", "rompepiernas", "culatazo", "grito_de_aliento", "muro_de_aliados"]


func _con(off_ruta: String) -> Array:
	var p: PersonajeData = Game.grupo.lider()
	var main_antes = p.equipped_main
	var off_antes = p.equipped_off
	p.equipped_main = load(MAZA)
	p.equipped_off = load(off_ruta) if off_ruta != "" else null
	var nombres: Array = Game.saber.pool_habilidades(p).map(func(a): return String(a.resource_path).get_file().get_basename())
	p.equipped_main = main_antes
	p.equipped_off = off_antes
	return nombres


func _siempre(lista: Array) -> bool:
	return SIEMPRE.all(func(n): return lista.has(n))


func test_aplastamiento_con_mediano_y_grande() -> void:
	for t in ["escudo_normal", "escudo_grande"]:
		var l: Array = _con("res://resources/shields/%s.tres" % t)
		cierto(_siempre(l) and l.has("aplastamiento"), "con %s: las 6" % t)


func test_sin_aplastamiento_con_rodela_maza_o_libre() -> void:
	for off in ["res://resources/shields/escudo_pequeno.tres", MAZA, ""]:
		var l: Array = _con(off)
		cierto(_siempre(l) and not l.has("aplastamiento"), "con '%s': sin Aplastamiento" % off.get_file())

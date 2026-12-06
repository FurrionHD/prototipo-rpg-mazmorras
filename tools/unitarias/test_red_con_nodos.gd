extends "res://tools/unitarias/caso.gd"
# Cubre: res://scripts/net/ids_red.gd
# (06/12) LO QUE LLEVA NODOS DE SU ARBOL LLEGA IGUAL A LOS DEMAS. El jefe: "si tiene mejoras, el otro lo debe ver igual
# que tu". Antes los impactos, los circulos y los conjuros mandaban solo el numero de la ficha y al otro le llegaba la
# magia o el arma PELADA. Ahora: en numeros, ficha + mascara de nodos (impactos); donde cabe texto, la ruta montada.

const Mejoras = preload("res://scripts/core/mejoras.gd")   # (06/12) montar lo que llega con nodos
const LUZ := "res://resources/spells/luz_restauradora.tres"
const ARMA := "res://resources/abilities/flecha_clavadora.tres"
const Impactos = preload("res://scripts/ui/espejo/impactos_red.gd")


func _montada(ruta: String, cuantos: int) -> Resource:
	var base: Resource = load(ruta)
	var ids: Array = []
	for i in range(0, mini(base.arbol.size(), cuantos * 3), 3):
		ids.append(String(base.arbol[i].id))
	return Mejoras.montar(base, ids)


func test_en_numeros_viaja_con_sus_nodos() -> void:
	for ruta in [LUZ, ARMA]:
		var m: Resource = _montada(ruta, 3)
		cierto(m.resource_path.contains("#"), "%s se monta con nodos" % ruta)
		var vuelta: Resource = IdsRed.cargar_con_nodos(IdsRed.de(m), IdsRed.mascara_nodos(m))
		igual(vuelta, m, "%s: ficha + mascara da LA MISMA copia montada" % ruta)
	igual(IdsRed.mascara_nodos(load(LUZ)), 0, "la pelada no lleva mascara")
	igual(IdsRed.cargar_con_nodos(IdsRed.de(load(LUZ)), 0), load(LUZ), "y vuelve pelada")


func test_el_ultimo_nodo_del_arbol_mas_grande_cabe() -> void:
	var base: Resource = load(LUZ)
	var ultimo: String = String(base.arbol[base.arbol.size() - 1].id)
	var m: Resource = Mejoras.montar(base, [ultimo])
	cierto(IdsRed.mascara_nodos(m) > 0, "el nodo %d cabe en la mascara" % (base.arbol.size() - 1))
	igual(IdsRed.cargar_con_nodos(IdsRed.de(m), IdsRed.mascara_nodos(m)), m, "y vuelve")


func test_en_texto_viaja_con_sus_nodos() -> void:
	var m: Resource = _montada(LUZ, 2)
	var v = IdsRed.de_o_texto(m)
	cierto(v is String, "montada: viaja en texto")
	igual(IdsRed.cargar_o_texto(v), m, "y llega la misma")
	igual(IdsRed.cargar_o_texto(IdsRed.de_o_texto(load(LUZ))), load(LUZ), "pelada: por numero, igual")


func test_el_bloque_de_la_animacion_lleva_los_nodos() -> void:
	var m: Resource = _montada(ARMA, 2)
	var b: PackedInt32Array = Impactos._bloques_anim(3, Impactos.cod_anim(m), 0, IdsRed.mascara_nodos(m))
	var leido: Array = Impactos._leer_anim(b, 0)
	igual(leido[1], m, "el espejo pinta el golpe con el arma montada, no la pelada")

extends "res://tools/unitarias/caso.gd"
# LA ESPADA LARGA A DOS MANOS (27/11, el jefe: "agarre + cambia el kit"). Con la otra mano VACIA se coge a dos manos: pega mas
# (sin llegar al mandoble) y salen sus 3 de mano libre (Media espada, Guardia del buey, Corte en cruz); con escudo MEDIANO, las
# 3 de escudo (Guardia rota, Voto de guardia, Voz de mando). Las 3 compartidas (Tajo pesado, Tajo desarmante, Estocada marcial),
# siempre. Y la GUARDIA DEL BUEY: tu siguiente habilidad sale en su forma del buey.

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Hab = preload("res://scripts/ui/combat_habilidades.gd")
const AB := "res://resources/abilities/%s.tres"
const ESCUDO := ["guardia_rota", "voto_de_guardia", "voz_de_mando"]
const LIBRE := ["media_espada", "guardia_del_buey", "corte_en_cruz"]
const SIEMPRE := ["tajo_pesado", "tajo_desarmante", "estocada_marcial"]


func _con(off_ruta: String) -> Array:
	var p: PersonajeData = Game.grupo.lider()
	var main_antes = p.equipped_main
	var off_antes = p.equipped_off
	p.equipped_main = load("res://resources/weapons/espada_larga.tres")
	p.equipped_off = load(off_ruta) if off_ruta != "" else null
	var nombres: Array = Game.saber.pool_habilidades(p).map(func(a): return String(a.resource_path).get_file().get_basename())
	var mods: Dictionary = Game.ficha.loadout_mods(p)
	p.equipped_main = main_antes
	p.equipped_off = off_antes
	return [nombres, mods]


func _tiene(lista: Array, cuales: Array) -> bool:
	return cuales.all(func(n): return lista.has(n))


func _ninguna(lista: Array, cuales: Array) -> bool:
	return not cuales.any(func(n): return lista.has(n))


func test_kit_segun_la_otra_mano() -> void:
	var libre: Array = _con("")
	cierto(_tiene(libre[0], SIEMPRE + LIBRE) and _ninguna(libre[0], ESCUDO), "a dos manos: las compartidas y las de mano libre")
	var med: Array = _con("res://resources/shields/escudo_normal.tres")
	cierto(_tiene(med[0], SIEMPRE + ESCUDO) and _ninguna(med[0], LIBRE), "con escudo mediano: las compartidas y las de escudo")
	var rod: Array = _con("res://resources/shields/escudo_pequeno.tres")
	cierto(_tiene(rod[0], SIEMPRE) and _ninguna(rod[0], ESCUDO + LIBRE), "con rodela: solo las compartidas")


func test_agarre_a_dos_manos() -> void:
	var libre: Dictionary = _con("")[1]
	var med: Dictionary = _con("res://resources/shields/escudo_normal.tres")[1]
	cerca(float(libre["hands"][0]["motion_value"]), 1.2, 0.0001, "a dos manos, el golpe x1,2")
	cerca(float(med["hands"][0]["motion_value"]), 1.0, 0.0001, "con escudo, el de siempre")
	cierto(bool(libre.get("a_dos_manos", false)) and not med.has("a_dos_manos"), "y lo dice")
	var mandoble: WeaponData = load("res://resources/weapons/mandobles.tres")
	var larga: WeaponData = load("res://resources/weapons/espada_larga.tres")
	cierto(larga.agarre_motion * larga.agarre_velocidad < mandoble.motion_value * mandoble.velocidad_mult,
		"a dos manos pega menos que el mandoble (%.3f < %.3f)" % [larga.agarre_motion * larga.agarre_velocidad,
			mandoble.motion_value * mandoble.velocidad_mult])


func test_ramas_de_la_mano() -> void:
	var n_escudo = preload("res://scripts/items/nodo_mejora.gd").new()
	n_escudo.rama = "escudo"
	var n_libre = preload("res://scripts/items/nodo_mejora.gd").new()
	n_libre.rama = "libre"
	var med: ShieldData = load("res://resources/shields/escudo_normal.tres")
	cierto(Mejoras.vale_rama(n_escudo, med) and not Mejoras.vale_rama(n_escudo, null), "rama de escudo: solo con escudo")
	cierto(Mejoras.vale_rama(n_libre, null) and not Mejoras.vale_rama(n_libre, med), "rama libre: solo con la mano vacia")


func test_forma_del_buey() -> void:
	var p := Combatant.new("p", 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)
	var tajo: AbilityData = load(AB % "tajo_pesado")
	cierto(Hab._TEspadaLargaHab.forma_del_buey(p, tajo) == null, "sin la postura, la de siempre")
	p.apply_status(StatusEffects.Id.GUARDIA_BUEY, 3)
	var buey: AbilityData = load(AB % "guardia_del_buey")
	cierto(Hab._TEspadaLargaHab.forma_del_buey(p, buey) == null and p.has_status(StatusEffects.Id.GUARDIA_BUEY),
		"la propia postura no sale en forma del buey (ni la gasta)")
	var f: AbilityData = Hab._TEspadaLargaHab.forma_del_buey(p, tajo)
	cierto(f != null and f.nombre == "Golpe del techo", "desde el buey, el Tajo pesado sale como Golpe del techo")
	cierto(f.forma_solo_primero and is_equal_approx(f.dano_mult, tajo.dano_mult * 1.6) and f.estado_golpe == StatusEffects.Id.ATURDIDO,
		"a uno, x1,6 y aturde")
	cierto(not tajo.forma_solo_primero and tajo.estado_golpe < 0, "la ficha no se toca")
	cierto(not p.has_status(StatusEffects.Id.GUARDIA_BUEY), "y la postura se gasta")
	cierto(String(f.get_meta(&"ruta_base", "")) == String(tajo.resource_path), "apunta a su ficha (su espera y su dominio los cobra la ficha)")
	cierto(load(AB % "guardia_del_buey").sale_directa(), "la Guardia del buey sale directa (es una postura)")

# PRUEBA (13/12, el jefe: "tajo doble solo hace un hit visualmente"): CADA GOLPE, SU GESTO, en una pelea de verdad. Lanza el Doble tajo y
# Señalar el hueco con la espada corta y mira al muñeco fotograma a fotograma: un gesto por golpe, y que cada uno llegue a tocar.
#   godot --headless --path . res://tools/prueba_gesto_por_golpe.tscn      (con DOS=1, dos espadas: PENDIENTE, hoy la prueba no llega a montar la segunda y entra con "1 mano")
extends "res://tools/prueba_avance_cubierto.gd"


func _init() -> void:
	arma_de = "res://resources/weapons/espada_corta.tres"
	izq_de = arma_de if OS.get_environment("DOS") != "" else ""


func _avance() -> void:
	var dos: bool = izq_de != ""
	for par in [["doble_tajo", 3 if dos else 2], ["senalar_el_hueco", 3 if dos else 2]]:
		var yo: Combatant = await _turno()
		await _colocar(yo, [10.0, 200.0, 240.0])
		var ab: AbilityData = (load("res://resources/abilities/%s.tres" % par[0]) as AbilityData).duplicate()
		ab.infalible = true
		var m: MunecoJugador = t.cuerpo_de(yo).get("_muneco")
		var avisos: Array = []
		var oye := func(_b, _d, dur, anim, _mano) -> void: avisos.append("%s(%.2f)" % [anim, dur])
		combat._fx.gesto_iniciado.connect(oye)
		_lanzar(ab, t.pies_de(es[0]))
		var tiradas: Array = []      # [anim, marco mas alto]
		var antes: int = 99
		for _i in 2000:
			await get_tree().process_frame
			var a: String = m._base_de(m.anim_actual())
			if a.contains("espada") and not a.begins_with("guardia") and not a.begins_with("desenv"):
				var k: int = m._marco_actual()
				if tiradas.is_empty() or tiradas[-1][0] != a or k < antes:
					tiradas.append([a, k])
				tiradas[-1][1] = maxi(tiradas[-1][1], k)
				antes = k
			if not combat._fx.ocupado() and _i > 20:
				break
		combat._fx.gesto_iniciado.disconnect(oye)
		print("    %s: avisos %s; el muñeco hace %s" % [par[0], avisos, tiradas])
		_ver(tiradas.size() >= int(par[1]), "%s: %d golpes, %d gestos" % [par[0], par[1], tiradas.size()])
		_ver(tiradas.all(func(x): return int(x[1]) >= 3), "y cada uno llega a tocar (marco 3)")


func _guardia_rodela() -> void:
	pass

# PRUEBA (13/12, el jefe: "tajo doble solo hace un hit visualmente"): CADA GOLPE, SU GESTO, en una pelea de verdad. Lanza el Doble tajo y
# Señalar el hueco con la espada corta y mira al muñeco fotograma a fotograma: un gesto por golpe, y que cada uno llegue a tocar.
#   godot --headless --path . res://tools/prueba_gesto_por_golpe.tscn      (con DOS=1, dos espadas: PENDIENTE, hoy la prueba no llega a montar la segunda y entra con "1 mano")
extends "res://tools/prueba_avance_cubierto.gd"
const _TGestosSdf = preload("res://scripts/fx/gestos_sdf.gd")
const _TAJO = preload("res://scripts/fx/tajo_hoja.gd")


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
		# (27/12) LOS PERSONAJES NUEVOS: el gesto de la habilidad trae TODOS sus golpes (el Doble tajo, sus dos cortes), asi que
		# es UNO y tiene que llegar hasta el ultimo golpe (gestos_sdf.gd); con los viejos, uno por golpe como siempre.
		var nuevo: bool = JugadorSprites.CapasSdf.config_del_muneco(m) != ""
		var gesto_nuevo: String = String(_TGestosSdf.DE_HABILIDAD.get(par[0], ""))
		var antes: int = 99
		var estela: bool = false
		for _i in 2000:
			await get_tree().process_frame
			var a: String = m._base_de(m.anim_actual())
			if (nuevo and a == gesto_nuevo) or (not nuevo and a.contains("espada") and not a.begins_with("guardia") and not a.begins_with("desenv")):
				var k: int = m._marco_actual()
				if tiradas.is_empty() or tiradas[-1][0] != a or k < antes:
					tiradas.append([a, k])
				tiradas[-1][1] = maxi(tiradas[-1][1], k)
				antes = k
			if OS.get_environment("FOTOS") != "" and _i % 8 == 0 and _i < 200:   # (27/12) con imagen: fotos de la pelea
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [OS.get_environment("FOTOS"), par[0], _i])
			if nuevo and not estela:   # (27/12, paso 5) y su estela nueva en el mapa (efectos_sdf.gd)
				estela = get_tree().root.find_children("*", "Node2D", true, false).any(func(n): return n.get_script() == _TAJO)
			if not combat._fx.ocupado() and _i > 20 and not (nuevo and a == gesto_nuevo):   # el gesto nuevo sigue tras el ultimo golpe
				break
		combat._fx.gesto_iniciado.disconnect(oye)
		print("    %s: avisos %s; el muñeco hace %s" % [par[0], avisos, tiradas])
		if nuevo:
			var sf0: SpriteFrames = (m._capas[0]["nodo"] as AnimatedSprite2D).sprite_frames
			SpriteLienzo.asegurar_anim(sf0, StringName(gesto_nuevo + "_0"))
			var marcos: int = sf0.get_frame_count(gesto_nuevo + "_0")
			var toca: int = int(ceil(_TGestosSdf.impacto_ultimo(gesto_nuevo) / maxf(_TGestosSdf.duracion(gesto_nuevo), 0.01) * marcos)) - 1
			_ver(tiradas.size() >= 1, "%s: el gesto nuevo '%s' sale (%d)" % [par[0], gesto_nuevo, tiradas.size()])
			_ver(tiradas.size() >= 1 and int(tiradas[0][1]) >= toca, "y llega hasta su ultimo golpe (marco %d)" % toca)
			_ver(estela, "y deja su estela nueva en el mapa")
		else:
			_ver(tiradas.size() >= int(par[1]), "%s: %d golpes, %d gestos" % [par[0], par[1], tiradas.size()])
			_ver(tiradas.all(func(x): return int(x[1]) >= 3), "y cada uno llega a tocar (marco 3)")


func _guardia_rodela() -> void:
	pass

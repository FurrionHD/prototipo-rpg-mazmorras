# PRUEBA (04/12): EL DERRIBO SE VE (cae, se revuelve en el suelo y se levanta) y LOS EFECTOS DE LOS NODOS de las armas salen. En una
# pelea tactica de verdad contra guardianes; y que todos los enemigos de los pisos 1 a 12 que se pueden derribar tienen sus hojas.
#   <godot> --headless --path . res://tools/prueba_derribo.tscn -- nube_local
extends "res://tools/base_prueba_arbol.gd"

const DE := StatusEffects.Id.DERRIBADO
const SUYAS := ["derribar_0", "derribado_0", "derribado_7", "levantarse_0"]
# Los de mas abajo del 12, aun sin hojas (la acorazada se vuelca con la suya), y los voladores con su 'volteado'.
const SIN := ["bestia_acorazada", "coloso", "gargola", "golem_arcilla"]


func _nombre() -> String:
	return "prueba_derribo"


func _arma_main() -> String:
	return "res://resources/weapons/martillo_grande.tres"


func _anim(e) -> String:
	var sp = t.cuerpo_de(e).get("_sprite")
	return String((sp as AnimatedSprite2D).animation) if sp is AnimatedSprite2D else ""


func _pruebas() -> void:
	_hojas()
	var e: Combatant = es[0]
	e.apply_status(DE, 1, -1.0, 6)
	_ver(e.has_status(DE), "lo derribo")
	await _esperar_a(func(): return _anim(e).begins_with("derribado"), 4.0)
	_ver(_anim(e).begins_with("derribado"), "cae y se queda en el suelo ('%s')" % _anim(e))
	combat.efectos._fx_golpe(combat._player, e, 5.0, false, false)
	await _esperar(20)
	_ver(_anim(e).begins_with("derribado"), "un golpe no lo levanta ('%s')" % _anim(e))
	e.quitar_estado(DE)
	await _esperar_a(func(): return _anim(e).begins_with("levantarse"), 2.0)
	_ver(_anim(e).begins_with("levantarse"), "al pasarsele se levanta ('%s')" % _anim(e))
	await _esperar_a(func(): return not _anim(e).begins_with("levantarse"), 4.0)
	_ver(not _anim(e).begins_with("levantarse"), "y sigue a lo suyo ('%s')" % _anim(e))
	await _efectos(e)


func _efectos(e: Combatant) -> void:
	for estilo in range(CombatFX.Estilo.ARBOL_EXPLOSION, CombatFX.Estilo.ARBOL_ANILLO + 1):
		combat.efectos._fx_golpe(combat._player, e, 1.0, false, false, Elementos.Elemento.NINGUNO, estilo, 1.0, true)
		combat._fx.arrancar_cola()
		var hay := func(): return not get_tree().root.find_children("*", "ArbolAire", true, false).filter(func(n): return n.modo == estilo - CombatFX.Estilo.ARBOL_EXPLOSION).is_empty()
		_ver(await _esperar_a(hay, 3.0), "el efecto %d sale" % estilo)
	var ab: AbilityData = load(HAB % "temblor")
	for tipo in ["replica", "temblor", "lluvia"]:
		t.charcos.poner_zona_grande(combat._player, ab, CombatFormas.circulo(t.pies_de(e), 50.0), tipo, 2)
	await _esperar(5)
	var zonas: Array = get_tree().root.find_children("*", "ArbolAire", true, false).filter(func(n): return n._de_suelo())
	_ver(zonas.size() == 3, "las tres zonas del suelo se ven (%d)" % zonas.size())
	t.charcos_vista.olvidar_charcos()


func _hojas() -> void:
	var faltan: Array = []
	var n := 0
	for dir in ["res://scenes/actors/enemy/", "res://resources/enemigos_invocados/"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".tres") or SIN.has(f.get_basename()):
				continue
			var ed: EnemyData = load(dir + f) as EnemyData
			if ed == null or ed.inmune_estados.has(DE):
				continue
			var lista: Array = [[f, SpritesEnemigo.frames_de(ed, 0.5)]]
			for m in ed.mutaciones:
				if m != null and not m.inmune_estados.has(DE) and SpritesEnemigo.mutante_propio(ed, m.id):
					lista.append(["%s %s" % [f, m.id], SpritesEnemigo.frames_de(ed, 0.5, true, m.id)])
			for x in lista:
				n += 1
				var sf: SpriteFrames = x[1]
				if sf == null or (not sf.has_animation(&"volteado_0") and SUYAS.any(func(a): return not sf.has_animation(StringName(a)))):
					faltan.append(x[0])
	_ver(faltan.is_empty() and n > 20, "los %d cuerpos que se pueden derribar tienen su caida %s" % [n, str(faltan) if not faltan.is_empty() else ""])

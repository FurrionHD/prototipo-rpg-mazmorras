# ============================================================
# LAS MAGIAS DEL MAPA, LADO DEL JUGADOR (06/12): pide a la sala (magia_mapa.gd) y ESPERA. Vive aparte del panel de recitar
# (casteo_mapa.gd) porque el panel se puede cerrar mientras la sala contesta (te alcanza un bicho, cancelas): la espera
# sigue aqui y no se pierde nada (lo pagado se devuelve; el estallido que mata, mata igual). Sin class_name: por preload.
# ============================================================
extends RefCounted


static func _vivo(casteo: Node) -> bool:
	return is_instance_valid(casteo) and not bool(casteo.get("_cerrado"))


# Cantada entera: que la sala cobre el mana. Luego el panel sigue (_recitado) o, si ya no esta, se devuelve.
static func recitar(casteo: Node, uid: String, ruta: String) -> void:
	var pagado = await Net.ficha.hacer("magia_mapa.recitar", [uid, ruta])
	if not _vivo(casteo):
		if pagado == true:
			Net.ficha.hacer("magia_mapa.devolver", [uid, ruta])
		return
	casteo._recitado(pagado == true)


# Una frase mal: el mana y el daño los pone la sala. Si el panel ya no esta y te ha matado, te mata igual.
static func fallar(casteo: Node, uid: String, ruta: String, frase: int, correcta: String) -> void:
	var r = await Net.ficha.hacer("magia_mapa.fallar", [uid, ruta, frase])
	var dano: float = float(r[0]) if r is Array and (r as Array).size() >= 2 else 0.0
	var muerto: bool = r is Array and (r as Array).size() >= 2 and bool(r[1])
	if _vivo(casteo):
		casteo._estallido(dano, muerto, correcta)
	elif muerto:
		Game.muerte.morir_jugador()


# LA DE APOYO (cura, Manto/Filo, estados, Escudo de luz): la sala la calcula y la apunta en las fichas (las mias y las de
# otros jugadores); aqui solo se PINTA lo que contesta. 'mios' = [[PersonajeData, retraso], ...]; 'otros' = [[peer, idx,
# nombre, cuerpo o null, retraso], ...] (idx magia_mapa.GRUPO = su grupo entero). 'area' = la cura de grupo (se reparte entre todos).
static func apoyo(jug, spell: SpellData, mios: Array, otros: Array, area: bool) -> void:
	var uids: Array = mios.map(func(m): return String((m[0] as PersonajeData).uid))
	var a_red: Array = otros.map(func(o): return [int(o[0]), int(o[1]), String(o[2])])
	var r = await Net.ficha.hacer("magia_mapa.apoyo", [String(Game.grupo.lider().uid), String(spell.resource_path),
		uids, a_red, area])
	if not (r is Dictionary) or not bool((r as Dictionary).get("ok", false)):
		jug._toast("✨ %s no ha salido." % spell.nombre)
		return
	var res: Dictionary = r.get("mios", {})
	var partes: PackedStringArray = []
	for m in mios:
		var pj: PersonajeData = m[0]
		var hecho: Array = res.get(String(pj.uid), [0.0, ""])
		if String(hecho[1]) != "":
			partes.append("%s: %s" % ["tú" if pj == Game.grupo.lider() else pj.nombre, hecho[1]])
		var cu: Node2D = jug.cuerpo_de(pj)
		_tras(jug, float(m[1]), func() -> void:
			if is_instance_valid(cu) and float(hecho[0]) > 0.0:
				CuraEnCurso.lanzar(cu, null, 0.0, float(hecho[0]))
			if area and is_instance_valid(cu) and cu.get_parent() != null:
				MagiaMayor._TLuzMayor.columna_luz(cu.get_parent(), Cuerpos.caja_de(cu), randi() | 1, 0.0, 1.0))
	# Los de otros: aqui solo su dibujo (su vida la pone la sala en su ficha, y su juego lo pinta tambien).
	for o in otros:
		var cu_o = o[3]
		_tras(jug, float(o[4]), func() -> void:
			if cu_o != null and is_instance_valid(cu_o):
				CuraEnCurso.lanzar(cu_o, null, 0.0, 0.0)
				if area and (cu_o as Node2D).get_parent() != null:
					MagiaMayor._TLuzMayor.columna_luz((cu_o as Node2D).get_parent(), Cuerpos.caja_de(cu_o), randi() | 1, 0.0, 1.0))
	if area:
		var n: int = mios.size() + otros.size()
		jug._toast("✨ %s: %d aliado%s en el área." % [spell.nombre, n, "" if n == 1 else "s"])
	elif not partes.is_empty():
		jug._toast("✨ %s.  %s" % [spell.nombre, "  ·  ".join(partes)])
	elif not otros.is_empty():
		jug._toast("✨ Lanzas %s a %s." % [spell.nombre, String(otros[0][2])])


static func _tras(jug, s: float, que: Callable) -> void:
	if s <= 0.0:
		que.call()
		return
	jug.get_tree().create_timer(s).timeout.connect(que)

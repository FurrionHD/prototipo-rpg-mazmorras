# (16/12, tanda 4) PASAR EQUIPO A UN COMPAÑERO, en el pueblo: A suelta un arma y B la recoge. Trozo de prueba_town_dos_jugadores
# (A y B llaman a lo suyo). Cubre core/game/suelo_equipo.gd (soltar, dar) entre dos jugadores de verdad.
extends RefCounted


static func _cruda(it: Resource) -> int:
	var d: Dictionary = Game.escaparate.serializar_equipo(it)
	return hash([d["id"], d["ruta"], d["tier"], d["rareza"], d["mejoras"], d["durabilidad"], d["runas"]])


static func a(yo: Node, uid_de_casa: String) -> void:
	await Net.ficha.hacer("mejora.desequipar_todo", [Game.grupo.pj_por_uid(uid_de_casa)])   # el de casa: no pelea aqui
	var arma: Resource = null
	for w in Game.owned_weapons:
		if not Game.mejora.item_equipado(w) and Game.desgaste.meta_de(w).get("id", "") != "":
			arma = w
	if arma == null:
		yo._ok(false, "tengo un arma que pasarle a B")
		return
	var era: int = _cruda(arma)
	var n: int = Game.owned_weapons.size()
	var cuerpo := yo.get_tree().get_first_node_in_group("player") as Node2D
	yo._ok(bool(await Net.ficha.hacer("suelo_equipo.soltar", [arma, cuerpo.global_position])), "suelto un arma para B")
	yo._ok(await yo._dato_de_b("arma_recogida", 60.0) == era, "B la recoge y es la misma")
	await yo._esperar(0.5)
	yo._ok(Net.suelo._drops.is_empty() and Game.owned_weapons.size() == n - 1, "a mi no me queda, ni en el equipo ni en el suelo")


static func b(yo: Node) -> void:
	var t := 0.0
	while Net.suelo._drops.is_empty() and t < 90.0:
		await yo._esperar(0.25)
		t += 0.25
	if Net.suelo._drops.is_empty():
		print("[B] dato arma_recogida=-1")
		return
	var id: int = int(Net.suelo._drops.keys()[0])
	var cuerpo := yo.get_tree().get_first_node_in_group("player") as Node2D
	Net.mover.salto_de_prueba = true   # (17/12) me coloco a mano: sin decirlo, la sala puede seguir viendome donde estaba y no me lo da
	cuerpo.recolocar((Net.suelo._drops[id] as Node2D).global_position + Vector2(0, 10))
	await yo._esperar(1.0)
	Net.mover.salto_de_prueba = false
	var antes: Array = Game.owned_weapons.duplicate()
	Net.suelo.solicitar_recoger(id)
	t = 0.0
	while Game.owned_weapons.size() == antes.size() and t < 8.0:
		await yo._esperar(0.25)
		t += 0.25
	print("[B] dato arma_recogida=%d" % (_cruda(Game.owned_weapons.back()) if Game.owned_weapons.size() == antes.size() + 1 else -2))

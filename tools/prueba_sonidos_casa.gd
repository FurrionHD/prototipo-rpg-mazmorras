# ============================================================
#  prueba_sonidos_casa.gd -- almacen, hucha y equipo del hogar suenan a lo suyo cuando SALE, y a "no" cuando no (17/12).
#  Con el menu DE VERDAD y sin ranura abierta: no toca ninguna partida.
# ============================================================
extends Node

var _mal: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(load("res://scenes/levels/town.tscn").instantiate())
	await _frames(10)
	load("res://tools/visores/partida_de_prueba.gd").llenar()
	var pj := PersonajeData.new()
	pj.uid = "prueba_casa"
	pj.nombre = "Prueba"
	Game.plantilla.append(pj)
	var otro := PersonajeData.new()
	otro.uid = "prueba_casa_2"
	otro.nombre = "Otro"
	Game.plantilla.append(otro)
	var hogar: Node = get_tree().get_first_node_in_group("home_menu")
	await hogar.abrir()
	var alm = hogar.almacen
	Game.money = 500
	await _suena("hucha sin cantidad", func(): alm.hucha._depositar(), "no")
	alm.hucha._input = "200"
	await _suena("meter en la hucha", func(): alm.hucha._depositar(), "hucha_meter")
	alm.hucha._input = "50"
	await _suena("sacar de la hucha", func(): alm.hucha._retirar(), "hucha_sacar")
	alm.hucha._input = "99999"
	await _suena("sacar mas de lo que hay", func(): alm.hucha._retirar(), "no")
	var mat: MaterialData = null
	for r in DirAccess.get_files_at("res://resources/materials"):
		mat = load("res://resources/materials/" + r.trim_suffix(".remap")) as MaterialData
		if mat != null:
			break
	if mat != null:
		Game.bolsa.anadir_de(mat, 0, 5)
	await _suena("guardar todos los materiales", func(): hogar.equipo._guardar_materiales(), "casa_guardar")
	await _suena("guardar sin nada encima", func(): hogar.equipo._guardar_materiales(), "no")
	alm._confirmar_bloque("todo")
	await _frames(2)
	await _suena("recoger todo", func(): _boton(hogar._root, "Confirmar").pressed.emit(), "casa_sacar")
	hogar.equipo.editor.abierto = true
	hogar.equipo.editor._borrador = ["prueba_casa_2"]
	await _suena("unirse al equipo", func(): hogar.equipo.editor._alternar(pj), "equipo_unirse")
	await _suena("quedarse en casa", func(): hogar.equipo.editor._alternar(pj), "equipo_quedarse")
	await _suena("dejar el equipo vacio", func(): hogar.equipo.editor._alternar(otro), "no")
	print("RESULTADO: %s" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


func _suena(que: String, gesto: Callable, quiero: String) -> void:
	await _frames(3)
	Sonido.menus.sonados.clear()
	gesto.call()
	await _frames(6)
	var hay: Array = Array(Sonido.menus.sonados)
	var bien: bool = not hay.is_empty() and hay.back() == quiero and hay.count(quiero) == 1
	if not bien:
		_mal += 1
	print("%s %-30s %s%s" % ["ok " if bien else "MAL", que, hay, "" if bien else "  queria " + quiero])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _boton(n: Node, txt: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text == txt and not b.is_queued_for_deletion():
			return b
	return null

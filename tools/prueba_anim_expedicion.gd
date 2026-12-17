# ============================================================
#  prueba_anim_expedicion.gd -- mandar un encargo desde el menu DE VERDAD enseña la animacion con los que van (17/12).
#  Sin ranura abierta: no toca ninguna partida.
# ============================================================
extends Node

const VAN := 2
var _mal: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var town: Node = load("res://scenes/levels/town.tscn").instantiate()
	add_child(town)
	for i in 10:
		await get_tree().process_frame
	load("res://tools/visores/partida_de_prueba.gd").llenar()
	for i in VAN + 1:
		var pj := PersonajeData.new()
		pj.uid = "prueba_exp_%d" % i
		pj.nombre = "Prueba %d" % i
		for s in ["fuerza", "resistencia", "destreza", "agilidad", "magia"]:
			pj.ability_internal[s] = 450.0
			pj.ability_consolidado[s] = 450.0
		Game.plantilla.append(pj)
	var hogar: Node = get_tree().get_first_node_in_group("home_menu")
	await hogar.abrir()
	hogar._on_tab(hogar.TABS.find("Encargos"))
	hogar.encargos._enc_sub = 1
	hogar.encargos._enc_uids = ["prueba_exp_0", "prueba_exp_1"]
	hogar._rebuild()
	await _frames(4)
	var b: Button = _boton(hogar._root, "Mandarlos")
	_ve("el boton esta y se puede pulsar", b != null and not b.disabled)
	_ve("el boton va callado", b != null and String(b.get_meta(&"sonido_menu", "x")) == "")
	if b != null:
		b.pressed.emit()
	await _frames(4)
	var a: Control = _anim(hogar._root)
	_ve("sale la animacion", a != null)
	_ve("el encargo esta mandado", Game.encargos_grupo.uid_de_encargo("prueba_exp_0") != 0)
	if a != null:
		_ve("van los elegidos", a._gente.size() == VAN)
		_ve("el papel dice el piso y las horas", a._piso == "Piso 1" and a._tiempo == "1 hora")
		Musica.poner("pueblo")
		Sonido.menus.sonados.clear()
		a._hitos.erase(a.MUSICA)   # en la prueba nadie habia puesto la del pueblo: que la apile ahora
		while is_instance_valid(a) and a._t < a.T_NOCHE + 1.5:
			await get_tree().process_frame
		var hay: Array = Array(Sonido.menus.sonados)
		_ve("suenan arrancar, sello y escalera: %s" % [hay], hay.has("encargo_arrancar") and hay.has("encargo_sello") and hay.has("encargo_escalera"))
		_ve("suena su musica", Musica.contexto() == "expedicion")
		var clic := InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = true
		if is_instance_valid(a):
			a._input(clic)
		await _frames(3)
		_ve("un clic la quita y el menu sigue ahi", _anim(hogar._root) == null and hogar._root.visible)
	_ve("y vuelve la del pueblo", Musica.contexto() == "pueblo")
	# RECOGER: el saco suena solo si se ha recogido de verdad
	var id: int = Game.encargos_grupo.uid_de_encargo("prueba_exp_0")
	Game.encargos_grupo.encargo_por_id(id)["estado"] = Encargos.ESTADO_LISTO
	hogar.encargos._enc_sub = 0
	hogar.encargos._enc_sel_id = id
	hogar._rebuild()
	await _frames(4)
	var r: Button = _boton(hogar._root, "Recoger")
	_ve("sale el boton Recoger", r != null)
	Sonido.menus.sonados.clear()
	if r != null:
		r.pressed.emit()
	await _frames(4)
	_ve("recogido, suena solo el saco: %s" % [Sonido.menus.sonados], Array(Sonido.menus.sonados) == ["encargo_recoger"])
	print("RESULTADO: %s" % ("TODO BIEN" if _mal == 0 else "%d MAL" % _mal))
	get_tree().quit(0 if _mal == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ve(que: String, bien: bool) -> void:
	if not bien:
		_mal += 1
	print("%s %s" % ["ok " if bien else "MAL", que])


func _boton(n: Node, txt: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text == txt and not b.is_queued_for_deletion():
			return b
	return null


func _anim(raiz: Node) -> Control:
	for h in raiz.get_children():
		if h.get_script() != null and h.get_script().resource_path.ends_with("anim_expedicion.gd") and not h.is_queued_for_deletion():
			return h
	return null

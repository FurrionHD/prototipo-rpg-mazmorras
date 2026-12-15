# ============================================================
#  prueba_sonidos_menu.gd -- que cada gesto de menu suena a lo suyo, y UNA sola vez (15/12).
#  Con los menus DE VERDAD: la bolsa, la ficha y un modal de la casa.
# ============================================================
extends Node

const Pastillas := preload("res://scripts/ui/scaffold/pastillas_modal.gd")
const Piezas := preload("res://scripts/ui/scaffold/piezas_menu.gd")
var _mal: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_probar.call_deferred()


func _espera(que: String, gesto: Callable, quiero: Array) -> void:
	await get_tree().process_frame
	Sonido.menus.sonados.clear()
	gesto.call()
	await get_tree().process_frame
	await get_tree().process_frame
	var hay: Array = Array(Sonido.menus.sonados)
	var bien: bool = hay == quiero
	if not bien:
		_mal += 1
	print("%s %-34s %s%s" % ["ok " if bien else "MAL", que, hay, "" if bien else "  queria %s" % [quiero]])


func _probar() -> void:
	for c in ["abrir", "cerrar", "pulsar", "pestana", "confirmar", "no", "interruptor", "aviso"]:
		if Sonido.menus._versiones(c).is_empty():
			_mal += 1
			print("MAL sin ficheros: ", c)
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(raiz)
	var b: Button = Piezas.boton(raiz, "Fabricar", Callable())
	await _espera("boton", func(): b.pressed.emit(), ["pulsar"])
	var c := CheckButton.new()
	raiz.add_child(c)
	await _espera("interruptor", func(): c.pressed.emit(), ["interruptor"])
	var t: Button = Piezas.pestana_icono("equis", "Prueba")
	raiz.add_child(t)
	await _espera("pestaña", func(): t.pressed.emit(), ["pestana"])
	var barra := HSlider.new()
	raiz.add_child(barra)
	await _espera("barra movida por el codigo", func(): barra.value = 30, [])
	barra.grab_focus()
	await _espera("barra movida por el jugador", func(): barra.value = 60, ["interruptor"])
	for caso in [["Comprar", true, "confirmar"], ["Cancelar", false, "cerrar"]]:
		var m: Dictionary = Pastillas.modal(raiz, "¿Seguro?")
		var capa: Control = m["capa"]
		var p: Button = Pastillas.pastilla(m["acciones"], caso[0], func(): capa.queue_free(), caso[1])
		await _espera("modal: " + caso[0], func(): p.pressed.emit(), [caso[2]])
	var m2: Dictionary = Pastillas.modal(raiz, "Orden")
	await get_tree().create_timer(0.3).timeout
	await _espera("modal cerrado con Esc", func(): (m2["capa"] as Control).queue_free(), ["cerrar"])
	await _espera("aviso", func(): Sonido.menus.aviso("Durabilidad baja"), ["aviso"])
	await _espera("autoguardado, callado", func(): Sonido.menus.aviso("Partida guardada"), [])
	await _espera("uno propio manda", func(): Sonido.menus.pedir("confirmar"); Sonido.menus.pedir("abrir"), ["confirmar"])
	var equis: Control = Piezas.equis_cerrar(raiz, func(): pass)
	await _espera("la X de cerrar", func():
		for abajo in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = abajo
			equis.gui_input.emit(e), ["cerrar"])
	equis.queue_free()
	var gris: Button = Piezas.boton(raiz, "Apagado", Callable(), false)
	gris.position = Vector2(300, 300)
	await get_tree().process_frame
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = gris.global_position + gris.size * 0.5
	clic.global_position = clic.position
	var mueve := InputEventMouseMotion.new()
	mueve.position = clic.position
	mueve.global_position = clic.position
	get_viewport().push_input(mueve, true)
	await _espera("boton apagado", func(): get_viewport().push_input(clic, true), ["no"])
	var bolsa = load("res://scripts/ui/inventory_menu.gd").new()
	add_child(bolsa)
	await _espera("abrir la bolsa", func(): bolsa._set_open(true), ["abrir"])
	await _espera("cerrar la bolsa", func(): bolsa._cerrar(), ["cerrar"])
	print("TODO BIEN" if _mal == 0 else "FALLOS: %d" % _mal)
	get_tree().quit(1 if _mal > 0 else 0)

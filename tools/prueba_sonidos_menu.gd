# ============================================================
#  prueba_sonidos_menu.gd -- que cada gesto de menu suena a lo suyo, y UNA sola vez (15/12).
#  Con los menus DE VERDAD: la bolsa, la ficha y un modal de la casa.
# ============================================================
extends Node

const Pastillas := preload("res://scripts/ui/scaffold/pastillas_modal.gd")
const Piezas := preload("res://scripts/ui/scaffold/piezas_menu.gd")
const Suena := preload("res://scripts/ui/inventario/sonidos_inv.gd")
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


# Con cosas de verdad: una pocion que se bebe, un arma y dos armaduras.
func _inventario(bolsa: Node) -> void:
	await _espera("tocar un objeto", func(): bolsa._pick(0), ["inv_seleccionar"])
	await _espera("ordenar", func(): bolsa.orden_inv._pulsa_criterio(0), ["inv_ordenar"])
	var pocion := ConsumableData.new()
	pocion.nombre = "Poción de prueba"
	Game.consumables[pocion] = 2
	var pj: PersonajeData = Game.grupo.lider()
	pj.current_hp = 1.0
	await _espera("beber", func(): bolsa.consumibles_mat._on_usar(pocion, pj), ["inv_beber"])
	pj.current_hp = Game.numeros_jugador.player_max_hp(pj)
	await _espera("beber sin falta", func(): bolsa.consumibles_mat._on_usar(pocion, pj), ["no"])
	var plato := ConsumableData.new()
	plato.es_comida = true
	var casco := ArmorData.new()
	casco.tipo = ArmorData.Tipo.PLACAS
	var cuero := ArmorData.new()
	cuero.tipo = ArmorData.Tipo.CUERO
	var arma := WeaponData.new()
	for caso in [["ponerse placas", casco, null, "inv_pesada"], ["ponerse cuero", cuero, casco, "inv_ligera"],
			["quitarse placas", null, casco, "inv_quitar_pesada"], ["quitarse cuero", null, cuero, "inv_quitar"],
			["ponerse un arma", arma, null, "inv_arma"], ["quitarse un arma", null, arma, "inv_quitar"]]:
		await _espera(caso[0], func(): Suena.equipo(caso[1], caso[2]), [caso[3]])


func _probar() -> void:
	for c in ["abrir", "cerrar", "pulsar", "pestana", "confirmar", "no", "interruptor", "aviso", "inv_abrir", "inv_cerrar",
			"inv_seleccionar", "inv_beber", "inv_comer", "inv_leer", "inv_arma", "inv_pesada", "inv_ligera", "inv_quitar",
			"inv_quitar_pesada", "inv_ordenar", "tienda_comprar", "tienda_vender",
			"taller_forjar", "taller_temple", "taller_fundir", "taller_carpintero", "taller_coser", "taller_cocinar",
			"taller_pocion", "taller_runa", "taller_arbol", "taller_mejorar", "taller_mejorar_madera", "taller_mejorar_arco",
			"taller_mejorar_metal", "taller_reparar", "taller_reparar_madera",
			"taller_brillo_legendario", "taller_brillo_mitico", "taller_brillo_pristino", "taller_mazo", "taller_tiron", "taller_cepillo",
			"taller_cae_metal", "taller_cae_madera", "taller_cae_cuero", "taller_cae_cristal", "taller_cae_plato",
			"taller_prep_fundir", "taller_prep_batir", "taller_prep_serrar", "taller_prep_coser", "taller_prep_cocinar", "taller_prep_mezclar",
			"encargo_arrancar", "encargo_sello", "encargo_escalera", "encargo_recoger",
			"casa_guardar", "casa_sacar", "hucha_meter", "hucha_sacar", "equipo_unirse", "equipo_quedarse",
			"altar_onda", "altar_estado", "altar_barra", "altar_barra_sube", "altar_runa"]:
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
	await _espera("abrir la bolsa", func(): bolsa._set_open(true), ["inv_abrir"])
	await _inventario(bolsa)
	await _espera("cerrar la bolsa", func(): bolsa._cerrar(), ["inv_cerrar"])
	var tienda = load("res://scripts/ui/shop_menu.gd").new()
	await _espera("cobrar una venta", func(): tienda.decir("Vendes", true, "tienda_vender"), ["tienda_vender"])
	await _espera("no te llega", func(): tienda.decir("No te llega", false, "tienda_comprar"), ["no"])
	await _espera("un mensaje cualquiera", func(): tienda.decir("Hola"), [])
	tienda.free()
	# LOS TALLERES: cada pieza con lo suyo, y el «no» si falla.
	const Taller = preload("res://scripts/ui/taller/sonidos_taller.gd")
	for caso in [["weapons/espada_larga", "taller_mejorar", "taller_reparar"], ["weapons/arco", "taller_mejorar_arco", "taller_reparar_madera"],
			["weapons/baston", "taller_mejorar_madera", "taller_reparar_madera"], ["weapons/maza_peq", "taller_mejorar_metal", "taller_reparar"],
			["shields/escudo_normal", "taller_mejorar_metal", "taller_reparar"], ["armor/cuero_pecho", "taller_coser", "taller_coser"],
			["armor/placas_pecho", "taller_mejorar_metal", "taller_reparar"]]:
		var pieza: Resource = load("res://resources/%s.tres" % caso[0])
		if Taller.mejorar(pieza) != caso[1] or Taller.reparar(pieza) != caso[2]:
			_mal += 1
			print("MAL %s: %s, %s" % [caso[0], Taller.mejorar(pieza), Taller.reparar(pieza)])
	var taller = load("res://scripts/ui/taller_menu.gd").new()
	await _espera("cocinar", func(): taller.decir("Cocinas", true, "taller_cocinar"), ["taller_cocinar"])
	await _espera("sin material", func(): taller.decir("No te llega", false, "taller_cocinar"), ["no"])
	taller.free()
	# LO QUE SALE: el trabajo, un golpe por pieza al posarse, y el clic que la salta.
	var sale = load("res://scripts/ui/taller/anim_salida.gd")
	var hierro: Resource = MaterialItem.crear(load("res://resources/materials/lingote_hierro.tres"), MaterialItem.Calidad.INTACTO)
	var an: Array = [null]
	await _espera("refinar: primero el trabajo", func(): an[0] = sale.lanzar(raiz, hierro, 3, "", "taller_prep_fundir", "taller_cae_metal"), ["taller_prep_fundir"])
	await _espera("el clic corta el trabajo", func(): an[0]._input(clic), [])
	if an[0]._t < 0.0 or Sonido.menus._voces.any(func(v): return v.playing and v.stream in Sonido.menus._versiones("taller_prep_fundir")):
		_mal += 1
		print("MAL el trabajo sigue sonando tras el clic")
	Sonido.menus.sonados.clear()
	await get_tree().create_timer(1.0).timeout
	if Sonido.menus.sonados.count("taller_cae_metal") != 3 or Sonido.menus.sonados.size() != 3:
		_mal += 1
		print("MAL tres lingotes, tres golpes: ", Sonido.menus.sonados)
	an[0]._input(clic)
	if not an[0].is_queued_for_deletion():
		_mal += 1
		print("MAL el segundo clic no la quita")
	print("TODO BIEN" if _mal == 0 else "FALLOS: %d" % _mal)
	get_tree().quit(1 if _mal > 0 else 0)

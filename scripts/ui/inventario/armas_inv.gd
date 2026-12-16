# ============================================================
# ARMAS Y ARMADURAS y el modal de cantidad
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/inventory_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


const _Soltar = preload("res://scripts/ui/inventario/soltar_inv.gd")   # «Soltar al suelo»

func _init(capa) -> void:
	_menu = capa


const WEAPON_TIPO_LABELS := ["Puños", "Daga", "Espada corta", "Espada larga", "Mandoble",
	"Estoque", "Hacha grande", "Maza pequeña", "Martillo grande", "Bastón"]
const ARMOR_SLOT_LABELS := ["Casco", "Pecho", "Manos", "Pantalones", "Botas"]
var _modal_spin: SpinBox = null     # selector de cantidad del modal
var _pending_modelo: Resource = null # stack que se va a soltar (espera al modal)


# Las tablas viven en MenuScaffold: el cofre del hogar y la tienda enseñan las MISMAS secciones con
# los MISMOS filtros, y tenerlas copiadas en cada pantalla era pedir que se separaran (y se
# separaron: la tienda mezclaba armas y herramientas en un solo monton y no tenia armaduras).
const FILTROS_ARMAS := MenuScaffold.FILTROS_ARMAS
const FILTROS_ARMADURA := MenuScaffold.FILTROS_ARMADURA

# Uno por pestaña y NO uno solo compartido: el filtro que dejaste puesto en armas tiene que seguir
# ahi al volver de armaduras, igual que la subpestaña de Equipo.
var _filtro_armas: int = 0
var _filtro_armadura: int = 0


# Los nombres e iconos de una tabla de filtros, para pasarselos a _subpestanas.
func _campos(tabla: Array, clave: String) -> Array:
	return MenuScaffold._TPiezasMenu.campos(tabla, clave)


# ¿Encaja esta pieza del baul de armas en el filtro elegido?
func _pasa_filtro_arma(item: Resource, f: Dictionary) -> bool:
	return MenuScaffold._TFilasArmas.pasa_filtro_arma(item, f)


func _on_filtro_armas(i: int) -> void:
	_filtro_armas = i
	_menu._sel = 0   # el indice viejo apunta a otra lista: sin esto la ficha enseñaba una pieza al azar
	_menu._rebuild()


func _on_filtro_armadura(i: int) -> void:
	_filtro_armadura = i
	_menu._sel = 0
	_menu._rebuild()


func _build_armas() -> void:
	_filtro_armas = clampi(_filtro_armas, 0, FILTROS_ARMAS.size() - 1)
	_menu._subpestanas(_campos(FILTROS_ARMAS, "nombre"), _campos(FILTROS_ARMAS, "icono"),
		_filtro_armas, _on_filtro_armas)
	if _filtro_armas > 0:
		_menu._titulo_seccion.text = String(FILTROS_ARMAS[_filtro_armas]["nombre"])
	var filtro: Dictionary = FILTROS_ARMAS[_filtro_armas]
	var todas: Array = []
	for w in Game.owned_weapons:
		if _pasa_filtro_arma(w, filtro):
			todas.append({"modelo": w, "cantidad": 1})
	# El embudo y el orden se aplican SOBRE lo que dejo la fila de iconos, no sobre el baul entero:
	# los dos filtros se suman, que es lo que espera cualquiera que ponga los dos.
	_menu._stacks = _menu.filtros_inv._aplicar(todas)
	_menu._contador("%d de %d" % [_menu._stacks.size(), Game.owned_weapons.size()])
	var piezas: Array = []
	for s in _menu._stacks:
		var w: Resource = s["modelo"]
		# La marca de esquina es QUIEN LA LLEVA, no un "[equipada]" a secas: con grupo, la misma
		# espada puede estar puesta en cualquiera de los tuyos (ver _marca_dueno).
		var dueno: PersonajeData = Game.mejora.quien_lleva(w)
		# La banda va VACIA: el +N que llevaba se pinta ahora en su esquina, con el color de su nivel
		# (ver CeldaObjeto), que es donde se lee sin tener que buscarlo.
		piezas.append(_menu._pieza(w, "", _nombre_equipo(w).replace("\n", " "),
			"" if dueno == null else dueno.nombre))
	_menu._grid_detail(piezas, _preview_arma)


func _nombre_equipo(item: Resource) -> String:
	if item is WeaponData:
		return (item as WeaponData).nombre + Game.escaparate.item_plus(item)
	if item is ShieldData:
		return (item as ShieldData).nombre + Game.escaparate.item_plus(item) + "\n(escudo)"
	if item is WandData:
		return (item as WandData).nombre + Game.escaparate.item_plus(item) + "\n(varita)"
	return "?"


# "Lo lleva Fulano", o "" si no lo lleva nadie. Con grupo, un [equipada] a secas no vale: la misma
# espada puede estar puesta en cualquiera de los tuyos, y mirando solo al lider (que es lo que se
# hacia) la de un compañero salia como si estuviera en el baul, suelta.
func _marca_dueno(item: Resource) -> String:
	var dueno: PersonajeData = Game.mejora.quien_lleva(item)
	return "" if dueno == null else "   [la lleva %s]" % dueno.nombre


func _preview_arma(vb: VBoxContainer) -> void:
	var item: Resource = _menu._stacks[_menu._sel]["modelo"]
	var equipada: String = _marca_dueno(item)
	if item is WeaponData:
		var w := item as WeaponData
		_menu._titulo_rareza(vb, w, equipada)
		_menu._banner(vb, w, 0, WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)])
		# Ficha COMPARTIDA (MenuScaffold._TFilasArmas.filas_arma): las mismas stats resueltas que ve la tienda
		# y el menu de personaje, con el tier/rareza/mejoras REALES de esta pieza (antes se
		# enseñaban los valores base a secas, ignorando las mejoras y sin la evasion).
		var meta: Dictionary = Game.desgaste.meta_de(w)
		# La DURABILIDAD de ESTA arma entra en la cuenta: aqui se mira una pieza concreta del baul,
		# no un modelo de catalogo, y decir "20 de ataque" con la fila de abajo marcando un 60% de
		# desgaste es contar dos cosas que no casan (el combate ya le aplica el ×0.90).
		for fila in MenuScaffold._TFilasArmas.filas_arma(w, int(meta["tier"]), int(meta["rareza"]),
				meta["mejoras"], null, Game.desgaste.durabilidad_item(w)):
			_menu._row(vb, fila[0], fila[1])
		_menu._row(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(w), Game.desgaste.durabilidad_color(w))
		MenuScaffold._TRunasSets.bloque_runas(vb, w)   # set (con sus piezas) y sub-stats de las runas
	elif item is ShieldData:
		var s := item as ShieldData
		_menu._titulo_rareza(vb, s, equipada)
		_menu._banner(vb, s, 0, "Escudo")
		# Ficha COMPARTIDA, igual que el arma de arriba: antes se pintaba el .tres crudo y un T3
		# pristino enseñaba (y rendia) exactamente lo mismo que uno comun.
		var meta_s: Dictionary = Game.desgaste.meta_de(s)
		for fila in MenuScaffold._TFilasDefensa.filas_escudo(s, int(meta_s["tier"]), int(meta_s["rareza"]), meta_s["mejoras"]):
			_menu._row(vb, fila[0], fila[1])
		_menu._row(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(s), Game.desgaste.durabilidad_color(s))
		MenuScaffold._TRunasSets.bloque_runas(vb, s)
	elif item is WandData:
		var wd := item as WandData
		_menu._titulo_rareza(vb, wd, equipada)
		_menu._banner(vb, wd, 0, "Varita")
		# Por su math (Upgrades.magic_mods) con el tier/rareza/mejoras REALES de esta varita, como
		# el baston y el resto de equipo: antes se pintaba el .tres crudo (una varita T3 pristina
		# amplificaba y regeneraba lo mismo que una comun).
		var meta_w: Dictionary = Game.desgaste.meta_de(wd)
		var mg: Dictionary = Upgrades.magic_mods(wd.magic_amp, Game.desgaste.tier_mult(int(meta_w["tier"])),
			int(meta_w["rareza"]), meta_w["mejoras"])
		_menu._row(vb, "Amplificación mágica", "×%.2f" % float(mg["magic_amp"]))
		_menu._row(vb, "Regeneración de maná", "%.2f/turno" % (wd.mp_regen_turno * float(mg["regen_mult"])))
		_menu._row(vb, "Velocidad de recitado", "×%.2f" % (wd.cast_vel_mult + float(mg["cast_vel_add"])))
		if float(mg["mana_reduccion"]) > 0.0:
			_menu._row(vb, "Coste de maná", "-%.0f%%" % (float(mg["mana_reduccion"]) * 100.0))
		for fila in MenuScaffold._TFilasArmas.filas_critico_magico(mg, wd.crit_bonus):
			_menu._row(vb, fila[0], fila[1])
		_menu._row(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(wd), Game.desgaste.durabilidad_color(wd))
		MenuScaffold._TRunasSets.bloque_runas(vb, wd)
	_Soltar.pie(_menu, vb, item)


# ============================================================
#  Pestaña ARMADURAS (baul)
# ============================================================

func _build_armaduras() -> void:
	_filtro_armadura = clampi(_filtro_armadura, 0, FILTROS_ARMADURA.size() - 1)
	_menu._subpestanas(_campos(FILTROS_ARMADURA, "nombre"), _campos(FILTROS_ARMADURA, "icono"),
		_filtro_armadura, _on_filtro_armadura)
	if _filtro_armadura > 0:
		_menu._titulo_seccion.text = String(FILTROS_ARMADURA[_filtro_armadura]["nombre"])
	var slot: int = int(FILTROS_ARMADURA[_filtro_armadura]["slot"])
	var todas_a: Array = []
	for p in Game.owned_armor:
		if slot < 0 or int((p as ArmorData).slot) == slot:
			todas_a.append({"modelo": p, "cantidad": 1})
	_menu._stacks = _menu.filtros_inv._aplicar(todas_a)
	_menu._contador("%d de %d" % [_menu._stacks.size(), Game.owned_armor.size()])
	var piezas: Array = []
	for s in _menu._stacks:
		var a: ArmorData = s["modelo"]
		var dueno_a: PersonajeData = Game.mejora.quien_lleva(a)
		piezas.append(_menu._pieza(a, ARMOR_SLOT_LABELS[clampi(int(a.slot), 0, 4)],
			"%s%s" % [a.nombre, Game.escaparate.item_plus(a)],
			"" if dueno_a == null else dueno_a.nombre))
	_menu._grid_detail(piezas, _preview_armadura)


func _preview_armadura(vb: VBoxContainer) -> void:
	var a: ArmorData = _menu._stacks[_menu._sel]["modelo"]
	_menu._titulo_rareza(vb, a, _marca_dueno(a))
	_menu._banner(vb, a, 0, ARMOR_SLOT_LABELS[clampi(int(a.slot), 0, 4)])
	_menu._row(vb, "Ranura", ARMOR_SLOT_LABELS[clampi(int(a.slot), 0, 4)])
	_menu._row(vb, "Tipo", Mod._TFiltrosInv.ARMOR_TIPO_LABELS[clampi(int(a.tipo), 0, Mod._TFiltrosInv.ARMOR_TIPO_LABELS.size() - 1)])
	_menu._row(vb, "Defensa física base", "%.2f" % (a.defensa_base * a.motion_def))
	_menu._row(vb, "Reducción de daño", "%.0f%%" % (a.reduccion * 100.0))
	_menu._row(vb, "Velocidad", "×%.2f" % a.velocidad_mult)
	_menu._row(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(a), Game.desgaste.durabilidad_color(a))
	MenuScaffold._TRunasSets.bloque_runas(vb, a)
	_Soltar.pie(_menu, vb, a)


# ============================================================
#  Modal de CANTIDAD (para soltar varias unidades de un stack)
# ============================================================

func _abrir_modal_cantidad(maximo: int) -> void:
	_cerrar_modal()
	# Por el MISMO armazon que orden y filtros (MenuScaffold._TPastillasModal.modal). Antes se montaba su propia caja
	# a mano, con otro borde y otras esquinas, asi que en la misma pantalla habia dos clases de
	# modal segun el boton que pulsaras.
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "¿Cuántas sueltas?", 420.0, _cerrar_modal)
	_menu._modal = m["capa"]
	var vb: VBoxContainer = m["cuerpo"]

	var l := Label.new()
	l.text = "Tienes %d." % maximo
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", MenuScaffold.GRIS)
	vb.add_child(l)

	_modal_spin = SpinBox.new()
	_modal_spin.min_value = 1
	_modal_spin.max_value = maximo
	_modal_spin.step = 1
	_modal_spin.value = 1
	vb.add_child(_modal_spin)
	# ENTER confirma, sin tener que ir a buscar el boton con el raton. Y el foco entra ya en la
	# caja: se abre el modal, se teclea el numero y se pulsa Enter.
	_modal_spin.get_line_edit().text_submitted.connect(func(_t): _modal_aceptar())
	_modal_spin.get_line_edit().call_deferred("grab_focus")

	var acciones: HBoxContainer = m["acciones"]
	MenuScaffold._TPastillasModal.pastilla(acciones, "Cancelar", _cancelar_modal, false)
	# El caso mas comun -y el que mas cansa de uno en uno- es vaciar el monton entero.
	MenuScaffold._TPastillasModal.pastilla(acciones, "Todo (%d)" % maximo, func():
		_cerrar_modal()
		_menu.bolsa_equipo._confirmar_soltar(maximo), false)
	MenuScaffold._TPastillasModal.pastilla(acciones, "Soltar", _modal_aceptar)


# OJO CON EL SpinBox: lo que TECLEAS no llega a .value hasta que se confirma el texto (Enter o
# perder el foco), y pulsar el boton con el raton no lo confirmaba. O sea que escribias 10, dabas a
# "Soltar" y se soltaba UNA: .value seguia siendo el 1 de partida. apply() vuelca el texto de la
# caja al valor, y por eso va ANTES de leerlo. Medido con dev_soltar.gd (16/08/2026).
func _modal_aceptar() -> void:
	var cant: int = 1
	if _modal_spin != null:
		_modal_spin.apply()
		cant = int(_modal_spin.value)
	_cerrar_modal()
	_menu.bolsa_equipo._confirmar_soltar(cant)


func _cancelar_modal() -> void:
	_pending_modelo = null
	_cerrar_modal()


func _cerrar_modal() -> void:
	if _menu._modal != null:
		_menu._modal.queue_free()
		_menu._modal = null
	_modal_spin = null

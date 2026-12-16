# ============================================================
# BOLSA, EQUIPO, MOCHILA Y HERRAMIENTAS: construir y previsualizar, soltar, farolillo y carbon
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted
const _Suena := preload("res://scripts/ui/inventario/sonidos_inv.gd")


var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


const _Soltar = preload("res://scripts/ui/inventario/soltar_inv.gd")   # «Soltar al suelo»

func _init(capa) -> void:
	_menu = capa


# ============================================================
#  Pestaña BOLSA
# ============================================================

func _build_bolsa() -> void:
	# El PESO va arriba, con el dinero: es el estado de la bolsa, no de ningun objeto, y ahi esta
	# siempre a la vista en vez de comerse una linea de la pantalla.
	# Sin la palabra "SOBRECARGADO": los propios numeros ya lo dicen (el de la izquierda pasa al de
	# la derecha) y ademas se pinta en rojo. La palabra doblaba el ancho del contador.
	_menu._contador("Peso  %d / %d" % [roundi(Game.ficha.peso_actual()), roundi(Game.ficha.capacidad_carga())],
		Game.ficha.esta_sobrecargado())

	var items: Array = Game.cristales.montones() + Game.bolsa.montones()
	_menu._stacks = _menu.filtros_inv._aplicar(_menu._agrupar(items))
	_menu._grid_detail(_menu._piezas_stacks(_menu._stacks), _preview_bolsa)


func _preview_bolsa(vb: VBoxContainer) -> void:
	var s: Dictionary = _menu._stacks[_menu._sel]
	var modelo: Resource = s["modelo"]
	var n: int = int(s["cantidad"])
	_menu._titulo_material(vb, modelo, _menu._nombre_item(modelo).replace("\n", " "))
	_menu._banner(vb, modelo, n, "Cristal" if modelo is Cristal else "Material")
	_menu._row(vb, "Cantidad", str(n))
	if modelo is Cristal:
		var c := modelo as Cristal
		_menu._row(vb, "Categoría", str(c.categoria))
		_menu._row(vb, "Calidad", c.calidad_texto())
		_menu._row(vb, "Valor estimado", "%d  (total %d)" % [c.valor_estimado(), c.valor_estimado() * n])
		_menu._row(vb, "Peso", "%s  (total %s)" % [MaterialData.texto_peso(c.peso()), MaterialData.texto_peso(c.peso() * n)])
	elif modelo is MaterialItem:
		var m := modelo as MaterialItem
		if m.data != null:
			_menu._row(vb, "Material", m.data.resumen())
		if m.calidad_texto() != "":
			_menu._row(vb, "Calidad", m.calidad_texto())
		_menu._row(vb, "Valor estimado", "%d  (total %d)" % [m.valor_estimado(), m.valor_estimado() * n])
		_menu._row(vb, "Peso", "%s  (total %s)" % [MaterialData.texto_peso(m.peso()), MaterialData.texto_peso(m.peso() * n)])
		if m.data != null and m.data.descripcion != "":
			_menu._note(vb, m.data.descripcion)
		preload("res://scripts/ui/inventario/botin_inv.gd").poner(vb, m, _menu)   # (6d) el saco de las ruinas

	var pie: VBoxContainer = MenuScaffold.pie(vb)
	MenuScaffold._TPastillasModal.pastilla(pie, "Soltar al suelo", _on_soltar, false)
	_menu._note(pie, "Lo que sueltes queda en el suelo a tus pies; puedes recogerlo otra vez con [F].")


func _on_soltar() -> void:
	var s: Dictionary = _menu._stacks[_menu._sel]
	var n: int = int(s["cantidad"])
	_menu.armas_inv._pending_modelo = s["modelo"]
	if n <= 1:
		_confirmar_soltar(1)   # una sola unidad: sin modal
	else:
		_menu.armas_inv._abrir_modal_cantidad(n)


func _confirmar_soltar(cant: int) -> void:
	if _menu.armas_inv._pending_modelo != null:
		var que: Resource = _menu.armas_inv._pending_modelo
		_menu.armas_inv._pending_modelo = null
		await Game.al_suelo.soltar_por_sala(que, cant)   # (04/12) lo suelta la sala
		if not is_instance_valid(_menu) or not _menu.is_inside_tree():
			return
	_menu._rebuild()


# ============================================================
#  Pestaña MOCHILA
#  La mochila es del EQUIPO, no de un personaje: la bolsa que llena tambien es una sola. Por eso
#  vive aqui, al lado del peso que modifica, y no en la ficha de nadie (estaba en la pestaña
#  Armadura del menu [C], entre cinco slots que si son personales, y eso hacia pensar que cada uno
#  llevaba la suya y que el peso se contaba por cabeza).
# ============================================================

# La pestaña EQUIPO. Tiene DOS subpestañas (mochila y herramientas) en vez de dos pestañas propias
# porque _rebuild() despacha por INDICE contra TABS: meter una pestaña nueva en medio desordena el
# match entero. Y ademas las dos cosas son lo mismo conceptualmente — equipo del GRUPO que no es de
# combate: no lo lleva un personaje, no pesa y no entra en el loadout.
# El FAROLILLO tiene hueco propio y no va con las otras cuatro herramientas: no comparte NADA con
# ellas -- no tiene minijuego, no ahorra golpes, y ademas gasta un consumible. Su pantalla enseña
# el farolillo Y el carbon juntos, porque son una sola cosa: la luz.
const SUBS_EQUIPO := ["Mochila", "Herramientas", "Farolillo"]
# Sus iconos, en el mismo orden (ver TAB_ICONOS para el porque de que vayan sin texto).
const SUBS_EQUIPO_ICONOS := ["mochila", "pico", "farol"]

func _build_equipo() -> void:
	_menu._subpestanas(SUBS_EQUIPO, SUBS_EQUIPO_ICONOS, _menu.orden_inv._sub_equipo, _on_sub_equipo)
	_menu._titulo_seccion.text = SUBS_EQUIPO[clampi(_menu.orden_inv._sub_equipo, 0, SUBS_EQUIPO.size() - 1)]
	match _menu.orden_inv._sub_equipo:
		0: _build_mochila()
		2: _build_farolillo()
		_: _build_herramientas()


func _on_sub_equipo(i: int) -> void:
	_menu.orden_inv._sub_equipo = i
	_menu._sel = 0
	_menu._rebuild()


func _build_mochila() -> void:
	_menu._contador("Peso  %d / %d" % [roundi(Game.ficha.peso_actual()), roundi(Game.ficha.capacidad_carga())])

	_menu._stacks = []
	for mo in Game.owned_mochilas:
		_menu._stacks.append({"modelo": mo, "cantidad": 1})
	var piezas: Array = []
	for s in _menu._stacks:
		var mo: BackpackData = s["modelo"]
		piezas.append(_menu._pieza(mo, "", Game.escaparate.item_display_name(mo),
			"PUESTA" if mo == Game.mochila_equipo else ""))
	_menu._grid_detail(piezas, _preview_mochila)


# Ficha de una MOCHILA: lo unico que hace es subir la carga, asi que se enseña lo que SUMA y lo que
# llevarias con ella puesta (la Fuerza del grupo multiplica el conjunto, asi que el numero final no
# es una suma a pelo).
func _preview_mochila(vb: VBoxContainer) -> void:
	var m: BackpackData = _menu._stacks[_menu._sel]["modelo"]
	var puesta: bool = m == Game.mochila_equipo
	var meta: Dictionary = Game.desgaste.meta_de(m)
	_menu._titulo_rareza(vb, m, "   [puesta]" if puesta else "")
	_menu._banner(vb, m, 0, "Mochila del equipo")
	_menu._row(vb, "Capacidad", "+%.0f de carga" % Game.ficha.capacidad_mochila(m))
	_menu._row(vb, "Carga máxima con esta", "%.0f  (ahora: %.0f)" % [
		Game.ficha.capacidad_con_mochila(m), Game.ficha.capacidad_carga()])
	if m.descripcion != "":
		_menu._note(vb, m.descripcion)

	var pie: VBoxContainer = MenuScaffold.pie(vb)
	_Suena.callar(MenuScaffold._TPastillasModal.pastilla(pie, "Quitar" if puesta else "Equipar", func():
		await Net.ficha.hacer("ficha.equipar_mochila", [null if puesta else m])   # (04/12) lo hace la sala
		_Suena.equipo(null if puesta else m, m)
		if not is_instance_valid(_menu) or not _menu.is_inside_tree():
			return
		_menu._rebuild(), not puesta, Game.en_pueblo()))
	_Soltar.pie(_menu, vb, m)
	if not Game.en_pueblo():
		_menu._note(pie, "El equipo solo se puede cambiar en el pueblo.")
	if puesta:
		_menu._note(pie, "Al quitarla os quedáis con el zurrón de serie (%d de carga)." % roundi(Game.ficha.base_capacity))


# --- HERRAMIENTAS: pico, hoz, hacha y caña. Del grupo, como la mochila. ---
func _build_herramientas() -> void:
	# La lista de "que llevas puesto de cada tipo" ya no hace falta escrita: la rejilla marca las
	# puestas con su etiqueta de esquina, que es el mismo dato en el sitio donde se actua sobre el.
	# La CAÑA es la unica que puede faltar del todo (sin caña forjada no se pesca, no hay una de
	# serie a la que volver), asi que ESO si se avisa, porque no se deduce mirando la rejilla.
	if Game.utiles.herramienta_de_tipo(int(ToolData.Tipo.CANA)) == null:
		_menu._contador("Sin caña", true)

	_menu._stacks = []
	for t in Game.owned_tools:
		# Los farolillos tienen su propia pestaña: aqui estorbarian y su ficha no habla de nada de
		# lo que esta pantalla promete (afinidad y golpes ahorrados).
		if (t as ToolData).es_lampara():
			continue
		_menu._stacks.append({"modelo": t, "cantidad": 1})
	if _menu._stacks.is_empty():
		_menu._note(_menu._content, "Todavía no has forjado ninguna. Se hacen en la herrería, con metal y un tablón; "
			+ "el metal veteado o profundo da mejores herramientas que el cobre en bruto.")
		return
	var piezas: Array = []
	for s in _menu._stacks:
		var t: ToolData = s["modelo"]
		piezas.append(_menu._pieza(t, t.tipo_texto(), Game.escaparate.item_display_name(t),
			"PUESTA" if Game.utiles.herramienta_equipada(t) else ""))
	_menu._grid_detail(piezas, _preview_herramienta)


# --- FAROLILLO: la luz y su combustible, juntos ---
func _build_farolillo() -> void:
	# LA LUZ TOTAL arriba, con el dinero: es el numero que decide si bajas otro piso o te vuelves, y
	# no es de ningun objeto -- suma la llama que arde ahora y todos los trozos que llevas. El
	# alcance y la llama de UN farolillo si son suyos, y por eso viven en su ficha.
	if Game.equipped_lampara == null:
		_menu._contador("Sin farolillo", true)
	else:
		var luz: float = Game.utiles.luz_total_restante()
		_menu._contador("Luz  %s" % _mmss(luz), luz <= 0.0)

	# EL CARBON, EN LA REJILLA junto a los farolillos y no en una linea de texto del cabecero. Dos
	# motivos: la linea AGRUPABA SOLO POR MATERIAL y cogia un trozo cualquiera de muestra para dar los
	# minutos, asi que con calidades mezcladas mentia en dos de cada tres (un vegetal Intacto dura un
	# tercio mas que uno Normal); y ademas asi se puede SELECCIONAR uno y soltarlo para pasarselo a un
	# companero, que antes no habia forma.
	#
	# Va aqui y no en la bolsa a proposito: no pesa y no se mezcla con el material de oficio al
	# guardar en casa (ver Game.carbon).
	_menu._stacks = []
	for t in Game.owned_tools:
		if (t as ToolData).es_lampara():
			_menu._stacks.append({"modelo": t, "cantidad": 1})
	var carbones: Array = _menu._agrupar(Game.carbonera.montones())   # por material Y calidad (ver _clave_item)
	_menu._stacks.append_array(carbones)
	if _menu._stacks.is_empty():
		_menu._note(_menu._content, "No tienes ningún farolillo. Se forjan en la herrería, en Herramientas, "
			+ "con metal y unas hebillas.")
		return
	var piezas: Array = []
	for s in _menu._stacks:
		var modelo: Resource = s["modelo"]
		if modelo is ToolData:
			piezas.append(_menu._pieza(modelo, "", Game.escaparate.item_display_name(modelo),
				"PUESTO" if Game.utiles.herramienta_equipada(modelo) else ""))
		else:
			# El CARBON lleva en la banda lo que dura UNO, que es el numero con el que se comparan
			# entre si; la cantidad se va al tooltip. Al reves (la cantidad en la banda) la rejilla
			# diria cuanto tienes pero no cual es mejor, que es a lo que se viene aqui.
			var m := modelo as MaterialItem
			piezas.append(_menu._pieza(m, _mmss(Lampara.duracion(m)),
				"%s  ×%d  (%s · %s cada uno)" % [m.data.nombre, int(s["cantidad"]),
					m.calidad_texto(), _mmss(Lampara.duracion(m))]))
	_menu._grid_detail(piezas, _preview_farolillo)


# Segundos como "m:ss". Los escalones del carbon son de 30 s (2:00, 2:30, 3:00...), asi que
# redondeando a minutos -que es lo que se hacia- tres carbones distintos salian con el mismo numero.
func _mmss(seg: float) -> String:
	var s: int = int(round(maxf(seg, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


# La rejilla del farolillo lleva DOS clases de cosa (lamparas y trozos de carbon), asi que la ficha
# se reparte aqui en vez de tener dos rejillas separadas por una linea.
func _preview_farolillo(vb: VBoxContainer) -> void:
	if _menu._stacks[_menu._sel]["modelo"] is ToolData:
		_preview_herramienta(vb)
	else:
		_preview_carbon(vb)


func _preview_carbon(vb: VBoxContainer) -> void:
	var s: Dictionary = _menu._stacks[_menu._sel]
	var m: MaterialItem = s["modelo"]
	var n: int = int(s["cantidad"])
	_menu._titulo_material(vb, m, m.data.nombre)
	_menu._banner(vb, m, n, "Combustible")
	_menu._row(vb, "Cantidad", str(n))
	_menu._row(vb, "Calidad", m.calidad_texto())
	# Los DOS numeros: lo que dura uno y lo que dan todos juntos. El de arriba es el que compara
	# carbones entre si; el de abajo, el que te dice cuanto aguantas con este monton.
	_menu._row(vb, "Llama", "%s cada uno" % _mmss(Lampara.duracion(m)))
	_menu._row(vb, "En total", _mmss(Lampara.duracion(m) * float(n)))
	if m.data != null and m.data.descripcion != "":
		_menu._note(vb, m.data.descripcion)
	var pie: VBoxContainer = MenuScaffold.pie(vb)
	MenuScaffold._TPastillasModal.pastilla(pie, "Soltar al suelo", _on_soltar, false)
	_menu._note(pie, "Lo que sueltes queda en el suelo a tus pies: es la forma de pasarle carbón a un "
		+ "compañero. Se recoge otra vez con [F].")


func _preview_herramienta(vb: VBoxContainer) -> void:
	var t: ToolData = _menu._stacks[_menu._sel]["modelo"]
	var puesta: bool = Game.utiles.herramienta_equipada(t)
	_menu._titulo_rareza(vb, t, "   [puesta]" if puesta else "")
	_menu._banner(vb, t, 0, t.tipo_texto())
	# Las filas salen de MenuScaffold, que las deriva de la MISMA math que usa el minijuego: lo que
	# lees aqui es exactamente lo que vas a jugar.
	for fila in MenuScaffold._TFilasArmas.filas_herramienta(t):
		_menu._row(vb, fila[0], fila[1])
	if t.descripcion != "":
		_menu._note(vb, t.descripcion)

	var pie: VBoxContainer = MenuScaffold.pie(vb)
	_Suena.callar(MenuScaffold._TPastillasModal.pastilla(pie, "Quitar" if puesta else "Equipar", func():
		if puesta:
			await Net.ficha.hacer("utiles.desequipar_herramienta", [int(t.tipo)])
		else:
			await Net.ficha.hacer("utiles.equipar_herramienta", [t])
		_Suena.equipo(null if puesta else t, t)
		if not is_instance_valid(_menu) or not _menu.is_inside_tree():
			return
		_menu._rebuild(), not puesta, Game.en_pueblo()))
	_Soltar.pie(_menu, vb, t)
	if not Game.en_pueblo():
		_menu._note(pie, "El equipo solo se puede cambiar en el pueblo.")
	if puesta:
		if t.es_cana():
			_menu._note(pie, "Sin caña no puedes pescar: no hay una de serie a la que volver.")
		else:
			_menu._note(pie, "Al quitar%s vuelves a %s de serie, que no ayuda en nada."
				% ["la" if t.es_femenina() else "lo", t.con_articulo()])

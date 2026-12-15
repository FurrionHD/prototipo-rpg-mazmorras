# ============================================================
#  herreria_deshacer.gd  --  DESHACER una pieza (equipo -> material). Ver forge_menu.gd.
#
#  A la fragua otra vez: recuperas la MITAD de lo que costo hacerla, nucleos incluidos, como material
#  NORMAL. No se llama "Fundir" porque esa ya es la primera pestaña (mineral -> lingote).
#
#  La rejilla es tu equipo SIN lo que llevas puesto (no vas a fundir lo que llevas encima) y con las
#  mochilas y las herramientas; el filtro por ranura es el de Mejorar. La ficha dice lo que pierdes y
#  lo que recuperas, en celdas.
# ============================================================
extends RefCounted

const SonidosTaller = preload("res://scripts/ui/taller/sonidos_taller.gd")

const HerreriaMejorar = preload("res://scripts/ui/herreria/herreria_mejorar.gd")
const LADO_CELDA_DEVUELVE := 64.0

var t = null   # el armazon (forge_menu.gd)
var _filtro: int = 0


func _init(armazon) -> void:
	t = armazon


func build() -> void:
	var items: Array = HerreriaMejorar.piezas_del_baul(t, true, _filtro, _on_filtro)
	t.stacks = items
	t.grid_detail(HerreriaMejorar.celdas(items, false), _ficha,
		"No tienes nada de esto en el baúl. Lo que llevas puesto no sale aquí: quítatelo primero [C].")


func _on_filtro(i: int) -> void:
	if i == _filtro:
		return
	_filtro = i
	t.cambiar_pantalla()


func _ficha(vb: VBoxContainer) -> void:
	var item: Resource = t.stacks[t.sel]
	MenuScaffold.titulo_item(vb, Game.escaparate.item_display_name(item), Game.escaparate.color_rareza_de(item),
		Game.escaparate.intensidad_rareza_de(item))
	MenuScaffold._TPastillasModal.banner_item(vb, item, "", "En el baúl")
	vb.add_child(HSeparator.new())
	# LO QUE PIERDES. Una mochila o una herramienta no se mejoran ni se desgastan: de ellas importa lo
	# que cargan o lo que te ahorran.
	if item is BackpackData:
		t.row(vb, "Capacidad", "+%.0f de carga" % Game.ficha.capacidad_mochila(item as BackpackData))
	elif item is ToolData:
		t.row(vb, "Aporta", MenuScaffold._TFilasArmas.texto_efecto_herramienta(item as ToolData, Game.utiles.tool_mods(item as ToolData)))
	else:
		t.row(vb, "Mejoras", "+%d" % Game.mejora.mejoras_actuales(item))
		t.row(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(item), Game.desgaste.durabilidad_color(item))
		MenuScaffold._TRunasSets.bloque_runas(vb, item)
		# Fundirla se lleva sus runas por delante: que se sepa ANTES de pulsar.
		if not Runas.runas_de(item).is_empty():
			MenuScaffold._TRunasSets._linea_color(vb, "⚠ Al fundirla pierdes su set y los atributos secundarios de sus runas (las runas no vuelven).",
				Color(0.95, 0.55, 0.45), 12)

	var d: Dictionary = Game.mejora.fundir_devuelve(item)
	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "RECUPERAS", 13)
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 8)
	fila.add_theme_constant_override("v_separation", 8)
	vb.add_child(fila)
	var algo: bool = false
	for m in (d["materiales"] as Array):
		MenuScaffold._TPastillasModal.celda_suelta(fila, MaterialItem.crear(m["material"] as MaterialData, MaterialItem.Calidad.NORMAL),
			LADO_CELDA_DEVUELVE, "%d unidades" % int(m["uds"]))
		algo = true
	var nucleos: Dictionary = d["nucleos"]
	for n in nucleos:
		MenuScaffold._TPastillasModal.celda_suelta(fila, n as MaterialData, LADO_CELDA_DEVUELVE, "x%d" % int(nucleos[n]))
		algo = true
	if not algo:
		t.note(vb, "De esta no sale nada aprovechable.")
	t.note(vb, "Vuelve como material de calidad normal: es chatarra reaprovechable, no material de primera. Y solo la mitad: la otra mitad se queda en el suelo de la fragua.")

	var pie: VBoxContainer = t.acciones()
	pie.add_child(HSeparator.new())
	MenuScaffold._TPastillasModal.pastilla(pie, "Deshacer", func() -> void: _deshacer(item), true, Game.mejora.puede_fundir(item)).set_meta(&"sonido_menu", "")


func _deshacer(item: Resource) -> void:
	var nombre: String = Game.escaparate.item_display_name(item)
	var suena: String = SonidosTaller.deshacer(item)
	var ok: bool = await Net.ficha.hacer("mejora.fundir_item", [item])   # (04/12) lo hace la sala
	if not is_instance_valid(t) or not t.is_inside_tree():   # se cerro mientras contestaba la sala: ya esta hecho
		return
	if ok:
		t.sel = 0   # la pieza ya no existe
		t.decir("Deshaces %s. El material está en tu baúl." % nombre, true, suena)
	else:
		t.decir(Net.ficha.motivo() if Net.ficha.motivo() != "" else "Esa pieza no se puede deshacer.", false)
	t.rebuild()

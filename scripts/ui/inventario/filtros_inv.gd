# ============================================================
# LOS FILTROS: grupos, opciones, filtrar, limpiar, la barra del pie y sus modales
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted


var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


const ARMOR_TIPO_LABELS := ["Cuero", "Hierro", "Hierro completo", "Placas", "Tela"]
var _filtros: Dictionary = {}
var _boton_orden: Button = null
var _boton_embudo: Button = null


# --- FILTROS -----------------------------------------------------------

# Los grupos de filtro de la pestaña actual: [{titulo, clave, opciones: [{nombre, valor}]}].
# Vacio = esta pestaña no lleva embudo.
func _grupos_filtro() -> Array:
	match _menu.orden_inv._clave_pestana():
		"bolsa":
			return [
				{"titulo": "Clase", "clave": "clase", "opciones": [
					{"nombre": "Cristales", "valor": 0}, {"nombre": "Materiales", "valor": 1}]},
				{"titulo": "Rango", "clave": "rango", "opciones": _ops_rango()},
				{"titulo": "Calidad", "clave": "calidad", "opciones": _ops_calidad()},
			]
		"materiales":
			return [
				{"titulo": "Tipo", "clave": "tipo_material", "opciones": _ops_tipo_material()},
				{"titulo": "Rango", "clave": "rango", "opciones": _ops_rango()},
				{"titulo": "Calidad", "clave": "calidad", "opciones": _ops_calidad()},
			]
		"consumibles":
			return [{"titulo": "Clase", "clave": "clase_consumible", "opciones": [
				{"nombre": "Poción de vida", "valor": 0}, {"nombre": "Poción de maná", "valor": 1},
				{"nombre": "Grimorio", "valor": 2}, {"nombre": "Plato de cocina", "valor": 3},
				{"nombre": "Cebo de pesca", "valor": 4}, {"nombre": "Otros", "valor": 5}]}]
		"armas":
			return [
				{"titulo": "Rareza", "clave": "rareza", "opciones": _ops_rareza()},
				{"titulo": "Tier", "clave": "tier", "opciones": _ops_tier()},
				{"titulo": "Estado", "clave": "estado", "opciones": _ops_estado()},
			]
		"armaduras":
			return [
				{"titulo": "Material", "clave": "material", "opciones": _ops_material_armadura()},
				{"titulo": "Rareza", "clave": "rareza", "opciones": _ops_rareza()},
				{"titulo": "Tier", "clave": "tier", "opciones": _ops_tier()},
				{"titulo": "Estado", "clave": "estado", "opciones": _ops_estado()},
			]
	return []


func _ops_rareza() -> Array:
	var out: Array = []
	for r in Upgrades.RAREZA_NOMBRE.size():
		out.append({"nombre": Upgrades.RAREZA_NOMBRE[r], "valor": r})
	return out


func _ops_tier() -> Array:
	return [{"nombre": "T1", "valor": 1}, {"nombre": "T2", "valor": 2}, {"nombre": "T3", "valor": 3}]


func _ops_estado() -> Array:
	return [{"nombre": "La lleva alguien", "valor": 0}, {"nombre": "En el baúl", "valor": 1},
		{"nombre": "Rota o casi", "valor": 2}]


func _ops_material_armadura() -> Array:
	var out: Array = []
	for i in ARMOR_TIPO_LABELS.size():
		out.append({"nombre": ARMOR_TIPO_LABELS[i], "valor": i})
	return out


func _ops_rango() -> Array:
	var out: Array = []
	for r in 5:
		out.append({"nombre": Upgrades.RAREZA_NOMBRE[r], "valor": r})
	return out


func _ops_calidad() -> Array:
	return [{"nombre": "Puro", "valor": int(MaterialItem.Calidad.PURO)},
		{"nombre": "Intacto", "valor": int(MaterialItem.Calidad.INTACTO)},
		{"nombre": "Normal", "valor": int(MaterialItem.Calidad.NORMAL)},
		{"nombre": "Dañado", "valor": int(MaterialItem.Calidad.DANADO)}]


const TIPO_MATERIAL_NOMBRE := ["Babas", "Plantas", "Minerales", "Cueros", "Núcleos", "Lingotes",
	"Maderas", "Tablones", "Carnes", "Pescados", "Despensa", "Combustible"]

func _ops_tipo_material() -> Array:
	var out: Array = []
	for i in TIPO_MATERIAL_NOMBRE.size():
		out.append({"nombre": TIPO_MATERIAL_NOMBRE[i], "valor": i})
	return out


# El valor de este monton en el eje 'clave'. -9999 = "no aplica", y entonces el filtro de ese eje
# no lo deja pasar nunca (un cristal no tiene tipo de material, asi que filtrar por tipo lo saca).
func _valor_filtro(s: Dictionary, clave: String) -> int:
	var m: Resource = s["modelo"]
	match clave:
		"clase":
			return 0 if m is Cristal else (1 if m is MaterialItem else -9999)
		"rango":
			return IconoItem.escalon(m) if (m is MaterialItem) else -9999
		"calidad":
			return int((m as MaterialItem).calidad) if m is MaterialItem else -9999
		"tipo_material":
			var d: MaterialData = (m as MaterialItem).data if m is MaterialItem else null
			return int(d.tipo) if d != null else -9999
		"rareza":
			return int(Game.desgaste.meta_de(m)["rareza"])
		"tier":
			# Igual que el orden: por la fuente unica, no por la meta del equipo. Asi el filtro "T2"
			# se queda con lo que la celda pinta como T2, materiales incluidos.
			return IconoItem.tier_de(m)
		"material":
			return int((m as ArmorData).tipo) if m is ArmorData else -9999
		"estado":
			# ROTA O CASI manda sobre las otras dos: si te queda un 15% de durabilidad, lo que
			# quieres saber es eso y no si la lleva puesta alguien.
			if Game.desgaste.durabilidad_item(m) <= UMBRAL_ROTA:
				return 2
			return 0 if Game.mejora.quien_lleva(m) != null else 1
		"clase_consumible":
			var c := m as ConsumableData
			if c == null:
				return -9999
			if c.es_grimorio():
				return 2
			if c.es_plato():
				return 3
			if c.es_cebo() or c.es_untura():
				return 4
			if c.da_mana() and not c.cura_hp():
				return 1
			if c.cura_hp():
				return 0
			return 5
	return -9999

# Por debajo de esto una pieza se considera "rota o casi". Es el mismo escalon en el que
# Game.desgaste.durabilidad_color ya la pinta en rojo, para que el filtro y el color digan lo mismo.
const UMBRAL_ROTA := 0.25


func _filtros_actuales() -> Dictionary:
	var k: String = _menu.orden_inv._clave_pestana()
	if not _filtros.has(k):
		_filtros[k] = {}
	return _filtros[k]


func _hay_filtro() -> bool:
	for g in _filtros_actuales().values():
		if not (g as Array).is_empty():
			return true
	return false


func _filtrar(stacks: Array) -> Array:
	var f: Dictionary = _filtros_actuales()
	if not _hay_filtro():
		return stacks
	var out: Array = []
	for s in stacks:
		var pasa: bool = true
		for clave in f.keys():
			var marcados: Array = f[clave]
			if marcados.is_empty():
				continue   # ese eje no filtra
			# DENTRO de un grupo es "o" (cuero O placas) y ENTRE grupos es "y" (cuero Y del tier 2).
			# Es lo que espera cualquiera que haya usado un filtro, y lo contrario no serviria: marcar
			# dos rarezas para no ver ninguna no tendria sentido.
			if not marcados.has(_valor_filtro(s, String(clave))):
				pasa = false
				break
		if pasa:
			out.append(s)
	return out


func _alterna_filtro(clave: String, valor: int) -> void:
	var f: Dictionary = _filtros_actuales()
	var lista: Array = f.get(clave, [])
	if lista.has(valor):
		lista.erase(valor)
	else:
		lista.append(valor)
	f[clave] = lista
	_menu._sel = 0   # la lista cambia de largo: el indice viejo apunta a otra cosa
	_refrescar_modal_filtros()
	_menu._rebuild()


func _limpiar_filtros() -> void:
	_filtros[_menu.orden_inv._clave_pestana()] = {}
	_menu._sel = 0
	_refrescar_modal_filtros()
	_menu._rebuild()


# --- APLICAR -----------------------------------------------------------

# Lo que llama cada pestaña justo despues de montar sus stacks. Filtra primero y ordena despues:
# al reves se ordenaria una lista de la que luego se tira la mitad, que es trabajo tirado.
#
# Se guarda ademas la lista SIN FILTRAR, porque es contra la que se cuentan las opciones del embudo
# ("Placas 4"): contra la filtrada, marcar un filtro pondria a cero todos los demas y no habria
# forma de cambiar de idea.
var _stacks_sin_filtrar: Array = []

func _aplicar(stacks: Array) -> Array:
	_stacks_sin_filtrar = stacks
	return _menu.orden_inv._ordenar(_filtrar(stacks))


# --- LA BARRA ----------------------------------------------------------

func _pintar_barra_pie() -> void:
	MenuScaffold.vaciar(_menu._barra_pie)
	_boton_embudo = null
	var grupos: Array = _grupos_filtro()
	if not grupos.is_empty():
		# El embudo se pinta AMBAR cuando hay algo filtrado. Sin eso, una rejilla a medias parece una
		# rejilla vacia y no hay forma de saber que sobra un filtro puesto de hace dos pantallas.
		_boton_embudo = MenuScaffold._TPastillasModal.pastilla(_menu._barra_pie, "Filtros", _abrir_modal_filtros, false)
		if _hay_filtro():
			MenuScaffold._TPastillasModal.estilo_chip(_boton_embudo, true)
			_boton_embudo.custom_minimum_size = Vector2(0, MenuScaffold._TPastillasModal.ALTO_PASTILLA)

	var o: Dictionary = _menu.orden_inv._orden_actual()
	var nombre: String = "Predeterminado"
	for c in _menu.orden_inv._criterios_orden():
		if String(c["campo"]) == String(o["campo"]):
			nombre = String(c["nombre"])
	# La flecha dice el SENTIDO, y solo cuando hay criterio: en "Predeterminado" no hay nada que
	# invertir, asi que una flecha ahi seria mentira.
	var flecha: String = "" if String(o["campo"]) == "" else ("  ↓" if bool(o["desc"]) else "  ↑")
	_boton_orden = MenuScaffold._TPastillasModal.pastilla(_menu._barra_pie, nombre + flecha, _abrir_modal_orden, false)

	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu._barra_pie.add_child(hueco)


func _abrir_modal_orden() -> void:
	_cerrar_modal_barra()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "Orden", MenuScaffold._TPastillasModal.ANCHO_MODAL, _cerrar_modal_barra)
	_menu._modal_capa = m["capa"]
	var crit: Array = _menu.orden_inv._criterios_orden()
	var o: Dictionary = _menu.orden_inv._orden_actual()
	var marcadas: Array = []
	for i in crit.size():
		if String(crit[i]["campo"]) == String(o["campo"]):
			marcadas.append(i)
	MenuScaffold._TPastillasModal.chips(m["cuerpo"], "", crit, marcadas, _menu.orden_inv._pulsa_criterio, 3)
	var pista := Label.new()
	pista.text = "Vuelve a pulsar el mismo criterio para invertirlo."
	pista.add_theme_font_size_override("font_size", 11)
	pista.add_theme_color_override("font_color", MenuScaffold.GRIS)
	(m["cuerpo"] as VBoxContainer).add_child(pista)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cerrar", _cerrar_modal_barra, false)


func _abrir_modal_filtros() -> void:
	_cerrar_modal_barra()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, "Filtros", MenuScaffold._TPastillasModal.ANCHO_MODAL, _cerrar_modal_barra)
	_menu._modal_capa = m["capa"]
	_modal_cuerpo = m["cuerpo"]
	_refrescar_modal_filtros()
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Quitar todo", _limpiar_filtros, false)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Listo", _cerrar_modal_barra)


var _modal_cuerpo: VBoxContainer = null

# Repinta las opciones del modal de filtros con los RECUENTOS al dia. Se llama al abrirlo y cada vez
# que se marca algo: los recuentos no cambian (van contra la lista sin filtrar) pero si cambia que
# chips estan encendidos, y el modal se queda abierto mientras marcas.
func _refrescar_modal_filtros() -> void:
	if _modal_cuerpo == null or not is_instance_valid(_modal_cuerpo):
		return
	MenuScaffold.vaciar(_modal_cuerpo)
	var f: Dictionary = _filtros_actuales()
	for g in _grupos_filtro():
		var clave: String = String(g["clave"])
		var marcados: Array = f.get(clave, [])
		var opciones: Array = []
		var marcadas: Array = []
		var i: int = 0
		for op in g["opciones"]:
			var valor: int = int(op["valor"])
			opciones.append({"nombre": String(op["nombre"]),
				"cuantos": _cuantos_con(clave, valor)})
			if marcados.has(valor):
				marcadas.append(i)
			i += 1
		var vals: Array = g["opciones"]
		MenuScaffold._TPastillasModal.chips(_modal_cuerpo, String(g["titulo"]), opciones, marcadas,
			func(idx: int): _alterna_filtro(clave, int(vals[idx]["valor"])), 4)


# Cuantos montones de la pestaña tienen este valor en este eje. Va contra la lista SIN filtrar a
# proposito (ver _aplicar).
func _cuantos_con(clave: String, valor: int) -> int:
	var n: int = 0
	for s in _stacks_sin_filtrar:
		if _valor_filtro(s, clave) == valor:
			n += 1
	return n


func _cerrar_modal_barra() -> void:
	if _menu._modal_capa != null and is_instance_valid(_menu._modal_capa):
		_menu._modal_capa.queue_free()
	_menu._modal_capa = null
	_modal_cuerpo = null

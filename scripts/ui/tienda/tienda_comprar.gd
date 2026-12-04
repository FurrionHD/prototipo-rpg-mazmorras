# ============================================================
#  tienda_comprar.gd  --  pestaña COMPRAR de la tienda (ver shop_menu.gd, que es el armazon).
#
#  El mostrador del tendero, con la misma cara que Vender: celdas, buscador, filtros y cesta. El equipo
#  sale a calidad COMUN y al tier del mostrador; el T2 lo abre el Rey Slime y aqui es un selector T1/T2
#  en la barra de abajo (antes era una pestaña entera que repetia las mismas cinco subpestañas).
#
#  Lo que se enseña del equipo es una COPIA DE ESCAPARATE con su tier (t.vitrina): los .tres del
#  catalogo no tienen tier y la celda diria "T1" en el mostrador T2.
#
#  NO hay grimorios: la magia se gana (maestro y cofres), no se compra por ventanilla.
#  NI COMIDA: desde el 22/09/2026 la venden los puestos del MERCADILLO (VendedoresPlan.GENERO,
#  mercadillo_menu.gd), cada uno lo suyo y solo de dia. La sal y los silvestres siguen sin venderse.
# ============================================================
extends RefCounted

const _Catalogo := preload("res://scripts/core/game/catalogo_tienda.gd")

const TiendaCesta = preload("res://scripts/ui/tienda/tienda_cesta.gd")

const SUBS := ["Armas", "Armaduras", "Mochilas", "Consumibles"]
const SUBS_ICONOS := ["espada", "coraza", "mochila", "pocion"]
const SUB_ARMAS := 0
const SUB_ARMADURAS := 1
const SUB_MOCHILAS := 2
const SUB_CONSUMIBLES := 3

# Armas y secundarias: la lista vive en CatalogoEquipo, porque el maestro de habilidades recorre esas
# MISMAS plantillas para saber que habilidades trae cada arma.
const CAT_ARMAS: Array[String] = CatalogoEquipo.ARMAS
const CAT_SECUNDARIAS: Array[String] = CatalogoEquipo.SECUNDARIAS
# La mochila basica: la unica que se compra hecha. Las buenas las cose el peletero.
const CAT_MOCHILAS: Array[String] = ["res://resources/backpacks/mochila_basica.tres"]
# Solo las pociones BASE: las +1/+2 te las mejora la boticaria.
const CAT_POCIONES: Array[String] = _Catalogo.POCIONES   # (04/12) la lista vive en catalogo_tienda.gd: la sala mira la misma
const CAT_POCIONES_T2: Array[String] = _Catalogo.POCIONES_T2   # (04/12) la lista vive en catalogo_tienda.gd: la sala mira la misma
# Armaduras: los 4 tipos x los 5 slots, de la mas ligera a la mas pesada.
const ARMOR_TIPOS: Array[String] = ["cuero", "hierro", "hierro_completo", "placas", "tela"]
const ARMOR_TIPO_LABELS := ["Cuero", "Hierro", "Hierro completo", "Placas", "Tela"]
const ARMOR_SLOT_LABELS := ["Casco", "Pecho", "Manos", "Pantalones", "Botas"]
# Tope de unidades por compra: el equipo de uno en uno cansa, pero cien espadas no las quiere nadie.
const TOPE_EQUIPO := 10
const TOPE_PUNADO := 99

var t = null   # el armazon (shop_menu.gd)
var cesta = TiendaCesta.new()
var _sub: int = SUB_ARMAS
var _tier: int = 1
# El filtro de la SEGUNDA fila (tipo de arma, slot de armadura), uno por seccion y con las MISMAS
# tablas del inventario y del cofre: el mostrador saca veinte armaduras de golpe y encontrar las
# botas de cuero entre ellas era un ejercicio de paciencia (playtest del 16/09).
var _sub2: Dictionary = {}


func _init(armazon) -> void:
	t = armazon


func clave() -> String:
	return "comprar_%d" % _sub


func por_defecto() -> String:
	return ""


func rotulo_cesta() -> String:
	return "Comprar cesta"


func al_cerrar() -> void:
	cesta.vaciar()
	t.vaciar_vitrina()


# ============================================================
#  PINTAR
# ============================================================

func build() -> void:
	if not Game.tienda.tienda_t2_abierta():
		_tier = 1
	# PRIMERO EL MOSTRADOR, en su fila de iconos encima de las subpestañas (lo pidio el usuario: antes era
	# un par de chips abajo, lejos de lo que cambia). Sin el Rey Slime muerto no hay nada que elegir.
	if Game.tienda.tienda_t2_abierta():
		MenuScaffold._TPiezasMenu.subpestanas(t.barra_tier, ["Mostrador T1", "Mostrador T2"], ["tier_1", "tier_2"],
			_tier - 1, _on_tier)
	var subs: Array = _subs_visibles()
	if not subs.has(_sub):
		_sub = SUB_ARMAS
	var nombres: Array = []
	var iconos: Array = []
	for i in subs:
		nombres.append(SUBS[i])
		iconos.append(SUBS_ICONOS[i])
	MenuScaffold._TPiezasMenu.subpestanas(t.barra_sub, nombres, iconos, subs.find(_sub),
		func(i: int): _on_sub(int(subs[i])))
	var titulo: String = SUBS[_sub]
	var tabla: Array = _tabla_filtros()
	if not tabla.is_empty():
		var s2: int = clampi(_sub2_de(_sub), 0, tabla.size() - 1)
		_sub2[_sub] = s2
		MenuScaffold._TPiezasMenu.subpestanas(t.barra_sub2, MenuScaffold._TPiezasMenu.campos(tabla, "nombre"),
			MenuScaffold._TPiezasMenu.campos(tabla, "icono"), s2, _on_sub2)
		# En "Todas/Todo" se queda el nombre de la seccion: ahi el filtro no dice nada.
		if s2 > 0:
			titulo = str(tabla[s2]["nombre"])
	t.titulo_seccion(titulo + ("  ·  T2" if _tier >= 2 else ""))
	var todos: Array = _recoger()
	t.orden.podar(clave(), grupos())
	t.stacks = t.orden.aplicar(clave(), todos, self, por_defecto())
	var piezas: Array = []
	for s in t.stacks:
		var apuntado: int = cesta.cantidad_de(String(s["clave"]))
		piezas.append(t.pieza(s["modelo"], "%d" % precio_unidad(s), nombre_de(s),
			("Cesta %d" % apuntado) if apuntado > 0 else ""))
	t.grid_detail(piezas, _ficha, "No hay nada que coincida.")


func _on_sub(i: int) -> void:
	if i == _sub:
		return
	_sub = i
	t.cambiar_pantalla()


# La fila de filtros de la seccion, o vacia si no tiene (mochilas, consumibles, comida: son pocas
# cosas y ya se ven todas de un vistazo).
func _tabla_filtros() -> Array:
	match _sub:
		SUB_ARMAS: return MenuScaffold.FILTROS_ARMAS
		SUB_ARMADURAS: return MenuScaffold.FILTROS_ARMADURA
	return []


func _sub2_de(sub: int) -> int:
	return int(_sub2.get(sub, 0))


func _on_sub2(i: int) -> void:
	if i == _sub2_de(_sub):
		return
	_sub2[_sub] = i
	t.cambiar_pantalla()


func _on_tier(i: int) -> void:
	if i + 1 == _tier:
		return
	_tier = i + 1
	t.cambiar_pantalla()


func _subs_visibles() -> Array:
	var out: Array = []
	for i in SUBS.size():
		out.append(i)
	return out


func _recoger() -> Array:
	var rutas: Array = []
	match _sub:
		SUB_ARMAS: rutas = CAT_ARMAS + CAT_SECUNDARIAS
		SUB_ARMADURAS:
			for tipo in ARMOR_TIPOS:
				for slot in Game.escaparate.ARMOR_SLOT_ORDEN:
					rutas.append("res://resources/armor/%s_%s.tres" % [tipo, slot])
		SUB_MOCHILAS: rutas = CAT_MOCHILAS
		SUB_CONSUMIBLES: rutas = CAT_POCIONES_T2 if _tier >= 2 else CAT_POCIONES
	var tabla: Array = _tabla_filtros()
	var filtro: Dictionary = {} if tabla.is_empty() \
		else tabla[clampi(_sub2_de(_sub), 0, tabla.size() - 1)]
	var out: Array = []
	for ruta in rutas:
		var base: Resource = load(ruta)
		if base == null:
			continue
		# La fila de filtros se aplica sobre el .tres del catalogo, no sobre la copia de escaparate:
		# el tier no cambia ni de que tipo es un arma ni en que slot va una armadura.
		if not filtro.is_empty():
			var pasa: bool = MenuScaffold._TFilasArmas.pasa_filtro_arma(base, filtro) if _sub == SUB_ARMAS \
				else MenuScaffold._TFilasArmas.pasa_filtro_armadura(base, filtro)
			if not pasa:
				continue
		# La comida y las pociones no tienen tier en la compra: su "T2" son recursos aparte.
		var tier: int = _tier if not (base is ConsumableData or base is MaterialData) else 1
		var modelo: Resource = base if (base is ConsumableData or base is MaterialData) else t.vitrina(base, tier)
		out.append({"modelo": modelo, "base": base, "tier": tier, "cantidad": 1, "origen": "tienda",
			"clave": "t|%d|%s" % [tier, ruta]})
	return out


func _ficha(vb: VBoxContainer) -> void:
	var s: Dictionary = t.stacks[t.sel]
	var base: Resource = s["base"]
	var precio: int = precio_unidad(s)
	t.ficha_objeto(vb, s["modelo"])
	vb.add_child(HSeparator.new())
	t.row(vb, "Precio", "%d monedas" % precio, t.AMBAR)
	t.row(vb, "Tu dinero", "%d monedas" % Game.money)
	match _sub:
		SUB_ARMAS, SUB_ARMADURAS:
			t.note(vb, "Sale a calidad común: el tendero no forja, revende. Lo bueno tendrás que fabricártelo tú." if _tier < 2
				else "Género de los pisos hondos, a tier 2 y calidad común. Se paga como lo que es.")
		SUB_MOCHILAS:
			t.note(vb, "La única que se compra hecha: las buenas (más carga) se cosen en la peletería.")
		SUB_CONSUMIBLES:
			t.note(vb, "Comprarlas sale caro: si puedes, fabrícalas en la boticaria con lo que traigas de la mazmorra.")
	var tope: int = TOPE_PUNADO if (base is ConsumableData or base is MaterialData) else TOPE_EQUIPO
	t.fila_accion(tope, precio, "Comprar",
		func(n: int): _comprar([{"base": base, "tier": int(s["tier"]), "n": n}], n, nombre_de(s)),
		func(n: int):
			cesta.poner(s, n)
			t.rebuild(),
		cesta.cantidad_de(String(s["clave"])))
	if not Game.tienda.puede_pagar(precio):
		t.note(vb, "No te llega. Baja a por más cristales.")


# ============================================================
#  LO QUE LA TIENDA LE PREGUNTA A LA SECCION
# ============================================================

func precio_unidad(s: Dictionary) -> int:
	return Game.tienda.precio_mostrador(s["base"], int(s["tier"]))


func nombre_de(s: Dictionary) -> String:
	var n: String = str((s["base"] as Resource).get("nombre"))
	return n + ("  T2" if int(s["tier"]) >= 2 else "")


func nombre_corto(s: Dictionary) -> String:
	return nombre_de(s)


# Del mostrador no se acaba nada: la cesta de la compra no hay que sanearla.
func disponible(_s: Dictionary) -> int:
	return TOPE_PUNADO


func criterios() -> Array:
	return [{"nombre": "Predeterminado", "campo": ""}, {"nombre": "Precio", "campo": "precio"},
		{"nombre": "Nombre", "campo": "nombre"}]


func grupos() -> Array:
	match _sub:
		SUB_ARMAS:
			# La CLASE (arma / escudo / varita) ya la elige la fila de iconos de arriba: aqui solo
			# estorbaba, porque marcar "Escudos" con el filtro de dagas puesto no deja nada.
			return []
		SUB_ARMADURAS:
			# La PIEZA la parte la fila de arriba, asi que aqui queda lo otro: de que esta hecha.
			var mats: Array = []
			for i in ARMOR_TIPO_LABELS.size():
				mats.append({"nombre": ARMOR_TIPO_LABELS[i], "valor": i})
			return [{"titulo": "Material", "clave": "material_armadura", "opciones": mats}]
	return []


# El mostrador T1/T2 se elige ahora en su fila de arriba (ver build): aqui abajo no queda nada.
func pie_extra(_barra: HBoxContainer) -> void:
	pass


# ============================================================
#  COMPRAR
# ============================================================

func _comprar(entradas: Array, n: int, nombre: String) -> void:
	var cobrado: int = await _lote_a_sala(entradas)
	if not is_instance_valid(t) or not t.is_inside_tree():
		return
	if cobrado <= 0:
		t.decir("No te llega para %s." % nombre, false)
	else:
		var equipo: bool = not (entradas[0]["base"] is ConsumableData or entradas[0]["base"] is MaterialData)
		t.decir(("Compras %s ×%d por %d monedas." % [nombre, n, cobrado] if n > 1
			else "Compras %s por %d monedas." % [nombre, cobrado])
			+ (" Está en tu baúl: equípalo en el menú de personaje [C]." if equipo else ""))
	t.cant = -1
	t.rebuild()


# (04/12, SALA DUENA) LA COMPRA LA DECIDE LA SALA (net_cartera.gd): se le manda que y cuanto, nunca el precio.
# Lo que lleva EQUIPO va todavia por el camino viejo: el equipo entra en tu baul, y el baul pasa a la sala en la
# tanda 2. Devuelve lo cobrado (0 = no se pudo).
func _lote_a_sala(entradas: Array) -> int:
	var lote: Array = []
	for e in entradas:
		if not (e["base"] is ConsumableData):
			return Game.tienda.comprar_lote(entradas)   # TANDA 2: el equipo y el baul, a la sala
		lote.append([(e["base"] as Resource).resource_path, int(e["n"])])
	var r: Dictionary = await Net.cartera.pedir("comprar_lote", [lote])
	return int(r["res"]) if bool(r.get("ok", false)) else 0


func confirmar_cesta() -> void:
	if cesta.vacia():
		return
	var total: int = cesta.total(precio_unidad)
	var m: Dictionary = t.abrir_modal("¿Compras la cesta?")
	var cuerpo: VBoxContainer = m["cuerpo"]
	for e in cesta.entradas:
		var s: Dictionary = e["stack"]
		t.row(cuerpo, "%s  ×%d" % [nombre_corto(s), int(e["n"])], "%d monedas" % (precio_unidad(s) * int(e["n"])))
	cuerpo.add_child(HSeparator.new())
	t.row(cuerpo, "Total", "%d monedas" % total, t.AMBAR)
	t.row(cuerpo, "Tu dinero", "%d monedas" % Game.money)
	var llego: bool = Game.tienda.puede_pagar(total)
	if not llego:
		t.note(cuerpo, "No te llega para toda la cesta: quita algo o baja a por más cristales.")
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cancelar", t.cerrar_modal, false)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Comprar", func():
		t.cerrar_modal()
		var entradas: Array = []
		for e in cesta.entradas:
			entradas.append({"base": e["stack"]["base"], "tier": int(e["stack"]["tier"]), "n": int(e["n"])})
		var cosas: int = entradas.size()
		var cobrado: int = await _lote_a_sala(entradas)
		if not is_instance_valid(t) or not t.is_inside_tree():
			return
		if cobrado <= 0:
			t.decir("No te llega para la cesta.", false)
		else:
			t.decir("Compras la cesta: %d %s por %d monedas. El equipo va a tu baúl." % [
				cosas, "cosa" if cosas == 1 else "cosas", cobrado])
			cesta.vaciar()
		t.cant = -1
		t.rebuild(), true, llego)

# ============================================================
# EL ORDEN: criterios, valores, grupos, ordenar y pulsar un criterio
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/inventory_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


var _sub_equipo: int = 0


# ============================================================
#  LA BARRA DE ABAJO: ORDEN Y FILTROS
#
#  El reparto es el de los menus de referencia y tiene su motivo:
#    - la FILA DE ICONOS de arriba se queda el eje ESTRUCTURAL (que pieza es: daga, casco...),
#      porque es el que se usa a todas horas y merece estar a un toque;
#    - la BARRA DE ABAJO se queda todo lo demas, que se usa de vez en cuando y no merece robarle
#      sitio a la rejilla.
#
#  El boton de orden lleva escrito EL ORDEN QUE HAY PUESTO ("Rareza ⇅"), no la palabra "Ordenar":
#  asi se sabe como esta ordenada la rejilla sin abrir nada. Volver a elegir el mismo criterio le da
#  la vuelta (asc/desc), que hace falta de verdad -- la durabilidad se mira de menor a mayor y el
#  ataque al reves.
#
#  El EMBUDO solo sale donde hay un segundo eje que filtrar. En Mochila y Herramientas no aparece:
#  ahi tienes cuatro piezas, y un filtro sobre cuatro cosas es un boton que estorba.
# ============================================================

# El estado va por PESTAÑA y no uno global: el orden que dejaste en armas tiene que seguir ahi al
# volver de armaduras, igual que pasa con la fila de iconos.
#   _orden[clave]   = {"campo": String, "desc": bool}
#   _filtros[clave] = {grupo: [valores marcados]}   (grupo vacio o ausente = ese eje no filtra)
var _orden: Dictionary = {}


# Que pestaña es a efectos de orden y filtros. Equipo cuenta como TRES: mochila, herramientas y
# farolillo no comparten ni criterios ni contenido.
func _clave_pestana() -> String:
	if _menu._tab == 1:
		return "equipo_%d" % _sub_equipo
	return String(Mod.TABS[clampi(_menu._tab, 0, Mod.TABS.size() - 1)]).to_lower()


# --- ORDEN -------------------------------------------------------------

# Los criterios de la pestaña actual: [{nombre, campo}]. El campo "" es "Predeterminado", que NO
# reordena nada: deja el orden en el que estan las cosas en la bolsa o en el baul, que es el orden
# en el que las conseguiste.
func _criterios_orden() -> Array:
	match _clave_pestana():
		"bolsa":
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Peso", "campo": "peso"},
				{"nombre": "Valor por peso", "campo": "valor_peso"},
				{"nombre": "Valor", "campo": "valor"},
				{"nombre": "Rango", "campo": "rango"},
				{"nombre": "Cantidad", "campo": "cantidad"},
				{"nombre": "Nombre", "campo": "nombre"}]
		"materiales":
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Rango", "campo": "rango"},
				{"nombre": "Valor", "campo": "valor"},
				{"nombre": "Cantidad", "campo": "cantidad"},
				{"nombre": "Tier", "campo": "tier"},
				{"nombre": "Nombre", "campo": "nombre"}]
		"consumibles":
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Tier", "campo": "tier"},
				{"nombre": "Cantidad", "campo": "cantidad"},
				{"nombre": "Nombre", "campo": "nombre"}]
		"armas":
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Rareza", "campo": "rareza"},
				{"nombre": "Tier", "campo": "tier"},
				{"nombre": "Mejoras", "campo": "mejoras"},
				{"nombre": "Ataque físico", "campo": "ataque"},
				{"nombre": "Velocidad", "campo": "velocidad"},
				{"nombre": "Durabilidad", "campo": "durabilidad"},
				{"nombre": "Nombre", "campo": "nombre"}]
		"armaduras":
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Rareza", "campo": "rareza"},
				{"nombre": "Tier", "campo": "tier"},
				{"nombre": "Mejoras", "campo": "mejoras"},
				{"nombre": "Defensa física", "campo": "defensa"},
				{"nombre": "Reducción", "campo": "reduccion"},
				{"nombre": "Velocidad", "campo": "velocidad"},
				{"nombre": "Durabilidad", "campo": "durabilidad"},
				{"nombre": "Nombre", "campo": "nombre"}]
		_:
			# Mochila, herramientas y farolillo: cuatro o cinco piezas, con la rareza basta.
			return [{"nombre": "Predeterminado", "campo": ""},
				{"nombre": "Rareza", "campo": "rareza"},
				{"nombre": "Nombre", "campo": "nombre"}]


func _orden_actual() -> Dictionary:
	var k: String = _clave_pestana()
	if not _orden.has(k):
		_orden[k] = {"campo": "", "desc": true}
	return _orden[k]


# El valor por el que se ordena un monton. Devuelve float SIEMPRE (los nombres se comparan aparte,
# ver _ordenar): mezclar tipos en un sort_custom es la forma mas rapida de que Godot reviente.
func _valor_orden(s: Dictionary, campo: String) -> float:
	var m: Resource = s["modelo"]
	var n: int = int(s["cantidad"])
	match campo:
		"cantidad":
			return float(n)
		"peso":
			# EL PESO DEL MONTON ENTERO, no el de una unidad: lo que decide si sueltas algo es lo que
			# te quitas de encima, y 40 piedras de 1 pesan mas que un lingote de 8.
			if m is Cristal:
				return (m as Cristal).peso() * float(n)
			if m is MaterialItem:
				return (m as MaterialItem).peso() * float(n)
			return 0.0
		"valor":
			# EL PRECIO DE UNA UNIDAD, no el del monton. Al reves que el peso, aqui la pregunta es
			# "que es lo caro", y multiplicar por la cantidad contesta otra: 200 piedras de 3 se
			# ponian por delante de la escama de 400 y lo valioso quedaba enterrado al final.
			return float(_valor_unidad(m))
		"valor_peso":
			# LO QUE RENTA CADA KILO. Es la pregunta de verdad cuando vas sobrecargado: no "que vale
			# mas" ni "que pesa mas", sino "que estoy cargando para nada". Ninguno de los otros dos
			# la contesta -- lo caro puede pesar una barbaridad y lo barato ocupar sitio por nada.
			# Peso 0 (el carbon no pesa) se manda arriba del todo: renta infinito, literalmente.
			var p: float = _valor_orden(s, "peso")
			if p <= 0.001:
				return 1e9
			return float(_valor_unidad(m)) * float(n) / p
		"rango":
			return float(IconoItem.escalon(m))
		"tier":
			# Por IconoItem.tier_de, que es la MISMA fuente que pinta la muesca de la celda. Antes
			# esto leia el 'tier' del material a pelo -- que en un nucleo es su GRADO, no su tier --
			# y entonces la lista ordenaba por un numero distinto del que enseñaba la celda: los
			# nucleos de gargola se iban al final como si fueran T5.
			return float(IconoItem.tier_de(m))
		"rareza":
			return float(Game.desgaste.meta_de(m)["rareza"])
		"mejoras":
			return float(Upgrades.total_mejoras(Game.desgaste.meta_de(m)["mejoras"]))
		"durabilidad":
			return Game.desgaste.durabilidad_item(m)
		"ataque":
			return (m as WeaponData).ataque_base * (m as WeaponData).motion_value if m is WeaponData else 0.0
		"velocidad":
			if m is WeaponData:
				return (m as WeaponData).velocidad_mult
			if m is ArmorData:
				return (m as ArmorData).velocidad_mult
			return 0.0
		"defensa":
			return (m as ArmorData).defensa_base * (m as ArmorData).motion_def if m is ArmorData else 0.0
		"reduccion":
			return (m as ArmorData).reduccion if m is ArmorData else 0.0
	return 0.0


func _valor_unidad(m: Resource) -> int:
	if m is Cristal:
		return (m as Cristal).valor_estimado()
	if m is MaterialItem:
		return (m as MaterialItem).valor_estimado()
	return 0


# El nombre por el que ordena "Nombre". Sale del mismo sitio que el tooltip de la celda, asi que
# ordenar por nombre deja la rejilla en el orden en el que se leen los tooltips.
func _nombre_orden(s: Dictionary) -> String:
	var m: Resource = s["modelo"]
	if m is MaterialItem or m is Cristal:
		return _menu._nombre_item(m).replace("\n", " ")
	if m is ConsumableData:
		return (m as ConsumableData).nombre
	return Game.escaparate.item_display_name(m)


# PREDETERMINADO: el orden en el que lo conseguiste, CON LOS ESTADOS DE UN MISMO MATERIAL JUNTOS Y DE
# MEJOR A PEOR -- puro, intacto, normal, dañado (lo pidio el jefe). Cada material sigue saliendo
# donde salio la primera vez; lo unico que cambia es que sus montones ya no van desperdigados ni con
# el dañado delante del puro. Los cristales, igual, por categoria.
#
# Las claves se calculan UNA vez por monton y el comparador solo compara numeros: calcularlas dentro del
# comparador era rehacer la cadena del grupo y la calidad miles de veces (702 montones: ~16 ms por pasada).
func _orden_predeterminado(stacks: Array) -> Array:
	var primero: Dictionary = {}
	var grupo := PackedInt32Array()
	var rango := PackedFloat64Array()
	for i in stacks.size():
		var k: String = _grupo_orden(stacks[i]["modelo"], i)
		if not primero.has(k):
			primero[k] = i
		grupo.append(int(primero[k]))
		rango.append(_rango_estado(stacks[i]["modelo"]))
	var idx: Array = range(stacks.size())
	idx.sort_custom(func(a, b):
		if grupo[a] != grupo[b]:
			return grupo[a] < grupo[b]
		if rango[a] != rango[b]:
			return rango[a] > rango[b]
		return a < b)   # a igualdad, el orden de siempre (sort_custom no es estable)
	var out: Array = []
	for i in idx:
		out.append(stacks[i])
	return out


# De que grupo es un monton para el orden predeterminado: el material (o la categoria del cristal).
# Lo que no tiene estados va solo, con su propio indice.
func _grupo_orden(m: Resource, i: int) -> String:
	if m is MaterialItem and (m as MaterialItem).data != null:
		return "m|" + String((m as MaterialItem).data.id)
	if m is Cristal:
		return "c|%d" % (m as Cristal).categoria
	return "u|%d" % i


# Lo bueno que es su estado: el puro arriba del todo (ver MaterialItem.score_calidad, la escala
# ordenada de verdad -- el enum no lo esta).
func _rango_estado(m: Resource) -> float:
	if m is MaterialItem:
		return (m as MaterialItem).score_calidad()
	if m is Cristal:
		match (m as Cristal).calidad:
			Cristal.Calidad.INTACTO: return 1.0
			Cristal.Calidad.NORMAL: return 0.5
		return 0.0
	return 0.0


func _ordenar(stacks: Array) -> Array:
	var o: Dictionary = _orden_actual()
	var campo: String = String(o["campo"])
	if campo == "":
		return _orden_predeterminado(stacks)
	var desc: bool = bool(o["desc"])
	# Igual que en el predeterminado: la clave de cada monton se calcula una vez y se ordenan INDICES.
	var clave: Array = []
	for st in stacks:
		clave.append(_nombre_orden(st) if campo == "nombre" else _valor_orden(st, campo))
	var idx: Array = range(stacks.size())
	idx.sort_custom(func(a, b):
		return (clave[a] > clave[b]) if desc else (clave[a] < clave[b]))
	var out: Array = []
	for i in idx:
		out.append(stacks[i])
	return out


func _pulsa_criterio(i: int) -> void:
	var crit: Array = _criterios_orden()
	if i < 0 or i >= crit.size():
		return
	Sonido.menus.pedir("inv_ordenar")
	var o: Dictionary = _orden_actual()
	var campo: String = String(crit[i]["campo"])
	# EL MISMO criterio otra vez = darle la vuelta. Uno nuevo empieza siempre de mayor a menor, que
	# es lo que se quiere el 90% de las veces (la rareza mas alta, el valor mas alto); para la
	# durabilidad, que se mira al reves, esta el segundo toque.
	if String(o["campo"]) == campo and campo != "":
		o["desc"] = not bool(o["desc"])
	else:
		o["campo"] = campo
		o["desc"] = true
	_menu.filtros_inv._cerrar_modal_barra()
	_menu._rebuild()

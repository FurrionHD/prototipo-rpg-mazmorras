# ============================================================
#  acciones_ficha.gd  (sin class_name: lo usa net_ficha.gd por preload)
#  LO QUE UN JUGADOR PUEDE PEDIR QUE LE HAGAN A SU FICHA (SALA DUENA, tandas 2 a 4, 04/12): forjar, mejorar, equipar, aprender,
#  subir de nivel, meditar... Es una LISTA CERRADA de las funciones de siempre (Game.forja.forjar_tanda...): la sala las
#  ejecuta con su ficha puesta (ficha_montar.gd). Lo que no este aqui no se puede pedir.
#
#  Cada una: [¿toca el baul del hogar?, que devuelve si no se puede, quien comprueba sus datos ("" = ya lo hace la funcion)].
#  AÑADIR UNA: su linea aqui y, en el menu, `await Net.ficha.hacer("modulo.funcion", [...])`, que devuelve lo mismo que ella.
#  OJO con lo que la funcion da por hecho del menu (que algo este a la venta, que la receta exista): eso lo mira su _ok_*.
# ============================================================
extends RefCounted

const _Meditar := preload("res://scripts/core/game/meditacion.gd")
const _Cofre := preload("res://scripts/core/game/cofre_equipo.gd")
const _SueloEquipo := preload("res://scripts/core/game/suelo_equipo.gd")
const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
const _MagiaMapa := preload("res://scripts/core/game/magia_mapa.gd")
const _Catalogo := preload("res://scripts/core/game/catalogo_tienda.gd")
const _Faena := preload("res://scripts/core/faena/faena_sala.gd")

const ACCIONES := {
	# EL TALLER
	"forja.forjar_tanda": [true, [], "_ok_forjar"],
	"forja.fabricar_mochila_tanda": [true, [], ""],
	"forja.fabricar_herramienta_tanda": [true, [], ""],
	"mejora.mejorar_item": [true, false, "_ok_mejorar"],
	"mejora.fundir_item": [true, false, "_ok_mia"],
	"botica.craftear_con": [true, 0, "_ok_receta"],
	"materiales_taller.fundir": [true, 0, ""],
	"materiales_taller.batir_chapa": [true, 0, ""],
	"materiales_taller.hilar": [true, 0, ""],
	"materiales_taller.curtir": [true, 0, ""],
	"materiales_taller.aserrar": [true, 0, ""],
	"materiales_taller.carbonizar": [true, 0, ""],
	"materiales_taller.hacer_hebillas": [true, 0, ""],
	"materiales_taller.hacer_correa": [true, 0, ""],
	"materiales_taller.hacer_cuerda": [true, 0, ""],
	"materiales_taller.fabricar_municion": [true, 0, ""],
	"runas.activar": [true, "", "_ok_mia"],
	"runas.subir": [true, "", "_ok_mia"],
	"runas.cambiar": [true, "", "_ok_mia"],
	"runas.retirar": [true, "", "_ok_mia"],
	"runas.desencantar": [true, "", "_ok_mia"],
	"desgaste.reparar_slot": [false, false, "_ok_ranura"],
	"desgaste.reparar_todo": [false, 0, ""],
	# LA TIENDA Y EL COFRE
	"tienda.comprar_lote": [false, 0, "_ok_lote"],
	"tienda.vender_equipo": [false, 0, "_ok_mia"],
	"tienda.recomprar": [false, false, ""],
	"objetos.reclamar_pack_inicial": [false, false, "_ok_pack"],
	"cofre.meter": [false, false, "_ok_mia"],
	"cofre.sacar": [false, "", ""],
	"suelo_equipo.soltar": [false, false, "_ok_soltar"],
	# EQUIPARSE
	"ficha.equipar_arma": [false, null, "_ok_mia_o_nada"],
	"ficha.equipar_secundaria": [false, false, "_ok_mia_o_nada"],
	"ficha.equipar_armadura": [false, null, "_ok_armadura"],
	"ficha.equipar_mochila": [false, null, "_ok_mia_o_nada"],
	"utiles.equipar_herramienta": [false, null, "_ok_herramienta"],
	"utiles.desequipar_herramienta": [false, null, ""],
	"mejora.desequipar_todo": [false, 0, ""],
	"grupo.aplicar_equipo": [false, "", ""],
	# APRENDER Y SUBIR
	"saber.aprender_habilidad": [false, false, ""],
	"saber.coger_nodo": [false, "", ""],
	"saber.poner_sin_mejoras": [false, null, ""],
	"saber.comprar_paso_basico": [false, "", ""],
	"saber.comprar_nodo_basico": [false, "", ""],
	"saber.poner_facultad_basico": [false, "", ""],
	"saber.comprar_linea_extra": [false, "", ""],
	"saber.equipar_habilidad": [false, false, ""],
	"saber.desequipar_habilidad": [false, null, ""],
	"saber.colocar_habilidad": [false, false, ""],
	"saber.equipar_hechizo": [false, false, ""],
	"saber.quitar_hechizo": [false, null, ""],
	"saber.colocar_hechizo": [false, false, ""],
	"consumo.aprender_de_grimorio": [false, false, ""],
	"consumo.leer_tocho": [false, false, ""],
	"consumo.comer_plato": [false, false, ""],
	"consumo.beber_pocion_fuera": [false, false, ""],
	"consumo.poner_cebo": [false, null, ""],
	# (07/12) LOS MINIJUEGOS LOS REPITE LA SALA (scripts/core/faena/faena_sala.gd)
	"faena.empezar": [false, {}, ""],
	"faena.acabar": [false, {}, ""],
	"faena.cancelar": [false, false, ""],   # (06/12) el cebo del anzuelo lo apunta la sala (poner_cebo ya mira que lo tengas)
	"excelia.actualizar_estado": [false, {}, ""],
	"excelia.subir_nivel": [false, false, ""],
	"grupo.fichar_en_taberna": [false, null, "_ok_fichar"],
	"meditacion.meditar": [false, {}, ""],
	# (06/12) LAS MAGIAS DEL MAPA: las calcula la sala (magia_mapa.gd)
	"magia_mapa.recitar": [false, false, ""],
	"magia_mapa.fallar": [false, [], ""],
	"magia_mapa.devolver": [false, 0.0, ""],
	"magia_mapa.apoyo": [false, {}, "_ok_apoyo"],
}


static func _funcion(fn: String) -> Callable:
	var partes: PackedStringArray = fn.split(".")
	match partes[0]:
		"meditacion": return Callable(_Meditar, partes[1])
		"cofre": return Callable(_Cofre, partes[1])
		"suelo_equipo": return Callable(_SueloEquipo, partes[1])
		"runas": return Callable(Runas, partes[1])
		"magia_mapa": return Callable(_MagiaMapa, partes[1])
		"faena": return Callable(_Faena, partes[1])
	return Callable(Game.get(partes[0]), partes[1])


static func llamar(fn: String, args: Array) -> Variant:
	return _funcion(fn).callv(args)


static func falla(fn: String) -> Variant:
	var v: Variant = ACCIONES[fn][1]
	return v.duplicate() if v is Array or v is Dictionary else v


# ¿Vienen bien los datos? Lo comun a todas, y lo suyo.
static func vale(fn: String, args: Array) -> bool:
	if fn != "grupo.fichar_en_taberna" and _hay_negativo(args):   # (un aspecto si puede llevar numeros negativos)
		return false
	var mira: String = String(ACCIONES[fn][2])
	return mira == "" or bool(Callable(_yo(), mira).call(args))


static func _yo() -> Script:
	return load("res://scripts/core/game/acciones_ficha.gd")


# Ni cantidades negativas ni claves raras: una seleccion de {calidad: -5} REGALARIA material.
static func _hay_negativo(v: Variant) -> bool:
	if v is int or v is float:
		return v < 0 or not is_finite(float(v))
	if v is Array:
		return (v as Array).any(_hay_negativo)
	if v is Dictionary:
		return (v as Dictionary).values().any(_hay_negativo)
	return false


# ------------------------------------------------------------
#  LO DE CADA UNA
# ------------------------------------------------------------
static func _plantilla(r: Variant) -> bool:
	return r is Resource and Game.plantillas_item._MANIFIESTO_PLANTILLAS.has((r as Resource).resource_path)


static func _mia(it: Variant) -> bool:
	return _Dif.es_pieza(it) and _Dif.piezas().values().has(it)


static func _ok_mia(a: Array) -> bool:
	return not a.is_empty() and _mia(a[0])


static func _ok_soltar(a: Array) -> bool:
	return a.size() == 2 and a[1] is Vector2 and _mia(a[0])


static func _ok_mia_o_nada(a: Array) -> bool:
	return not a.is_empty() and (a[0] == null or _mia(a[0]))


static func _ok_armadura(a: Array) -> bool:
	if a.size() < 2 or not Game.escaparate.ARMOR_SLOT_ORDEN.has(String(a[0])):
		return false
	return a[1] == null or (a[1] is ArmorData and _mia(a[1]) \
		and int((a[1] as ArmorData).slot) == Game.escaparate.ARMOR_SLOT_ORDEN.find(String(a[0])))


# Las herramientas basicas son .tres del proyecto, de todos.
static func _ok_herramienta(a: Array) -> bool:
	return not a.is_empty() and a[0] is ToolData and (_mia(a[0]) or _plantilla(a[0]))


static func _ok_ranura(a: Array) -> bool:
	return not a.is_empty() and Game.mejora.EQUIP_SLOTS.has(String(a[0]))


static func _ok_forjar(a: Array) -> bool:
	return a.size() >= 4 and _plantilla(a[0]) and a[1] is MaterialData and a[2] is Array \
		and (a[2] as Array).size() == Game.materiales_taller.ingredientes_forja(a[0], a[1]).size()


static func _ok_mejorar(a: Array) -> bool:
	return a.size() >= 3 and _mia(a[0]) and Upgrades.CAT_NOMBRE.has(a[1]) and a[2] is MaterialData


static func _ok_receta(a: Array) -> bool:
	if a.size() < 2 or not (a[0] is RecipeData) or not (a[1] is Array):
		return false
	return Game.botica.recetas_cocina().has(a[0]) or Game.botica.recetas_boticaria().has(a[0])


# LA CESTA: cada cosa, de las que vende el mostrador de su tier (catalogo_tienda.gd).
static func _ok_lote(a: Array) -> bool:
	if a.is_empty() or not (a[0] is Array) or (a[0] as Array).is_empty() or (a[0] as Array).size() > 64:
		return false
	for e in a[0]:
		if not (e is Dictionary) or not _Catalogo.en_venta(e.get("base"), int(e.get("tier", 0))) \
				or int(e.get("n", 0)) < 1 or int(e.get("n", 0)) > _Catalogo.TOPE_PUNADO:
			return false
	return true


static func _ok_pack(a: Array) -> bool:
	return not a.is_empty() and a[0] is Resource and Game.grupo.PACK_ARMAS.has((a[0] as Resource).resource_path)


# (06/12) [uid, ruta, mios: Array, otros: Array de [identidad, idx, nombre], area: bool]
static func _ok_apoyo(a: Array) -> bool:
	return a.size() == 5 and a[2] is Array and a[3] is Array and a[4] is bool 		and (a[3] as Array).all(func(o): return o is Array and (o as Array).size() == 3)


static func _ok_fichar(a: Array) -> bool:
	return a.size() >= 2 and a[0] is String and (a[0] as String).length() <= 64 and a[1] is Dictionary

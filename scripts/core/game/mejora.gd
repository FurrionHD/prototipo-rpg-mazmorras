# ============================================================
# MEJORAR Y FUNDIR piezas, y contar lo del hogar
# ============================================================
extends Node


# Los 7 slots de equipo de UNA persona, en el orden en que se recorren. La MOCHILA no esta: es del
# GRUPO (ver mochila_equipo), no de nadie.
const EQUIP_SLOTS := ["main", "off", "casco", "pecho", "manos", "pantalones", "botas"]


# TODOS los nucleos que existen. nucleos_para() solo mira los que TIENES, y para FUNDIR hace
# falta la escalera entera: hay que saber que nucleo se comio cada mejora aunque ya no te quede
# ninguno de ese tipo.
const _NUCLEOS: Array = [
	"res://resources/materials/nucleo_slime.tres",
	"res://resources/materials/nucleo_rata.tres",
	"res://resources/materials/nucleo_venenoso.tres",
	"res://resources/materials/nucleo_rey_rata.tres",
	"res://resources/materials/nucleo_fuego.tres",
	"res://resources/materials/nucleo_jabali.tres",
	"res://resources/materials/nucleo_slime_abisal.tres",
	"res://resources/materials/nucleo_trent.tres",
	"res://resources/materials/nucleo_rey_slime.tres",
	# T2 armas: 0..3, 3..6, 6..9, 9..12
	"res://resources/materials/nucleo_arana.tres",
	"res://resources/materials/nucleo_profundo.tres",     # equivalente del de araña
	"res://resources/materials/nucleo_ciempies.tres",
	"res://resources/materials/nucleo_chillon.tres",      # equivalente del de ciempiés
	"res://resources/materials/nucleo_aberracion.tres",
	"res://resources/materials/nucleo_polilla.tres",
	# T2 armadura: 0..3, 3..6, 6..9, 9..12
	"res://resources/materials/nucleo_escarabajo.tres",
	"res://resources/materials/nucleo_miconido.tres",
	"res://resources/materials/nucleo_sanguijuela.tres",
	"res://resources/materials/nucleo_segadora.tres",
	"res://resources/materials/nucleo_acechador.tres",    # equivalente del de segadora
	# T2 techo global
	"res://resources/materials/nucleo_minotauro.tres",
	# T3+ APARCADOS. Sus bichos se fueron a los pisos hondos (ver constructos.tres) y estos se
	# fueron con ellos: siguen en la lista porque una partida vieja puede tener uno en el baul y
	# escalera_nucleos tiene que saber reconocerlo, pero su tier_equipo ya no es 2 y por eso
	# nucleo_vale los descarta contra cualquier pieza de las que hay hoy.
	"res://resources/materials/nucleo_golem.tres",        # T3 armadura
	"res://resources/materials/nucleo_bestia.tres",       # T3 armadura
	"res://resources/materials/nucleo_gargola.tres",      # T5 arma
	"res://resources/materials/nucleo_coloso.tres",       # T6 armadura
]
# Coste, en unidades (mismas que el resto del crafteo: puro 4 / intacto 3 / normal 2 / dañado 1).
# Las hebillas eran 3 y cada juego costaba 3 lingotes; al bajar la hebilla a 1 lingote se suben a
# 6 para que la mochila siga pidiendo metal de verdad (6 lingotes, algo menos que los 9 de antes).
const MOCHILA_COSTE := {"hebillas": 6, "correa": 3, "cuero": 6}
# En unidades (puro 4 / intacto 3 / normal 2 / dañado 1), como el resto del crafteo. 6 en total
# frente a las 15 de la mochila: es lo primero que se craftea y no puede pedir una expedicion entera.
#
# El FAROLILLO lleva HEBILLAS en vez de tablon. Cuando cada hebilla costaba 3 lingotes se le bajaba
# el metal a 3 para no cobrarselo dos veces; con la hebilla a 1 lingote vuelve al 4 + 2 de las demas.
const HERRAMIENTA_COSTE := {"metal": 4, "tablon": 2}


# --- MEJORAR una pieza con NUCLEOS ---
# Tope de mejoras de la pieza: lo MENOR entre lo que admite su rareza (huecos) y hasta donde
# deja llegar el nucleo que uses. Un nucleo de slime no te sube una legendaria mas alla de +3
# por muchos huecos que tenga: para eso hay que bajar a por bichos mas hondos.
func tope_mejoras(item: Resource, nucleo: MaterialData) -> int:
	if item == null:
		return 0
	var por_rareza: int = Upgrades.rareza_slots(int(Game.desgaste.meta_de(item)["rareza"]))
	if nucleo == null:
		return por_rareza
	return mini(por_rareza, maxi(0, nucleo.mejora_max))

# EL +N DE CUALQUIER COSA, que es lo que pinta la celda en su esquina. En el equipo son las mejoras
# que le han puesto (viven en su meta, por instancia); en una POCION es su nivel, que viaja en el
# nombre porque cada nivel es un .tres distinto (ver ConsumableData.plus). Se pregunta aqui y no en
# cada pantalla para que las dos clases de "+N" se pinten igual sin que nadie tenga que saber de
# donde sale cada una.
# EL BASTON YA NO ADMITE MEJORAS CUERPO A CUERPO (15/09/2026: "molestan y lo hacen confuso"; ahora tiene las
# mismas que la varita). Los que ya llevaran Agudeza o Peso las pierden y se les DEVUELVE lo que costaron
# -nucleos y material- y quedan esos huecos libres (decision del usuario).
#
# De UNA EN UNA DESDE ARRIBA: el coste de una mejora depende de que numero de mejora es (y el material, de la
# banda de ese nivel), no de su categoria, y el orden en que se pusieron no se apunta. Quitando la de mas
# arriba, la pieza queda exactamente como estaba antes de comprarla, y la forja dice lo que costo con sus
# mismas cuentas (nucleo_auto, materiales_mejora, Forge). Volver a subirla cuesta justo lo devuelto.
func _devolver_mejoras_melee_de_baston(it: WeaponData) -> void:
	var mj: Dictionary = Game.desgaste.meta_de(it)["mejoras"]
	var quitar: int = int(mj.get(Upgrades.AGUDEZA, 0)) + int(mj.get(Upgrades.PESO, 0))
	if quitar <= 0:
		return
	var nucleos_dev: int = 0
	var partes: PackedStringArray = []
	for _i in quitar:
		var cat: String = Upgrades.AGUDEZA if int(mj.get(Upgrades.AGUDEZA, 0)) > 0 else Upgrades.PESO
		mj[cat] = int(mj[cat]) - 1
		if int(mj[cat]) <= 0:
			mj.erase(cat)
		var nivel: int = mejoras_actuales(it)   # el nivel en el que se compro la que acabamos de quitar
		var nucleo: MaterialData = Game.materiales_taller.nucleo_auto(it)
		var n: int = 0
		if nucleo != null:
			n = Forge.nucleos_para_mejora(nivel, nucleo, it)
			Game.baul.anadir_de(nucleo, MaterialItem.Calidad.NORMAL, n)
			nucleos_dev += n
		var mats: Dictionary = materiales_mejora(it)
		var c: Dictionary = Forge.material_para_mejora(nivel, it, mats["metal"], mats["fibra"])
		_devolver_unidades(mats["metal"], int(c["metal"]))
		_devolver_unidades(mats["fibra"], int(c["fibra"]))
		partes.append("+%d: %d nucleo(s), %d metal, %d fibra" % [nivel + 1, n, int(c["metal"]), int(c["fibra"])])
	print("[herrero] %s pierde %d mejora(s) cuerpo a cuerpo y se devuelve lo que costaron: %d nucleo(s) (%s)" % [
		Game.escaparate.item_display_name(it), quitar, nucleos_dev, "; ".join(partes)])


func mejoras_actuales(item: Resource) -> int:
	if item is ConsumableData:
		return (item as ConsumableData).plus()
	# SIN META NO HAY MEJORAS, y no se le crea una para averiguarlo: meta_de() CREA la entrada si
	# falta, y la celda pregunta esto por CADA objeto de la rejilla -- materiales y cristales
	# incluidos --, asi que abrir el baul lleno metia cientos de entradas inutiles en item_meta.
	if not Game.desgaste.tiene_meta(item):
		return 0
	return Upgrades.total_mejoras(Game.desgaste.meta_de(item)["mejoras"])

# Nucleos (items, no unidades) que hay en el hogar de ese tipo.
func nucleos_en_hogar(nucleo: MaterialData) -> int:
	# Con un menu repintando, del recuento (ver abrir_recuento_hogar): Mejorar lo pregunta por pieza.
	if _recuento_abierto > 0 and nucleo != null:
		var suma: int = 0
		for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
				MaterialItem.Calidad.DANADO, MaterialItem.Calidad.ROTO]:
			suma += items_calidad_en_hogar(nucleo, int(cal))
		return suma
	return Game.baul.cantidad(nucleo)

# El MATERIAL que pide mejorar esta pieza: el mismo con el que se forjo y del MISMO tier, o sea
# {metal (lingote/chapa), fibra (madera/cuero)}. Cualquiera de los dos puede venir null si a ese
# tier no existe (la fibra de una armadura T2, hoy), y entonces la pieza no se puede mejorar.
func materiales_mejora(item: Resource) -> Dictionary:
	if item == null:
		return {"metal": null, "fibra": null}
	var tier: int = int(Game.desgaste.meta_de(item)["tier"])
	# AQUI es donde muerde el gate de banda (sub-tiers): mejorar pide el material de la banda que
	# cubre el nivel actual, no el mismo del principio. Forjar la pieza NO lo pide (ver
	# ingredientes_forja): el sub-tier es un peaje para SUBIRLA, no para fabricarla.
	var nivel: int = mejoras_actuales(item)
	var metales: Array = Game.materiales_taller.metales_forja_de(item)
	var metal: MaterialData = Game.materiales_taller._material_de(metales, tier, nivel)
	# EL FAROLILLO NO LLEVA FIBRA. Un arma pide madera y una armadura cuero porque tienen mango o
	# forro; un farolillo es hojalata y cristal. Pedirle madera seria inventarle una pieza que no
	# tiene solo para que encajara en el molde.
	if item is ToolData and (item as ToolData).es_lampara():
		return {"metal": metal, "fibra": null}
	# La fibra se busca con el metal de la MISMA banda; si no hay metal a esa altura tampoco hay
	# pieza que mejorar, y el null se propaga solo (puede_mejorar lo corta).
	return {"metal": metal, "fibra": Game.materiales_taller.fibra_de_forja(item, metal, nivel)}


# Lo que cuesta de METAL cada mejora del farolillo, en unidades. Plano: el nivel no lo sube.
const LAMPARA_MEJORA_METAL := 2

func es_lampara_item(item: Resource) -> bool:
	return item is ToolData and (item as ToolData).es_lampara()

# Todos los nucleos del juego, cargados. Hermana de escalera_nucleos pero SIN filtrar por pieza:
# la pareja se busca por BANDA, no por si el nucleo vale para lo que estas mejorando.
func todos_los_nucleos() -> Array:
	var out: Array = []
	for ruta in _NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null:
			out.append(n)
	return out

# La pareja del nucleo en la OTRA rama (slime<->rata, venenoso<->rey rata...). La pide el
# farolillo, que es la unica pieza que gasta una de cada.
func pareja_de_nucleo(nucleo: MaterialData) -> MaterialData:
	return Forge.pareja_nucleo(nucleo, todos_los_nucleos())


func puede_mejorar(item: Resource, nucleo: MaterialData) -> bool:
	if item == null or not Forge.nucleo_vale(nucleo, item, int(Game.desgaste.meta_de(item)["tier"])):
		return false
	# CANDADO de banda: cada nucleo solo vale para SU tramo de mejoras. nucleo_vale filtra por tier
	# y arma/armadura, pero NO por banda, asi que sin esto un nucleo superior (fuego, +6..+9) podia
	# financiar una mejora baja (+1) y encima barata. cubre_mejora corta ese abuso.
	if not nucleo.cubre_mejora(mejoras_actuales(item)):
		return false
	if mejoras_actuales(item) >= tope_mejoras(item, nucleo):
		return false
	if nucleos_en_hogar(nucleo) < Forge.nucleos_para_mejora(mejoras_actuales(item), nucleo, item):
		return false
	# Y el material de refuerzo (ver materiales_mejora). Los materiales van A Forge, no solo salen de
	# el: el coste se reparte dentro de la BANDA de ese material (sub-tier), y sin ellos no la sabe.
	var mats: Dictionary = materiales_mejora(item)
	if mats["metal"] == null:
		return false
	# EL FAROLILLO: uno de CADA rama y un poco de metal, plano. La pareja tiene que estar tambien
	# en el baul, y ese es el freno de verdad -- obliga a matar de las dos familias, no a farmear
	# la misma cien veces.
	if es_lampara_item(item):
		var otro: MaterialData = pareja_de_nucleo(nucleo)
		if otro == null:
			return false
		# Si la pareja es EL MISMO nucleo, es un comodin haciendo los dos papeles: cuenta como uno
		# y basta con tener ese. Pedir dos de un nucleo de jefe seria otro precio, no este.
		if otro != nucleo and nucleos_en_hogar(otro) < 1:
			return false
		return unidades_material_en_hogar(mats["metal"]) >= LAMPARA_MEJORA_METAL
	if mats["fibra"] == null:
		return false
	var c: Dictionary = Forge.material_para_mejora(mejoras_actuales(item), item,
		mats["metal"], mats["fibra"])
	return unidades_material_en_hogar(mats["metal"]) >= int(c["metal"]) \
		and unidades_material_en_hogar(mats["fibra"]) >= int(c["fibra"])

# Mete UNA mejora de la categoria `cat` en la pieza, gastando nucleos Y material. La meta va POR
# OBJETO (item_meta), y equip_meta apunta al MISMO dict: mejorar el arma que llevas puesta la
# mejora de verdad, sin tener que desequiparla.
func mejorar_item(item: Resource, cat: String, nucleo: MaterialData) -> bool:
	if not puede_mejorar(item, nucleo):
		return false
	var nivel: int = mejoras_actuales(item)
	var mats: Dictionary = materiales_mejora(item)
	if es_lampara_item(item):
		var otro: MaterialData = pareja_de_nucleo(nucleo)
		_consumir_nucleos(nucleo, 1)
		if otro != nucleo:
			_consumir_nucleos(otro, 1)
		_consumir_unidades(mats["metal"], LAMPARA_MEJORA_METAL)
		var mjf: Dictionary = Game.desgaste.meta_de(item)["mejoras"]
		mjf[Upgrades.LUMINOSIDAD] = int(mjf.get(Upgrades.LUMINOSIDAD, 0)) + 1
		print("[herrero] Mejoras %s con 1 x %s + 1 x %s + %d uds de %s -> luz +%d" % [
			str(item.get("nombre")), nucleo.nombre, otro.nombre, LAMPARA_MEJORA_METAL,
			(mats["metal"] as MaterialData).nombre, int(mjf[Upgrades.LUMINOSIDAD])])
		return true
	var cuesta: int = Forge.nucleos_para_mejora(nivel, nucleo, item)
	var c: Dictionary = Forge.material_para_mejora(nivel, item, mats["metal"], mats["fibra"])
	_consumir_nucleos(nucleo, cuesta)
	_consumir_unidades(mats["metal"], int(c["metal"]))
	_consumir_unidades(mats["fibra"], int(c["fibra"]))
	var mj: Dictionary = Game.desgaste.meta_de(item)["mejoras"]
	mj[cat] = int(mj.get(cat, 0)) + 1
	print("[herrero] Mejoras %s con %d x %s + %d uds de %s + %d uds de %s -> %s +%d" % [
		str(item.get("nombre")), cuesta, nucleo.nombre,
		int(c["metal"]), (mats["metal"] as MaterialData).nombre,
		int(c["fibra"]), (mats["fibra"] as MaterialData).nombre,
		Upgrades.cat_nombre(cat), int(mj[cat])])
	return true

# ============================================================
#  FUNDIR EQUIPO: deshacer una pieza y recuperar la mitad del material
#  Hasta ahora la unica salida para el equipo que no querias era venderlo. Fundirlo le da una
#  segunda vida al material, nucleos incluidos si la habias mejorado. La math vive en Forge.
# ============================================================

# ¿Lo lleva puesto ALGUIEN? No se funde ni se vende lo que alguien tiene encima: primero se lo quita.
# Mira a la PLANTILLA entera, no solo al lider: el baul es comun, y hasta que hubo grupo esto solo
# preguntaba por el que iba en cabeza, asi que la armadura que llevaba puesta un compañero salia como
# libre en la tienda y en el herrero. Se la vendias y seguia peleando con ella.
# Las HERRAMIENTAS entran por su propia via (herramienta_equipada) y no por quien_lleva: como la
# mochila, no son de una PERSONA sino del grupo, asi que no estan en el equip_meta de nadie.
func item_equipado(item: Resource) -> bool:
	if item == null:
		return false
	if item is ToolData:
		return Game.utiles.herramienta_equipada(item as ToolData)
	return item == Game.mochila_equipo or quien_lleva(item) != null


# Le quita TODO lo que lleva puesto y lo devuelve al baul comun (donde ya estaba: el equipo son
# referencias, no copias). Devuelve cuantas piezas se le han quitado.
#
# Hace falta porque guardar a alguien en el Hogar NO le desequipa (lo suyo sigue siendo suyo, que es
# lo que se quiere: al volver a bajarlo sigue vestido). Pero entonces su equipo se queda bloqueado
# para el resto -no se vende, no se funde, no se le pone a otro sin robarselo- y no habia forma de
# recuperarlo sin volver a meterlo en el equipo.
func desequipar_todo(pj: PersonajeData) -> int:
	if pj == null or Game.encargos_grupo.esta_de_encargo(pj):
		return 0   # quien esta fuera se lleva su equipo puesto
	var n: int = 0
	for slot in EQUIP_SLOTS:
		if pj.get("equipped_" + slot) != null:
			pj.set("equipped_" + slot, null)
			pj.equip_meta[slot] = Game.desgaste._meta_por_defecto()
			n += 1
	if n > 0:
		print("[equipo] %s deja %d pieza%s en el baul" % [pj.nombre, n, "" if n == 1 else "s"])
	return n


# QUIEN lo lleva puesto (null = nadie). Lo usan los avisos de la UI para poder decir el nombre en vez
# de un "esta equipado" a secas, que con un grupo no dice nada.
func quien_lleva(item: Resource) -> PersonajeData:
	if item == null:
		return null
	for pj in Game.plantilla:
		for slot in EQUIP_SLOTS:
			if pj.get("equipped_" + slot) == item:
				return pj
	return null


func puede_fundir(item: Resource) -> bool:
	if item == null or item_equipado(item):
		return false
	# Se pregunta al array de SU clase. Los tres estan TIPADOS, y un .has() con un objeto que no
	# hereda del tipo del array no devuelve false: escupe un error del motor por cada llamada.
	if item is ArmorData:
		return Game.owned_armor.has(item)
	if item is BackpackData:
		return Game.owned_mochilas.has(item)
	if item is ToolData:
		return Game.owned_tools.has(item)
	return Game.owned_weapons.has(item)


# Lo que SACARIAS de fundirla, sin fundirla (la UI pinta esto antes de que le des al boton).
# {"materiales": [{material, uds}...], "nucleos": {mat: n}}. Los materiales son los mismos con los
# que se forja (metal del tier, madera del tier, cuero base), cada uno a la mitad.
func fundir_devuelve(item: Resource) -> Dictionary:
	# MOCHILA: no pasa por Forge.coste (que deduce la receta de la CLASE y a una mochila la tomaria
	# por un arma, devolviendo metal que no lleva). Su receta es MOCHILA_COSTE, y se descose con la
	# misma tasa de recuperacion que todo lo demas.
	#
	# Lo que sale son LINGOTES y CUERO, no las piezas intermedias: descoser una mochila te deja la
	# materia prima, no un puñado de hebillas y correas sueltas que solo valen para volver a coser
	# otra. Asi lo recuperado sirve para cualquier cosa. Las hebillas vuelven al lingote de su tier
	# (materiales_mejora da el LINGOTE para todo lo que no es armadura) y la correa vuelve a cuero,
	# que es de lo que esta hecha. Tampoco lleva nucleos: no se mejora, no hay escalera que rehacer.
	if item is BackpackData:
		var mats: Array = []
		var lingote: MaterialData = materiales_mejora(item)["metal"]
		var uds_metal: int = int(floor(float(MOCHILA_COSTE["hebillas"]) * Forge.RECUPERACION))
		if lingote != null and uds_metal > 0:
			mats.append({"material": lingote, "uds": uds_metal})
		var uds_cuero: int = int(floor(
			float(int(MOCHILA_COSTE["correa"]) + int(MOCHILA_COSTE["cuero"])) * Forge.RECUPERACION))
		# El cuero que sale es el de SU tier, no el de T1: una mochila T2 se cose con curtido de T2 y
		# descoserla tiene que devolver eso mismo. Si ese tier no tiene curtido propio, cae al de T1.
		var cue_dev: MaterialData = Game.materiales_taller.cuero_de_tier(int(Game.desgaste.meta_de(item)["tier"]))
		if cue_dev == null:
			cue_dev = Game.materiales_taller.cuero_forja()
		if uds_cuero > 0 and cue_dev != null:
			mats.append({"material": cue_dev, "uds": uds_cuero})
		return {"materiales": mats, "nucleos": {}}
	# HERRAMIENTA: mismo caso que la mochila (coste propio, sin nucleos porque no se mejora). Lo que
	# vuelve es el lingote de SU BANDA, no el de la banda base: si forjaste el pico con cobre
	# profundo, deshacerlo tiene que devolver cobre profundo o seria una forma de degradar material
	# caro a base. La banda vive en la meta desde que se fabrico.
	if item is ToolData:
		var mats_t: Array = []
		var met_t: MaterialData = Game.materiales_taller._lingote_de_banda(int(Game.desgaste.meta_de(item)["tier"]),
			int(Game.desgaste.meta_de(item).get("banda", 0)))
		var uds_met: int = int(floor(float(HERRAMIENTA_COSTE["metal"]) * Forge.RECUPERACION))
		if met_t != null and uds_met > 0:
			mats_t.append({"material": met_t, "uds": uds_met})
		var uds_tab: int = int(floor(float(HERRAMIENTA_COSTE["tablon"]) * Forge.RECUPERACION))
		var tab_t: MaterialData = Game.materiales_taller.tablon_de_tier(int(Game.desgaste.meta_de(item)["tier"]))
		if tab_t != null and uds_tab > 0:
			mats_t.append({"material": tab_t, "uds": uds_tab})
		return {"materiales": mats_t, "nucleos": {}}
	var mejoras: int = mejoras_actuales(item)
	# La escalera de metales va DENTRO: el coste de cada mejora se reparte en la banda de su
	# sub-tier, asi que sin ella fundir devolveria de mas en las bandas hondas (material infinito).
	var f: Dictionary = Forge.fundir_material(item, mejoras, Game.materiales_taller.escalera_metal(item))
	var tier: int = int(Game.desgaste.meta_de(item)["tier"])
	var metal_mat: MaterialData = materiales_mejora(item)["metal"]   # el metal de SU tier
	# En el arco y la ballesta el "metal" de la mejora es el tablon: el metal de su RECETA es el lingote.
	if Forge.es_de_distancia(item):
		metal_mat = Game.materiales_taller._material_de(Game.materiales_taller.lingotes_forja(), tier, -1)
	var materiales: Array = []
	if int(f["metal"]) > 0 and metal_mat != null:
		materiales.append({"material": metal_mat, "uds": int(f["metal"])})
	if int(f["madera"]) > 0:
		var mad: MaterialData = Game.materiales_taller.madera_de_tier(tier)
		if mad != null:
			materiales.append({"material": mad, "uds": int(f["madera"])})
	if int(f["cuero"]) > 0:
		# El curtido de SU tier, como el metal y la madera de arriba (antes salia siempre el de T1).
		var cue: MaterialData = Game.materiales_taller.cuerda_de_tier(tier) if Forge.es_de_distancia(item) \
			else Game.materiales_taller.fibra_armadura_de_tier(item, tier)
		if cue == null:
			cue = Game.materiales_taller.cuero_forja()
		if cue != null:
			materiales.append({"material": cue, "uds": int(f["cuero"])})
	return {
		"materiales": materiales,
		"nucleos": Forge.fundir_nucleos(Game.materiales_taller.escalera_nucleos(item), mejoras),
	}


# Funde la pieza: se va del baul y el material vuelve al hogar. Devuelve false si no se podia.
func fundir_item(item: Resource) -> bool:
	if not puede_fundir(item):
		return false
	var d: Dictionary = fundir_devuelve(item)
	# El nombre, ANTES de borrar la meta: item_display_name la lee para el tier y la rareza, y
	# sin ella la pieza que acabas de deshacer sale en el log como una comun T1 cualquiera.
	var nombre: String = Game.escaparate.item_display_name(item)

	# Cada array esta TIPADO (owned_armor es Array[ArmorData]), asi que pasarle un arma a erase()
	# no es un no-op: revienta con un error de TypedArray. Se borra del que le toca.
	if item is ArmorData:
		Game.owned_armor.erase(item)
	elif item is BackpackData:
		Game.owned_mochilas.erase(item)
	elif item is ToolData:
		Game.owned_tools.erase(item)
	else:
		Game.owned_weapons.erase(item)
	Game.item_meta.erase(item)

	var partes: PackedStringArray = []
	for m in (d["materiales"] as Array):
		_devolver_unidades(m["material"], int(m["uds"]))
		partes.append("%d uds de %s" % [int(m["uds"]), (m["material"] as MaterialData).nombre])
	var nucleos: Dictionary = d["nucleos"]
	for n in nucleos:
		Game.baul.anadir_de(n, MaterialItem.Calidad.NORMAL, int(nucleos[n]))

	print("[herrero] Fundes %s -> %s, %d núcleo(s)" % [
		nombre, ", ".join(partes) if partes.size() > 0 else "nada", _total_nucleos(nucleos)])
	return true


func _total_nucleos(nucleos: Dictionary) -> int:
	var n: int = 0
	for k in nucleos:
		n += int(nucleos[k])
	return n


# Mete `uds` unidades de un material en el baul, en el MENOR numero de piezas posible: piezas
# normales (2 uds) y, si sobra una unidad suelta, una dañada. No se devuelven intactas: lo que
# sale de una pieza fundida es chatarra reaprovechable, no material de primera.
func _devolver_unidades(mat: MaterialData, uds: int) -> void:
	if mat == null or uds <= 0:
		return
	Game.baul.anadir_de(mat, MaterialItem.Calidad.NORMAL, uds / 2)
	if uds % 2 == 1:
		Game.baul.anadir_de(mat, MaterialItem.Calidad.DANADO)
	Game.materiales_taller.descubrir(mat)


# Quita n nucleos del hogar, los PEORES primero (dañado antes que intacto): un nucleo es un
# permiso, no un ingrediente de calidad, asi que no tiene sentido quemar los buenos.
func _consumir_nucleos(nucleo: MaterialData, n: int) -> void:
	var orden: Array = [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.INTACTO]
	var restan: int = n
	for cal in orden:
		if restan <= 0:
			break
		restan -= Game.baul.quitar_material(nucleo, int(cal), restan)


# Quita `uds` UNIDADES de un material del hogar, gastando lo PEOR primero. Es lo que usa la
# MEJORA, y por eso no hay selector de calidades como en la forja: ahi la calidad decide la
# rareza y tienes que poder elegir, pero la rareza de una pieza ya forjada no se toca, asi que
# meter material bueno a reforzarla no te daria nada. Se gasta la morralla y punto.
func _consumir_unidades(mat: MaterialData, uds: int) -> void:
	if mat == null or uds <= 0:
		return
	var orden: Array = [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
		MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]
	var restan: int = uds
	for cal in orden:
		var por_pieza: int = MaterialItem.crear(null, int(cal)).unidades_crafteo()
		while restan > 0 and Game.baul.quitar_material(mat, int(cal), 1) == 1:
			restan -= por_pieza


# ============================================================
#  CRAFTEO (boticaria): pociones a partir de materiales del HOGAR
#  Los materiales salen del baul (Game.baul), no de la bolsa: craftear es una
#  actividad de pueblo. La CALIDAD no cambia la receta, cambia cuantos items hacen falta
#  (un intacto = 3 unidades, normal = 2, dañado = 1; ver MaterialItem.unidades_crafteo).
# ============================================================

# Unidades DISPONIBLES de un material en el baul del Hogar (suma de calidades).
func unidades_material_en_hogar(mat: MaterialData) -> int:
	if mat == null:
		return 0
	return Game.baul.unidades(mat)


# EL RECUENTO DEL BAUL, mientras un menu repinta. Contar recorre el baul ENTERO, y un menu de oficio
# pregunta cientos de veces por repintado (cada receta, cada ingrediente, cada calidad): con el mundo
# compartido del usuario (19.000 materiales) la cocina tardaba 1,25 s en cambiar de tier y 1 s en
# elegir una receta. Con esto se cuenta UNA vez y se responde del diccionario.
#
# Solo vale mientras nada toca el baul, por eso va ACOTADO: el menu lo abre al empezar a repintar y lo
# cierra al acabar (pintar solo lee). Fabricar, curtir... pasan fuera, con el recuento cerrado. Se
# anida (un repintado dentro de otro) con el contador. Y por si algo llegara a tocar el baul con el
# recuento abierto, se rehace solo si el baul ha cambiado de tamaño (ver items_calidad_en_hogar).
var _recuento_hogar: Dictionary = {}   # mat_id -> {calidad: n}
var _recuento_abierto: int = 0
var _recuento_tam: int = -1            # la version del baul al contar (Monton.version)

func abrir_recuento_hogar() -> void:
	_recuento_abierto += 1
	# PEREZOSO: no se cuenta hasta la primera pregunta (el -1 no coincide nunca con el tamaño). Muchas
	# pestañas no preguntan nada, y contar diecinueve mil para nada eran 11 ms por repintado.
	if _recuento_abierto == 1:
		_recuento_tam = -1


func _contar_hogar() -> void:
	_recuento_hogar.clear()
	_recuento_tam = Game.baul.version
	for it in Game.baul.montones():
		if it == null or it.data == null:
			continue
		var por_cal: Dictionary = _recuento_hogar.get(it.data.id, {})
		if por_cal.is_empty():
			_recuento_hogar[it.data.id] = por_cal
		por_cal[int(it.calidad)] = int(por_cal.get(int(it.calidad), 0)) + int(it.n)


func cerrar_recuento_hogar() -> void:
	_recuento_abierto = maxi(0, _recuento_abierto - 1)
	if _recuento_abierto == 0:
		_recuento_hogar.clear()


# Cuantos ITEMS de un material Y calidad concreta hay en el baul (tope del contador de la UI).
func items_calidad_en_hogar(mat: MaterialData, cal: int) -> int:
	if mat == null:
		return 0
	if _recuento_abierto > 0:
		if Game.baul.version != _recuento_tam:
			_contar_hogar()
		return int((_recuento_hogar.get(mat.id, {}) as Dictionary).get(int(cal), 0))
	return Game.baul.cantidad(mat, int(cal))


# DISPONIBLE para MI: lo que hay en el baul menos lo que otros humanos tienen RESERVADO ahora mismo
# (profesiones concurrentes, ver Net.hogar.reservado_por_otros). Es lo que la UI enseña y el tope de los
# steppers; el consumo real sigue viendo el baul entero bajo el candado. En solitario == items_*.
func disponible_calidad_en_hogar(mat: MaterialData, cal: int) -> int:
	if mat == null:
		return 0
	return maxi(0, items_calidad_en_hogar(mat, cal) - Net.hogar.reservado_por_otros(str(mat.id), int(cal)))


# Gemelo en UNIDADES DE FORJA (puro 4 / intacto 3...): resta lo reservado por otros calidad a calidad.
func disponible_unidades_material_en_hogar(mat: MaterialData) -> int:
	if mat == null:
		return 0
	var total: int = 0
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
			MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]:
		var libres: int = disponible_calidad_en_hogar(mat, int(cal))
		if libres > 0:
			total += libres * MaterialItem.crear(null, int(cal)).unidades_crafteo()
	return total


# Unidades que aporta un item segun su calidad (puro 4 / intacto 3 / normal 2 / dañado 1).
# Es la MISMA tabla que MaterialItem.unidades_crafteo(), y tiene que seguir siendolo: aqui se
# olvidaba el PURO y devolvia 0, asi que un lingote puro (el que saca la Metalurgia alta, el
# mejor material del juego) contaba como NADA al forjar. El premio del oficio no valia nada.
func _uds_calidad(cal: int) -> int:
	match cal:
		MaterialItem.Calidad.PURO: return 4
		MaterialItem.Calidad.INTACTO: return 3
		MaterialItem.Calidad.NORMAL: return 2
		MaterialItem.Calidad.DANADO: return 1
		_: return 0


# Unidades sumadas por una entrada de seleccion {calidad: cantidad}.
func _uds_de_seleccion(dict: Dictionary) -> int:
	var u: int = 0
	for cal in dict:
		u += int(dict[cal]) * _uds_calidad(int(cal))
	return u


# ¿Es valida ESTA seleccion para fabricar `veces` pociones? La 'seleccion' es un Array
# paralelo a receta.ingredientes; cada entrada un {calidad: cantidad} POR POCION. Vale si:
# hay `veces` pociones base (si es mejora), cada ingrediente llega a sus unidades (se permite
# pasarse) y hay stock para `veces` × lo elegido de cada calidad.
# Cuantas POCIONES completas cubre esta seleccion = min por ingrediente de (unidades
# elegidas / unidades por poción). Meter 6 uds en una receta de 3 -> 2 pociones. Acotado por
# el stock (no puedes elegir mas de lo que tienes) y, si es mejora, por las pociones base.
func pociones_de_seleccion(receta: RecipeData, seleccion: Array) -> int:
	if receta == null or receta.resultado == null:
		return 0
	if seleccion.size() < receta.ingredientes.size():
		return 0
	var n: int = 1000000
	var hubo: bool = false
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null or ing.unidades <= 0:
			continue
		hubo = true
		var dict: Dictionary = seleccion[i]
		for cal in dict:
			if int(dict[cal]) > items_calidad_en_hogar(ing.material, int(cal)):
				return 0   # pides mas de lo que tienes
		n = mini(n, _uds_de_seleccion(dict) / ing.unidades)
	if not hubo:
		return 0
	if receta.es_mejora():
		n = mini(n, int(Game.consumables.get(receta.pocion_base, 0)))
	return maxi(0, n)


# ¿Se puede fabricar al menos UNA poción con esta seleccion?
func seleccion_valida(receta: RecipeData, seleccion: Array) -> bool:
	return pociones_de_seleccion(receta, seleccion) >= 1


# Lo que se va a gastar DE VERDAD de cada ingrediente (array paralelo a receta.ingredientes).
# Es la seleccion recortada a lo justo para las n pociones que salen: el resto se queda en el
# baul. Lo usa el crafteo y lo pinta el menu, para que lo que ves sea lo que se gasta.
func gasto_crafteo(receta: RecipeData, seleccion: Array) -> Array:
	var out: Array = []
	var n: int = pociones_de_seleccion(receta, seleccion)
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null or i >= seleccion.size():
			out.append({})
			continue
		out.append(Game.forja.recortar_seleccion(seleccion[i], n * ing.unidades))
	return out


# BONUS DE DOBLE: probabilidad de que la receta rinda 2 pociones en vez de 1, segun la
# calidad MEDIA (ponderada por unidades) de los materiales que ELIGES. Premia meter buen
# material: todo intacto -> MAX_PROB_DOBLE; baja con calidades peores; todo dañado -> 0%.
# No cuenta la poción base de una mejora (no es un material).
const MAX_PROB_DOBLE := 0.25   # tope: usando SOLO intactos

func prob_doble_desde_seleccion(receta: RecipeData, seleccion: Array) -> float:
	if receta == null:
		return 0.0
	var suma_score: float = 0.0
	var suma_uds: float = 0.0
	for i in mini(seleccion.size(), receta.ingredientes.size()):
		var dict: Dictionary = seleccion[i]
		for cal in dict:
			var cant: int = int(dict[cal])
			if cant <= 0:
				continue
			var u: float = float(_uds_calidad(int(cal))) * float(cant)
			suma_score += Game.botica._score_calidad(int(cal)) * u
			suma_uds += u
	if suma_uds <= 0.0:
		return 0.0
	# El OFICIO (Mezcla en la boticaria, Cocina en el cocinero) suma un bonus por su rango a la
	# prob. de doble (misma curva exp->bonus que la Herrería). Sin la habilidad, el factor es 0.
	return clampf(MAX_PROB_DOBLE * (suma_score / suma_uds)
		+ Forge.bonus_herreria(Game.materiales_taller._oficio_taller_activo(receta)), 0.0, 1.0)


# La prob. de doble de CADA una de las `n` piezas que salen, repartiendo lo que se gasta en lotes
# (ver lotes_de_seleccion). Lo usan el crafteo y el menu, para que lo que ves sea lo que se tira:
# antes se pintaba y se tiraba UNA media de toda la tanda, y las piezas hechas con el material bueno
# pagaban el malo de las demas.
func probs_doble_por_pieza(receta: RecipeData, gasto: Array, n: int) -> Array:
	var out: Array = []
	if receta == null or n <= 0:
		return out
	var uds_pieza: Array = []
	for ing in receta.ingredientes:
		uds_pieza.append(0 if ing == null else int(ing.unidades))
	# El oficio suma igual a todas: lo que cambia por pieza es la calidad del material.
	var bono: float = Forge.bonus_herreria(Game.materiales_taller._oficio_taller_activo(receta))
	for lote in Game.forja.lotes_de_seleccion(gasto, uds_pieza, n):
		out.append(clampf(MAX_PROB_DOBLE * Game.forja.score_uds(lote) + bono, 0.0, 1.0))
	return out


# Los LOTES de una tanda de forja (uno por pieza), para que el menu pinte la rareza de cada una con
# el mismo reparto con el que se va a forjar. Hermana de probs_doble_por_pieza: parte de lo que se
# va a GASTAR (el total recortado a la tanda), igual que forjar_tanda.
func lotes_forja(base: Resource, metal: MaterialData, selecciones: Array, n: int) -> Array:
	var ings: Array = Game.materiales_taller.ingredientes_forja(base, metal)
	if ings.is_empty() or selecciones.size() != ings.size() or n <= 0:
		return []
	var uds_pieza: Array = []
	var gastos: Array = []
	for i in ings.size():
		uds_pieza.append(int(ings[i]["uds"]))
		gastos.append(Game.forja.recortar_seleccion(selecciones[i], int(ings[i]["uds"]) * n))
	return Game.forja.lotes_de_seleccion(gastos, uds_pieza, n)

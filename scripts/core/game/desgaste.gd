# ============================================================
# EL ESTADO DE CADA PIEZA: tier, rareza, mejoras, durabilidad y reparar
# ============================================================
extends Node


# --- TIER de equipo: multiplicador del RAW (sin duplicar .tres) ---
# Mejorar la MISMA arma/armadura = subir su tier. GEOMETRICO: tier^(t-1). Solo
# escala NUMEROS (raw del arma, DEF de la armadura), SIN techo; NO toca la
# reduccion % (acotada por tipo) ni la identidad (motion_value/velocidad). Deja
# listo el enganche para la tienda/crafteo futuros. Provisional; se afina con Excel.
const TIER_GROWTH := 2.2   # t1 x1, t2 x2.2, t3 x4.84

func tier_mult(tier: int) -> float:
	return pow(TIER_GROWTH, float(maxi(tier, 1) - 1))

# ¿Tiene meta propia (pieza forjada, tuya o ajena)? Pregunta sin crearla, a diferencia de meta_de.
func tiene_meta(item: Resource) -> bool:
	return item != null and (Game.item_meta.has(item) or item.has_meta(Game.META_AJENA))

# La meta si la tiene (tuya o ajena), o {} si no: LEER sin crear. Para quien pregunta por cualquier objeto
# (runas, fichas, celdas) y no debe dejar metas por defecto colgando como haria meta_de.
func meta_si_hay(item: Resource) -> Dictionary:
	if item == null:
		return {}
	if item.has_meta(Game.META_AJENA):
		return item.get_meta(Game.META_AJENA)
	return Game.item_meta.get(item, {})

# Meta de un item, creandola por defecto (T1/Comun/sin mejoras) la primera vez.
func meta_de(item: Resource) -> Dictionary:
	if item == null:
		return _meta_por_defecto()
	if item.has_meta(Game.META_AJENA):
		return item.get_meta(Game.META_AJENA)
	if not Game.item_meta.has(item):
		Game.item_meta[item] = _meta_por_defecto()
	return Game.item_meta[item]

# 'banda' = el sub-tier del MINERAL con el que se hizo (su mejora_min: 0 en bruto, 3 veteado,
# 9 profundo). Hoy solo lo usan las HERRAMIENTAS, donde decide cuantos golpes te ahorras
# (Upgrades.TOOL_GOLPES_MENOS); en armas y armaduras se queda en 0 y no lo lee nadie.
#
# Todo el que lo lea tiene que hacerlo con int(m.get("banda", 0)) y NUNCA con m["banda"]: las metas
# de las partidas guardadas antes del 29/07 no lo traen. Por eso tampoco hace falta migracion ni
# subir VERSION_ACTUAL — meta_datos se guarda como Array de dicts duplicados, no como lista de
# campos, asi que una clave nueva viaja sola.
func _meta_por_defecto() -> Dictionary:
	return {"tier": 1, "rareza": Upgrades.Rareza.COMUN, "mejoras": {}, "durabilidad": 1.0, "banda": 0}


func _meta(slot: String, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if not p.equip_meta.has(slot):
		p.equip_meta[slot] = _meta_por_defecto()   # personaje recien contratado / slot nuevo
	return p.equip_meta[slot]


# El objeto equipado en un slot de un personaje (o null). Directo sobre el pj y no via las
# propiedades equipped_*, que delegan en el LIDER: aqui hace falta el de cualquier miembro.
func _item_equipado_de(slot: String, pj: PersonajeData) -> Resource:
	if pj == null:
		return null
	match slot:
		"main": return pj.equipped_main
		"off":  return pj.equipped_off
		_:      return pj.get("equipped_" + slot) as Resource


# RE-ALIASA equip_meta con item_meta tras cargar la partida. Al equipar, equip_meta[slot] y
# item_meta[objeto] son EL MISMO dict (ver equipar_arma/armadura), pero al cargar se reconstruyen
# como copias profundas SEPARADAS: a partir de ahi divergen, y reparar/desgastar (que escriben en
# equip_meta) no se veian en inventario/ficha (que leen item_meta). Aqui se re-apunta cada slot
# equipado de CADA miembro del grupo al mismo dict de su objeto en item_meta, restaurando la
# invariante que el resto del codigo da por hecha. item_meta es del baul compartido, asi que el
# objeto que lleve cualquiera esta en el.
func _realinear_equip_meta() -> void:
	for pj in Game.party:
		if pj == null:
			continue
		for slot in Game.mejora.EQUIP_SLOTS:
			var item: Resource = _item_equipado_de(slot, pj)
			if item != null and Game.item_meta.has(item):
				pj.equip_meta[slot] = Game.item_meta[item]   # misma instancia: vuelven a ir a la par
func equip_tier(slot: String, pj: PersonajeData = null) -> int:
	return int(_meta(slot, pj)["tier"])
func equip_rareza(slot: String, pj: PersonajeData = null) -> int:
	return int(_meta(slot, pj)["rareza"])
func equip_mejoras(slot: String, pj: PersonajeData = null) -> Dictionary:
	return _meta(slot, pj)["mejoras"]

# ============================================================
#  DURABILIDAD / MANTENIMIENTO
#  El equipo se gasta al usarlo (arma por golpe dado, armadura por golpe recibido), penaliza
#  en combate segun lo gastado (con TOPE) y se ROMPE al llegar a 0 (penalizacion en acantilado).
#  Se repara pagando en el Herrero. La durabilidad vive en la meta por instancia (fraccion
#  0..1, 1.0 = llena), asi persiste sola y la comparten el item equipado y su copia del baul.
#  Guardamos FRACCION (no puntos): la mejora de Durabilidad sube el MAXIMO y hace que cada
#  golpe reste MENOS fraccion (dura mas), sin que reparar por % cueste mas por tener mas maximo.
# ============================================================
# El MAXIMO se monta TODO por PORCENTAJES sobre una base pequeña (ver max_durabilidad):
#   base × (tier) × (mejoras de Durabilidad) × (rareza)
# Por porcentajes A PROPOSITO: con bonos FLAT, un +30 se notaba cada vez menos segun crecia la
# base (sobre 100 es +30%, sobre una t2 de 140 ya solo +21%). Multiplicando, una mejora de
# Durabilidad rinde SIEMPRE lo mismo (+30%) la metas en una t1 comun o en una t3 obra maestra.
const DURABILIDAD_BASE := 10.0         # puntos de aguante de un item T1 COMUN sin mejoras
const DURABILIDAD_TIER_PCT := 0.40     # +40% de aguante por cada tier por encima de T1
const DURABILIDAD_MEJORA_PCT := 0.30   # +30% de aguante por cada mejora de Durabilidad
# Desgaste en PUNTOS (se convierte a fraccion dividiendo por el maximo, asi mas maximo = dura
# mas). A escala de la base de 10: un arma T1 comun aguanta 10/0.08 = 125 golpes (~1 expedicion).
# DUPLICADO (playtest): el equipo apenas se gastaba y reparar no llegaba a ser una decision.
const DESGASTE_ARMA := 0.08            # puntos que pierde el arma por golpe DADO (era 0.04)
const DESGASTE_ARMOR := 0.16           # puntos que pierde CADA pieza por golpe RECIBIDO (era 0.08)
const PENAL_MAX := 0.25                # tope de penalizacion mientras esta gastada (no rota)
const PENAL_ROTO := 0.75               # penalizacion al estar ROTA (acantilado): rinde el 25%
# Precio de reparar = coste_full × (% roto). Reparar por fraccion hace que mas maximo NO encarezca.
#
# El TIER va GEOMETRICO, no lineal. Antes era (1 + tier × 0.5), o sea que reparar un T2 costaba
# solo un x1.33 de un T1 (68 -> 90) mientras los ingresos de su zona se multiplicaban por ~7: en el
# piso 7 reparar la pieza entera valia menos de medio cristal y el mantenimiento dejaba de existir.
#
# El 3.3 NO es a ojo: es la misma escala que T2_PRECIO_MULT, que el juego ya deriva de la capacidad
# adquisitiva de los pisos 7-12 (cristales de categoria 8-9 = 256-324 frente a los 100-144 de la
# zona T1). Reparar es un servicio que te cobra el herrero, asi que sigue la escala de lo que cobra
# un tendero por tier y no la de la potencia (TIER_GROWTH 2.2). Con esto reparar cuesta ~1 cristal
# de la zona en los tres tiers, que es la proporcion que el T1 ya tenia.
#
# Es constante APARTE de T2_PRECIO_MULT a proposito, por lo mismo que aquella lo es de TIER_GROWTH:
# hablan de cosas distintas (una es el recargo del mostrador T2, esta el escalon por tier del
# herrero) y unificarlas ata dos balances que hay que poder mover por separado.
const REPARA_BASE := 67.5              # coste de reparar un T1 entero (era 45 x el factor lineal)
const REPARA_TIER_MULT := 3.3          # x3.3 por cada tier: T1 68, T2 223, T3 735
const REPARA_K_MEJ := 0.12

# Maximo de durabilidad (en puntos) de un slot equipado (arma o pieza de armadura, mismo modelo).
# TODO multiplicativo: el TIER, las mejoras de Durabilidad y la RAREZA son porcentajes sobre la
# base, asi cada uno rinde lo mismo en proporcion sin importar lo alto que este ya el maximo.
# Mas maximo = dura mas y cada golpe resta menos fraccion; NO encarece reparar (el precio es por
# % roto), asi que tier/rareza ademas abaratan el mantenimiento (reparas menos veces).
func max_durabilidad(slot: String, pj: PersonajeData = null) -> float:
	var tier: int = maxi(equip_tier(slot, pj), 1)
	var n: int = int((equip_mejoras(slot, pj) as Dictionary).get(Upgrades.DURABILIDAD, 0))
	var pieza: ArmorData = _pieza_equipada(slot, pj)
	return DURABILIDAD_BASE \
		* (1.0 + float(tier - 1) * DURABILIDAD_TIER_PCT) \
		* (1.0 + float(n) * DURABILIDAD_MEJORA_PCT) \
		* Upgrades.rareza_mult(equip_rareza(slot, pj)) \
		* (pieza.durabilidad_mult if pieza != null else 1.0)

# Maximo de durabilidad (en puntos) de un OBJETO del baul, de su propia meta. Espejo de
# max_durabilidad(slot, pj) pero por objeto: sirve para el menu de Mejora, donde la pieza puede no
# estar equipada y hay que enseñar cuanto sube el aguante una mejora de Durabilidad.
func max_durabilidad_item(item: Resource) -> float:
	if item == null:
		return 0.0
	var m: Dictionary = meta_de(item)
	var tier: int = maxi(int(m.get("tier", 1)), 1)
	var n: int = int((m.get("mejoras", {}) as Dictionary).get(Upgrades.DURABILIDAD, 0))
	return DURABILIDAD_BASE \
		* (1.0 + float(tier - 1) * DURABILIDAD_TIER_PCT) \
		* (1.0 + float(n) * DURABILIDAD_MEJORA_PCT) \
		* Upgrades.rareza_mult(int(m.get("rareza", 0))) \
		* ((item as ArmorData).durabilidad_mult if item is ArmorData else 1.0)

# Fraccion de durabilidad de un slot (1.0 llena, 0.0 rota). Retrocompat: sin la clave = llena.
func durabilidad_slot(slot: String, pj: PersonajeData = null) -> float:
	return clampf(float(_meta(slot, pj).get("durabilidad", 1.0)), 0.0, 1.0)

# Fraccion de durabilidad de un OBJETO (baul o equipado), de su propia meta. Para la UI.
func durabilidad_item(item: Resource) -> float:
	return clampf(float(meta_de(item).get("durabilidad", 1.0)), 0.0, 1.0)

# Texto de durabilidad de un item para las fichas/inventario/herrero: "87%" o "ROTO".
func durabilidad_txt_item(item: Resource) -> String:
	if item == null:
		return "—"
	var frac: float = durabilidad_item(item)
	return "ROTO" if frac <= 0.0 else "%d%%" % int(round(frac * 100.0))

# Color para el texto de durabilidad segun lo gastada (verde llena -> ambar -> rojo casi rota).
func durabilidad_color(item: Resource) -> Color:
	var f: float = durabilidad_item(item)
	if f <= 0.30:
		return Color(0.90, 0.35, 0.30)   # rojo: casi rota / rota
	if f <= 0.60:
		return Color(0.95, 0.75, 0.30)   # ambar: gastada
	return Color(0.55, 0.80, 0.55)       # verde: bien

# --- LAS DOS ESCALERAS DE COLOR DEL HUD -------------------------------------------------------
# Las dos cuentan lo mismo -"como de mal vas"- y por eso acaban las dos en rojo, pero recorren el
# camino al reves: la mochila se LLENA (blanco vacio -> rojo a tope) y el equipo se GASTA (blanco
# nuevo -> rojo roto). Van juntas aqui para que nadie las separe.
#
# Son APARTE de durabilidad_color (arriba) a proposito: aquella tiñe TEXTO en los menus, donde
# verde/ambar/rojo es la convencion de toda la vida y un texto blanco no diria nada. Estas tiñen un
# DIBUJO, y ahi el blanco es justo lo que lee como "metal sano".

# Interpola entre paradas [[x, Color], ...] ORDENADAS por x. Fuera de rango, se queda en el extremo.
func _rampa(paradas: Array, x: float) -> Color:
	if paradas.is_empty():
		return Color.WHITE
	if x <= float(paradas[0][0]):
		return paradas[0][1]
	for i in range(1, paradas.size()):
		var x0: float = float(paradas[i - 1][0])
		var x1: float = float(paradas[i][0])
		if x <= x1:
			var t: float = 0.0 if x1 <= x0 else (x - x0) / (x1 - x0)
			return (paradas[i - 1][1] as Color).lerp(paradas[i][1] as Color, t)
	return paradas[paradas.size() - 1][1]

# CARGA de la mochila: blanco vacio -> amarillo a media -> naranja oscuro al empezar a ir lento ->
# rojo a tope -> rojo oscuro cuando ya vas al minimo de velocidad.
#
# Los dos ultimos escalones NO son numeros inventados: son overload_threshold (donde empiezas a ir
# lento) y overload_threshold + overload_rango (donde tocas el suelo de velocidad, ver
# overload_speed_factor). Se leen de ahi para que tocar el balance mueva tambien el color.
func color_carga(ratio: float) -> Color:
	return _rampa([
		[0.0, Color(0.95, 0.95, 0.95)],                      # vacio: blanco
		[0.5, Color(0.95, 0.85, 0.20)],                      # medio: amarillo
		[Game.overload_threshold, Color(0.90, 0.45, 0.10)],       # 90%: naranja oscuro (ya vas lento)
		[1.0, Color(0.85, 0.15, 0.15)],                      # lleno: rojo
		[Game.overload_threshold + Game.overload_rango, Color(0.45, 0.05, 0.05)],   # 110%: rojo oscuro
	], ratio)

# DESGASTE de una pieza: entera es blanca y rota es roja (justo al reves que la mochila).
func color_desgaste(frac: float) -> Color:
	return _rampa([
		[0.0, Color(0.85, 0.15, 0.15)],     # rota: rojo
		[0.25, Color(0.90, 0.45, 0.10)],    # naranja
		[0.5, Color(0.95, 0.85, 0.20)],     # amarillo
		[1.0, Color(0.95, 0.95, 0.95)],     # entera: blanco
	], clampf(frac, 0.0, 1.0))


# Multiplicador de rendimiento por desgaste (daño del arma / proteccion de la pieza).
# Gastada: rampa lineal con TOPE PENAL_MAX. Rota (frac<=0): acantilado a 1-PENAL_ROTO.
func durabilidad_mult(frac: float) -> float:
	if frac <= 0.0:
		return 1.0 - PENAL_ROTO
	return 1.0 - PENAL_MAX * (1.0 - clampf(frac, 0.0, 1.0))

# Resta desgaste a un slot (arma/pieza), en fraccion = puntos/max. No baja de 0 (roto).
# 'pj' = de quien es el equipo (null = el lider): en el combate en grupo cada uno gasta LO SUYO,
# y quien encaja el golpe no siempre es el que llevas delante.
func _desgastar_slot(slot: String, puntos: float, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if not p.equip_meta.has(slot):
		return
	var maxd: float = max_durabilidad(slot, p)
	if maxd <= 0.0:
		return
	var antes: float = durabilidad_slot(slot, p)
	var frac: float = clampf(antes - puntos / maxd, 0.0, 1.0)
	p.equip_meta[slot]["durabilidad"] = frac
	_avisar_durabilidad(slot, p, antes, frac)


# --- AVISO DE DURABILIDAD --------------------------------------------------------------------
# En el playtest, un tanque jugo MEDIA EXPEDICION con cuatro piezas ROTAS y las grebas al 2%, sin
# manera de enterarse: la durabilidad solo se veia entrando pieza a pieza en el menu. Y le pasa al
# tanque antes que a nadie, porque encajar un golpe desgasta armadura (ver desgastar_armadura), o
# sea justo al que mas le duele quedarse sin ella.
#
# UNA VEZ POR PIEZA Y UMBRAL sin guardar nada: se mira si el golpe CRUZA el liston (antes por
# encima, ahora por debajo). Como reparar deja la pieza a 1.0, el siguiente desgaste vuelve a
# cruzarlo y vuelve a avisar, que es lo que se quiere.
const DUR_AVISO_GASTADA := 0.25   # pildora discreta en la esquina
# Con su "de" + articulo, para "Durabilidad del peto de Dasui" (el % tiene que decir de que es).
const DUR_DE := {
	"main": "del arma", "off": "de la mano secundaria", "casco": "del casco", "pecho": "del peto",
	"manos": "de los guanteletes", "pantalones": "de las grebas", "botas": "de las botas"}

func _avisar_durabilidad(slot: String, p: PersonajeData, antes: float, ahora: float) -> void:
	if ahora >= antes:
		return
	# EN MULTI la pelea la resuelve UNA maquina para todos, asi que aqui pasa tambien el equipo del
	# personaje de otro humano: sus avisos son suyos, no mios. El desgaste le vuelve en el lote
	# (desgaste_a_dict, "dur") y el aviso le sale al aplicarlo (Net.partida.aplicar_desgaste).
	if not Game.plantilla.has(p):
		return
	var hud: Node = get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud == null:
		return
	var pieza: String = String(DUR_DE.get(slot, "de " + slot))
	if ahora <= 0.0 and antes > 0.0:
		# Sin articulos ni participios concordados: por aqui pasan el peto, las grebas y el arma, y
		# "ROTA" quedaba mal en la mitad. El 0% ya lo dice todo.
		if hud.has_method("mostrar_toast"):
			hud.mostrar_toast("💥 Durabilidad %s de %s: 0 %%. Rinde un %d %% menos hasta que se repare." % [
				pieza, p.nombre, roundi(PENAL_ROTO * 100.0)])
		print("[durabilidad] ROTA: %s de %s" % [pieza, p.nombre])
	elif ahora <= DUR_AVISO_GASTADA and antes > DUR_AVISO_GASTADA:
		if hud.has_method("mostrar_aviso_esquina"):
			hud.mostrar_aviso_esquina("Durabilidad %s de %s: %d %%" % [
				pieza, p.nombre, roundi(ahora * 100.0)], 3.0)
		print("[durabilidad] %s de %s al %d%%" % [pieza, p.nombre, roundi(ahora * 100.0)])

# Desgasta el ARMA de la mano indicada ("main"/"off") por un golpe dado. Los puños (sin arma)
# no se gastan (no hay pieza equipada de verdad).
func desgastar_arma(slot: String, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if slot == "main" and p.equipped_main == null:
		return
	if slot == "off" and not (p.equipped_off is WeaponData):
		return
	_desgastar_slot(slot, DESGASTE_ARMA, p)

# EL ESCUDO se gasta al PARAR un golpe con la guardia levantada (Defender), como el arma al darlo (09/10, el
# jefe: "cuando te defiendes y paras el golpe se gasta el escudo"). Sin guardia no lo toca: no lo has usado.
func desgastar_escudo(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if p != null and p.equipped_off is ShieldData:
		_desgastar_slot("off", DESGASTE_ARMA, p)

# LA MAGIA gasta lo que la canaliza: la VARITA de la secundaria y el arma magica de la principal (baston),
# un golpe de arma por conjuro soltado (09/10, el jefe: "cuando tiras magias con una varita se gasta").
func desgastar_por_magia(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.lider()
	if p == null:
		return
	if p.equipped_off is WandData:
		_desgastar_slot("off", DESGASTE_ARMA, p)
	if p.equipped_main is WeaponData and (p.equipped_main as WeaponData).es_magica:
		_desgastar_slot("main", DESGASTE_ARMA, p)

# Desgasta TODAS las piezas de armadura equipadas por un golpe recibido (un poco cada una).
func desgastar_armadura(pj: PersonajeData = null) -> void:
	for slot in ["casco", "pecho", "manos", "pantalones", "botas"]:
		if _pieza_equipada(slot, pj) != null:
			_desgastar_slot(slot, DESGASTE_ARMOR, pj)

func _pieza_equipada(slot: String, pj: PersonajeData = null) -> ArmorData:
	var p: PersonajeData = pj if pj != null else Game.lider()
	match slot:
		"casco": return p.equipped_casco as ArmorData
		"pecho": return p.equipped_pecho as ArmorData
		"manos": return p.equipped_manos as ArmorData
		"pantalones": return p.equipped_pantalones as ArmorData
		"botas": return p.equipped_botas as ArmorData
	return null

# Precio de reparar un slot al 100%: coste_full × fraccion rota (0 si esta llena).
func precio_reparar(slot: String, pj: PersonajeData = null) -> int:
	var frac: float = durabilidad_slot(slot, pj)
	if frac >= 1.0:
		return 0
	var tier: int = equip_tier(slot, pj)
	var n: int = Upgrades.total_mejoras(equip_mejoras(slot, pj))
	var coste_full: float = REPARA_BASE * pow(REPARA_TIER_MULT, float(maxi(tier, 1) - 1)) \
		* (1.0 + float(n) * REPARA_K_MEJ)
	return maxi(1, int(round(coste_full * (1.0 - frac))))

# Repara un slot al 100% cobrando su precio. false si ya esta lleno o no puedes pagar.
func reparar_slot(slot: String, pj: PersonajeData = null) -> bool:
	var precio: int = precio_reparar(slot, pj)
	if precio <= 0:
		return false
	if not Game.tienda.gastar(precio):
		return false
	_meta(slot, pj)["durabilidad"] = 1.0
	return true

# Slots reparables (equipados y dañados). El puño (main vacio) no cuenta.
func _slots_reparables(pj: PersonajeData = null) -> Array:
	var out: Array = []
	for slot in Game.mejora.EQUIP_SLOTS:
		if _slot_es_equipo(slot, pj) and precio_reparar(slot, pj) > 0:
			out.append(slot)
	return out

# True si el slot tiene una pieza reparable equipada: arma, ESCUDO, VARITA o armadura (los puños no).
# Escudo y varita entran el 09/10 (playtest: "la reparacion no detecta los escudos"): los encargos ya los
# gastaban desde el 20/09 y no habia donde arreglarlos; y desde el 09/10 se gastan tambien peleando.
func _slot_es_equipo(slot: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.lider()
	match slot:
		"main": return p.equipped_main != null
		"off": return p.equipped_off != null
		_: return _pieza_equipada(slot, p) != null

# Coste total de reparar todo el equipo dañado. Sin argumento, el del GRUPO ENTERO: el herrero
# repara lo de los tres de una tacada, que es lo que espera cualquiera al pulsar "REPARAR TODO".
func precio_reparar_todo(pj: PersonajeData = null) -> int:
	var total: int = 0
	for p in ([pj] if pj != null else Game.party):
		for slot in _slots_reparables(p):
			total += precio_reparar(slot, p)
	return total

# Repara TODO el equipo dañado si puedes pagar la suma. Devuelve lo gastado (0 si no llega/nada).
func reparar_todo(pj: PersonajeData = null) -> int:
	var total: int = precio_reparar_todo(pj)
	if total <= 0 or not Game.tienda.gastar(total):
		return 0
	for p in ([pj] if pj != null else Game.party):
		for slot in _slots_reparables(p):
			_meta(slot, p)["durabilidad"] = 1.0
	return total

# --- Setters (los usa el panel de debug / futura tienda) ---
func set_equip_tier(slot: String, t: int) -> void:
	Game.equip_meta[slot]["tier"] = maxi(1, t)
func set_equip_rareza(slot: String, r: int) -> void:
	Game.equip_meta[slot]["rareza"] = clampi(r, 0, Upgrades.RAREZA_SLOTS.size() - 1)
	_recortar_mejoras(slot)  # la nueva rareza puede admitir menos mejoras
# Suma delta (+/-) a una categoria de mejora, respetando el maximo de la rareza.
func add_mejora(slot: String, cat: String, delta: int) -> void:
	var mj: Dictionary = Game.equip_meta[slot]["mejoras"]
	var actual: int = int(mj.get(cat, 0))
	var nuevo: int = maxi(0, actual + delta)
	if delta > 0 and Upgrades.total_mejoras(mj) >= Upgrades.rareza_slots(equip_rareza(slot)):
		return  # sin slots libres
	if nuevo == 0:
		mj.erase(cat)
	else:
		mj[cat] = nuevo
# Recorta el total de mejoras al maximo de la rareza (quita de las ultimas categorias).
func _recortar_mejoras(slot: String) -> void:
	var mj: Dictionary = Game.equip_meta[slot]["mejoras"]
	var maxm: int = Upgrades.rareza_slots(equip_rareza(slot))
	while Upgrades.total_mejoras(mj) > maxm:
		var claves: Array = mj.keys()
		var k: String = claves[claves.size() - 1]
		mj[k] = int(mj[k]) - 1
		if int(mj[k]) <= 0:
			mj.erase(k)
# Cobertura de cada slot para la MEDIA PONDERADA de la reduccion (suma 1.0). El
# pecho cubre lo mas; manos/botas lo menos. Un slot VACIO aporta 0 -> baja la media
# (premia el set completo pero permite mezclar/ir sin armadura).
const COBERTURA_CASCO := 0.20
const COBERTURA_PECHO := 0.35
const COBERTURA_MANOS := 0.125
const COBERTURA_PANTALONES := 0.20
const COBERTURA_BOTAS := 0.125

# La cobertura POR NOMBRE DE SLOT, en un solo sitio. Existe porque la ficha de una pieza tiene que
# poder decir lo que esa pieza aporta DE VERDAD a la reduccion (su % x su cobertura), y hasta ahora
# las coberturas solo vivian dentro de la tabla de armor_mods: la ficha ensenaba "Reduccion 11%" y
# el jugador leia que llevar SOLO el peto le daba un 11%, cuando le da un 3.85%.
# El orden del diccionario es el mismo que el de ArmorData.Slot (ver cobertura_de_pieza).
const COBERTURA_SLOT := {
	"casco": COBERTURA_CASCO, "pecho": COBERTURA_PECHO, "manos": COBERTURA_MANOS,
	"pantalones": COBERTURA_PANTALONES, "botas": COBERTURA_BOTAS,
}


func cobertura_slot(slot: String) -> float:
	return float(COBERTURA_SLOT.get(slot, 0.0))


# La cobertura de una PIEZA, que sabe su propio slot (ArmorData.Slot). Las claves de COBERTURA_SLOT
# van en el mismo orden que el enum, asi que basta con indexar.
func cobertura_de_pieza(a: ArmorData) -> float:
	if a == null:
		return 0.0
	var nombres: Array = COBERTURA_SLOT.keys()
	var i: int = int(a.slot)
	return float(COBERTURA_SLOT[nombres[i]]) if i >= 0 and i < nombres.size() else 0.0

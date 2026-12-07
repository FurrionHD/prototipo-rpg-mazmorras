# ============================================================
#  ficha_dif.gd  (sin class_name: lo usan net_ficha.gd y ficha_montar.gd por preload)
#  LA FICHA DE UN JUGADOR COMO DIFERENCIAS (SALA DUENA, tandas 2 a 4, 04/12): su equipo, sus personajes y lo suyo suelto.
#  Se saca una FOTO antes y otra despues de una accion y se manda SOLO lo que ha cambiado; el otro lado lo aplica EN SITIO,
#  sobre los mismos objetos (los menus, el cuerpo del mapa y las metas del equipo los referencian: cambiarlos por copias los
#  desataria, ver arena_foto.gd).
#
#  COMO SE NOMBRA CADA COSA en las dos maquinas:
#   - una PIEZA de equipo, por su numero ("id" en su meta: lo pone quien la crea, y viaja en serializar_equipo);
#   - un PERSONAJE, por su uid; lo del proyecto (.tres), por su ruta; un material o un cristal, desmontado.
#  El dinero y la bolsa no van aqui: son de la cartera (cartera_cuenta.gd).
# ============================================================
extends RefCounted

# Lo que no viaja de un personaje: la foto (va por Net.fotos, aqui su huella), la meta del equipo (sale de sus piezas) y las
# cuentas que se rehacen solas.
const FUERA: Array[String] = ["imagen", "equip_meta", "estados_spd", "estados_chip", "estados_chips", "estados_mochila",
	"estados_hab", "estados_drop_mult", "estados_drop_doble", "_tex", "_huella"]
const HUELLA := "@foto"

# LO VIVO: lo que cambia solo mientras juegas (pelear, andar, recolectar, comer) y lleva el juego del jugador. Es lo unico
# que la sala acepta como diferencia suya; lo demas (equipo, nivel, arboles, hechizos, gacha...) solo cambia por una accion.
# (06/12) El ESCUDO DE LUZ (escudo_luz, escudo_luz_max) y la magia pagada (conjuro_pagado) NO son de aqui: los pone la sala
# (magia_mapa.gd, y la pelea que corre en ella). Que su juego dijera "tengo 500 de escudo" no puede valer.
# (06/12) El PISO MAS HONDO tampoco: lo apunta la sala al llegar a un piso (sala_cuenta.piso_hondo).
# (07/12) Ni los ESTADOS ni las CURAS de pocion (heal_*, mana_heal_*): salen de la pelea y de las acciones en la sala, y en el
# mapa los gasta su reloj (reloj_sala.gd). Ni la IMBUICION, la MUNICION cargada y el FOCO (07/12): salen de la pelea (que
# corre en la sala) y la imbuicion del mapa la pone magia_mapa (en la sala); al caer los borra ella (net_ficha.ha_caido).
# (07/12) Ni la EXPERIENCIA: la de hechizos y frases la cuentan la pelea, los encargos y las magias del mapa; la de las Stats
# (ability_internal) la pelea, los minijuegos (scripts/core/faena/) y, andando, la huida y la oscuridad
# (net/red/excelia_andar_sala.gd, con la sombra). Todo en la sala.
# (07/12) Ni el AGUANTE (stamina): lo lleva la sombra de la sala (net/red/aguante_sala.gd) y, en el pueblo, su reloj.
const VIVO: Array[String] = ["current_hp", "current_mp",
	"nombre", "color", "metalico", "color_alpha", "aspecto"]   # (y su cara: se cambia en el hogar y no da nada)

# Y de lo suelto: a quien lleva de los suyos, en que orden y quien es su artesano. No da nada: solo es elegir.
const G_VIVO: Array[String] = ["lider_idx", "party", "artesanos"]
# LO PREDICHO (07/12): lo que su juego mueve al momento para que no se note el retraso, pero lo lleva la SALA y le corrige
# (el aguante: net/red/aguante_corregir.gd). Su juego no lo declara y, si llega, no es un rechazo: se tira sin mas.
const PREDICHO: Array[String] = ["stamina"]

const HERRAMIENTAS: Array[String] = ["equipped_pico", "equipped_hoz", "equipped_hacha", "equipped_cana", "equipped_lampara",
	"equipped_cuchillo"]

static var _campos: Array[String] = []   # los de PersonajeData que viajan (se miran una vez)


# ------------------------------------------------------------
#  NOMBRAR COSAS
# ------------------------------------------------------------
static func nuevo_id() -> String:
	return "%08x%08x" % [randi(), randi()]


# El numero de una pieza mia (se le pone si no lo tenia: las de antes del 04/12).
static func id_de(pieza: Resource) -> String:
	if pieza == null:
		return ""
	var m: Dictionary = Game.desgaste.meta_de(pieza)
	if String(m.get("id", "")) == "":
		m["id"] = nuevo_id()
	return String(m["id"])


static func es_pieza(r: Variant) -> bool:
	# (una copia tuya no tiene ruta; si viene de un guardado .tres, la suya es "archivo::trozo". La plantilla si la tiene)
	return r is Resource and ((r as Resource).resource_path == "" or "::" in (r as Resource).resource_path) and (r is WeaponData or r is ShieldData or r is WandData \
		or r is ArmorData or r is BackpackData or r is ToolData)


# Todas mis piezas: numero -> objeto.
static func piezas() -> Dictionary:
	var out: Dictionary = {}
	for lista in [Game.owned_weapons, Game.owned_armor, Game.owned_mochilas, Game.owned_tools]:
		for it in lista:
			if es_pieza(it):
				out[id_de(it)] = it
	return out


static func a_red(v: Variant) -> Variant:
	if v is PersonajeData:
		return {"@j": (v as PersonajeData).uid}
	if v is MaterialItem or v is Cristal:
		return {"@i": Net.suelo._item_a_dict(v)}
	if v is Resource:
		if es_pieza(v):
			return {"@p": id_de(v)}
		return {"@r": (v as Resource).resource_path}
	if v is Array:
		var l: Array = []
		for x in v:
			l.append(a_red(x))
		return l
	if v is Dictionary:
		var d: Dictionary = {}
		for k in v:
			d[a_red(k) if k is Resource else k] = a_red(v[k])
		return d
	return null if v is Object else v


# 'mias' = piezas(): se pasa hecha para no rehacerla en cada referencia.
static func de_red(v: Variant, mias: Dictionary) -> Variant:
	if v is Array:
		var l: Array = []
		for x in v:
			l.append(de_red(x, mias))
		return l
	if not (v is Dictionary):
		return v
	var d: Dictionary = v
	if d.size() == 1:
		if d.has("@p"):
			return mias.get(String(d["@p"]))
		if d.has("@j"):
			return pj_de(String(d["@j"]))
		if d.has("@i"):
			return Net.suelo._item_de_dict(d["@i"])
		if d.has("@r"):
			var ruta: String = String(d["@r"])
			return load(ruta) if ruta.begins_with("res://resources/") and not ".." in ruta and ResourceLoader.exists(ruta) else null
	var out: Dictionary = {}
	for k in d:
		out[de_red(k, mias) if k is Dictionary else k] = de_red(d[k], mias)
	return out


static func pj_de(uid: String) -> PersonajeData:
	for pj in Game.plantilla:
		if pj != null and String(pj.uid) == uid:
			return pj
	return null


# ------------------------------------------------------------
#  LA FOTO
# ------------------------------------------------------------
static func campos() -> Array[String]:
	if _campos.is_empty():
		for p in PersonajeData.new().get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and not FUERA.has(String(p["name"])):
				_campos.append(String(p["name"]))
	return _campos


static func foto() -> Dictionary:
	var p: Dictionary = {}
	var mias: Dictionary = piezas()
	for id in mias:
		p[id] = Game.escaparate.serializar_equipo(mias[id])
		(p[id] as Dictionary).erase("desc")
	var j: Dictionary = {}
	var orden: Array = []
	for pj in Game.plantilla:
		Game.grupo.asegurar_uid(pj)
		orden.append(String(pj.uid))
		var d: Dictionary = {HUELLA: Net.fotos.huella_de_pj(pj)}
		for c in campos():
			d[c] = a_red(pj.get(c))
		j[String(pj.uid)] = d
	var g: Dictionary = {"plantilla": orden, "party": Game.party.map(func(x): return String(x.uid)), "lider_idx": Game.lider_idx,
		"mochila": a_red(Game.mochila_equipo), "pack": Game.pack_inicial_reclamado,
		"gacha_historial": a_red(Game.gacha_historial), "artesanos": Game.grupo.artesanos.duplicate(),
		"recompra": Game.tienda.recompra.map(func(e): return {"d": Game.escaparate.serializar_equipo(e["item"]), "precio": int(e["precio"])})}
	for h in HERRAMIENTAS:
		g[h] = a_red(Game.get(h))
	return {"p": p, "j": j, "g": g}


# Lo que hay que hacerle a 'a' para que sea 'b'. Vacio = iguales.
static func restar(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for zona in ["p", "j", "g"]:
		var antes: Dictionary = a.get(zona, {})
		var ahora: Dictionary = b.get(zona, {})
		var dif: Dictionary = {}
		for k in ahora:
			if not antes.has(k):
				dif[k] = ahora[k]
			elif antes[k] != ahora[k]:
				if zona == "g":
					dif[k] = ahora[k]
					continue
				var cambios: Dictionary = {}
				for c in ahora[k]:
					if not (antes[k] as Dictionary).has(c) or antes[k][c] != ahora[k][c]:
						cambios[c] = ahora[k][c]
				if not cambios.is_empty():
					dif[k] = cambios
		if not dif.is_empty():
			out[zona] = dif
		var fuera: Array = antes.keys().filter(func(k): return not ahora.has(k))
		if not fuera.is_empty():
			out["-" + zona] = fuera
	return out


# Deja de una diferencia solo lo VIVO (lo que el jugador puede cambiar por su cuenta). Devuelve [lo que vale, lo rechazado].
static func solo_vivo(dif: Dictionary) -> Array:
	var vale: Dictionary = {}
	var no: PackedStringArray = []
	for uid in dif.get("j", {}):
		var d: Dictionary = {}
		for c in dif["j"][uid]:
			if VIVO.has(c) or c == HUELLA:
				d[c] = dif["j"][uid][c]
			elif PREDICHO.has(c):
				continue
			else:
				no.append("%s.%s" % [String(uid).left(6), c])
		if not d.is_empty():
			if not vale.has("j"):
				vale["j"] = {}
			vale["j"][uid] = d
	for id in dif.get("p", {}):   # de una pieza, solo que se GASTE (reparar es una accion)
		var pz: Dictionary = dif["p"][id]
		if pz.has("durabilidad") and not pz.has("ruta"):
			if not vale.has("p"):
				vale["p"] = {}
			vale["p"][id] = {"durabilidad": pz["durabilidad"], "@baja": true}
		for c in pz:
			if c != "durabilidad":
				no.append("pieza.%s" % c)
	for k in dif.get("g", {}):
		if not G_VIVO.has(k) or (k == "party" and (dif["g"][k] as Array).is_empty()):
			no.append("g.%s" % k)
			continue
		if not vale.has("g"):
			vale["g"] = {}
		vale["g"][k] = dif["g"][k]
	for z in ["-p", "-j"]:
		if dif.has(z):
			no.append(z)
	return [vale, no]


# ------------------------------------------------------------
#  APLICARLA, EN SITIO
# ------------------------------------------------------------
static func aplicar(dif: Dictionary) -> void:
	var mias: Dictionary = piezas()
	for id in dif.get("p", {}):
		var d: Dictionary = dif["p"][id]
		var it: Resource = mias.get(id)
		if it == null:
			if d.has("ruta"):
				it = Game.escaparate.deserializar_equipo(d, true)
				if it != null:
					mias[id] = it
			continue
		_aplicar_pieza(it, d)
	for uid in dif.get("j", {}):   # los nuevos, primero: los demas pueden nombrarlos
		if pj_de(uid) == null and (dif["j"][uid] as Dictionary).has("uid"):
			var nuevo := PersonajeData.new()
			nuevo.uid = uid
			Game.plantilla.append(nuevo)
	for uid in dif.get("j", {}):
		var pj: PersonajeData = pj_de(uid)
		if pj != null:
			_aplicar_pj(pj, dif["j"][uid], mias)
	var g: Dictionary = dif.get("g", {})
	for k in g:
		match k:
			"plantilla": Game.plantilla.assign(_pjs(g[k]))
			"party": Game.party.assign(_pjs(g[k]).slice(0, Game.grupo.PARTY_MAX))
			"lider_idx": Game.lider_idx = clampi(int(g[k]), 0, maxi(0, Game.party.size() - 1))
			"mochila": Game.mochila_equipo = de_red(g[k], mias) as BackpackData
			"pack": Game.pack_inicial_reclamado = bool(g[k])
			"gacha_historial": Game.gacha_historial = de_red(g[k], mias)
			"artesanos": Game.grupo.artesanos = (g[k] as Dictionary).duplicate()
			"recompra": Game.tienda.recompra = (g[k] as Array).map(func(e): return {
				"item": Game.escaparate.deserializar_equipo(e["d"], false), "precio": int(e["precio"])})
			_:
				if HERRAMIENTAS.has(k):
					Game.set(k, de_red(g[k], mias) as ToolData)
	for id in dif.get("-p", []):
		if mias.has(id):
			Game.escaparate.sacar_de_baul(mias[id])


static func _pjs(uids: Array) -> Array:
	return uids.map(func(u): return pj_de(String(u))).filter(func(x): return x != null)


static func _aplicar_pieza(it: Resource, d: Dictionary) -> void:
	var m: Dictionary = Game.desgaste.meta_de(it)
	for c in d:
		match c:
			"tier", "rareza", "banda": m[c] = int(d[c])
			"durabilidad": m[c] = minf(float(m.get(c, 1.0)), float(d[c])) if d.has("@baja") else float(d[c])
			"mejoras", "runas": m[c] = (d[c] as Dictionary).duplicate(true)
			"capacidad":
				if it is BackpackData:
					it.set("capacidad", int(d[c]))


static func _aplicar_pj(pj: PersonajeData, d: Dictionary, mias: Dictionary) -> void:
	for c in d:
		if c == HUELLA:
			if int(d[c]) == 0:
				pj.set_imagen(PackedByteArray())
			elif int(d[c]) != pj.huella_imagen():   # la de ahora se queda hasta que llegue la nueva
				Net.fotos.poner_en(pj, int(d[c]))
			continue
		if not campos().has(c):
			continue
		var v: Variant = de_red(d[c], mias)
		if v == null and not String(c).begins_with("equipped_"):
			continue
		pj.set(c, v)
		if String(c).begins_with("equipped_") and c != "equipped_spells":   # la meta de la ranura es LA MISMA que la de su pieza
			pj.equip_meta[String(c).trim_prefix("equipped_")] = Game.desgaste.meta_de(v) if v != null \
				else Game.desgaste._meta_por_defecto()
	Game.estados_mapa.refrescar_cache_estados(pj)


# Quita de una diferencia lo PREDICHO (antes de declararla: no es suyo).
static func sin_predicho(dif: Dictionary) -> Dictionary:
	for uid in (dif.get("j", {}) as Dictionary).keys():
		for c in PREDICHO:
			(dif["j"][uid] as Dictionary).erase(c)
		if (dif["j"][uid] as Dictionary).is_empty():
			(dif["j"] as Dictionary).erase(uid)
	if dif.has("j") and (dif["j"] as Dictionary).is_empty():
		dif.erase("j")
	return dif

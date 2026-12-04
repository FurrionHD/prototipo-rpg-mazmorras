# ============================================================
#  ficha_montar.gd  (sin class_name: lo usa net_ficha.gd por preload)
#  PONERSE A UN JUGADOR (SALA DUENA, 04/12): la sala coloca la ficha de uno en su Game (equipo, personajes, herramientas),
#  ejecuta la funcion de siempre y se la quita, dejandolo todo en su JugadorData. Lo hermano de cartera_jd.gd, que hace lo
#  mismo con el dinero y la bolsa. Todo en el mismo instante, sin esperas: nadie ve a la sala con una ficha puesta.
#
#  LA META DE SUS PIEZAS: en la sala va PEGADA a cada una (Objetos.META_AJENA: no son del baul de la sala). Mientras esta
#  puesto van a item_meta, que es donde la busca el codigo del taller; al quitarselo vuelven a su pieza.
# ============================================================
extends RefCounted

const _Dif := preload("res://scripts/core/game/ficha_dif.gd")
const _SUELTO: Array[String] = ["lider_idx", "mochila_equipo", "equipped_pico", "equipped_hoz", "equipped_hacha", "equipped_cana",
	"equipped_lampara", "equipped_cuchillo", "pack_inicial_reclamado", "gacha_historial", "velocidad_combate"]
const _LISTAS: Array[String] = ["plantilla", "party", "owned_weapons", "owned_armor", "owned_mochilas", "owned_tools"]
const OFICIOS: Array[String] = ["mezcla_exp", "peleteria_exp", "herreria_exp", "carpinteria_exp", "cocina_exp"]


# LO QUE NO SE GUARDA de cada jugador, solo mientras la sala esta viva: lo que le ha vendido al tendero (Recomprar) y quien es
# su artesano en cada oficio. identidad -> {"recompra", "artesanos"}
static var _de_sesion: Dictionary = {}


# Le pone numero a todas sus piezas (las de antes del 04/12 no lo tenian). Antes de mandarle su ficha.
static func asegurar_ids(jd: JugadorData) -> void:
	for it in _sus_piezas(jd):
		_Dif.id_de(it)


static func _sus_piezas(jd: JugadorData) -> Array:
	var out: Array = []
	var mirar: Array = [jd.equipped_mochila] + jd.owned_mochilas + jd.owned_tools + jd.baul
	for h in _Dif.HERRAMIENTAS:
		mirar.append(jd.get(h))
	for pj in jd.personajes:
		for r in Game.mejora.EQUIP_SLOTS:
			mirar.append(pj.get("equipped_" + r))
	for it in mirar:
		if _Dif.es_pieza(it) and not out.has(it):
			out.append(it)
	return out


# Se la pone. Devuelve lo que habia en Game, para desmontar().
static func montar(jd: JugadorData) -> Dictionary:
	var antes: Dictionary = {"meta": Game.objetos.item_meta}
	for k in _SUELTO:
		antes[k] = Game.get(k)
	for k in _LISTAS:
		antes[k] = (Game.get(k) as Array).duplicate()
	antes["recompra"] = Game.tienda.recompra
	antes["artesanos"] = Game.grupo.artesanos
	var ses: Dictionary = _de_sesion.get(jd.id, {})
	Game.tienda.recompra = ses.get("recompra", [])
	Game.grupo.artesanos = ses.get("artesanos", {})
	var metas: Dictionary = {}
	for it in _sus_piezas(jd) + Game.tienda.recompra.map(func(e): return e["item"]):
		metas[it] = Game.desgaste.meta_de(it)
		it.remove_meta(Game.objetos.META_AJENA)
		Game.objetos.item_meta.erase(it)   # (si venia del disco, su meta estaba en la de la sala)
	Game.objetos.item_meta = metas
	for k in _LISTAS:
		(Game.get(k) as Array).clear()
	for pj in jd.personajes:
		Game.plantilla.append(pj)
	for pj in jd.equipo:
		Game.party.append(pj)
	Game.lider_idx = clampi(jd.lider_pos, 0, maxi(0, jd.equipo.size() - 1))
	for it in _sus_piezas(jd):
		if it is ArmorData:
			Game.owned_armor.append(it)
		elif it is BackpackData:
			Game.owned_mochilas.append(it)
		elif it is ToolData:
			Game.owned_tools.append(it)
		else:
			Game.owned_weapons.append(it)
	Game.mochila_equipo = jd.equipped_mochila as BackpackData
	for h in _Dif.HERRAMIENTAS:
		Game.set(h, jd.get(h) as ToolData)
	Game.pack_inicial_reclamado = jd.pack_inicial
	Game.gacha_historial = jd.gacha_historial
	Game.velocidad_combate = jd.velocidad_combate
	for pj in jd.personajes:   # la ranura y su pieza comparten meta (ver Desgaste._realinear_equip_meta)
		for r in Game.mejora.EQUIP_SLOTS:
			var it: Resource = pj.get("equipped_" + r)
			if it != null and metas.has(it):
				pj.equip_meta[r] = metas[it]
	return antes


# Se la quita: lo que haya quedado en Game pasa a su JugadorData y Game vuelve a como estaba.
static func desmontar(jd: JugadorData, antes: Dictionary) -> void:
	jd.personajes = Array(Game.plantilla.duplicate(), TYPE_NIL, &"", null)
	jd.equipo = Array(Game.party.duplicate(), TYPE_NIL, &"", null)
	jd.lider_pos = clampi(Game.lider_idx, 0, maxi(0, jd.equipo.size() - 1))
	jd.owned_mochilas = Array(Game.owned_mochilas.duplicate(), TYPE_NIL, &"", null)
	jd.owned_tools = Array(Game.owned_tools.duplicate(), TYPE_NIL, &"", null)
	for pj in jd.personajes:
		pj.dueno = jd.id
	jd.baul = Game.partidas._baul_sin_equipar()
	jd.equipped_mochila = Game.mochila_equipo
	for h in _Dif.HERRAMIENTAS:
		jd.set(h, Game.get(h))
	jd.pack_inicial = Game.pack_inicial_reclamado
	jd.gacha_historial = Game.gacha_historial
	if not jd.equipo.is_empty():
		for o in OFICIOS:
			jd.set(o, (jd.equipo[jd.lider_pos] as PersonajeData).get(o))
	for it in Game.objetos.item_meta:
		if it is Resource:
			(it as Resource).set_meta(Game.objetos.META_AJENA, Game.objetos.item_meta[it])
	Game.objetos.item_meta = antes["meta"]
	_de_sesion[jd.id] = {"recompra": Game.tienda.recompra, "artesanos": Game.grupo.artesanos}
	Game.tienda.recompra = antes["recompra"]
	Game.grupo.artesanos = antes["artesanos"]
	for k in _LISTAS:
		(Game.get(k) as Array).assign(antes[k])
	for k in _SUELTO:
		Game.set(k, antes[k])


# Una copia APARTE de su ficha (la de mentira de la arena): otros personajes y otras piezas, con los mismos numeros.
static func copia(jd: JugadorData) -> JugadorData:
	asegurar_ids(jd)
	var c: JugadorData = Net.partida.jd_de_dict(Net.partida.jd_a_dict(jd), false)
	c.id = jd.id
	return c

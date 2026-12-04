# ============================================================
#  net_partida.gd  (hijo de Net: /root/Net/Partida)
#  LA PARTIDA POR RED: los personajes de verdad (pj_a_dict/jd_a_dict, no el doble de combate), el
#  guardado (preventivo del LAN y el del mundo compartido, que recoge el estado de todos) y el baile de
#  entrada del que se une a un mundo compartido (su personaje, crearlo o traerlo). Net.partida.<funcion>.
# ============================================================
extends Node

# El canal de cada mensaje (ver net_canales.gd: por que va cada uno en el suyo).
const Canal := preload("res://scripts/net/net_canales.gd")

# ============================================================
#  UN PERSONAJE DE VERDAD (no el doble de combate) Y SU JUGADOR
#  ficha_a_dict/ficha_de_dict son el DOBLE: mandan lo justo para pelear, viajan en CADA union a una
#  pelea y traen el equipo SIN registrar a proposito (el bug de las 6 hachas). No se tocan.
#
#  Esto es lo otro: mandar a una PERSONA para que VIVA en un mundo que no esta en su disco. Va una
#  vez al entrar y otra al guardar, asi que puede permitirse ser fiel. Lo que el doble no lleva y
#  aqui es imprescindible:
#    es_original          el personaje de referencia DE ESA PERSONA (a quien se recurre si no queda nadie)
#    dueno                de quien es (ver personaje_data.gd)
#    rol                  su kit y su ficha
#    pasivas_pendientes   una tirada de 1 entre 500.000 sin leer; perderla seria una crueldad
#  Y su equipo se deserializa REGISTRANDO: en un mundo compartido el baul del mundo es la casa de
#  esos objetos, no un prestamo para una pelea.
# ------------------------------------------------------------
# OJO: esta lista es FIJA. Un campo permanente de PersonajeData que no este aqui funciona perfecto en
# solitario y desaparece SOLO en multi, que es de las averias mas caras de encontrar. `uid` esta aqui
# porque los ENCARGOS apuntan a la gente por uid y se cobran horas despues, quiza en otra maquina.
#
# EL PITY DE LOS BANNERS es de esta clase y faltaba (playtest del 19/09: "no se guarda el pity, o al
# menos no el de los otros jugadores"). No se perdia solo al guardar: recoger_estados() es PERIODICO
# y rehace el JugadorData del invitado desde este diccionario, asi que se lo borraba CADA MINUTO. Al
# host no le pasaba porque el suyo no cruza el cable.
const _PERMANENTES := ["es_original", "rol", "dueno", "pasivas_pendientes", "uid",
	"gacha_pity", "gacha_n50", "gacha_n200", "gacha_total",
	# LOS OFICIOS DE CADA UNO (24/09/2026, lo cazo tools/prueba_viaja_todo): el JugadorData solo lleva
	# los del LIDER, asi que los compañeros volvian a 0 de alquimia, herreria... en cada entrada al mundo.
	"mezcla_exp", "metalurgia_exp", "peleteria_exp", "herreria_exp", "carpinteria_exp", "cocina_exp"]
# Los campos de arriba que son diccionarios o arrays: se copian a fondo al entrar y al salir, o las
# dos puntas acabarian escribiendo sobre el mismo objeto cuando el viaje no pasa por la red.
const _PERMANENTES_HONDOS := ["gacha_pity", "pasivas_rng", "desarrollos_rango", "nodos_elegidos", "dominio", "sin_mejoras",
	"basico_arbol", "basico_lineas"]


func pj_a_dict(pj: PersonajeData) -> Dictionary:
	var d := ficha_a_dict(pj)
	for campo in _PERMANENTES:
		d[campo] = pj.get(campo)
	for campo in _PERMANENTES_HONDOS:
		var v = d.get(campo)
		if v is Dictionary:
			d[campo] = (v as Dictionary).duplicate(true)
		elif v is Array:
			d[campo] = (v as Array).duplicate(true)
	return d


# 'registrar' por defecto true porque el caso normal de esta funcion es el ALTA (un personaje que
# pasa a vivir en este mundo). Ver la nota de ficha_de_dict, y sobre todo _mi_estado, que es
# periodico y tiene que pasar false.
func pj_de_dict(d: Dictionary, registrar := true) -> PersonajeData:
	return ficha_de_dict(d, registrar)


# ------------------------------------------------------------
#  LAS FICHAS POR LA RED, CON IDS (IdsRed, 29/10)
#  ficha_a_dict / jd_a_dict siguen con RUTAS porque tambien se GUARDAN (la ficha va en las peleas guardadas de la sala,
#  sesion_peleas). Al mandarlas se pasan a numeros: cada "ruta" de un dict (el equipo, el conjuro que trae) y las
#  listas de rutas sueltas (hechizos, habilidades, sus sets, los cooldowns, los consumibles, el cebo). Al recibirlas
#  se deshace. Lo comprimido ya cambia las "ruta" solo (Net.zip); estas son las que no lo son.
# ------------------------------------------------------------
const _LISTAS_DE_RUTAS := ["spells", "spells_sabidos", "habs_sabidas"]


static func ficha_a_red(f: Dictionary) -> Dictionary:
	var r: Dictionary = IdsRed.a_red(f)
	for k in _LISTAS_DE_RUTAS:
		if f.has(k):
			r[k] = IdsRed.lista_a_red(f[k])
	if f.has("habs_sets"):
		var sets: Dictionary = {}
		for k in (f["habs_sets"] as Dictionary):
			sets[k] = IdsRed.lista_a_red(f["habs_sets"][k])
		r["habs_sets"] = sets
	if f.has("cds"):
		r["cds"] = IdsRed.claves_a_red(f["cds"])
	return r


static func ficha_de_red(f: Dictionary) -> Dictionary:
	var r: Dictionary = IdsRed.de_red(f)
	for k in _LISTAS_DE_RUTAS:
		if f.has(k):
			r[k] = IdsRed.lista_de_red(f[k])
	if f.has("habs_sets"):
		var sets: Dictionary = {}
		for k in (f["habs_sets"] as Dictionary):
			sets[k] = IdsRed.lista_de_red(f["habs_sets"][k])
		r["habs_sets"] = sets
	if f.has("cds"):
		r["cds"] = IdsRed.claves_de_red(f["cds"])
	return r


static func fichas_a_red(fichas: Array) -> Array:
	return fichas.map(func(f): return ficha_a_red(f as Dictionary))


static func fichas_de_red(fichas: Array) -> Array:
	return fichas.map(func(f): return ficha_de_red(f as Dictionary))


# El jugador entero (o una PARTE suya, ver solo_lo_cambiado): sus fichas, sus consumibles (por ruta) y su cebo.
static func jd_a_red(d: Dictionary) -> Dictionary:
	var r: Dictionary = IdsRed.a_red(d)
	if d.has("personajes"):
		r["personajes"] = fichas_a_red(d["personajes"])
	if d.has("consumibles"):
		r["consumibles"] = IdsRed.claves_a_red(d["consumibles"])
	if d.has("cebo"):
		r["cebo"] = IdsRed.de(d["cebo"])
	return r


static func jd_de_red(d: Dictionary) -> Dictionary:
	var r: Dictionary = IdsRed.de_red(d)
	if d.has("personajes"):
		r["personajes"] = fichas_de_red(d["personajes"])
	if d.has("consumibles"):
		r["consumibles"] = IdsRed.claves_de_red(d["consumibles"])
	if d.has("cebo"):
		r["cebo"] = IdsRed.ruta(int(d["cebo"])) if d["cebo"] is int else String(d["cebo"])
	return r


# TODO lo de una persona en un mundo: sus personajes y lo que es suyo y de nadie mas (dinero, bolsa,
# oficios, donde se quedo). Es el JugadorData de jugador_data.gd, pero por cable.
func jd_a_dict(jd: JugadorData) -> Dictionary:
	var fichas: Array = []
	for pj in jd.personajes:
		if pj is PersonajeData:
			fichas.append(pj_a_dict(pj as PersonajeData))
	# El equipo va por INDICE dentro de `personajes`, NUNCA como copias: si el mismo personaje viajara
	# dos veces, al otro lado serian DOS objetos distintos y estaria a la vez en el equipo y en la
	# plantilla como dos personas (dos vidas, dos inventarios, y el desgaste de la pelea perdido).
	var huecos: Array = []
	for pj in jd.equipo:
		var i: int = jd.personajes.find(pj)
		if i >= 0:
			huecos.append(i)
	var bolsa: Array = []
	for it in jd.materiales:
		var m: Dictionary = Net.suelo._item_a_dict(it)
		if not m.is_empty():
			bolsa.append(m)
	var cris: Array = []
	for it in jd.crystals:
		var c: Dictionary = Net.suelo._item_a_dict(it)
		if not c.is_empty():
			cris.append(c)
	var carbonera: Array = []
	for it in jd.carbon:
		var cb: Dictionary = Net.suelo._item_a_dict(it)
		if not cb.is_empty():
			carbonera.append(cb)
	# SU INVENTARIO (lo no equipado, ver JugadorData.baul): cada pieza con su identidad entera.
	var baul: Array = []
	for it in jd.baul:
		var e: Dictionary = Game.escaparate.serializar_equipo(it as Resource)
		if not e.is_empty():
			baul.append(e)
	return {
		"baul": baul,
		"velocidad_combate": jd.velocidad_combate,
		"gacha_historial": jd.gacha_historial.duplicate(true),
		"id": jd.id, "nombre_visible": jd.nombre_visible,
		"personajes": fichas, "equipo": huecos, "lider_pos": jd.lider_pos,
		"dinero": jd.dinero, "materiales": bolsa, "crystals": cris,
		"consumibles": jd.consumibles.duplicate(),
		"mochila": Game.escaparate.serializar_equipo(jd.equipped_mochila),
		# Las HERRAMIENTAS equipadas. Solo viajan las puestas, como la mochila: el baul de
		# herramientas de cada uno se queda en su save y no tiene por que existir en este mundo.
		"pico": Game.escaparate.serializar_equipo(jd.equipped_pico),
		"hoz": Game.escaparate.serializar_equipo(jd.equipped_hoz),
		"hacha": Game.escaparate.serializar_equipo(jd.equipped_hacha),
		"cana": Game.escaparate.serializar_equipo(jd.equipped_cana),
		"cuchillo": Game.escaparate.serializar_equipo(jd.equipped_cuchillo),
		# EL FAROLILLO Y SU CARBON. No viajaban: cada autoguardado del mundo escribia al invitado sin
		# lampara, sin carbonera y sin la llama que llevaba encendida, y al volver a entrar se lo
		# encontraba a oscuras (playtest del 11/09/2026). El cebo tampoco venia.
		"lampara": Game.escaparate.serializar_equipo(jd.equipped_lampara),
		"carbon": carbonera,
		"lampara_llama": jd.lampara_llama, "lampara_llama_total": jd.lampara_llama_total,
		"cebo": jd.cebo,
		"registro_pesca": jd.registro_pesca.duplicate(true),
		"mezcla": jd.mezcla_exp, "metalurgia": jd.metalurgia_exp,
		"peleteria": jd.peleteria_exp, "herreria": jd.herreria_exp,
		"carpinteria": jd.carpinteria_exp, "cocina": jd.cocina_exp,
		"materiales_vistos": jd.materiales_vistos.duplicate(),
		"pack_inicial": jd.pack_inicial,
		"en_mazmorra": jd.en_mazmorra, "current_floor": jd.current_floor, "pos": jd.pos,
	}


# 'registrar': ¿el equipo que trae este jugador pasa a vivir en MI baul? true en un ALTA (entra al
# mundo por primera vez, o vuelve: sus cosas tienen que existir aqui). FALSE en las
# SINCRONIZACIONES periodicas (_mi_estado), donde ya estan registradas de antes y volver a hacerlo
# mete una COPIA NUEVA cada vez -- ver la nota larga de _mi_estado.
func jd_de_dict(d: Dictionary, registrar := true) -> JugadorData:
	var jd := JugadorData.new()
	jd.id = String(d.get("id", ""))
	jd.nombre_visible = String(d.get("nombre_visible", ""))
	jd.personajes = []
	for f in d.get("personajes", []):
		jd.personajes.append(pj_de_dict(f as Dictionary, registrar))
	jd.equipo = []
	for i in d.get("equipo", []):
		var idx: int = int(i)
		if idx >= 0 and idx < jd.personajes.size() and not jd.equipo.has(jd.personajes[idx]):
			jd.equipo.append(jd.personajes[idx])   # la MISMA instancia, no una copia
	if jd.equipo.is_empty() and not jd.personajes.is_empty():
		jd.equipo.append(jd.personajes[0])   # sin equipo no hay con quien jugar
	jd.lider_pos = clampi(int(d.get("lider_pos", 0)), 0, maxi(0, jd.equipo.size() - 1))
	jd.dinero = int(d.get("dinero", 0))
	jd.materiales = []
	for m in d.get("materiales", []):
		var it: Resource = Net.suelo._item_de_dict(m as Dictionary)
		if it != null:
			jd.materiales.append(it)
	jd.crystals = []
	for c in d.get("crystals", []):
		var it2: Resource = Net.suelo._item_de_dict(c as Dictionary)
		if it2 != null:
			jd.crystals.append(it2)
	jd.carbon = []
	for cb in d.get("carbon", []):
		var it3: Resource = Net.suelo._item_de_dict(cb as Dictionary)
		if it3 != null:
			jd.carbon.append(it3)
	jd.lampara_llama = float(d.get("lampara_llama", 0.0))
	jd.lampara_llama_total = float(d.get("lampara_llama_total", 0.0))
	jd.cebo = String(d.get("cebo", ""))
	jd.consumibles = (d.get("consumibles", {}) as Dictionary).duplicate()
	# La mochila va por el MISMO criterio que el resto del equipo (antes llevaba un `true` a pelo, y
	# por ahi se colaba una mochila nueva en el baul en cada sincronizacion). Es suya y vive en este
	# mundo, pero eso se decide al darla de alta, no cada minuto. Ver Game.escaparate.serializar_equipo, que le
	# guarda la capacidad porque es el unico campo de instancia que no esta en la meta.
	var mo: Resource = Game.escaparate.deserializar_equipo(d.get("mochila", {}), registrar)
	if mo is BackpackData:
		jd.equipped_mochila = mo
		jd.owned_mochilas = [mo]
	# HERRAMIENTAS, por el MISMO criterio 'registrar' que la mochila y por la misma razon: con un
	# `true` a pelo cada sincronizacion periodica metería TRES herramientas nuevas en el baul. Es el
	# bug de las 6 hachas multiplicado por tres.
	jd.owned_tools = []
	for par in [["pico", "equipped_pico"], ["hoz", "equipped_hoz"], ["hacha", "equipped_hacha"],
			["cana", "equipped_cana"], ["cuchillo", "equipped_cuchillo"], ["lampara", "equipped_lampara"]]:
		var t: Resource = Game.escaparate.deserializar_equipo(d.get(String(par[0]), {}), registrar)
		if t is ToolData:
			jd.set(String(par[1]), t)
			jd.owned_tools.append(t)
	# SU INVENTARIO, por el mismo 'registrar' que el resto: en el alta (mi _tu_jugador) pasa a mi baul;
	# en la sala cada minuto (_mi_estado) solo se apunta a su nombre. Las mochilas y herramientas de
	# repuesto van tambien a sus listas del JugadorData: _adoptar_jugador las ASIGNA y se perderian.
	jd.baul = []
	for e in d.get("baul", []):
		var it4: Resource = Game.escaparate.deserializar_equipo(e as Dictionary, registrar)
		if it4 == null:
			continue
		jd.baul.append(it4)
		if it4 is BackpackData:
			jd.owned_mochilas.append(it4)
		elif it4 is ToolData:
			jd.owned_tools.append(it4)
	jd.velocidad_combate = float(d.get("velocidad_combate", 1.0))
	jd.gacha_historial = (d.get("gacha_historial", []) as Array).duplicate(true)
	jd.registro_pesca = (d.get("registro_pesca", {}) as Dictionary).duplicate(true)
	jd.mezcla_exp = float(d.get("mezcla", 0.0))
	jd.metalurgia_exp = float(d.get("metalurgia", 0.0))
	jd.peleteria_exp = float(d.get("peleteria", 0.0))
	jd.herreria_exp = float(d.get("herreria", 0.0))
	jd.carpinteria_exp = float(d.get("carpinteria", 0.0))
	jd.cocina_exp = float(d.get("cocina", 0.0))
	jd.materiales_vistos = (d.get("materiales_vistos", {}) as Dictionary).duplicate()
	jd.pack_inicial = bool(d.get("pack_inicial", false))
	jd.en_mazmorra = bool(d.get("en_mazmorra", false))
	jd.current_floor = maxi(1, int(d.get("current_floor", 1)))
	jd.pos = d.get("pos", Vector2.ZERO)
	jd.fecha_visto = Time.get_datetime_string_from_system(false, true)
	return jd


func ficha_a_dict(pj: PersonajeData) -> Dictionary:
	var d := {}
	for campo in ["nombre", "color", "metalico", "color_alpha", "aspecto", "level",
			"ability_internal", "ability_consolidado", "ability_base_nivel",
			"fuerza", "resistencia", "destreza", "agilidad", "magia", "voluntad",
			"base_hp", "base_attack", "base_attack_des", "base_defense", "base_magic", "base_speed",
			"base_mp", "base_magia_factor", "base_crit", "base_eficacia", "base_resist_voluntad",
			"current_hp", "current_mp", "stamina",
			"desarrollos_rango", "pasivas_rng", "guardianes_vencidos",
			"nodos_elegidos", "dominio", "sin_mejoras",   # (22/11) los arboles: el doble pelea con sus nodos
			"basico_arbol", "basico_lineas", "piso_hondo",   # (23/11) y el del basico
			"esquivas_exp", "hechizos_exp", "recitado_exp",
			"dano_recibido_exp", "dano_infligido_exp", "dano_bloqueado_exp"]:
		d[campo] = pj.get(campo)
	# SU UID. Sin el, el lote que vuelve de la pelea (desgaste_a_dict lo sella con el uid del DOBLE) llegaba
	# con uid '' y _devolver_desgaste lo descartaba entero: quien peleaba en otra maquina salia sin la
	# excelia ganada y con la vida de la entrada. Tambien es la llave de hueco_huido_de al reentrar.
	d["uid"] = String(pj.uid)
	# De la FOTO, su huella (Net.fotos): esta ficha viaja en cada guardado y en cada union a una pelea, y la foto pesa
	# decenas de KB. Publicarla aqui es lo que la sube a la sala, por delante de la ficha.
	d[_HUELLA] = Net.fotos.huella_de_pj(pj)
	# Y su pocion a medias, para que el anfitrion pueda meterla en la pelea (ver _COLAS_POCION), y lo
	# que lleve puesto: estados, cargas de Foco e imbuicion (ver _LO_PUESTO).
	for campo in Net.peleas._COLAS_POCION + Net.peleas._LO_PUESTO:
		d[campo] = pj.get(campo)
	var sin_viajar: Array = []
	for r in Net.peleas._RANURAS:
		var pieza: Resource = pj.get(r)
		d[r] = Game.escaparate.serializar_equipo(pieza)
		# No basta con que el diccionario no este vacio: tiene que llevar una ruta USABLE. Una
		# version anterior mandaba la ruta del propio guardado ("user://saves/...::Resource_x"), que
		# al otro lado no carga — y como el dict no venia vacio, este aviso no saltaba.
		if pieza != null and not Game.plantillas_item._ruta_plantilla_valida(str((d[r] as Dictionary).get("ruta", ""))):
			sin_viajar.append(str(pieza.get("nombre")))
	# Una pieza que no viaja NO es un detalle: el doble entra sin ella y pelea con los puños, que es
	# un bug de balance silencioso. Se dice UNA vez por ficha, con nombres, en vez de callarlo.
	if not sin_viajar.is_empty():
		push_warning("[multi] %s viaja SIN: %s (no se pudo identificar su plantilla)" % [
			pj.nombre, ", ".join(sin_viajar)])
	# CON LOS HUECOS, y el hueco viaja como "". El set de magias guarda la RANURA de cada una (ver
	# Game.saber._set_hechizos), asi que saltarse los null aqui corria las magias del doble una posicion:
	# el clasico campo que se pierde solo en multi y no da ningun error.
	var hechizos: Array = []
	for s in Game.saber.hechizos_con_huecos(pj):
		if s != null and not String(s.resource_path).is_empty():
			hechizos.append(s.resource_path)
		else:
			hechizos.append("")
	d["spells"] = hechizos
	# Y los que SABE, que no son los mismos desde que aprender dejo de tener tope: sin mandarlos, al
	# otro lado el doble llega sin lista de sabidos y su pantalla de magias sale vacia -- no podria
	# volver a ponerse uno que se acaba de quitar. Es justo el fallo que solo se ve en multi.
	var sabidos: Array = []
	for s in Game.saber.hechizos_sabidos(pj):
		if s != null and not String(s.resource_path).is_empty():
			sabidos.append(s.resource_path)
	d["spells_sabidos"] = sabidos
	# HABILIDADES de arma: lo que SABE y el set que lleva puesto POR TIPO DE ARMA. Sin esto el
	# doble entraba a la pelea con el set por DEFECTO de su arma en vez de con el suyo, que es un
	# bug de balance callado (el jugador ve otras cuatro habilidades y nadie avisa).
	# Viajan como rutas .tres, igual que los hechizos; el dict va con la clave en texto porque el
	# JSON no tiene claves enteras (al otro lado se vuelve a int, ver ficha_de_dict).
	var sabidas: Array = []
	for ab in pj.habilidades_aprendidas:
		if ab != null and not String(ab.resource_path).is_empty():
			sabidas.append(ab.resource_path)
	d["habs_sabidas"] = sabidas
	var sets: Dictionary = {}
	for clave in pj.loadout_habilidades:
		var rutas: Array = []
		for ab in pj.loadout_habilidades[clave]:
			# Los HUECOS viajan como "" y NO se saltan. Saltarlos acorta el array, y un set corto
			# es justo lo que Game.saber._set_guardado interpreta como "posiciones que nunca han
			# existido" -> se las autorrellena. Resultado: el doble entraba con cuatro habilidades
			# donde su dueño llevaba una a proposito.
			rutas.append(ab.resource_path if ab != null and not String(ab.resource_path).is_empty() else "")
		sets[str(clave)] = rutas
	d["habs_sets"] = sets
	# SOBREPESO del que se une: viaja para que su doble vaya lento EL solo, no todo el grupo del
	# anfitrion. Es del loadout del HUMANO (su mochila), asi que va una vez por ficha con el mismo valor.
	d["overload"] = Game.overload_speed_factor()
	# AGOTAMIENTO (correr sin fuelle) y COOLDOWNS pendientes de sus habilidades. Los dos duran ENTRE
	# combates y los dos se perdian al unirse a la pelea de otro: el doble entraba descansado y con
	# los CD a cero. Van aqui, no en _LO_PUESTO, porque no son campos de la ficha (uno es una meta y
	# el otro vive en Game.en_pelea.ability_cooldowns_persist). Los CD viajan por RUTA, ver Game.en_pelea.cds_a_rutas.
	d["sin_fuelle"] = bool(pj.get_meta("sin_fuelle", false))
	d["cds"] = Game.en_pelea.cds_a_rutas(Game.en_pelea.ability_cooldowns_persist.get(pj, {}))
	# Y SU AGUANTE [actual, maximo], medido AQUI, que es donde esta su cuerpo. La pelea que ejecuta la
	# sala no tiene jugador en el mapa del que leerlo; y aun con jugador, el del LIDER vive en
	# variables del cuerpo (current_stamina), no en la ficha, asi que el doble entraba con el rancio.
	var pnode: Node = get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("aguante_de_grupo"):
		var ag: Vector2 = pnode.aguante_de_grupo(pj)
		d["aguante"] = [ag.x, ag.y]
	# QUE CUERPO DEL MAPA ES: 0 = yo (el lider), k = mi compañero k-1, en el orden de Game.grupo.companeros(),
	# que es el mismo en el que viajan sus posiciones (party_trail.posiciones_red). Lo necesita el
	# combate en el mapa: quien lleva la pelea tiene que saber a que cuerpo de los mios -- el avatar, o
	# el cuerpo de compañero numero tal -- corresponde este doble para ver donde esta. -1 = sin cuerpo.
	d["cuerpo"] = Game.arena_mapa.indice_de_cuerpo(pj)
	return d


# registrar: ¿el equipo que llega pasa a vivir en MI baul?
#   false (por defecto) = es el DOBLE de otro humano en una pelea: su arma NO es mia. Sin esto se
#     colaba en mi baul una copia por cada vez que se unia a mi pelea (el bug de las 6 hachas).
#   true = el personaje es PERMANENTE y este mundo es su casa (un invitado que se crea o que vuelve
#     en un mundo compartido): entonces su equipo TIENE que registrarse, porque el baul del mundo es
#     el sitio donde viven esos objetos.
const _HUELLA := "imagen_huella"

func ficha_de_dict(d: Dictionary, registrar := false) -> PersonajeData:
	var pj := PersonajeData.new()
	for campo in d:
		if campo == "spells" or campo == "habs_sabidas" or campo == "habs_sets" or Net.peleas._RANURAS.has(campo) \
				or campo == _HUELLA:
			continue
		var v = d[campo]
		if _PERMANENTES_HONDOS.has(campo) and v is Dictionary:
			v = (v as Dictionary).duplicate(true)
		elif _PERMANENTES_HONDOS.has(campo) and v is Array:
			v = (v as Array).duplicate(true)
		pj.set(campo, v)
	# La foto: ya, o en cuanto llegue (ver ficha_a_dict).
	Net.fotos.poner_en(pj, int(d.get(_HUELLA, 0)))
	for r in Net.peleas._RANURAS:
		var item: Resource = Game.escaparate.deserializar_equipo(d.get(r, {}), registrar)
		if item != null:
			pj.set(r, item)
			# Y su meta EQUIPADA apuntando al MISMO dict que la del objeto. Sin esto el doble
			# llevaba el arma pero con tier 1 y rareza comun: la identidad la lee equip_meta[slot]
			# (ver Game.desgaste._meta), no el objeto. Es la misma invariante que restaura
			# _realinear_equip_meta al cargar una partida.
			pj.equip_meta[r.replace("equipped_", "")] = Game.desgaste.meta_de(item)
	# El "" es un hueco VACIO y se restaura como tal: las ranuras del doble son las del original.
	# Una ficha vieja llega compacta y sin "": entra tal cual y Game.saber._set_hechizos la rellena de
	# huecos por detras, que es exactamente lo que era.
	var hechizos: Array = []
	for ruta in d.get("spells", []):
		var s = load(String(ruta)) if not String(ruta).is_empty() else null
		hechizos.append(s)
	pj.equipped_spells = hechizos
	# Los SABIDOS. Una ficha de una version anterior no trae la clave: se queda vacia y
	# Game.saber.hechizos_sabidos la reconstruye desde los equipados, que es lo que habia antes.
	var sabidos: Array = []
	for ruta in d.get("spells_sabidos", []):
		var s2 = load(String(ruta))
		if s2 != null:
			sabidos.append(s2)
	pj.hechizos_aprendidos = sabidos
	# Habilidades de arma (ver ficha_a_dict). La clave del set vuelve a int: es el
	# WeaponData.Tipo con el que la guardo Game.saber.clave_loadout.
	var sabidas: Array = []
	for ruta in d.get("habs_sabidas", []):
		var ab = load(String(ruta))
		if ab != null:
			sabidas.append(ab)
	pj.habilidades_aprendidas = sabidas
	var sets: Dictionary = {}
	var sets_in: Dictionary = d.get("habs_sets", {})
	for clave in sets_in:
		var lista: Array = []
		for ruta in sets_in[clave]:
			# "" = hueco que su dueño dejo vacio; entra como null y se respeta tal cual.
			lista.append(load(String(ruta)) if String(ruta) != "" else null)
		sets[int(str(clave))] = lista
	pj.loadout_habilidades = sets
	# Lo que no es campo de la ficha, en metas (ver ficha_a_dict): las lee Game al meterlo en la
	# pelea. Los cooldowns siguen aqui en RUTAS; se traducen al aplicarlos.
	pj.set_meta("sin_fuelle", bool(d.get("sin_fuelle", false)))
	pj.set_meta("cds", d.get("cds", {}))
	if d.has("aguante"):
		pj.set_meta("aguante", d["aguante"])   # lo lee Game.en_pelea.aguante_para_combate
	pj.set_meta("cuerpo_red", int(d.get("cuerpo", -1)))   # que cuerpo de su dueño es (ver ficha_a_dict)
	pj.asegurar_stats()   # una ficha de una version de antes de la Voluntad no trae su clave
	return pj


# Lo que el doble ha vivido en la pelea, para devolverselo a su dueño.
func desgaste_a_dict(pj: PersonajeData) -> Dictionary:
	var d := {}
	for campo in Net.peleas._VUELVE:
		var v = pj.get(campo)
		# COPIA, no referencia. Los tres dicts de habilidad y los estados son objetos: metidos a pelo,
		# el lote apunta al MISMO dict de la ficha, asi que cualquier cambio posterior lo reescribe por
		# detras. Por red no se nota (el RPC serializa), pero en local el lote mentia.
		d[campo] = v.duplicate(true) if (v is Dictionary or v is Array) else v
	# DE QUIEN ES ESTE LOTE. Va aparte de _VUELVE a proposito: el uid identifica, no se aplica (si
	# entrara en el bucle de arriba, aplicar_desgaste se lo escribiria encima al de casa).
	#
	# Antes el lote no llevaba identidad ninguna y el dueño lo cruzaba POR POSICION con su formacion
	# (ver _devolver_desgaste). Un solo puesto de desfase no "suma mal": COPIA un personaje entero
	# encima de otro -- excelia, nivel, las cinco stats, vida y contadores.
	d["uid"] = String(pj.uid)
	# Los COOLDOWNS que le queden al doble: van APARTE de _VUELVE porque no son un campo de la ficha
	# (viven en Game.en_pelea.ability_cooldowns_persist, ver Game.en_pelea.cds_a_rutas). Si no vuelven, el que se une a
	# la pelea de otro sale de ella con todas sus habilidades listas. Mientras se pelea los buenos
	# son los del COMBATIENTE (el dict de Game solo tiene los de la entrada): asi tambien salen bien
	# si se marcha a mitad, que es el otro camino que pasa por aqui.
	var vivo: Combatant = Game.estados_mapa.combatant_de_pj(pj)
	# Por id (IdsRed): el lote solo viaja, no se guarda. Game.en_pelea.cds_de_rutas entiende los dos.
	d["cds"] = IdsRed.claves_a_red(Game.en_pelea.cds_a_rutas(vivo.ability_cooldowns if vivo != null \
		else Game.en_pelea.ability_cooldowns_persist.get(pj, {})))
	# LA DURABILIDAD de lo que lleva puesto, por ranura. La pelea desgasta el arma y la armadura DEL
	# DOBLE (su equip_meta), que es una copia: sin esto el equipo de quien peleaba en otra maquina no se
	# gastaba nunca. Con la pelea en la sala eso seria el de TODOS.
	var dur: Dictionary = {}
	for slot in pj.equip_meta:
		var m = pj.equip_meta[slot]
		if m is Dictionary and (m as Dictionary).has("durabilidad"):
			dur[slot] = float(m["durabilidad"])
	d["dur"] = dur
	# Y LAS PASIVAS que haya sacado dentro (una tirada de 1 entre 500.000 no puede quedarse en la copia).
	d["pasivas_pendientes"] = (pj.pasivas_pendientes as Dictionary).duplicate()
	# LA MUNICION que se QUITO cargando otra encima: salio de SU bolsa, asi que vuelve a ella (por ruta y calidad).
	# La que quedo cargada NO: se queda puesta para la pelea siguiente (municion_cargada, en _VUELVE).
	var mun: Array = []
	if vivo != null:
		for par in vivo.municion_devolver:
			mun.append([IdsRed.de(par[0]), int(par[1])])   # por id: el lote solo viaja
	d["municion"] = mun
	return d


# LO QUE SOLO SUBE se funde por MAXIMO; lo demas se asigna.
#
# La excelia y los contadores ocultos nunca bajan, asi que si lo que llega es MENOR que lo que ya
# tengo, lo que llega esta rancio y hay que ignorarlo. Asignar a pelo tenia dos formas de perder
# progreso de verdad:
#   - la excelia de un ENCARGO que aterriza mientras espejo una pelea (Net._set_excelia_encargo
#     escribe en el PersonajeData real) se borraba al cerrarse la pelea;
#   - cualquier lote rezagado o repetido revertia lo ganado desde que se mando la ficha.
# Con el maximo, el peor caso de un paquete raro es que no aporte nada, nunca que reste.
const _SOLO_SUBEN := ["esquivas_exp", "hechizos_exp", "recitado_exp",
	"dano_recibido_exp", "dano_infligido_exp", "dano_bloqueado_exp"]
const _DICTS_HABILIDAD := ["ability_internal", "ability_consolidado", "ability_base_nivel", "dominio"]   # dominio: 22/11

# LO VIVIDO EN UNA PELEA POR UN JUGADOR QUE SE CAYO (fase 5 de la BD): se apunta en su ficha del mundo, en
# la sala. Si ya ha vuelto con otra conexion, su partida viva es la suya: se le manda a el.
func desgaste_de_ausente(ident: String, lote: Array) -> void:
	if Net.es_host:
		_desgaste_de_ausente(ident, lote)
	else:
		_desgaste_de_ausente.rpc_id(1, ident, lote)


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _desgaste_de_ausente(ident: String, lote: Array) -> void:
	if not Net.es_host:
		return
	var vivo: int = Net.peer_de_identidad(ident)
	if vivo != 0:
		_desgaste_suelto.rpc_id(vivo, lote)
		return
	var jd = Game.grupo.jugadores_mundo.get(ident)
	if jd == null:
		push_warning("[multi] lo vivido en la pelea por %s no tiene ficha en el mundo: se pierde" % ident)
		return
	for d_ in lote:
		var d := d_ as Dictionary
		for pj in (jd as JugadorData).personajes:
			if pj != null and String((pj as PersonajeData).uid) == String(d.get("uid", "")):
				aplicar_desgaste(pj, d)
				break
	print("[multi] lo vivido en la pelea por %s, apuntado en su ficha del mundo (%d personajes)" % [ident, lote.size()])


# Corre en el jugador que ya volvio: lo de la pelea que dejo, sobre sus personajes (por uid).
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _desgaste_suelto(lote: Array) -> void:
	for d_ in lote:
		var d := d_ as Dictionary
		var pj: PersonajeData = Net.peleas.caidos_red._mio_de_la_plantilla(String(d.get("uid", "")))
		if pj != null:
			aplicar_desgaste(pj, d)


func aplicar_desgaste(pj: PersonajeData, d: Dictionary) -> void:
	for campo in Net.peleas._VUELVE:
		if not d.has(campo):
			continue
		if campo in _DICTS_HABILIDAD:
			pj.set(campo, _fundir_maximo(pj.get(campo), d[campo]))
		elif campo in _SOLO_SUBEN:
			pj.set(campo, maxf(float(pj.get(campo)), float(d[campo])))
		else:
			pj.set(campo, d[campo])
	if d.has("cds"):
		Game.en_pelea.ability_cooldowns_persist[pj] = Game.en_pelea.cds_de_rutas(d["cds"] as Dictionary)
	# La durabilidad solo BAJA en una pelea: se queda la menor (un lote rezagado no puede reparar nada).
	# El aviso de pieza gastada/rota sale aqui, en la maquina de su dueño, que es quien lo tiene que ver.
	var dur: Dictionary = d.get("dur", {})
	for slot in dur:
		if not (pj.equip_meta.get(slot) is Dictionary):
			continue
		var antes: float = Game.desgaste.durabilidad_slot(String(slot), pj)
		var ahora: float = minf(antes, float(dur[slot]))
		if ahora < antes:
			pj.equip_meta[slot]["durabilidad"] = ahora
			Game.desgaste._avisar_durabilidad(String(slot), pj, antes, ahora)
	for id in (d.get("pasivas_pendientes", {}) as Dictionary):
		pj.pasivas_pendientes[id] = true
	var mun: Array = []
	for par in (d.get("municion", []) as Array):
		var md: MunicionData = (IdsRed.cargar(int(par[0])) if par[0] is int else load(String(par[0]))) as MunicionData
		if md != null:
			mun.append([md, int(par[1])])
	Game.consumo.devolver_municion_a_bolsa(mun)
	# Los estados vuelven como datos, pero lo que el mapa lee de ellos (cuanto te frenan, sus chips)
	# esta CACHEADO en la ficha: sin recalcularlo, el que se une a una pelea salia con el Pegajoso
	# puesto y andando a velocidad normal, y sin chips que lo dijeran.
	Game.estados_mapa.refrescar_cache_estados(pj)


# Dos dicts de habilidad, quedandose con el mayor de cada stat. Las claves que solo esten en uno de
# los dos entran tal cual: un peer de otra version puede no traerlas todas.
func _fundir_maximo(mio_, suyo_) -> Dictionary:
	var mio := (mio_ if mio_ is Dictionary else {}) as Dictionary
	var suyo := (suyo_ if suyo_ is Dictionary else {}) as Dictionary
	var out: Dictionary = mio.duplicate()
	for k in suyo:
		out[k] = maxf(float(mio.get(k, 0.0)), float(suyo[k]))
	return out


# --- GUARDADO PREVENTIVO: el host guarda por los dos -------------------------------------------
#
# El guardado sincronizado de verdad (hito 6: un save autoritativo, la expedicion congelada y la
# posicion de cada invitado por identidad) es mucho mas grande y sigue pendiente. Esto es el
# PREVENTIVO acordado con el usuario: cuando el host da a Guardar, el invitado tambien guarda -- en SU
# ranura, en el PUEBLO de SU mundo, con el personaje tal y como esta en ese momento.
#
# Lo que se le guarda: objetos, nivel, excelia, oficios, pasivas... todo lo del PERSONAJE.
# Lo que NO: el progreso del MUNDO (bosses, tienda T2, mapa, vetas agotadas, baul y cofres comunes),
# porque eso es del mundo del HOST y en el suyo no lo ha hecho. De ahi el congelado de abajo.
#
# CONTRAPARTIDA (avisada): el invitado pierde el SITIO. Si estaba en el piso 8, al cargar sale en su
# pueblo. Su personaje y su bolsa, intactos.

# Lo que era MIO al entrar en la sesion, para devolverlo al save y no volcar el mundo del host.
# Vacio = no estoy de invitado (o ya me fui).
var _mundo_propio: Dictionary = {}


# Solo cliente, al conectar: aparta los campos del mundo PROPIO antes de que el host mande el suyo.
#
# No es cosmetico: mientras tengo el candado del taller, Game.baul ES EL BAUL DEL HOST
# (ver _taller_ok). Guardar a pelo me metia en mi save los materiales de mi compañero.
func _congelar_mi_mundo() -> void:
	_mundo_propio = {
		"almacen_materiales": Game.baul.a_lista(),
		"bote_dinero": Game.bote_dinero,
		"cofre_equipo": Game.cofre_equipo.duplicate(true),
		"cofre_consumibles": Game.cofre_consumibles.duplicate(true),
		# Los ENCARGOS son del mundo, igual que el cofre: los del host apuntan a gente y herramientas
		# que en mi partida no existen, asi que los mios se apartan y vuelven al desconectar.
		"encargos": Game.encargos.duplicate(true),
		"encargo_next_id": Game.encargos_grupo._encargo_next_id,
		"mazmorra_persistente": Game.mazmorra_persistente.duplicate(true),
		"mapa_snapshot": Game.mapa_snapshot.duplicate(true),
		"mapa_trabajo": Game.mapa_trabajo.duplicate(true),
		"bosses_derrotados": Game.bosses_derrotados.duplicate(),
		# Que METALES/MADERAS conoce mi oficio. Es progreso del MUNDO tanto como los bosses: lo que
		# se descubre picando aqui sale de las vetas del host, y si se queda pegado, al volver a mi
		# partida el herrero me ofrece sub-tiers que en mi mundo no he sacado nunca. Es la mitad
		# "LAN de siempre" del bug de los sub-tiers regalados; la otra mitad (mundo compartido) la
		# tapa Game.partidas.limpiar_mundo_heredado.
		"materiales_vistos": Game.materiales_vistos.duplicate(),
		# LA BIBLIOTECA con la que entre. Mientras dure la sesion es COMUN (lo que lea uno vale para
		# todos, ver _set_biblioteca), pero al salir cada uno recupera la suya: una tarde jugando con
		# tu hermano no te puede completar media coleccion. Es lo mismo que se hace con los bosses y
		# con los materiales conocidos.
		"biblioteca": Game.biblioteca.duplicate(),
		# El cupo del novato de MI mundo. Mientras juegue de invitado gasto el del host, y este vuelve
		# intacto al salir (Game.partidas.exportar_partida_invitado).
		"tiradas_novato": Game.tiradas_novato,
	}


# ¿Estoy jugando de invitado en el mundo de otro? Lo consulta Game.partidas.exportar_partida_invitado.
func mundo_propio_congelado() -> Dictionary:
	return _mundo_propio


# ============================================================
#  GUARDAR EN UN MUNDO COMPARTIDO: al reves que en el LAN de siempre
#  LAN de siempre: "guardaos todos" = cada uno escribe SU ranura. Aqui no: hay UN save y lo escribe
#  el HOST, asi que lo que se pide no es "guardate" sino "MANDAME LO TUYO".
#
#  Se espera a que contesten, pero con plazo: si alguien no responde (se le fue la red justo ahora),
#  se escribe su ultimo JugadorData conocido. Nunca se pierde su personaje; como mucho, sus ultimos
#  minutos. Bloquear el guardado del mundo por un peer mudo seria peor.
# ------------------------------------------------------------
const _PLAZO_ESTADOS := 1.5

var _estados_pedidos: Array = []   # peers a los que se les ha pedido y aun no han contestado


func recoger_estados(cerrando: bool = false) -> void:
	if not Net.activo or not Net.es_host or not Net.mundo_compartido:
		return
	_estados_pedidos = Net._peers.keys()
	if _estados_pedidos.is_empty():
		return
	# A cada uno, diciendole si ya tengo una base suya con la que juntar solo lo que cambie (ver _mi_estado).
	for pid in _estados_pedidos:
		# Con BARRERA (canales, 29/10): lo que le he mandado antes por otros canales (el desgaste de una pelea, un retiro
		# del hogar...) tiene que estar ya en su estado cuando me lo mande.
		var hay_base: bool = _base_estado.has(String(Net._identidades.get(pid, "")))
		_dame_tu_estado.rpc_id(pid, cerrando, hay_base, Net.canales.barrera(pid))
	var esperado := 0.0
	while not _estados_pedidos.is_empty() and esperado < _PLAZO_ESTADOS:
		await get_tree().create_timer(0.1).timeout
		esperado += 0.1
	if not _estados_pedidos.is_empty():
		push_warning("[multi] %d jugador(es) no mandaron su estado: se guarda el ultimo que tengo" % \
			_estados_pedidos.size())
	_estados_pedidos.clear()


# El host pide lo mio. Corre en el INVITADO.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _dame_tu_estado(cerrando: bool, hay_base: bool = false, barrera: int = 0) -> void:
	if Net.es_host:
		return
	# Primero, lo que la sala me mando antes de pedirmelo (por los otros canales): si no, mandaria un estado sin ello.
	await Net.canales.pasada(multiplayer.get_remote_sender_id(), barrera)
	# SOLO LO QUE HA CAMBIADO (fase 3, 28/10): eran ~83 KB en cada guardado (el baul entero, cada minuto), y
	# casi nada cambia de uno a otro. Sin base en la sala (sala nueva, o es la primera vez), entero.
	var d: Dictionary = jd_a_red(jd_a_dict(Game.partidas.mi_jugador_data()))   # con ids: las partes se comparan ya asi
	if not hay_base:
		_hash_enviado.clear()
	var r: Array = solo_lo_cambiado(d, _hash_enviado)
	_hash_enviado = r[1]
	Net.cartera.declarar()
	_mi_estado.rpc_id(1, Net.zip(r[0] if hay_base else d), Net.canales.barrera(1))
	if not cerrando:
		Net._aviso_esquina("Partida guardada")
		return
	# El mundo se cierra: aqui no me queda nada (mi personaje se queda dentro de el). Un respiro para
	# que el paquete de arriba salga antes de cortar, o se guardaria sin mi ultimo rato.
	await get_tree().create_timer(0.4).timeout
	Net.desconectar()
	Net.estado_cambiado.emit("Se cerró el mundo. Tu personaje queda guardado dentro.")
	Net.avatares_red._sacar_a_escena(Mundos.menu_al_salir())


# Lo que manda el invitado. Corre EN EL HOST: lo mete en el mundo, tal cual, a nombre de su identidad.
#
# SIN REGISTRAR EL EQUIPO, y esto es lo importante. Esto corre en CADA guardado (el autoguardado del
# mundo es cada 60 s), y reconstruir una ficha con registrar=true mete su equipo en MI baul. Como
# crear_item hace base.duplicate(), cada vuelta son objetos NUEVOS y el guardia `not
# owned_weapons.has(item)` -- que compara por REFERENCIA -- no los reconoce: cada guardado añadia
# arma + escudo + 5 piezas + mochila al baul del host, y en media hora lo dejaba inservible.
# Su equipo ya se registro cuando entro al mundo (_alta_jugador / _alta_personaje); esto es una
# ACTUALIZACION, no un alta. Es el mismo fallo que el "bug de las 6 hachas" de ficha_de_dict, que se
# arreglo para el camino del combate y quedo vivo en este.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _mi_estado(z: Array, barrera: int = 0) -> void:
	var d: Dictionary = jd_de_red(Net.unzip_dict(z))
	if not Net.es_host or not Net.mundo_compartido:
		return
	var quien := multiplayer.get_remote_sender_id()
	# Lo que me pidio antes por otros canales (depositar, recoger...) va primero: su estado ya lo cuenta hecho.
	await Net.canales.pasada(quien, barrera)
	var identidad := String(Net._identidades.get(quien, ""))
	if identidad == "":
		return
	if bool(d.get(_PARCIAL, false)):
		if not _base_estado.has(identidad):
			# No deberia pasar (solo se manda en parte si le dije que tenia base): me quedo con lo ultimo y la
			# siguiente vez se lo pido entero.
			push_warning("[multi] estado en parte sin base de %s: se ignora" % identidad)
			_estados_pedidos.erase(quien)
			return
		d = juntar_estado(_base_estado[identidad], d)
	_base_estado[identidad] = d
	var jd: JugadorData = jd_de_dict(d, false)
	jd.id = identidad          # manda MI registro de quien es, no lo que diga el paquete
	_conservar_fotos(jd, Game.grupo.jugadores_mundo.get(identidad))
	Net.cartera.conservar(Game.grupo.jugadores_mundo.get(identidad), jd)   # (04/12) el dinero y la bolsa los lleva la sala
	# El estado ANTERIOR se tira: que se lleve consigo la meta de su equipo. Sin esto la fuga seguia
	# por debajo: crear_item apunta en item_meta ANTES de mirar 'registrar', asi que cada
	# sincronizacion dejaba ~8 entradas huerfanas que no purga nadie y que se vuelcan enteras al
	# save (y cada clave es un Resource, o sea un [sub_resource] entero en el .tres).
	_olvidar_meta_de(Game.grupo.jugadores_mundo.get(identidad))
	Game.grupo.jugadores_mundo[identidad] = jd
	_estados_pedidos.erase(quien)
	print("[multi] estado recibido de ", jd.nombre_visible, ": ", jd.resumen())


# LA SALA NO PIERDE UNA FOTO: si el estado nuevo trae la huella de una foto que aun no me ha llegado (no deberia: la
# subida va por delante en el mismo canal), el personaje se queda con la que ya tenia hasta que llegue la nueva. Si
# no, el guardado de ese rato lo dejaria sin cara.
func _conservar_fotos(nuevo: JugadorData, viejo) -> void:
	if not (viejo is JugadorData):
		return
	var antes: Dictionary = {}
	for pj in (viejo as JugadorData).personajes:
		if pj is PersonajeData and not (pj as PersonajeData).imagen.is_empty():
			antes[String((pj as PersonajeData).uid)] = pj
	for pj in nuevo.personajes:
		if not (pj is PersonajeData) or not (pj as PersonajeData).imagen.is_empty():
			continue
		var espera: int = int(pj.get_meta(PersonajeData.META_FOTO_PENDIENTE, 0))
		var old: PersonajeData = antes.get(String((pj as PersonajeData).uid))
		if espera == 0 or old == null:
			continue
		push_warning("[fotos] %s llega con una foto que la sala aun no tiene: se queda con la de antes" % old.nombre)
		(pj as PersonajeData).set_imagen(old.imagen)
		if old.huella_imagen() != espera:
			Net.fotos.poner_en(pj, espera)   # y la nueva la pisa al llegar


# EL ESTADO EN PARTES (fase 3). En el invitado, el hash de cada seccion de lo ultimo que mande; en la sala, el ultimo
# estado ENTERO de cada identidad, con el que se juntan las partes. Las secciones son las claves de jd_a_dict.
const _PARCIAL := "_parcial"
const _CLAVES := "_claves"
var _hash_enviado: Dictionary = {}   # (invitado) clave -> hash de lo que se mando
var _base_estado: Dictionary = {}    # (sala) identidad -> el ultimo estado entero


# Lo que hay que mandar de 'd' sabiendo los hashes de lo que ya se mando: [envio, hashes nuevos]. El envio lleva las
# secciones que han cambiado y la lista de todas (para que la sala quite las que ya no esten).
static func solo_lo_cambiado(d: Dictionary, enviado: Dictionary) -> Array:
	var envio: Dictionary = {_PARCIAL: true, _CLAVES: PackedStringArray(d.keys())}
	var hashes: Dictionary = {}
	for k in d:
		var h: int = hash(d[k])
		hashes[k] = h
		if not enviado.has(k) or int(enviado[k]) != h:
			envio[k] = d[k]
	return [envio, hashes]


# La sala: el estado entero que resulta de poner 'parte' sobre 'base'.
static func juntar_estado(base: Dictionary, parte: Dictionary) -> Dictionary:
	var claves: PackedStringArray = parte.get(_CLAVES, PackedStringArray(base.keys()))
	var out: Dictionary = {}
	for k in claves:
		if parte.has(k):
			out[k] = parte[k]
		elif base.has(k):
			out[k] = base[k]
	return out


# La meta del equipo de un JugadorData que se va a TIRAR. Esas piezas las fabrico la sincronizacion
# anterior y no las referencia ya nadie, pero item_meta las tiene de CLAVE y eso las mantiene vivas
# (y las escribe en el save) para siempre.
func _olvidar_meta_de(jd) -> void:
	if not (jd is JugadorData):
		return
	for pj in (jd as JugadorData).personajes:
		if pj is PersonajeData:
			for r in Net.peleas._RANURAS:
				_olvidar_meta_item((pj as PersonajeData).get(r))
	_olvidar_meta_item((jd as JugadorData).equipped_mochila)
	for it in (jd as JugadorData).baul:
		_olvidar_meta_item(it)
	for t in [(jd as JugadorData).equipped_pico, (jd as JugadorData).equipped_hoz,
			(jd as JugadorData).equipped_hacha, (jd as JugadorData).equipped_cana,
			(jd as JugadorData).equipped_cuchillo, (jd as JugadorData).equipped_lampara]:
		_olvidar_meta_item(t)


func _olvidar_meta_item(item) -> void:
	if not (item is Resource):
		return
	# SALVAGUARDA: si la pieza SI vive en mi baul (viene de un alta con registro, o de lo que dejo
	# acumulado este bug), su meta es la buena y borrarla la degradaria a T1/Comun -- meta_de fabrica
	# un por-defecto cuando no encuentra la entrada. Solo se olvida lo que no es de nadie.
	# Se pregunta por TIPO antes del has(): los arrays estan tipados y preguntarle a owned_armor por
	# un arma revienta (ver la nota de Game.escaparate.sacar_de_baul).
	if item is ArmorData:
		if Game.owned_armor.has(item):
			return
	elif item is BackpackData:
		if Game.owned_mochilas.has(item):
			return
	elif item is ToolData:
		if Game.owned_tools.has(item):
			return
	elif Game.owned_weapons.has(item):
		return
	Game.objetos.item_meta.erase(item)


# Solo host: guardar por los dos. Mi partida la guarda quien me llama (el menu de pausa); aqui se le
# pide a cada invitado que guarde la suya. 'cerrando' = el host ha dado a "Guardar y SALIR": el
# invitado, ademas de guardar, se vuelve A SU MUNDO con la partida ya guardada, en vez de comerse un
# "el host ha cerrado la partida" a secas.
#
# ⚠️ ESTO ES EL CAMINO LEGADO (cada uno con su ranura). En un MUNDO COMPARTIDO no se usa: alli se
# llama a recoger_estados() y el host escribe UN save (ver arriba).
func guardar_todos(cerrando: bool = false) -> void:
	if not Net.activo or not Net.es_host or multiplayer.multiplayer_peer == null:
		return
	# A TODOS los peers. Con dos o tres invitados guardan todos, cada uno en su ranura: aqui no hay nada que asuma un
	# solo invitado.
	# A cada uno con su BARRERA (canales, 29/10): que guarde con lo que le he mandado antes por los otros canales.
	for pid in Net._peers:
		_guardar_ahora.rpc_id(pid, cerrando, Net.canales.barrera(pid))
	if not cerrando:
		return
	# Un respiro antes de que el host corte: los RPC salen en el siguiente poll, y desconectar en el
	# mismo frame tiraria el paquete sin enviarlo (misma trampa que _rechazado). Sin esto el invitado
	# se quedaria sin guardar.
	await get_tree().create_timer(0.3).timeout


# Lo llama el INVITADO desde el menu de pausa: guardar no es privilegio del host. El invitado no
# puede guardar por su cuenta y ya (el host tiene que volcar SU mundo, que es donde estais jugando),
# asi que se lo PIDE y el host hace exactamente lo mismo que si hubiera pulsado el boton el.
func pedir_guardar_todos(cerrando: bool = false) -> void:
	if not Net.activo or multiplayer.multiplayer_peer == null:
		return
	if Net.es_host:
		return   # el host no se pide nada a si mismo: pause_menu ya llama a guardar_todos
	_pedir_guardar.rpc_id(1, cerrando)


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _pedir_guardar(cerrando: bool = false) -> void:
	if not Net.es_host:
		return
	var quien: int = multiplayer.get_remote_sender_id()
	# MUNDO COMPARTIDO: no hay "guardar por los dos", hay UN save. Se recogen los estados de todos
	# (incluido el del que lo pide) y se escribe; Mundos.autoguardar ya hace las dos cosas en orden.
	if Net.mundo_compartido:
		var bien: bool = await Mundos.autoguardar()
		_aviso_guardado.rpc_id(quien, bien)
		return
	# El guardado del host lo hace Game (es quien habla con Perfil: ver la nota de _guardar_ahora).
	var ok: bool = Game.partidas.guardar_mi_partida()
	_aviso_guardado.rpc_id(quien, ok)
	if ok:
		# Y de aqui salen los guardados de TODOS los invitados, el que lo pidio incluido.
		guardar_todos(cerrando)


# Corre en el INVITADO que pidio guardar: si el host no pudo, que no se quede pensando que si.
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _aviso_guardado(ok: bool) -> void:
	Net.guardado_respondido.emit(ok)
	if not ok:
		Net._toast("El anfitrión no ha podido guardar: tu partida tampoco se ha guardado.")


# Corre en el INVITADO: guarda en SU ranura, en el pueblo de SU mundo.
@rpc("authority", "call_remote", "reliable", Canal.PARTIDA)
func _guardar_ahora(cerrando: bool = false, barrera: int = 0) -> void:
	await Net.canales.pasada(multiplayer.get_remote_sender_id(), barrera)
	# El guardado en si lo hace Game (es quien habla con Perfil): si net.gd llamara a Perfil se cerraria
	# un ciclo net -> Perfil -> Game -> net y GDScript deja de inferir los tipos de Game.* aqui dentro.
	var ok: bool = Game.partidas.guardar_partida_invitado()
	if not cerrando:
		# El exito es rutina (va a la esquina); el FALLO si es una noticia y sale en grande.
		if ok:
			Net._aviso_esquina("Partida guardada")
		else:
			Net._toast("El anfitrión ha guardado, pero tu partida no se ha podido guardar.")
		return
	# El host cierra la sesion. Me vuelvo A MI MUNDO con lo que se acaba de guardar: se RECARGA de la
	# ranura, que es la unica forma de garantizar que no me llevo nada del mundo del host (baul, mapa,
	# bosses, el piso en el que estaba). Salgo de la sesion PRIMERO, o desconectar pisaria lo cargado
	# restaurando el baul de antes.
	Net.desconectar()
	if ok and Game.partidas.recargar_mi_partida():
		Net.estado_cambiado.emit("El anfitrión ha guardado y cerrado. Vuelves a tu mundo.")
	else:
		# No se pudo guardar/recargar: al menos no dejarle dentro de un piso del mundo del host.
		Game.current_floor = 1
		Game.mapa_visto.olvidar_mazmorra()
		Net.estado_cambiado.emit("El anfitrión ha cerrado la partida.")
	Net.avatares_red._sacar_a_escena("res://scenes/levels/town.tscn")


# ============================================================
#  EL PERSONAJE DEL QUE SE UNE (mundo compartido)
#  Tres mensajes y una regla: el invitado NO entra hasta que tiene ficha.
#    host -> _tu_jugador        "este eres tu en este mundo" (vuelve alguien conocido)
#    host -> _crea_tu_personaje "no te conozco: hazte uno" (primera vez)
#    cliente -> _alta_personaje  el que acaba de crear; el host lo guarda EN EL MUNDO
#    cliente -> _listo           ya lo he aplicado, y este es mi aspecto de verdad
#  El aspecto viaja en _listo y no en el saludo porque al saludar el invitado todavia no tiene cara.
# ------------------------------------------------------------

# El mundo pide un personaje nuevo. Lo recoge la UI (el menu de multijugador), porque abrir una
# pantalla no es cosa de la capa de red.
signal pedir_personaje(nombre_mundo: String)
# Ya tengo mi personaje del mundo y estoy dentro: quien escuche esto lleva al jugador al pueblo.
signal entrada_lista


# Lo llama la UI cuando el jugador ha terminado de crear su personaje para este mundo.
func mandar_alta_personaje(pj: PersonajeData) -> void:
	if not Net.activo or Net.es_host:
		return
	Net.fase_entrada("alta")
	_alta_personaje.rpc_id(1, Net.zip(ficha_a_red(pj_a_dict(pj))))


# MUDANZA: en vez de un personaje recien creado, se manda uno TRAIDO de una partida de un jugador,
# con sus acompañantes, su equipo puesto y su bolsa (ver Game.partidas.jugador_data_desde_ranura).
func mandar_alta_jugador(jd: JugadorData) -> void:
	if not Net.activo or Net.es_host or jd == null:
		return
	Net.fase_entrada("alta")
	_alta_jugador.rpc_id(1, jd_a_red(jd_a_dict(jd)))


@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _crea_tu_personaje(nombre_mundo: String) -> void:
	Net.fase_entrada("creando")   # lo hace la persona: sin plazo
	Net.estado_cambiado.emit("Es tu primera vez en este mundo: crea tu personaje.")
	pedir_personaje.emit(nombre_mundo)


# El invitado manda el personaje recien creado. Corre EN EL HOST: es el que lo guarda en el mundo,
# porque el mundo es suyo mientras tenga el cerrojo.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _alta_personaje(z: Array) -> void:
	var d: Dictionary = ficha_de_red(Net.unzip_dict(z))
	if not Net.es_host or not Net.mundo_compartido:
		return
	var quien := multiplayer.get_remote_sender_id()
	if not Net._en_la_puerta.has(quien):
		return
	var identidad := String(Net._identidades.get(quien, ""))
	if identidad == "":
		return
	var pj: PersonajeData = pj_de_dict(d)
	pj.es_original = true       # EL personaje de esa persona en este mundo (su referencia)
	pj.dueno = identidad
	# Red de seguridad para clientes de versiones anteriores, que mandaban el uid vacio (no pasaban
	# por Game.grupo.fichar). Un personaje sin uid no se puede mandar de encargo ni cobrar su excelia. Se le
	# pone AQUI, antes de guardarlo, para que el uid que salga viaje de vuelta en jd_a_dict y las dos
	# maquinas partan del mismo.
	Game.grupo.asegurar_uid(pj)
	var jd := JugadorData.new()
	jd.id = identidad
	jd.nombre_visible = String(Net._en_la_puerta[quien].get("nombre", ""))
	jd.personajes = [pj]
	jd.equipo = [pj]
	jd.lider_pos = 0
	Game.grupo.jugadores_mundo[identidad] = jd
	print("[multi] alta de ", pj.nombre, " (", jd.nombre_visible, ") en el mundo")
	# Se le devuelve YA empaquetado: asi los dos lados parten de lo mismo y no hay dos verdades.
	_tu_jugador.rpc_id(quien, Net.zip(jd_a_red(jd_a_dict(jd))), Game.semilla_mundo, _donde_estaba(quien))


# MUDANZA: el invitado trae un jugador ENTERO de una de sus partidas (personajes + bolsa + oficios).
# Corre EN EL HOST, que es quien manda mientras tenga el cerrojo del mundo, asi que aqui se valida
# todo lo que llega: no se admite un paquete que diga ser de otra persona, ni un equipo mas grande
# del que cabe. El equipo que traen los personajes se registra en el baul de este mundo (lo hace
# jd_de_dict via ficha_de_dict con registrar=true), que es donde tienen que vivir a partir de ahora.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _alta_jugador(d: Dictionary) -> void:
	if not Net.es_host or not Net.mundo_compartido:
		return
	d = jd_de_red(d)
	var quien := multiplayer.get_remote_sender_id()
	if not Net._en_la_puerta.has(quien):
		return
	var identidad := String(Net._identidades.get(quien, ""))
	if identidad == "":
		return
	# Ya tiene personaje aqui: no se le deja traer otro encima (seria machacar al que vive en el
	# mundo, y con el todo lo que hubiera hecho dentro).
	if Game.grupo.jugadores_mundo.get(identidad) is JugadorData:
		print("[multi] %s ya tiene personaje en este mundo: no se importa nada" % identidad)
		_tu_jugador.rpc_id(quien, Net.zip(jd_a_red(jd_a_dict(Game.grupo.jugadores_mundo[identidad]))), Game.semilla_mundo,
			_donde_estaba(quien))
		return

	var jd: JugadorData = jd_de_dict(d)
	if jd.equipo.is_empty():
		print("[multi] el paquete de %s no trae equipo: no se da de alta" % identidad)
		return
	# La IDENTIDAD la pone el host con la del que lo manda, pase lo que pase en el diccionario.
	jd.id = identidad
	jd.nombre_visible = String(Net._en_la_puerta[quien].get("nombre", ""))
	# El grupo que baja no puede pasar del tope, y cada personaje queda a nombre de su dueño. Solo el
	# LIDER es "el original" de esa persona en este mundo; los acompañantes son contratados suyos.
	while jd.equipo.size() > Game.grupo.PARTY_MAX:
		jd.equipo.pop_back()
	jd.lider_pos = clampi(jd.lider_pos, 0, maxi(0, jd.equipo.size() - 1))
	for pj2 in jd.personajes:
		if pj2 is PersonajeData:
			(pj2 as PersonajeData).dueno = identidad
			(pj2 as PersonajeData).es_original = false
	var lider = jd.equipo[jd.lider_pos]
	if lider is PersonajeData:
		(lider as PersonajeData).es_original = true

	Game.grupo.jugadores_mundo[identidad] = jd
	print("[multi] MUDANZA: entra %s con %d personajes y %d materiales" % [
		jd.resumen(), jd.personajes.size(), jd.materiales.size()])
	_tu_jugador.rpc_id(quien, Net.zip(jd_a_red(jd_a_dict(jd))), Game.semilla_mundo, _donde_estaba(quien))


# Donde estaba este jugador cuando se guardo el mundo ({lugar, pos}, o vacio): se le devuelve alli al
# entrar (fase 4 de la BD; ver multi_menu._entrar_al_mundo_ajeno y Net.pisos._pedir_volver).
func _donde_estaba(quien: int) -> Dictionary:
	return (Net._posiciones.get(Net.lugar_red._identidad_de_peer(quien), {}) as Dictionary).duplicate()


# Lo que llego en _tu_jugador: a donde volver al entrar. Lo consume el menu al llegar al pueblo.
var donde_volver: Dictionary = {}


# El host le da al invitado SU jugador de este mundo. Corre en el CLIENTE.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _tu_jugador(z: Array, semilla: int, donde: Dictionary = {}) -> void:
	var d: Dictionary = jd_de_red(Net.unzip_dict(z))
	donde_volver = donde
	Net.fase_entrada("presentacion")   # mando _listo aqui abajo: ahora la sala tiene que presentarme
	# LO PRIMERO, antes de reconstruir nada: fuera lo que quede de mi partida anterior. Game es un
	# autoload y si venia de "Continuar" en una de mis ranuras, mi baul/almacen/mapa siguen puestos y
	# me los llevaba dentro del mundo de otro (ver Game.partidas.limpiar_mundo_heredado). Y va ANTES de
	# jd_de_dict porque ese registra en owned_*/item_meta el equipo que trae puesto mi personaje:
	# limpiar despues seria borrarselo.
	Game.partidas.limpiar_mundo_heredado()
	var jd: JugadorData = jd_de_dict(d)
	Net.cartera.empezar(jd)
	Game.partidas.aplicar_jugador_mundo(jd, semilla)
	# Entro SIEMPRE por el pueblo: la posicion de la mazmorra que traiga mi JugadorData es de una
	# expedicion que no es esta, y sin esto mi primera bajada me dejaba en ese sitio viejo.
	Game.partidas.pos_cargada = Vector2.INF
	Net.mundo_compartido = true
	var l: PersonajeData = Game.grupo.lider()
	# Y ahora si tengo cara: se manda con el "estoy listo" para que el host me registre con ella.
	_listo.rpc_id(1, Game.player_color, Game.player_metalico, Game.player_nombre,
		Net.fotos.publicar_pj(Game.grupo.lider()), Game.player_color_alpha,
		Game.grupo.lider().aspecto_completo()["piezas"])
	Net.estado_cambiado.emit("Entrando con %s." % (l.nombre if l != null else "tu personaje"))
	entrada_lista.emit()


# El invitado ya tiene ficha: ahora si se le mete dentro. Corre EN EL HOST.
@rpc("any_peer", "call_remote", "reliable", Canal.PARTIDA)
func _listo(color: Color, metal: float, nombre: String, huella: int, alpha: float,
		piezas: Dictionary = {}) -> void:
	if not Net.es_host:
		return
	var quien := multiplayer.get_remote_sender_id()
	if not Net._en_la_puerta.has(quien):
		return
	var lugar := String(Net._en_la_puerta[quien].get("lugar", "pueblo"))
	Net.admitir_red._admitir(quien, color, metal, nombre, lugar, huella, alpha, piezas)

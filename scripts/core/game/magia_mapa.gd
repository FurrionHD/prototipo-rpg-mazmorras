# ============================================================
# LAS MAGIAS DEL MAPA LAS DECIDE LA SALA (06/12, el jefe: "hasta en un jugador se encarga TODO el servidor").
# El juego del jugador recita (el minijuego de las frases es suyo) y PIDE; la sala comprueba que esa magia la sabe CON ESOS
# NODOS, cobra el mana, calcula y apunta en las fichas (las suyas y las de otros jugadores) y contesta. El juego solo PINTA.
#   recitar  cantada entera: cobra el mana y apunta que esta PAGADA (conjuro_pagado). Sin pagar no sale nada.
#   fallar   una frase mal: cobra el mana y el daño del estallido.
#   devolver se disipo sin llegar a ninguna pelea: devuelve el mana (solo si estaba pagada).
#   apoyo    la de apoyo (cura, Manto/Filo, estados, Escudo de luz) a los suyos y/o a otros jugadores: gasta lo pagado.
#   cobrar_al_entrar  la que trae a una pelea ("pagado": true) vale solo si la sala la tiene pagada.
# Son acciones de la ficha (acciones_ficha.gd): corren en la SALA con su ficha puesta, y sin sala (pruebas) aqui mismo.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TLuzFicha = preload("res://scripts/core/game/escudo_luz_ficha.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")

# Lo que va a OTROS jugadores: se reparte al acabar la accion (net_ficha.ejecutar), con la ficha del que lanza ya quitada.
static var _pendientes: Array = []
# 'idx' de un destino de otro jugador que quiere decir "su grupo entero" (no -1: la sala no acepta negativos en lo que pides).
const GRUPO := 99


static func _pj(uid: String) -> PersonajeData:
	for p in Game.party:
		if String((p as PersonajeData).uid) == uid:
			return p
	return null


# La magia, SOLO si este personaje la sabe y ASI: con LOS NODOS QUE EL HA COGIDO (Mejoras.para_combate, lo mismo que monta
# la pelea). Una ruta con nodos que no tiene no vale. La usa tambien net_ficha.las_de_la_sala (lo que trae a una pelea).
static func _suya(pj: PersonajeData, ruta: String) -> SpellData:
	if pj == null or ruta == "":
		return null
	for x in Game.saber.hechizos_disponibles(pj):
		if x == null:
			continue
		var m: Resource = Mejoras.para_combate(pj, x)
		if m != null and String(m.resource_path) == ruta:
			return m as SpellData
	return null


# ------------------------------------------------------------
#  RECITAR / FALLAR / DEVOLVER
# ------------------------------------------------------------
static func recitar(uid: String, ruta: String) -> bool:
	var pj: PersonajeData = _pj(uid)
	var sp: SpellData = _suya(pj, ruta)
	if sp == null:
		print("[magia] %s pide recitar %s y NO la sabe asi (con esos nodos)" % [pj.nombre if pj else uid, ruta])
		return false
	if not Game.numeros_jugador.gastar_mana(pj, Game.numeros_jugador.coste_mana_efectivo(sp, pj)):
		print("[magia] %s no tiene mana para %s (%.1f de %.1f)" % [pj.nombre, sp.nombre, Game.numeros_jugador.player_mp(pj),
			Game.numeros_jugador.coste_mana_efectivo(sp, pj)])
		return false
	pj.conjuro_pagado = ruta
	for _i in sp.longitud():   # (06/12) las frases recitadas las cuenta la sala (antes su juego, una a una)
		Game.contadores.contar_frase_recitada(pj)
	return true


# [daño, si muere]. El mana se cobra aunque no llegue (se queda a 0), como siempre.
static func fallar(uid: String, ruta: String, frase: int) -> Array:
	var pj: PersonajeData = _pj(uid)
	var sp: SpellData = _suya(pj, ruta)
	if sp == null:
		return []
	var coste: float = Game.numeros_jugador.coste_mana_efectivo(sp, pj)
	pj.current_mp = maxf(0.0, Game.numeros_jugador.player_mp(pj) - coste)
	for _i in clampi(frase, 0, sp.longitud()):   # (06/12) las que dijo bien antes de fallar, las cuenta la sala
		Game.contadores.contar_frase_recitada(pj)
	var vida_max: float = Game.numeros_jugador.player_max_hp(pj)
	var dano: float = StatsMath.backfire_damage(sp, clampi(frase, 0, sp.longitud() - 1), sp.longitud(), vida_max)
	var antes: float = Game.numeros_jugador.player_hp(pj)
	pj.current_hp = maxf(0.0, antes - dano)
	return [dano, dano >= antes]


static func devolver(uid: String, ruta: String) -> float:
	var pj: PersonajeData = _pj(uid)
	if pj == null or ruta == "" or pj.conjuro_pagado != ruta:
		return 0.0
	pj.conjuro_pagado = ""
	var sp: SpellData = _suya(pj, ruta)
	var vuelve: float = Game.numeros_jugador.coste_mana_efectivo(sp, pj) if sp != null else 0.0
	pj.current_mp = minf(Game.numeros_jugador.player_max_mp(pj), Game.numeros_jugador.player_mp(pj) + vuelve)
	return vuelve


# La que trae a una pelea. Pagada: tiene que estarlo de verdad (y se gasta). A medias: no se ha pagado aun (se paga dentro).
static func cobrar_al_entrar(pj: PersonajeData, cast: Dictionary) -> bool:
	if not bool(cast.get("pagado", false)):
		return true
	var ruta: String = String(cast.get("ruta", ""))
	if pj == null or ruta == "" or pj.conjuro_pagado != ruta:
		return false
	pj.conjuro_pagado = ""
	return true


# ------------------------------------------------------------
#  APOYO: 'mios' = uids de su grupo; 'otros' = [[identidad, idx, nombre], ...] de otros jugadores (idx -1 = su grupo entero).
#  (idx GRUPO = su grupo entero)
#  'area' = la cura de grupo: se reparte entre TODOS los que alcanza. Devuelve {"ok", "mios": {uid: [lo que cura, texto]}}
#  ({} = no ha salido: no la sabe asi o no la tenia pagada). Los otros: [peer, idx, nombre]; la sala sabe quien es cada peer.
# ------------------------------------------------------------
static func apoyo(uid: String, ruta: String, mios: Array, otros: Array, area: bool) -> Dictionary:
	var pj: PersonajeData = _pj(uid)
	var sp: SpellData = _suya(pj, ruta)
	if sp == null or not sp.es_apoyo() or pj.conjuro_pagado != ruta:
		return {}
	pj.conjuro_pagado = ""
	# (la de AREA se reparte entre todos los cuerpos que alcanza, tuyos y de otros; la de uno, entera)
	var entre: int = maxi(1, mios.size() + otros.size()) if area else 1
	var cura: float = Game.estados_mapa.cura_magica_de(sp, pj)
	var pct: float = Game.estados_mapa.pct_magia_de(sp, pj)
	var out: Dictionary = {}
	for u in mios:
		var d: PersonajeData = _pj(String(u))
		if d != null and not out.has(String(u)):
			out[String(u)] = aplicar(sp, d, pj.nombre, cura, entre, pct)
	for o in otros:
		if o is Array and (o as Array).size() >= 3:
			_pendientes.append([int(o[0]), int(o[1]), String(o[2]), ruta, pj.nombre, cura, entre, pct])
	print("[apoyo] %s echa %s desde el mapa (sala): %d de los suyos, %d de otros" % [pj.nombre, sp.nombre, out.size(), otros.size()])
	return {"ok": true, "mios": out}


# LO QUE LE HACE A UNO (en su ficha, sin dibujo): la cura, el Escudo de luz con lo que sobra, los estados y la imbuicion.
# [lo que cura el hechizo (el numero que se enseña), texto]. La misma cuenta que la pelea (SpellData.cura_de).
static func aplicar(spell: SpellData, pj: PersonajeData, lanzador: String, cura_magica: float, entre: int, pct_m: float) -> Array:
	if spell.es_imbuicion():
		if int(spell.imbue_tipo) == 1 and pj.equipped_main == null:
			return [0.0, ""]
		var elem: int = Game.estados_mapa.imbuir_desde_mapa(spell, pj, lanzador)
		return [0.0, "%s de %s" % [spell.imbue_texto(), Elementos.nombre(elem)]]
	if Game.numeros_jugador.player_hp(pj) <= 0.0:
		return [0.0, ""]
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	var partes: PackedStringArray = []
	var pedida: float = 0.0
	if spell.tipo == SpellData.TipoEfecto.CURACION:
		var antes: float = c.current_hp
		pedida = spell.cura_de(c.max_hp, cura_magica, entre, pct_m) * c.status_heal_recv_mult()
		c.heal(spell.cura_de(c.max_hp, cura_magica, entre, pct_m))
		pj.current_hp = c.current_hp
		_TLuzFicha.poner_desde_mapa(spell, pj, c.max_hp, pedida - (c.current_hp - antes))
		partes.append("+%.0f de vida" % pedida)
	var con_estado := false
	for a in spell.efectos:
		if a == null or a.estado < 0 or a.en_objetivo or c.es_inmune(a.estado):
			continue
		c.apply_status(a.estado, a.turns, a.magnitud, 1, false, a.cap)
		partes.append(str(StatusEffects.def(a.estado).get("nombre", "?")))
		con_estado = true
	if con_estado:
		Game.estados_mapa.guardar_estados_en_ficha(c, pj)
	if pj.escudo_luz > 0.0 and spell.cura_escudo_tope > 0.0:
		partes.append("escudo de luz %.0f" % pj.escudo_luz)
	return [pedida, ", ".join(partes)]


# EN LA SALA, al acabar la accion (ya sin la ficha del que lanza): a cada otro jugador, en SU ficha, y se lo manda.
static func repartir_pendientes(lanza: JugadorData = null) -> void:
	var lista: Array = _pendientes
	_pendientes = []
	var de: int = Net.peer_de_identidad(String(lanza.id)) if lanza != null else 0
	var lugar: String = String(Net._peers.get(de, {}).get("lugar", "?"))
	for p in lista:
		var peer: int = p[0]
		var ident: String = String(Net._identidades.get(peer, ""))
		# Solo a quien esta en el mismo sitio y no esta peleando (su vida la lleva su pelea): lo mismo que miraba quien lanza.
		var suyo: Dictionary = Net._peers.get(peer, {})
		if ident == "" or peer == de or String(suyo.get("lugar", "")) != lugar or bool(suyo.get("peleando", false)):
			print("[apoyo] la magia de %s no llega a %s: no esta a su lado o esta peleando" % [String(p[4]), String(p[2])])
			continue
		var idx: int = p[1]
		var nombre: String = p[2]
		var sp: SpellData = Mejoras.cargar(String(p[3])) as SpellData
		if sp == null:
			continue
		var filas: Array = []   # [uid, lo que cura] para pintarlo alli
		var textos: Array = []   # (Array y no PackedStringArray: la lambda lo captura y tiene que verse lo que añade)
		Net.ficha.en_la_ficha(ident, func() -> void:
			# A QUIEN: idx -1 = su grupo entero; si no, el del puesto idx si sigue llamandose asi, o el que se llame asi
			# (su grupo puede haber cambiado entre medias). Lo mismo que hacia antes su juego.
			var destinos: Array = []
			if idx == GRUPO:
				destinos = Game.party.duplicate()
			elif idx < Game.party.size() and (Game.party[idx] as PersonajeData).nombre == nombre:
				destinos = [Game.party[idx]]
			else:
				for g in Game.party:
					if (g as PersonajeData).nombre == nombre:
						destinos = [g]
						break
			for d in destinos:
				var r: Array = aplicar(sp, d, String(p[4]), float(p[5]), int(p[6]), float(p[7]))
				filas.append([String((d as PersonajeData).uid), float(r[0])])
				if String(r[1]) != "":
					textos.append("%s: %s" % [(d as PersonajeData).nombre, r[1]]))
		if peer > 1:
			Net.ficha._pinta_apoyo.rpc_id(peer, String(p[4]), sp.nombre, filas, "  ·  ".join(PackedStringArray(textos)))


# ------------------------------------------------------------
#  EN EL JUEGO DEL QUE LO RECIBE: solo el dibujo (la espiral y el numero) y el aviso. La vida ya la ha puesto la sala.
# ------------------------------------------------------------
static var pintadas: int = 0   # las que me han echado otros y he dibujado (registro y pruebas)

static func pintar(lanzador: String, nombre_magia: String, filas: Array, texto: String) -> void:
	pintadas += 1
	print("[apoyo] %s me echa %s (la sala ya me lo ha apuntado): %s" % [lanzador, nombre_magia, texto])
	for f in filas:
		var pj: PersonajeData = _pj(String((f as Array)[0]))
		var cu: Node2D = Game.estados_mapa.cuerpo_de(pj) if pj != null else null
		if cu != null and float(f[1]) > 0.0:
			CuraEnCurso.lanzar(cu, null, 0.0, float(f[1]))
	if texto != "":
		Net._toast("✨ %s te lanza %s.  %s" % [lanzador, nombre_magia, texto])

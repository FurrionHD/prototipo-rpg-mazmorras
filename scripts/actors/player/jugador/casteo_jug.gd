# ============================================================
# CONJUROS EN EL MAPA: abrir el casteo, recitar, soltar, apoyos, curar en area y disparar
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted

const CASTEO_MAPA = preload("res://scripts/ui/casteo_mapa.gd")
const PROYECTIL_HECHIZO = preload("res://scripts/actors/player/proyectil_hechizo.gd")
const _TMagiaMapa = preload("res://scripts/core/game/magia_mapa.gd")
const _TCliente = preload("res://scripts/ui/magia_mapa_cliente.gd")   # (06/12) magias del mapa: pide a la sala
const CONJURO_CARGADO = preload("res://scripts/ui/conjuro_cargado.gd")
const Mod = preload("res://scripts/actors/player/player.gd")

var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


func _abrir_casteo() -> void:
	if is_instance_valid(_jug._casteo) or Game.en_pelea.combate_activo():
		return
	var pj: PersonajeData = Game.grupo.lider()
	if not Game.consumo.lleva_arma_magica(pj):
		return   # sin baston ni varita no hay nada que sacar: ni aviso, seria ruido de UI
	if Game.saber.hechizos_equipados(pj).is_empty():
		_jug._toast("No llevas hechizos equipados.")
		return
	# YA LLEVAS UNO CARGADO: mantener lo deshace (el maná recitado no vuelve), y ya podras recitar otro.
	if Game.conjuros.conjuro_cargado() != null:
		_jug._toast("Deshaces %s." % Game.conjuros.conjuro_cargado().nombre)
		Game.conjuros.olvidar_conjuro_cargado()
		return
	# Sin bicho a tiro se abre igual: lo de ataque se queda cargado y lo sueltas cuando encuentres a quien.
	var c: Node = CASTEO_MAPA.new()
	c.setup(pj, _jug)
	c.lanzado.connect(_soltar_conjuro)
	c.fallado.connect(func(_sp, _dano, _muerto) -> void: _jug._casteo = null)
	c.cancelado.connect(func() -> void: _jug._casteo = null)
	_jug.add_child(c)
	_jug._casteo = c


# ¿Puede un MANTENIDO del espacio acabar en recitado? Es lo que decide si el espadazo espera a saber
# si es toque o mantenido (ver _golpe_diferido). Un guerrero no tiene nada que mantener: pega al pulsar.
func _mantener_recita() -> bool:
	if Game.en_pelea.combate_activo():
		return false
	var pj: PersonajeData = Game.grupo.lider()
	return Game.consumo.lleva_arma_magica(pj) and not Game.saber.hechizos_equipados(pj).is_empty()


# Cantado entero. El mana ya lo cobro el panel.
#
# 'destino' solo viene en las de APOYO: entonces no se abre pelea, se le pone al personaje elegido y ya.
# Lo demas se queda CARGADO (04/11, el jefe): andas con el y eliges donde cae (conjuro_cargado.gd).
func _soltar_conjuro(spell: SpellData, destino: Variant = null) -> void:
	_jug._casteo = null
	if destino == null:
		Game.conjuros.cargar_conjuro(spell, Game.grupo.lider())
		return
	# EL GESTO va aqui y no al empezar a mantener: el baston se mueve cuando el conjuro sale. Solo la
	# animacion (y su sonido y la red), sin _golpe_pendiente: no pega a nadie cuerpo a cuerpo.
	_jug.golpes_jug._arrancar_golpe()
	if destino is Dictionary:
		_soltar_apoyo(spell, destino)
		return
	if destino is PersonajeData:
		_apoyo_a_los_mios(spell, [destino])


# LO CARGADO SE VE Y SE APUNTA con su pieza: se monta aqui porque la nota puede volver sola (la sala no te dejo entrar en
# esa pelea), y se quita ella sola cuando la nota se va o entras en una pelea.
var _conjuro_cargado: Node = null

func _tick_conjuro_cargado() -> void:
	if is_instance_valid(_conjuro_cargado) or Game.conjuros.conjuro_cargado() == null or Game.en_pelea.combate_activo():
		return
	_conjuro_cargado = CONJURO_CARGADO.new()
	_conjuro_cargado.setup(_jug)
	_jug.add_child(_conjuro_cargado)


# Un destino que no es un personaje mio suelto: mi grupo entero, o alguien de OTRO jugador.
#   - de otro y PELEANDO -> entro en su pelea con el conjuro ya recitado y apuntado a el (o a todos).
#     Es la misma nota que el conjuro de ataque con el que abres una pelea: viaja con mi ficha y el
#     anfitrion me saca el disparo en mi primer turno (ver Game.conjuros.apuntar_hechizo_de_entrada).
#   - de otro y libre    -> se lo calcula y apunta LA SALA en su ficha (magia_mapa.apoyo, 06/12).
func _soltar_apoyo(spell: SpellData, d: Dictionary) -> void:
	if bool(d.get("area", false)):
		_curar_en_area(spell)
		return
	var peer: int = int(d.get("peer", 0))
	var grupo: bool = bool(d.get("grupo", false))
	var nombre: String = String(d.get("nombre", "?"))
	if peer == 0:
		_apoyo_a_los_mios(spell, Game.party)
		return
	# Se vuelve a mirar AHORA si pelea: se eligio hace tres frases y la pelea puede haber empezado o
	# acabado entre medias.
	var peleando: bool = Net._peers.has(peer) and bool((Net._peers[peer] as Dictionary).get("peleando", false))
	if peleando:
		Game.conjuros.apuntar_hechizo_de_entrada(spell, null, Game.grupo.lider(),
			{"peer": peer, "nombre": nombre, "grupo": grupo})
		Net.jugadores.unirme_a_la_pelea_del_jugador(peer)
		_jug._toast("⚔ Entras en la pelea con %s listo." % spell.nombre)
		return
	# (06/12) La calcula y la apunta LA SALA en su ficha (magia_mapa.apoyo); aqui solo se pinta.
	var cu_o = Net._avatares.get(peer)
	_TCliente.apoyo(_jug, spell, [], [[peer, _TMagiaMapa.GRUPO if grupo else int(d.get("idx", 0)), nombre, cu_o, 0.0]], false)


# LA CURA DE GRUPO EN EL MAPA (decision del usuario, 21/09/2026). Antes te hacia elegir "tu grupo" o
# "el grupo de fulano"; ahora cura a TODOS los que esten a SpellData.RADIO_CURA_AREA de ti al soltarla:
# los tuyos, los otros jugadores y los suyos. Lo que cura se REPARTE entre todos ellos.
#
# Sale una onda de ti hacia fuera (AreaCuracion) y a cada uno le cura cuando le llega, asi que se
# retrasa por su distancia. Los que estan peleando se quedan fuera: su vida la lleva la pelea.
func _curar_en_area(spell: SpellData) -> void:
	var radio: float = AreaCuracion.radio_de(spell)   # (06/12) el del hechizo: Circulo ancho lo ensancha
	var centro: Vector2 = _jug.global_position
	var mios: Array = []      # [PersonajeData, distancia]
	for pj in Game.party:
		var p := pj as PersonajeData
		var cuerpo: Node2D = _jug.cuerpo_de(p)
		if p == null or Game.numeros_jugador.player_hp(p) <= 0.0 or cuerpo == null:
			continue
		var dist: float = cuerpo.global_position.distance_to(centro)
		if dist <= radio:
			mios.append([p, dist])
	var otros: Array = []     # [peer, idx, nombre, cuerpo, distancia]
	if Net.activo:
		for pid in Net._peers:
			var peer: Dictionary = Net._peers[pid]
			if String(peer.get("lugar", "")) != Net._mi_lugar or bool(peer.get("peleando", false)):
				continue
			var cuerpos: Array = [Net._avatares.get(pid)]
			cuerpos.append_array(Net._avatares_comp.get(pid, []) as Array)
			var fichas: Array = [{"nombre": String(peer.get("nombre", "?"))}]
			fichas.append_array(peer.get("comps", []) as Array)
			for i in cuerpos.size():
				var cu = cuerpos[i]   # SIN tipar: puede estar liberado
				if cu == null or not is_instance_valid(cu):
					continue
				var dist2: float = (cu as Node2D).global_position.distance_to(centro)
				if dist2 <= radio:
					var nom: String = String((fichas[i] as Dictionary).get("nombre", "?")) if i < fichas.size() else "?"
					otros.append([int(pid), i, nom, cu, dist2])
	AreaCuracion.onda(_jug, radio)
	Net.jugadores.anunciar_fx_cura(Net.jugadores.FX_CURA_ONDA, radio)
	# (06/12) La cura la calcula y la apunta LA SALA (magia_mapa.apoyo), repartida entre todos; aqui se pinta cuando llega
	# la onda a cada uno (su retraso por la distancia).
	_TCliente.apoyo(_jug, spell, mios.map(func(m): return [m[0], AreaCuracion.retraso(float(m[1]), radio)]),
		otros.map(func(o): return [o[0], o[1], o[2], o[3], AreaCuracion.retraso(float(o[4]), radio)]), true)


# APOYO A LOS DE MI GRUPO desde el mapa (imbuir, curar o buff). Se aplica en la ficha y ya: nada vuela
# ni abre pelea. (06/12) Lo calcula LA SALA: magia_mapa.apoyo / aplicar.
func _apoyo_a_los_mios(spell: SpellData, quienes: Array) -> void:
	# (06/12) La calcula y la apunta LA SALA (magia_mapa.apoyo); aqui solo se pinta.
	var mios: Array = []
	for q in quienes:
		if q is PersonajeData:
			mios.append([q, 0.0])
	_TCliente.apoyo(_jug, spell, mios, [], false)


# EL DISPARO EN EL MAPA (arco y ballesta, 02/10). De centro a centro: el alcance del arma (que es HUECO, como en la
# pelea) mas los dos medios cuerpos que _enemigos_a_tiro le vuelve a restar.
func _rango_disparo() -> float:
	var w: WeaponData = Game.grupo.lider().equipped_main as WeaponData
	var alcance: float = w.alcance_real() if w != null else 0.0
	return alcance + PoseJugador.CAJA_CUERPO.size.x * 0.5 + Cuerpos.MEDIO_BASE

func _disparar_en_mapa(objetivo: Node) -> void:
	var p: Node2D = PROYECTIL_HECHIZO.new()
	p.setup(objetivo, Mod.COLOR_DISPARO, null)
	p.global_position = _jug.global_position
	var mundo: Node = _jug.get_parent()
	if mundo == null:
		return
	mundo.add_child(p)
	p.impacto.connect(_impacto_disparo)
	Net.jugadores.anunciar_conjuro(objetivo, Mod.COLOR_DISPARO)   # que se vea volar en las otras pantallas

func _impacto_disparo(objetivo: Node) -> void:
	if not is_instance_valid(objetivo) or not objetivo.has_method("atacado_por_jugador"):
		return
	if not bool(objetivo.atacado_por_jugador(0.0)):
		_jug._avisar_no_puedo_entrar()

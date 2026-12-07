# ============================================================
# UNIRSE A UNA PELEA: unirme a la de otro, solicitarlo, fichas del grupo, formacion, pedirlo, dobles, adoptar y la respuesta
# (tema de net_peleas.gd; llega a la capa por _np)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net_peleas.gd")

var _np   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_np = capa


# Le he pegado a un bicho que YA esta en una pelea: quiero entrar a ayudar. Quien sabe de quien es
# esa pelea es el DUEÑO del piso (lleva las reservas), asi que si no lo soy, se lo pregunto por la
# via de siempre —solicitar_pelea ya devuelve el anfitrion al que unirse—.
func unirme_a_la_pelea_de(id: int) -> void:
	if not Net.activo:
		return
	Medidor.marca("pelea_compa", "pido_unirme")
	# Ya estoy en una pelea (la mia o espejando otra): una pantalla de combate por maquina.
	if Game.en_pelea.combate_activo() or _np.ocupado_en_pelea():
		return
	if not _np._soy_servidor():
		# Si el tick ya me ha dicho en que pelea esta, voy directo; si no (o aun se esta montando: id negativo), se lo
		# pregunto a la sala, que lleva las reservas. Si el dato del tick se ha quedado viejo, _pedir_unirme lo rechaza
		# con su aviso, que es lo mismo que pasaria preguntando.
		var n = Net.enemigos._enem_nodos.get(id)
		var directo: int = int(n.pelea_de) if n != null and is_instance_valid(n) else 0
		if directo > 0 and directo != _np.mi_pelea():
			solicitar_unirse(directo)
		else:
			_np.solicitar_pelea(id)
		return
	var pelea: int = _np.pedir_pelea._pelea_del_enemigo(id, _np.llegada._nodo_de_id(id))
	if pelea > 0 and pelea != _np.mi_pelea():
		solicitar_unirse(pelea)


# --- UNIRSE ---------------------------------------------------------------------------------

# La llama el jugador al querer meterse en la pelea de un compañero que tiene al lado.
func solicitar_unirse(pelea: int) -> void:
	if not Net.activo or pelea <= 0 or Game.en_pelea.combate_activo() or _np.ocupado_en_pelea() or pelea == _np.mi_pelea():
		return
	# A QUIEN se le pide: a quien la ejecuta, que sale del propio id (etapa 3: la sala).
	var a: int = Mod.ejecutor_de(pelea)
	if a == 0 or a == _np.multiplayer.get_unique_id():
		return
	# Ya le he mandado mis fichas a ESE para MI pelea (me la abre ahora mismo): no hay nada a lo que unirse. Pasaba
	# cuando el bicho me embestia (la pelea me llegaba por el empuje) y detras llegaba la respuesta a mi golpe (12/10).
	if _np._fichas_mandadas_a != 0 and _np._fichas_mandadas_a == a:
		return
	Game.en_pelea.marcar_entrando_en_pelea()   # quieto mientras me contestan (ver _llega_pelea)
	Net.mover.vaciar()   # (pasada 07/12) que la sala sepa donde estoy antes de pedirlo
	_np._pedir_unirme.rpc_id(a, Net.zip(Net.partida.fichas_a_red(_np._fichas_de_mi_grupo())), pelea, _np._espera_golpe())


# Mi grupo en ORDEN DE FORMACION: el lider primero y detras los acompañantes. Es el orden en el que
# se ofrecen para la pelea compartida (formacion decidida: pos 1 seguro, pos 2 si queda hueco).
func _mi_formacion() -> Array:
	var out: Array = [Game.grupo.lider()]
	for comp in Game.grupo.companeros():
		out.append(comp)
	return out


# Mete en la pelea de la pantalla 'p' un DOBLE por cada ficha de 'quien', marcados como suyos y con el
# conjuro que traigan sembrado. Devuelve {"dobles": [...], "idxs": [huecos en la fila de aliados]}.
# Lo usan las dos formas de meter a un humano: que se una a una pelea (_pedir_unirme) y que la pelea
# se monte entera con fichas en la sala (Game.en_pelea.abrir_pelea_de_fichas).
func meter_dobles(p: Node, quien: int, fichas: Array, pe: PeleaViva = null) -> Dictionary:
	if pe == null:
		pe = Game.pelea
	# Un DOBLE por personaje suyo: pelean aqui con sus stats y su equipo. Se meten POR ORDEN DE
	# FORMACION y entra lo que quepa (MAX_ALIADOS): su pos 1 seguro, la pos 2 si queda hueco.
	var dobles: Array = []
	var idxs: Array = []
	for f in fichas:
		var doble: PersonajeData = Net.partida.ficha_de_dict(f)
		if not Game.en_pelea.unir_aliado_al_combate(doble, float(f.get("overload", 1.0)), pe):
			break   # la pelea esta llena: los que falten se quedan fuera
		dobles.append(doble)
		# Y que la pelea sepa que ese personaje lo mueve EL, no yo: cuando le toque el turno se le
		# pediran a el los botones (ver combat.turno_jugador._begin_player_turn).
		var suyo: Combatant = Game.estados_mapa.combatant_de_pj(doble)
		if suyo != null and p.has_method("marcar_dueno"):
			p.marcar_dueno(suyo, quien)
		var idx_al: int = p.indice_de_aliado(suyo)
		idxs.append(idx_al)
		# El conjuro que traia se siembra sobre SU doble. A partir de ahi lo lleva el flujo de turnos
		# de siempre: al llegarle el turno se le pedira a EL el disparo (o la frase por la que iba).
		var cast := (f as Dictionary).get("casteo", {}) as Dictionary
		if not cast.is_empty() and p.has_method("aplicar_casteo_entrante"):
			p.aplicar_casteo_entrante(idx_al, cast)
	return {"dobles": dobles, "idxs": idxs}


# La pelea que acabo de montar con fichas (Game.en_pelea.abrir_pelea_de_fichas) es de ESTOS humanos: sus dobles
# (para devolverles lo suyo al cerrar) y como participantes (reciben instantaneas y se les piden turnos).
func adoptar_pelea(dobles_por_peer: Dictionary, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	for peer in dobles_por_peer:
		pe.dobles[peer] = dobles_por_peer[peer]
		if not pe.participantes.has(peer):
			pe.participantes.append(peer)

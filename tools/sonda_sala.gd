# SONDA DE LA SALA, SOLO PARA PRUEBAS (fase 2, 20/10, todo por la sala, paso 6). Las pruebas town_* ya no son el
# anfitrion: entran como un cliente mas. Lo que antes miraban dentro del anfitrion (en que piso esta cada uno, quien
# lleva cada piso, las peleas, las fotos...) lo apunta la sala en su registro con lineas
#   [S] dato <clave>=<valor>
# cada vez que cambia, y la prueba las lee de alli. La pone sala.gd si se lanza con la palabra "sonda".
extends Node

const CADA := 0.25

var _visto: Dictionary = {}
# LA VUELTA DESDE LA FOTO (etapa 2): la ultima foto de cada piso (sus sitios) y los pisos montados que ya se han mirado.
var _ultima_foto: Dictionary = {}
var _montados_mirados: Dictionary = {}
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ORDEN))   # la de la pasada anterior: se hacia nada mas arrancar (17/12)
	print("[S] sonda puesta")


func _process(delta: float) -> void:
	if delta > 0.2:
		print("[S] tiron de %d ms (a los %d ms)" % [int(delta * 1000.0), Time.get_ticks_msec()])
	_mirar_vuelta_desde_foto()
	_leer_orden()
	_t += delta
	if _t < CADA:
		return
	_t = 0.0
	var d := _datos()
	for clave in d:
		var v: String = str(d[clave])
		if not _visto.has(clave) or String(_visto[clave]) != v:
			_visto[clave] = v
			print("[S] dato %s=%s" % [clave, v])


func _datos() -> Dictionary:
	var d := {}
	var humanos := 0
	for peer in Net._peers:
		humanos += 1
		var ident: String = Net.lugar_red._identidad_de_peer(peer)
		if ident != "":
			d["peer_" + ident] = peer
			d["piso_" + ident] = Net.pisos._piso_de(peer)
	d["humanos"] = humanos
	for piso in Net._dueno_piso:
		d["dueno_piso_%d" % int(piso)] = int(Net._dueno_piso[piso])
	# LOS PISOS DE LA SALA (etapa 2): cuales tiene montados, cuantos enemigos lleva cada uno y cuantos trae la foto de
	# los congelados.
	if Net.servidor != null:
		d["montados"] = _lista(Net.servidor.pisos())
		for piso in Net.servidor.pisos():
			var n := 0
			for id in Net.enemigos._enemigos:
				if String(Net.enemigos._enemigos[id]["lugar"]) == "piso:%d" % int(piso):
					n += 1
			d["enem_piso_%d" % int(piso)] = n
	for piso in Net._fotos_piso:
		var en_foto: Array = Net._fotos_piso[piso].get("enemigos", [])
		d["foto_piso_%d" % int(piso)] = en_foto.size()
		# Y donde esta cada uno en la foto ("x:y;x:y", redondeado): con esto se mira que vuelven a SU sitio.
		d["foto_pos_%d" % int(piso)] = ";".join(en_foto.map(func(e): return "%d:%d" % [
			int((e.get("pos", Vector2.ZERO) as Vector2).x), int((e.get("pos", Vector2.ZERO) as Vector2).y)]))
	# LAS FOTOS (Net.fotos): cuantos jugadores me han subido alguna, y las peticiones repetidas (tiene que ser 0: cada
	# maquina pide cada foto UNA vez).
	d["fotos_de"] = Net.fotos._subidas_de.size()
	d["fotos_repetidas"] = Net.fotos.repetidas
	# Y las que van a la partida: personajes de jugadores_mundo con su foto puesta (las fichas solo traen la huella).
	var con_foto := 0
	for ident in Game.grupo.jugadores_mundo:
		var jd = Game.grupo.jugadores_mundo[ident]
		if jd is JugadorData:
			for pj in (jd as JugadorData).personajes:
				if pj is PersonajeData and not (pj as PersonajeData).imagen.is_empty():
					con_foto += 1
	d["fotos_mundo"] = con_foto
	# A cuantos les manda la sala los cambios del baul (los que lo han pedido: Net.hogar._con_baul).
	d["con_baul"] = Net.hogar._con_baul.size()
	# LAS PELEAS DE LA SALA (etapa 3): cuantas lleva, en que pisos, y cuantos enemigos tiene reservados.
	d["peleas"] = Net.peleas._peleas.size()
	var lugares: Array = []
	for pe in Net.peleas._peleas.values():
		if is_instance_valid(pe):
			lugares.append(pe.piso.lugar if is_instance_valid(pe.piso) else "?")
	d["peleas_lugares"] = _lista(lugares)
	d["reservas"] = Net.peleas._enem_ocupados.size()
	# (07/12, todo al servidor) EL ALBOROTO de cada piso montado (lo cuenta la sala con las sombras) y los pasos que la sala
	# le ha frenado a cada uno por un golpe que su juego no marco.
	if Net.servidor != null:
		for piso in Net.servidor.pisos():
			var pv: PisoVivo = PisoVivo.del_lugar("piso:%d" % int(piso))
			if pv != null:
				d["alboroto_piso_%d" % int(piso)] = int(pv.alboroto)
	for peer in Net.mover._sombras:
		var ident: String = Net.lugar_red._identidad_de_peer(peer)
		if ident != "":
			d["golpe_forzado_" + ident] = int((Net.mover._sombras[peer] as Dictionary).get("golpe_forzado", 0))
	return d


func _lista(a: Array) -> String:
	var s: Array = a.duplicate()
	s.sort()
	return ",".join(s.map(func(x): return str(x)))


# ¿VUELVEN A SU SITIO? En cuanto un piso que estaba congelado se monta y salen sus enemigos (el mismo fotograma, antes de
# que anden), se cuenta cuantos estan donde decia su foto: "[S] dato vuelta_piso_N=en_su_sitio/total". Lo mira la sala
# porque al jugador le llegan despues de cargar su piso, y para entonces ya han andado.
func _mirar_vuelta_desde_foto() -> void:
	for piso in Net._fotos_piso:
		_ultima_foto[int(piso)] = (Net._fotos_piso[piso].get("enemigos", []) as Array).map(
			func(e): return e.get("pos", Vector2.INF))
	if Net.servidor == null:
		return
	for piso in _montados_mirados.keys():
		if not Net.servidor.pisos().has(piso):
			_montados_mirados.erase(piso)
	for piso in Net.servidor.pisos():
		if _montados_mirados.has(piso) or not _ultima_foto.has(int(piso)):
			continue
		var pos: Array = []
		for id in Net.enemigos._enemigos:
			var e: Dictionary = Net.enemigos._enemigos[id]
			if String(e["lugar"]) == "piso:%d" % int(piso) and is_instance_valid(e["nodo"]):
				pos.append((e["nodo"] as Node2D).global_position)
		if pos.is_empty():
			continue   # aun no han salido
		_montados_mirados[piso] = true
		var sitios: Array = _ultima_foto[int(piso)]
		var en_su_sitio := 0
		for p in pos:
			for s in sitios:
				if (p as Vector2).distance_to(s) < 4.0:
					en_su_sitio += 1
					break
		print("[S] dato vuelta_piso_%d=%d/%d" % [int(piso), en_su_sitio, pos.size()])


# ============================================================
#  LAS ORDENES (09/11, prueba_mut_miconido_espejo): lo que en el juego pasa a media pelea por suerte (que caiga uno
#  infectado), la prueba se lo PIDE a la sala, que es quien lleva la pelea, y luego mira en SU espejo lo que ve el jugador.
#  La prueba escribe "<n> <orden> [nombre]" en ORDEN; la sonda la hace una vez y contesta "[S] dato orden_<n>=<resultado>".
# ============================================================
const ORDEN := "user://sonda_orden.txt"
var _orden_hecha := -1


func _leer_orden() -> void:
	if not FileAccess.file_exists(ORDEN):
		return
	var f := FileAccess.open(ORDEN, FileAccess.READ)
	if f == null:
		return
	var partes: PackedStringArray = f.get_as_text().strip_edges().split(" ", false, 2)
	f.close()
	if partes.size() < 2 or int(partes[0]) == _orden_hecha:
		return
	_orden_hecha = int(partes[0])
	var res: String = _hacer_orden(partes[1], partes[2] if partes.size() > 2 else "")
	print("[S] dato orden_%d=%s" % [_orden_hecha, res])


# La pantalla de la (unica) pelea que lleva la sala.
func _pelea() -> Node:
	for pe in Net.peleas._peleas.values():
		if is_instance_valid(pe):
			var p: Node = Net.peleas.llegada._pantalla_combate(pe)
			if p != null:
				return p
	return null


func _hacer_orden(orden: String, nombre: String) -> String:
	# (07/12) PARA LAS FOTOS DE UN PISO (tools/ver_piso_cueva): se cierran las peleas y se van todos los bichos (al salir del
	# arbol avisan a los espejos con baja_enemigo). Va antes de mirar la pelea: no la necesita.
	if orden == "vaciar_piso":
		for pe in Net.peleas._peleas.values():
			if is_instance_valid(pe):
				Net.peleas.cerrar_pelea([], pe)
		var n: int = 0
		for e in get_tree().get_nodes_in_group("enemy"):
			e.queue_free()
			n += 1
		return "vaciado_%d" % n
	var p: Node = _pelea()
	if p == null:
		return "sin_pelea"
	if orden == "choques":   # (16/12) lo que choca en la pelea, visto por la sala
		return preload("res://tools/huella_choques.gd").de(p)
	if orden.begins_with("pos_"):   # (17/12) donde cree la sala que estas
		return preload("res://tools/sonda_posicion.gd").hacer(p, orden)
	match orden:
		# (07/12) EL SELLO ARCANO (prueba_sello_red): se lo pone el Pulso (con su nodo) a un bicho, y luego un golpe por turno.
		"sello_poner":
			var sp: SpellData = preload("res://scripts/core/mejoras.gd").montar(load("res://resources/spells/pulso_menor.tres"),
				["alcance_largo", "atraviesa", "rebote_a", "sello_arcano"]) as SpellData
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive():
					p.magia.nodos_magia.pulso.sello.poner(sp, e, 40.0, p._aliados[0])
					p.espejo.atb_red._difundir()   # (en el juego la foto sale tras el golpe; aqui no hay golpe)
					return ("ok:" + e.nombre) if e.has_status(StatusEffects.Id.SELLO_ARCANO) else "no_prende"
			return "sin_bicho"
		"sello_golpe":
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.has_status(StatusEffects.Id.SELLO_ARCANO):
					p.magia.nodos_magia.pulso.sello._al_turno(null)
					e.take_damage(1.0)
					p.espejo.atb_red._difundir()
					var st = e.get_status(StatusEffects.Id.SELLO_ARCANO)
					return ("runas:%d" % int(st.extras.get("sello_runas", 0))) if st != null else "estalla"
			return "sin_sello"
		"preparar":
			# Que no se acabe sola: todos con muchisima vida.
			for c in p._aliados + p._enemies:
				var cb: Combatant = c
				cb.max_hp = 100000.0
				cb.current_hp = 100000.0
			return "ok"
		"florecer_bicho":
			# Un bicho que no es micónido cae infectado: tiene que levantarse con setas.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"" and not e.nombre.to_lower().contains("mic"):
					e.apply_status(StatusEffects.Id.INFECTADO)
					e.take_damage(e.current_hp + 10.0)
					p.muertes._morir_enemigo(e)
					return "ok:" + e.nombre
			return "sin_bicho"
		"florecer_aliado":
			for c in p._aliados:
				var al: Combatant = c
				if al.nombre == nombre and al.is_alive():
					al.apply_status(StatusEffects.Id.INFECTADO)
					al.take_damage(al.current_hp + 10.0)
					p.altas._caer_aliado(al)
					return "ok"
			return "sin_aliado"
		"provocar":
			# (10/11, tanda 4) El personaje florecido 'nombre' provoca a todos los tuyos en pie 3 turnos (lo que haria su
			# Provocacion): en el cliente tiene que salir el provocado y el objetivo fijado.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.nombre == nombre and e.has_status(StatusEffects.Id.FLORECIDO):
					e.provocar_turnos = 3
					e.provocados = p._aliados.filter(func(a): return a.is_alive())
					p._update_hp()
					return "ok"
			return "sin_florecido"
		"empezar_recitar":
			# (10/11, fase 3) El personaje florecido 'nombre' empieza a recitar su Andanada (su circulo, en el cliente).
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.nombre == nombre and e.has_status(StatusEffects.Id.FLORECIDO):
					var hab: AbilityData = p.pasivas_golpe.habilidad_de_hechizo(load("res://resources/spells/bola_fuego.tres"))
					var vic: Combatant = null
					for a in p._aliados:
						if a.is_alive():
							vic = a
							break
					p.enemigos.invocar._enemy_begin_charge(e, hab, vic)
					return "ok"
			return "sin_florecido"
		"soltar_hechizo":
			# (10/11, fase 3) El personaje florecido 'nombre' suelta su Andanada ignea (la de un mago) contra los tuyos:
			# el golpe de un hechizo suyo tiene que llegar al cliente como cualquier otro.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.nombre == nombre and e.has_status(StatusEffects.Id.FLORECIDO):
					var hab: AbilityData = p.pasivas_golpe.habilidad_de_hechizo(load("res://resources/spells/bola_fuego.tres"))
					var vic: Combatant = null
					for a in p._aliados:
						if a.is_alive():
							vic = a
							break
					p.enemigos._enemy_use_ability(e, hab, vic)
					return "ok"
			return "sin_florecido"
		"tumbar":
			# El personaje florecido (el que usa el muñeco de un caido) cae otra vez.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.nombre == nombre and e.has_status(StatusEffects.Id.FLORECIDO):
					e.take_damage(e.current_hp + 10.0)
					p.muertes._morir_enemigo(e)
					return "ok"
			return "sin_florecido"
		"escudo_jaula":
			# (13/11, prueba_mut_aberracion_espejo) El primer aliado en pie con el escudo de la Jaula de Faraday (el set de
			# la aberracion): en el cliente tiene que llegar el escudo y que es el de la Jaula (no el de la Marea).
			for c in p._aliados:
				var al: Combatant = c
				if al.is_alive():
					al.runa_jaula = 2.0
					al.runa_escudo_agua = 50.0
					al.runa_escudo_max = 50.0
					p._update_hp()
					return "ok:" + al.nombre
			return "sin_aliado"
		"costra", "romper_costra":
			# (18/11, prueba_mut_chupasimas_espejo) Al Coagulo le sale (o se le rompe) la Costra de sangre: en el cliente su hoja
			# tiene que cambiar, y al romperse saltar las postillas.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"coagulo":
					e.costra = 30.0 if orden == "costra" else 0.0
					e.costra_rota = orden != "costra"
					p._update_hp()
					return "ok:" + e.nombre
			return "sin_coagulo"
		"drenaje", "rayo_lleno":
			# (18/11) El Coagulo chupa (Drenaje) o la Vidriada suelta el Rayo de mana LLENO al primero de los tuyos: en el cliente,
			# las gotas y la costra que se cuaja, o el haz con el grosor de la carga (que viaja en el peso del golpe).
			var mut: StringName = &"coagulo" if orden == "drenaje" else &"vidriada"
			var hab: String = "chupasimas_drenaje" if orden == "drenaje" else "chupasimas_rayo_mana"
			var vic: Combatant = null
			for a in p._aliados:
				if a.is_alive():
					vic = a
					break
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == mut and vic != null:
					if orden == "rayo_lleno":
						e.mana_bebido = e.rayo_tope
					p.enemigos._enemy_use_ability(e, load("res://resources/abilities/%s.tres" % hab), vic)
					return "ok:" + e.nombre
			return "sin_" + String(mut)
		"chillido_oscuro":
			# (18/11, prueba_mut_chillon_espejo) El Apagaluces chilla (Chillido de oscuridad) al primero de los tuyos: en el
			# cliente, la sombra por el suelo y, al que se queda A oscuras, su luz que se apaga y las motas.
			var vic_o: Combatant = null
			for a in p._aliados:
				if a.is_alive():
					vic_o = a
					break
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"apagaluces" and vic_o != null:
					p.enemigos._enemy_use_ability(e, load("res://resources/abilities/chillon_chillido_oscuro.tres"), vic_o)
					return "ok:" + e.nombre
			return "sin_apagaluces"
		"soltar_cria":
			# (18/11) La Piña suelta una cria (lo de cada turno suyo): en el cliente tiene que llegar con su sprite y Bebe la luz.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"pina":
					p.enemigos.crias_costras._soltar_cria(e)
					return "ok:" + e.nombre
			return "sin_pina"
		"eco_sombras":
			# (18/11) El primero de los tuyos con el set ECOLOCALIZACION a 5 piezas y el Apagaluces En las sombras: el set viaja
			# en su fila del roster (se reenvia), y en su turno su espejo tiene que verlo y dejarle elegirlo.
			var al_e: Combatant = null
			for a in p._aliados:
				if a.is_alive():
					al_e = a
					break
			if al_e == null:
				return "sin_aliado"
			al_e.runa_eco = true
			al_e.runa_eco_dano = 0.15
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"apagaluces":
					e.sigilo_prob = 0.0
					e.apply_status(StatusEffects.Id.EN_SOMBRAS)
					p._update_hp()   # (07/12) la foto a los espejos: ya no sale sola cada segundo (combat._tick_platos)
					Net.peleas.difundir_roster(p.espejo.montaje_espejo.roster_para_espejo(), p.pelea)
					return "ok:" + al_e.nombre
			return "sin_apagaluces"
		"acechador_media_luna", "acechador_marca", "acechador_caida", "acechador_cargar":
			# (20/11, prueba_mut_acechador_espejo) EL CAZADOR LUNAR, a 70 px del primero de los tuyos (como prueba_mut_acechador),
			# suelta lo suyo: la Media luna, la Marca (se puede resistir: hasta 8 veces), la Caida (sin cargar) o EMPIEZA A
			# CARGAR la Caida (en el cliente la luna tiene que temblar).
			var vic_l: Combatant = null
			for a in p._aliados:
				if a.is_alive():
					vic_l = a
					break
			for c in p._enemies:
				var e: Combatant = c
				if not (e.is_alive() and e.mutacion == &"cazador" and vic_l != null):
					continue
				var tm = p.turno_mapa
				tm._colocar(e, tm.cuerpo_de(e), tm.pos_de(vic_l) + Vector2(70.0, 0.0))
				var cl: AbilityData = load("res://resources/abilities/acechador_caida_luna.tres")
				match orden:
					"acechador_media_luna":
						p.enemigos._enemy_use_ability(e, load("res://resources/abilities/acechador_media_luna.tres"), vic_l)
					"acechador_marca":
						for _i in 8:
							p.enemigos._enemy_use_ability(e, load("res://resources/abilities/acechador_marca_luna.tres"), vic_l)
							if vic_l.has_status(StatusEffects.Id.MARCA_LUNA):
								break
					"acechador_caida":
						var ya: AbilityData = cl.duplicate()
						ya.carga_turnos = 0
						e.charging = null
						p.enemigos._enemy_use_ability(e, ya, vic_l)
					"acechador_cargar":
						p.enemigos.invocar._enemy_begin_charge(e, cl, vic_l)
				p._update_hp()
				return "ok:" + vic_l.nombre
			return "sin_cazador"
		"aliado_cargar", "aliado_empujar":
			# (08/12, prueba_carga_sigue_red) EL PRIMERO DE LOS TUYOS empieza a cargar el Disparo cargado apuntando 100 px a su
			# derecha (su huella de carga queda pintada), y luego algo le EMPUJA 60 px hacia abajo: su huella tiene que irse con el.
			for a in p._aliados:
				var al: Combatant = a
				if not al.is_alive():
					continue
				var tm_c = p.turno_mapa
				if orden == "aliado_cargar":
					tm_c.apunte = tm_c.pies_de(al) + Vector2(100.0, 0.0)
					tm_c._hay_apunte = true
					tm_c._hay_apunte_mueve = false
					tm_c.ataque_enemigo.guardar_carga(al, load("res://resources/abilities/disparo_cargado.tres"))
				else:
					tm_c._colocar(al, tm_c.cuerpo_de(al), tm_c.pos_de(al) + Vector2(0.0, 60.0))
				return "ok:" + al.nombre
			return "sin_aliado"
		"brotar":
			# (08/12, prueba_brotado_red) EL PRIMER SLIME pasa a dividirse al morir (como el brotado) y se queda a 1 de vida:
			# el primer golpe de los tuyos lo mata y le salen sus dos crias.
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive():
					e.se_divide = true
					e._dividido = false
					if e.sprite_res == "":
						e.sprite_res = "res://scenes/actors/enemy/slime.tres"
					e.current_hp = 1.0
					p._update_hp()
					p.espejo.atb_red._difundir()
					return "ok:" + e.nombre
			return "sin_bicho"
		"escarabajo_rodar", "escarabajo_cargar":
			# (08/12, prueba_rodante_red) EL ESCARABAJO suelta la Embestida rodante (sin cargar) desde 130 px a la izquierda del primero
			# de los tuyos: en el cliente la bola tiene que rodar A LA VEZ que sale su rastro.
			var vic_r: Combatant = null
			for a in p._aliados:
				if a.is_alive():
					vic_r = a
					break
			for c in p._enemies:
				var e: Combatant = c
				if not (e.is_alive() and e.nombre.to_lower().contains("escarabajo") and vic_r != null):
					continue
				var tm_r = p.turno_mapa
				tm_r._colocar(e, tm_r.cuerpo_de(e), tm_r.pos_de(vic_r) + Vector2(-130.0, 0.0))   # de LADO: rueda en horizontal
				var ab_r: AbilityData = (load("res://resources/abilities/escarabajo_rodar.tres") as AbilityData).duplicate()
				if orden == "escarabajo_cargar":   # (como en la partida: se hace bola y suelta en su turno siguiente)
					# LA DE VERDAD, no una copia: el cliente reconoce la habilidad por su archivo (sin el, ni bola ni rodar).
					p.enemigos.invocar._enemy_begin_charge(e, load("res://resources/abilities/escarabajo_rodar.tres"), vic_r)
					return "ok:" + vic_r.nombre
				ab_r.carga_turnos = 0
				e.charging = null
				print("[S] dato rodar_t=%d" % Time.get_ticks_msec())
				p.enemigos._enemy_use_ability(e, ab_r, vic_r)
				return "ok:" + vic_r.nombre
			return "sin_escarabajo"
		"acechador_esconder":
			# (20/11) La Sombra sin rostro se funde en las sombras: en el cliente su cuerpo se va (y no deja ver su circulo).
			for c in p._enemies:
				var e: Combatant = c
				if e.is_alive() and e.mutacion == &"sombra":
					e.apply_status(StatusEffects.Id.EN_SOMBRAS)
					p._update_hp()
					return "ok:" + e.nombre
			return "sin_sombra"
		"noche_luna":
			# (20/11) El primero de los tuyos con el set NOCHE DE LUNA en su luna LLENA: en el cliente, su chip con la lunita
			# llena (el estado NOCHE_LUNA viaja con su fase en la magnitud).
			for a in p._aliados:
				var al: Combatant = a
				if al.is_alive():
					al.runa_luna = true
					al.runa_luna_esq = 0.15
					al.luna_vel = 0.10
					al.luna_magia = 0.24
					al.luna_cura = 0.06
					al.turnos_luna = Combatant.FASE_LLENA
					p.enemigos.rarezas.fase_de_luna_runa(al)
					p._update_hp()
					return "ok:" + al.nombre
			return "sin_aliado"
	return "orden_desconocida"

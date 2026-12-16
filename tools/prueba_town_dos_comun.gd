# Lo que comparten los dos guiones de la prueba de dos jugadores: la FASE (un fichero que escribe el host y
# lee el jugador B, estan en la misma maquina) y pelear desde el espejo pulsando botones de verdad.
extends Node

const FASE := "user://logs/prueba_dos_fase.txt"
var fallos: Array = []
var prefijo := ""


func _ok(cond: bool, texto: String) -> void:
	print(prefijo + ("[PASA] " if cond else "[FALLA] ") + texto)
	if not cond:
		fallos.append(texto)


func _esperar(seg: float) -> void:
	await get_tree().create_timer(seg).timeout


func escribir_fase(n: int, datos: Array = []) -> void:
	var f := FileAccess.open(FASE, FileAccess.WRITE)
	f.store_string(" ".join([str(n)] + datos.map(func(x): return str(x))))
	f.close()


# [numero, datos...] de la fase actual ([-1] si no hay fichero).
func leer_fase() -> Array:
	if not FileAccess.file_exists(FASE):
		return [-1]
	var f := FileAccess.open(FASE, FileAccess.READ)
	var partes := f.get_as_text().strip_edges().split(" ")
	f.close()
	var out: Array = [int(partes[0])]
	for i in range(1, partes.size()):
		out.append(partes[i])
	return out


func esperar_fase(n: int, plazo: float) -> Array:
	var t := 0.0
	while int(leer_fase()[0]) < n and t < plazo:
		await _esperar(0.25)
		t += 0.25
	return leer_fase()


func pantalla() -> Node:
	return Net.peleas.llegada._pantalla_combate()


func caja_abierta(p: Node) -> bool:
	for caja in ["_cast_box", "_ability_box", "_objeto_box", "_spell_box"]:
		var c: Control = p.get(caja)
		if c != null and c.visible:
			return true
	return false


# Pulsa la accion 'id' (0 Atacar, 3 Defender, 5 Huir) si me toca elegir. Devuelve si ha pulsado.
func pulsar(id: int) -> bool:
	var p: Node = pantalla()
	if p == null or int(p.get("_state")) != 1 or caja_abierta(p):
		return false
	var b: BaseButton = (p.get("_action_buttons") as Dictionary).get(id)
	if b == null or b.disabled or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	return true


# HUIR DE VERDAD en el mapa (12/10, A8): el sexto boton solo huye pegado al muro de la zona; lejos de el es "Pasar"
# (combat.turno_jugador._huir_es_pasar). El guion no sabe andar, asi que en mi turno pone mi cuerpo en el borde mas cercano y
# pulsa. Quien lleva la pelea no mira la posicion para dejar huir, solo la recorta a mi circulo.
func huir() -> bool:
	var p: Node = pantalla()
	if p == null or int(p.get("_state")) != 1 or caja_abierta(p):
		return false
	var arena = Game.get("_arena_nodo")
	var cuerpo = p.turno_mapa.get("_cuerpo")
	if is_instance_valid(arena) and is_instance_valid(cuerpo):
		var tramo: Dictionary = arena._tramo_cercano(cuerpo.global_position)
		if not tramo.is_empty():
			var q: Vector2 = tramo["q"]
			cuerpo.global_position = q + (cuerpo.global_position - q).limit_length(2.0)
	return pulsar(5)


# GASTAR EL TURNO SIN HUIR (28/10): el sexto boton es "Pasar" lejos del muro de la zona y "Huir" pegado a el
# (combat.turno_jugador._huir_es_pasar). El guion lo pulsaba a ciegas y, con su cuerpo en el borde, el grupo huia y la pelea se
# cerraba con los enemigos vivos (vueltas con carga: town_dos_peleas 3 veces, town_dos_jugadores 1). En el borde, Defender.
func pasar_turno() -> bool:
	var p: Node = pantalla()
	if p == null or not p.turno_jugador._huir_es_pasar():
		return pulsar(3)
	return pulsar(5)


# Como esperar_fase, pero acabando las peleas que me salten mientras espero: si no, la sala no la cierra nunca (el
# turno es mio) y el otro proceso se queda esperando a que la sala se vacie (28/10, town_dos_peleas con carga).
func esperar_fase_peleando(n: int, plazo: float) -> Array:
	var t := 0.0
	while int(leer_fase()[0]) < n and t < plazo:
		await acabar_pelea_suelta()
		await _esperar(0.25)
		t += 0.25
	return leer_fase()


# Pulsa Atacar en mis turnos hasta que la pelea acabe; luego Continuar. Devuelve si acabo en plazo.
func pelear_hasta_el_final(plazo: float) -> bool:
	var t := 0.0
	var actue: int = 0
	var ataques: int = 0
	var traza: Array = []   # (23/10) que pulse en cada turno y a cuanto estaba cada enemigo: para saber de quien es un "SIN ACABAR"
	var p: Node = pantalla()
	while p != null and is_instance_valid(p) and not p.acabada() and t < plazo:
		# (12/10) Si el enemigo esta lejos, Atacar esta apagado y el guion no sabe andar: se pasa el turno (Huir es
		# "Pasar" lejos del borde) para que el bicho venga. Antes se quedaba esperando y la pelea no acababa nunca.
		var antes: String = _foto_turno(p)
		apuntar_a_tiro(p)
		if pulsar(0):
			actue += 1
			ataques += 1
			traza.append("ATACA " + antes)
		elif acercarme(p) and pulsar(0):
			actue += 1
			ataques += 1
			traza.append("ANDA Y ATACA " + antes)
		elif pasar_turno():
			actue += 1
			traza.append("PASA " + antes)
		await _esperar(0.25)
		t += 0.25
		p = pantalla()
	var acabo: bool = p != null and is_instance_valid(p) and p.acabada()
	# PARA SABER SI UN FALLO ES LENTITUD O ATASCO: con el PC cargado (la bateria entera) una pelea puede no
	# acabar en el plazo aunque avance. Muchas veces actuando = iba lenta; ninguna = la pelea estaba parada.
	print("[dev] pelear_hasta_el_final: %s en %.1f s de %.0f; pude actuar %d veces (%d atacando)" % [
		"acabada" if acabo else "SIN ACABAR", t, plazo, actue, ataques])
	if not acabo:
		for linea in traza:
			print("[dev]   " + linea)
	if acabo:
		# EL CONTINUAR, CUANDO SE HA VISTO EL ULTIMO GOLPE (30/10, playtest): sale, y con la cola de efectos ya parada.
		var t_c := 0.0
		while is_instance_valid(p) and not p._continue_button.visible and t_c < 8.0:
			await _esperar(0.1)
			t_c += 0.1
		if is_instance_valid(p):
			_ok(p._continue_button.visible and not (p._fx != null and p._fx.ocupado()),
				"el Continuar sale cuando ya se ha visto el ultimo golpe (a los %.1f s)" % t_c)
			p.acciones._on_continue_pressed()
	t = 0.0
	while (Game.en_pelea.hay_pelea_en_pantalla() or Net.peleas._desgaste_pendiente) and t < 10.0:
		await _esperar(0.25)
		t += 0.25
	return acabo


# ANDAR HASTA EL ENEMIGO (29/10). Pasar el turno para que el bicho venga no basta: el SLIME BROTADO no se mueve, y la
# pelea se quedaba con el lider a 228 px sin poder pegar (batería entera, town_dos_jugadores colgada: solo pegaba el
# acompañante). En MI turno, mi cuerpo anda hacia el enemigo vivo mas cercano lo que le deja su circulo (radio_de), como
# lo andaria el jugador; quien lleva la pelea lo recorta a ese circulo igual. Devuelve si se ha movido.
func acercarme(p: Node) -> bool:
	if p == null or int(p.get("_state")) != 1 or caja_abierta(p):
		return false
	var tm = p.turno_mapa
	var q = tm.get("_quien")
	var cuerpo = tm.get("_cuerpo")
	if q == null or not is_instance_valid(cuerpo):
		return false
	var destino := Vector2.INF
	for e in p.get("_enemies"):
		if e != null and e.current_hp > 0.0:
			var pe: Vector2 = tm.pos_de(e)
			if destino == Vector2.INF or pe.distance_to(cuerpo.global_position) < destino.distance_to(cuerpo.global_position):
				destino = pe
	if destino == Vector2.INF:
		return false
	var hacia: Vector2 = destino - cuerpo.global_position
	# Hasta quedar a medio alcance de su centro (dentro del golpe), sin pasar de lo que anda en un turno.
	var paso: float = minf(tm.radio_de(q) * 0.95, maxf(0.0, hacia.length() - tm.alcance_de(q) * 0.5))
	var sitio: Vector2 = cuerpo.global_position + hacia.normalized() * paso
	# (16/12, dos_peleas colgada en el banco) pegado al bicho y sin poder darle (la esquina de una pared en medio) pasaba
	# turno sin fin: lo que haria un jugador, buscar a su alrededor un sitio de suelo desde el que SI llegue.
	if paso < 1.0 or not tm._sobre_suelo(sitio, cuerpo):
		sitio = _sitio_a_tiro(p, tm, q, cuerpo, destino)
		if sitio == Vector2.INF:
			return false
	cuerpo.global_position = sitio
	p.turno_jugador._refresh_actions()
	apuntar_a_tiro(p)
	return true


func _sitio_a_tiro(p: Node, tm, q, cuerpo: Node2D, destino: Vector2) -> Vector2:
	var estaba: Vector2 = cuerpo.global_position
	var mejor := Vector2.INF
	var cerca: float = INF   # (si desde ninguno llega, el que mas me acerque)
	for r in [0.0, 0.3, 0.6, 0.95]:
		for k in 16:
			var s: Vector2 = estaba + Vector2.from_angle(TAU * k / 16.0) * tm.radio_de(q) * r
			cuerpo.global_position = estaba
			if not tm._sobre_suelo(s, cuerpo):
				continue
			cuerpo.global_position = s
			for e in p.get("_enemies"):
				if e != null and e.is_alive() and tm.llega(q, e):
					cuerpo.global_position = estaba
					return s
			if s.distance_to(destino) < cerca:
				cerca = s.distance_to(destino)
				mejor = s
	cuerpo.global_position = estaba
	return mejor


# Si me ha pillado un bicho mientras esperaba (te ataca si te quedas quieto a su lado), acabo esa pelea antes de seguir
# con el guion: si no, lo siguiente que mira la prueba cree que es la suya (23/10, con carga: B se unia "a la pelea de A"
# estando en la de una rata que le habia saltado encima). En pelea tampoco se va a la arena.
func acabar_pelea_suelta() -> void:
	if Game.en_pelea.hay_pelea_en_pantalla() or Net.peleas.espejando():
		print(prefijo + "[dev] me ha pillado una pelea suelta: la acabo antes de seguir")
		await pelear_hasta_el_final(60.0)


# Quien juega el turno, donde esta y a cuanto tiene a cada enemigo vivo (con su vida). Solo para la traza.
# ATACAR MIRA AL OBJETIVO ELEGIDO, NO AL MAS CERCANO (03/11, banco 8442cbe0): con varios enemigos el guion se pegaba al
# mas cercano mientras seguia apuntando al primero, fuera de alcance, y pasaba turnos hasta agotar el plazo. Lo que haria
# un jugador: si al elegido no llega y a otro si, cambiar de objetivo.
func apuntar_a_tiro(p: Node) -> void:
	if p == null or int(p.get("_state")) != 1 or caja_abierta(p):
		return
	var tm = p.turno_mapa
	var q = tm.get("_quien")
	if q == null or tm.llega(q, p._objetivo()):
		return
	var enemigos: Array = p.get("_enemies")
	for i in enemigos.size():
		var e = enemigos[i]
		if e != null and e.is_alive() and tm.llega(q, e):
			p.set("_target_idx", i)
			p.turno_jugador._refresh_actions()
			return


func _foto_turno(p: Node) -> String:
	if p == null or not is_instance_valid(p):
		return ""
	var tm = p.turno_mapa
	var q = tm.get("_quien")
	var cuerpo = tm.get("_cuerpo")
	if q == null or not is_instance_valid(cuerpo):
		return "(sin turno)"
	var partes: Array = []
	for e in p.get("_enemies"):
		if e != null and e.current_hp > 0.0:
			partes.append("%s %.0f hp a %.0f px" % [e.nombre, e.current_hp,
				(tm.pos_de(e) as Vector2).distance_to(cuerpo.global_position)])
	var b: BaseButton = (p.get("_action_buttons") as Dictionary).get(0)
	return "%s en %s, atacar %s: %s" % [q.nombre, str(cuerpo.global_position.round()),
		"encendido" if b != null and not b.disabled else "apagado (%s; piso suelo %s)" % [
			p.turno_jugador._motivo_bloqueo(0), tm._sobre_suelo(cuerpo.global_position, cuerpo)], ", ".join(partes)]


# El enemigo vivo y suelto mas LEJOS de 'lejos_de' (o el que se pide por id), para no pisarle la pelea al otro.
func enemigo_libre(lejos_de: Vector2 = Vector2.INF, id: int = 0) -> Node2D:
	var mejor: Node2D = null
	var mejor_d := -1.0
	for nid in Net.enemigos._enem_nodos:
		var n = Net.enemigos._enem_nodos[nid]
		if not is_instance_valid(n) or n.esta_muerto():
			continue
		if id != 0:
			if int(nid) == id:
				return n
			continue
		if int(n.get("pelea_de")) != 0:
			continue
		var d: float = 0.0 if lejos_de == Vector2.INF else (n as Node2D).global_position.distance_to(lejos_de)
		if d > mejor_d:
			mejor_d = d
			mejor = n
	return mejor


# El sitio a 'px' por DELANTE de 'presa' (hacia donde mira: su _mira, el angulo que llega de la sala). Para que te VEA:
# el enemigo detecta por su cono de vista (130 px, 50 grados a cada lado) o por el ruido de tus pasos, y uno quieto a su
# espalda no lo nota (el sigilo, enemy.deteccion._detecta_a). Plantarse a su lado a ciegas fallaba cuando miraba al otro lado
# (31/10: "un enemigo me embiste" 3 de 3 con la maquina cargada, y el enemigo se alejaba deambulando).
func delante_de(presa: Node2D, px: float) -> Vector2:
	var mira = presa.get("_mira")
	var f = presa.get("_facing")
	var hacia: Vector2 = Vector2.RIGHT.rotated(float(mira)) if mira != null 		else ((f as Vector2).normalized() if f is Vector2 and (f as Vector2).length_squared() > 0.0001 else Vector2.RIGHT)
	return presa.global_position + hacia * px


# Me planto al lado de 'presa' y, si no me embiste sola, le ataco. Espera a tener pantalla.
func pelear_con(presa: Node2D) -> void:
	var jugador: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if jugador == null or presa == null:
		print(prefijo, "[dev] no hay jugador o enemigo")
		return
	Net.mover.salto_de_prueba = true   # (la sala no se cree un salto sin motivo: y sin el, la presa esta lejos)
	jugador.recolocar(presa.global_position + Vector2(40, 0))
	print(prefijo, "[dev] me pongo junto a ", presa.name, " en ", presa.global_position)
	await _esperar(0.5)   # (que la sala vea el salto antes que el golpe: andando, su sombra ya iria conmigo)
	var t := 0.0
	while not Game.en_pelea.hay_pelea_en_pantalla() and t < 2.0:
		await _esperar(0.25)
		t += 0.25
	if not Game.en_pelea.hay_pelea_en_pantalla() and is_instance_valid(presa):
		presa.atacado_por_jugador(0.3)
		t = 0.0
		while not Game.en_pelea.hay_pelea_en_pantalla() and t < 8.0:
			await _esperar(0.25)
			t += 0.25


# EL CORRO ENTERO ANTES DE PEGAR (22/11): a la pelea solo entra la manada que esta a Enemy.RADIO_REFUERZO (160 px) del
# enemigo al que pegas y lo ve. Las pruebas de mutantes en espejo hacian aparecer 2-3 y pegaban a uno cualquiera: con el
# PC cargado alguno se alejaba deambulando, y en la de la polilla los de los lados estan a 220 px uno del otro (si se
# pegaba a uno de ellos, el del otro lado no entraba). Falla asi: "en mi pantalla esta: <la mutante> (?)" (banco
# 5f0792a5 el acechador, 74502adb la polilla). Espera a que los 'n' esten a menos de 'radio' de uno de ellos y devuelve
# ESE (el del medio), que es al que hay que pegar.
func esperar_corro(n: int, radio: float = 140.0, tope: float = 20.0) -> Node2D:
	var t := 0.0
	var mejor: Node2D = null
	var peor_d := INF
	while t <= tope:
		var ns: Array = Net.enemigos._enem_nodos.values().filter(func(e): return is_instance_valid(e) and not e.esta_muerto())
		mejor = null
		peor_d = INF
		if ns.size() >= n:
			for c in ns:
				var lejos := 0.0
				for o in ns:
					lejos = maxf(lejos, (c as Node2D).global_position.distance_to((o as Node2D).global_position))
				if lejos < peor_d:
					peor_d = lejos
					mejor = c
			if peor_d < radio:
				break
		await _esperar(0.25)
		t += 0.25
	print(prefijo, "[dev] el corro: %d enemigos, el mas lejos a %.0f px del del medio (%.1f s)" % [n, peor_d, t])
	return mejor if mejor != null else enemigo_libre()


func agilidad_grupo() -> float:
	var s := 0.0
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		s += float((pj.ability_internal as Dictionary).get("agilidad", 0.0))
	return s


func excelia_grupo() -> float:
	var s := 0.0
	for pj in [Game.grupo.lider()] + Game.grupo.companeros():
		for k in (pj.ability_internal as Dictionary):
			s += float(pj.ability_internal[k])
	return s


# Veo la CARA del cuerpo del jugador 'peer' (Net.fotos): me ha llegado su huella, tengo la foto y su muñeco la lleva.
func veo_cara_de(peer: int, plazo: float) -> bool:
	var t := 0.0
	while true:
		var h: int = int((Net._peers.get(peer, {}) as Dictionary).get("huella", 0))
		var av = Net._avatares.get(peer)   # sin tipar: puede estar liberado
		if h != 0 and Net.fotos.tiene(h) and av != null and is_instance_valid(av) and av._muneco != null \
				and av._muneco._cara != null and av._muneco._cara.texture != null:
			return true
		if t >= plazo:
			return false
		await _esperar(0.5)
		t += 0.5
	return false


# Lo mismo con el PRIMER ACOMPAÑANTE de 'peer' (su ficha del grupo y su cuerpo).
func veo_cara_de_companero(peer: int, plazo: float) -> bool:
	var t := 0.0
	while true:
		var comps: Array = (Net._peers.get(peer, {}) as Dictionary).get("comps", [])
		var cuerpos: Array = Net._avatares_comp.get(peer, [])
		var h: int = int((comps[0] as Dictionary).get("huella", 0)) if not comps.is_empty() else 0
		var c = cuerpos[0] if not cuerpos.is_empty() else null   # sin tipar: puede estar liberado
		if h != 0 and Net.fotos.tiene(h) and c != null and is_instance_valid(c) and c._muneco != null \
				and c._muneco._cara != null and c._muneco._cara.texture != null:
			return true
		if t >= plazo:
			return false
		await _esperar(0.5)
		t += 0.5
	return false


# Una foto de cara de mentira (un cuadrado liso del tamaño de las de verdad), para probar que viaja.
func foto_de_prueba(col: Color) -> PackedByteArray:
	var img := Image.create(Game.caras.IMAGEN_CUERPO_MAX, Game.caras.IMAGEN_CUERPO_MAX, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return img.save_png_to_buffer()


# B ENTRA EN LA SALA DE LA PRUEBA (paso 6, todo por la sala), con lo que la prueba le dejo en la ranura:
#   -- cliente <ip> <puerto> <codigo> <identidad>
# Apunta su peer ("dato mi_peer") y devuelve la fase 0 de A: [0, peer de A, uid de su personaje de casa].
func entrar_en_la_sala() -> Array:
	var args := OS.get_cmdline_user_args()
	var i := args.find("cliente")
	if i < 0 or args.size() < i + 5:
		print(prefijo, "faltan argumentos: cliente <ip> <puerto> <codigo> <identidad>")
		return []
	Identidad.id = args[i + 4]   # solo en memoria: cada proceso es otra persona
	var dentro := [false]
	Net.partida.entrada_lista.connect(func():
		var arbol := get_tree()
		arbol.change_scene_to_file("res://scenes/levels/town.tscn")
		await arbol.process_frame
		Net.anunciar_lugar("pueblo")
		dentro[0] = true)
	_ok(Net.unirse(args[i + 1], args[i + 3], int(args[i + 2]), true) == OK, "me conecto a la sala")
	var t := 0.0
	while not dentro[0] and t < 60.0:
		await _esperar(0.25)
		t += 0.25
	_ok(dentro[0], "entro en el mundo con mi grupo (%.1f s)" % t)
	print(prefijo, "[dev] mi grupo: ", ", ".join(Game.party.map(func(p): return p.nombre)))
	print(prefijo, "dato mi_peer=%d" % multiplayer.get_unique_id())
	return leer_fase() if dentro[0] else []


# 'cuales' = posiciones en la plantilla de la partida de referencia. Dos personajes cada uno (el cupo de dos
# humanos) y DISTINTOS entre jugadores (otros uid). Ojo con la 1: es un personaje enorme que acaba las
# peleas del piso 1 antes de que al otro le llegue un turno.
func cargar_grupo(cuales: Array) -> void:
	var ref = ResourceLoader.load("res://tools/huellas/mundo_ref.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	if ref is SaveData:
		Game.partidas.importar_partida(ref)
	var pl: Array = Game.plantilla
	var elegidos: Array = cuales.filter(func(i): return i < pl.size()).map(func(i): return pl[i])
	if elegidos.size() == cuales.size():
		Game.party.clear()
		for pj in elegidos:
			Game.party.append(pj)
		Game.lider_idx = 0
	print(prefijo, "[dev] mi grupo: ", ", ".join(Game.party.map(func(p): return p.nombre)))


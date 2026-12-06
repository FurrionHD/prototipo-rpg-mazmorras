# ============================================================
#  HUELLA DEL COMBATE (red de seguridad para partir combat.gd)
#  Juega peleas guionizadas SIN ventana, con el azar y el reloj fijados, y apunta una traza de todo
#  lo que pasa: cada linea nueva del registro y cada cambio de vida/energia/mana. Si al trocear el
#  combate la traza sale IDENTICA a la de referencia, el troceo no ha cambiado nada del juego.
#
#  Hay que lanzarla con --fixed-fps 60 (sin eso el ATB avanza con el reloj real y cambia cada vez):
#    godot --headless --fixed-fps 60 --path . res://tools/prueba_huella_combate.tscn -- grabar
#    godot --headless --fixed-fps 60 --path . res://tools/prueba_huella_combate.tscn -- comparar
# ============================================================
extends Node

const SEMILLA := 20260914
const MAX_FRAMES := 60 * 150    # 2,5 minutos de pelea como mucho (sin mapa, en tablas, no acaban)
const CARPETA := "res://tools/huellas"

var _modo := "comparar"
var _traza: PackedStringArray = []
var _ultimo_log := ""
var _ultimo_estado := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.has("grabar"):
		_modo = "grabar"
	var fallos := 0
	var escenarios: Array = ["prueba_4v3_atacar", "mundo_rey_slime", "mundo_venenos_huir", "espejo_rey_slime",
		"fichas_rey_slime"]
	# PRUEBA CORTA: "solo=<escenario>" juega una pelea sola (para ver rapido si algo revienta).
	for a in args:
		if String(a).begins_with("solo="):
			escenarios = [String(a).trim_prefix("solo=")]
	for esc in escenarios:
		var traza: PackedStringArray
		if esc.begins_with("fichas_"):
			traza = await _jugar_fichas(esc)
		else:
			traza = await _jugar(esc)
		fallos += _guardar_o_comparar(esc, traza)
	fallos += _numeros_fallos
	print("[huella] RESULTADO: ", "TODO IGUAL" if fallos == 0 else "CAMBIA %d" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)


# Aparte de la traza: la ficha de detalle del ESPEJO tiene que enseñar los numeros de quien ejecuta la pelea
# (no los del maniqui, que nacen a 0). No entra en las huellas grabadas; cuenta como un fallo mas.
var _numeros_fallos := 0

func _comparar_numeros(pelea: Node, espejo: Node, escenario: String) -> int:
	var malos: Array = []
	for i in mini((pelea.get("_aliados") as Array).size(), (espejo.get("_aliados") as Array).size()):
		var real: Array = CombateDetalle.numeros_aliado(pelea._aliados[i])
		var visto: Array = espejo.espejo.instantanea_red.numeros_de(espejo._aliados[i])
		if visto.size() != real.size():
			malos.append("%d sin numeros" % i)
			continue
		for k in real.size():
			if absf(float(real[k]) - float(visto[k])) > 0.001:
				malos.append("%d campo %d: %.3f vs %.3f" % [i, k, real[k], visto[k]])
				break
	print("[huella] %s: numeros del detalle en el espejo %s" % [escenario, "IGUALES" if malos.is_empty() else "DISTINTOS: " + ", ".join(malos)])
	return 0 if malos.is_empty() else 1


func _jugar(escenario: String) -> PackedStringArray:
	seed(SEMILLA)
	StatusEffects.techo = StatusEffects.PROB_TECHO   # (07/12) la huella mide el juego TAL CUAL (las pruebas lo ponen a 1)
	_traza = []
	_ultimo_log = ""
	_ultimo_estado = {}
	var pelea: Node = load("res://scenes/ui/combat.tscn").instantiate()
	var espejo: Node = null
	var red_falsa = null
	var peleas_de_verdad = Net.peleas
	if escenario.begins_with("mundo_") or escenario.begins_with("espejo_"):
		if not _montar_con_mundo(pelea, escenario.replace("espejo_", "mundo_")):
			pelea.free()
			return PackedStringArray(["SIN PARTIDA DE REFERENCIA (tools/huellas/mundo_ref.tres)"])
	if escenario.begins_with("espejo_"):
		# La pelea la lleva 'pelea' y la sigue 'espejo', unidas por la red falsa (ver su cabecera).
		red_falsa = load("res://tools/prueba_huella_red_falsa.gd").new()
		red_falsa._pelea_id = 1
		red_falsa._pelea_participantes = [999]
		red_falsa.anfitrion = pelea
		Net.peleas = red_falsa
		Net.activo = true
	add_child(pelea)
	if red_falsa != null:
		await get_tree().process_frame
		espejo = load("res://scenes/ui/combat.tscn").instantiate()
		espejo.setup_espejo(pelea.roster_para_espejo())
		red_falsa.espejo = espejo
		add_child(espejo)
	var f := 0
	var turnos := 0
	var espera := 0
	var ultimo_estado := -1
	while f < MAX_FRAMES:
		await get_tree().process_frame
		f += 1
		# En el escenario de espejo la huella es LO QUE VE EL ESPEJO; la del anfitrion ya la cubre su
		# escenario de siempre.
		_apuntar(espejo if espejo != null else pelea, f)
		var st: int = int(pelea.get("_state"))
		if st == 3:   # FINISHED
			break
		if st != ultimo_estado:
			ultimo_estado = st
			espera = 0
			if st == 1:
				turnos += 1
		if st != 1:   # WAITING_PLAYER: el piloto decide (tras dos fotogramas, que la UI se monte)
			continue
		espera += 1
		if espera < 3 or espera % 3 != 0:
			continue
		if espera > 600:
			_traza.append("f%d ATASCADO: nadie contesta en el turno %d" % [f, turnos])
			break
		match escenario:
			"espejo_rey_slime":
				var pulsado_e: String = _piloto(pelea, "mundo_rey_slime", turnos)
				if pulsado_e != "":
					_traza.append("f%d PULSA %s" % [f, pulsado_e])
			"prueba_4v3_atacar":
				pelea.acciones._accion_atacar()
			_:
				var pulsado: String = _piloto(pelea, escenario, turnos)
				if pulsado != "":
					_traza.append("f%d PULSA %s" % [f, pulsado])
	_apuntar(espejo if espejo != null else pelea, f)
	_traza.append("FIN f%d estado=%d" % [f, int(pelea.get("_state"))])
	if espejo != null:
		_numeros_fallos += _comparar_numeros(pelea, espejo, escenario)
	pelea.queue_free()
	if espejo != null:
		espejo.queue_free()
	if red_falsa != null:
		Net.peleas = peleas_de_verdad
		Net.activo = false
	await get_tree().process_frame
	return _traza


# ------------------------------------------------------------
#  LA PELEA DE LA SALA: montada SOLO CON FICHAS (Game.en_pelea.abrir_pelea_de_fichas), sin grupo propio.
#  El grupo de la partida de referencia se reparte entre DOS humanos falsos; cada uno tiene su pantalla
#  espejo, y el piloto pulsa en la del humano al que el anfitrion le ha pedido el turno. La huella es
#  la pantalla del anfitrion (la de la sala) y lo que pulsa cada humano.
# ------------------------------------------------------------
const PEERS_FALSOS := [998, 999]

func _jugar_fichas(escenario: String) -> PackedStringArray:
	# Game cuelga la pantalla de la RAIZ, y mientras la escena de la prueba se esta montando (su _ready)
	# la raiz no admite hijos: sin este fotograma la pantalla no llegaba a existir.
	await get_tree().process_frame
	seed(SEMILLA)
	StatusEffects.techo = StatusEffects.PROB_TECHO   # (07/12) la huella mide el juego TAL CUAL (las pruebas lo ponen a 1)
	_traza = []
	_ultimo_log = ""
	_ultimo_estado = {}
	var base: String = escenario.replace("fichas_", "mundo_")
	if not FileAccess.file_exists(MUNDO_REF):
		return PackedStringArray(["SIN PARTIDA DE REFERENCIA (tools/huellas/mundo_ref.tres)"])
	Game.partidas.importar_partida(ResourceLoader.load(MUNDO_REF, "", ResourceLoader.CACHE_MODE_IGNORE))
	var pjs: Array = [Game.grupo.lider()]
	for comp in Game.grupo.companeros():
		pjs.append(comp)
	# Reparto: la primera mitad (redondeando hacia arriba) es del que abre la pelea, el resto del otro.
	var corte: int = ceili(pjs.size() / 2.0)
	var grupos: Array = []
	var dueno_de: Dictionary = {}   # PersonajeData original -> peer
	for g in 2:
		var suyos: Array = pjs.slice(0, corte) if g == 0 else pjs.slice(corte)
		if suyos.is_empty():
			continue
		var fichas: Array = []
		for pj in suyos:
			var f: Dictionary = Net.partida.ficha_a_dict(pj)
			# Sin cuerpo en el mapa no hay aguante que medir: entra descansado (misma formula que el jugador).
			var maxi_: float = Game.excelia.max_aguante_de(pj)
			f["aguante"] = [maxi_, maxi_]
			fichas.append(f)
			dueno_de[pj] = PEERS_FALSOS[g]
		grupos.append({"peer": PEERS_FALSOS[g], "fichas": fichas})
	var nodos: Array = []
	for spec in ENEMIGOS[base]:
		var n: Node = load("res://tools/prueba_huella_enemigo_falso.gd").new()
		n.data = load("res://scenes/actors/enemy/%s.tres" % spec[0])
		n.current_t = float(spec[1])
		n.es_boss = bool(spec[2])
		add_child(n)
		nodos.append(n)
	var red_falsa = load("res://tools/prueba_huella_red_falsa.gd").new()
	red_falsa._pelea_id = 1
	add_child(red_falsa)   # en el arbol, que la pelea le pregunta por 'multiplayer'
	var peleas_de_verdad = Net.peleas
	Net.peleas = red_falsa
	Net.activo = true
	var huecos: Dictionary = Game.en_pelea.abrir_pelea_de_fichas(nodos, false, grupos)
	var pelea: Node = Game._active_layer.get_child(0) if is_instance_valid(Game._active_layer) else null
	if pelea == null or huecos.is_empty():
		_traza.append("NO SE HA MONTADO la pelea de fichas")
	else:
		red_falsa.anfitrion = pelea
		_traza.append("HUECOS " + str(huecos) + " participantes=" + str(red_falsa._pelea_participantes))
		await get_tree().process_frame
		for peer in huecos:
			var e: Node = load("res://scenes/ui/combat.tscn").instantiate()
			e.setup_espejo(pelea.roster_para_espejo())
			red_falsa.espejos[peer] = e
			add_child(e)
			# Cada hueco, con el personaje ORIGINAL de su dueño (con el que su espejo viste al maniqui).
			var originales: Array = pjs.filter(func(p): return dueno_de.get(p) == peer)
			for i in mini(originales.size(), (huecos[peer] as Array).size()):
				red_falsa.pjs_por_hueco[int(huecos[peer][i])] = originales[i]
		var f := 0
		var turnos := 0
		var espera := 0
		var ultimo_estado := -1
		while f < MAX_FRAMES:
			await get_tree().process_frame
			f += 1
			_apuntar(pelea, f)
			var st: int = int(pelea.get("_state"))
			if st == 3:   # FINISHED
				break
			if st != ultimo_estado:
				ultimo_estado = st
				espera = 0
				if st == 1:
					turnos += 1
			if st != 1:
				continue
			espera += 1
			if espera < 3 or espera % 3 != 0:
				continue
			if espera > 600:
				_traza.append("f%d ATASCADO: nadie contesta en el turno %d (esperando a %d)" % [
					f, turnos, int(pelea.get("_esperando_a"))])
				break
			var quien: int = int(pelea.get("_esperando_a"))
			var e2: Node = red_falsa.espejos.get(quien)
			if e2 == null:
				continue   # un aliado sin dueño en una pelea sin grupo propio: no deberia pasar
			if int(e2.get("_state")) != 1:
				continue
			var pulsado: String = _piloto(e2, base, turnos, pelea)
			if pulsado != "":
				_traza.append("f%d %d PULSA %s" % [f, quien, pulsado])
		_apuntar(pelea, f)
		_traza.append("FIN f%d estado=%d" % [f, int(pelea.get("_state"))])
		for peer in red_falsa.espejos:
			_numeros_fallos += _comparar_numeros(pelea, red_falsa.espejos[peer], escenario)
	# Recoger lo que monto Game SIN cerrar la pelea por su camino (ese cierre mataria enemigos, tocaria
	# fichas y mandaria lotes: no es lo que mide esta huella).
	for peer in red_falsa.espejos:
		if is_instance_valid(red_falsa.espejos[peer]):
			red_falsa.espejos[peer].queue_free()
	if is_instance_valid(Game._active_layer):
		Game.modales.salir_modal(Game._active_layer)
		Game._active_layer.queue_free()
		Musica.desapilar()
		Ambiente.pausar(false)
	Game._active_layer = null
	Game._active_enemies.clear()
	Game._active_player_cs = []
	Game._active_player_pjs = []
	Game.recolectar.esconder_mundo(false)
	for n in nodos:
		n.queue_free()
	Net.peleas = peleas_de_verdad
	Net.activo = false
	red_falsa.queue_free()
	await get_tree().process_frame
	return _traza


# ------------------------------------------------------------
#  CON UNA PARTIDA DE VERDAD: el grupo de la partida congelada contra enemigos del juego
# ------------------------------------------------------------
const MUNDO_REF := "res://tools/huellas/mundo_ref.tres"
const ENEMIGOS := {
	"mundo_rey_slime": [["rey_slime", 0.5, true], ["slime", 0.4, false], ["slime_veneno", 0.6, false]],
	"mundo_venenos_huir": [["arana", 0.7, false], ["trent", 0.5, false], ["jabali", 0.3, false]],
}

func _montar_con_mundo(pelea: Node, escenario: String) -> bool:
	if not FileAccess.file_exists(MUNDO_REF):
		return false
	var d = ResourceLoader.load(MUNDO_REF, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not (d is SaveData):
		return false
	Game.partidas.importar_partida(d)
	var pjs: Array = [Game.grupo.lider()]
	for comp in Game.grupo.companeros():
		pjs.append(comp)
	var pcs: Array = []
	for pj in pjs:
		var c: Combatant = Game.ficha.crear_player_combatant(pj)
		# La energia la pone start_combat con el aguante del mapa (player.aguante_jug._calc_max_aguante), que aqui no
		# hay: se calcula con la misma formula y se entra descansado.
		c.max_energy = maxf(1.0, Game.excelia.max_aguante_de(pj))
		c.current_energy = c.max_energy
		pcs.append(c)
	Game._active_player_pjs = pjs
	Game._active_player_cs = pcs
	var ecs: Array = []
	for spec in ENEMIGOS[escenario]:
		var ed: EnemyData = load("res://scenes/actors/enemy/%s.tres" % spec[0])
		ecs.append(ed.crear_combatant(float(spec[1]), false, bool(spec[2])))
	pelea.setup(pcs, ecs, false)
	var nombres: Array = pjs.map(func(p): return "%s (%s)" % [p.nombre,
		p.equipped_main.nombre if p.equipped_main != null else "puños"])
	_traza.append("GRUPO " + ", ".join(nombres))
	return true


# EL PILOTO: pulsa botones de verdad, como un jugador. Devuelve lo que ha pulsado ("" = nada).
#  - recitando: la frase correcta; disparo o soltar carga: el unico boton
#  - con un submenu abierto: la primera opcion que se pueda (no "Volver")
#  - en el menu: la accion que toque por turno, o Atacar si esa no se puede
const POLITICA := {
	"mundo_rey_slime": ["Habilidad", "Magia", "Atacar", "Objeto", "Defender"],
	"mundo_venenos_huir": ["Magia", "Habilidad", "Atacar", "Atacar", "Defender", "Objeto", "Huir"],
}

var _turno_atras := -1   # el turno en el que el piloto ya tuvo que volver atras de un submenu

# 'sabe' = la pantalla que conoce la frase correcta. En un ESPEJO no viaja (la comprueba el anfitrion),
# asi que el piloto del espejo la lee de la del anfitrion, como un jugador que se sabe su conjuro.
func _piloto(pelea: Node, escenario: String, turno: int, sabe: Node = null) -> String:
	# EN EL MAPA, elegir algo abre el APUNTADO: se apunta al cuerpo del objetivo y se confirma, como un clic.
	# Si no sale (lejos, tapado...), se cancela y en este turno ya solo se ataca o se defiende.
	var tm = pelea.get("turno_mapa")
	if tm != null and tm.apuntado.esta_apuntando():
		var obj: Combatant = pelea._objetivo()
		var cuerpo: Node2D = tm.cuerpo_de(obj) if obj != null else null
		tm.apuntado.raton_simulado = cuerpo.global_position if cuerpo != null else Vector2.ZERO
		tm.apuntado._refrescar_apunte(tm.apuntado.raton_simulado)
		tm.apuntado._confirmar_apunte()
		if tm.apuntado.esta_apuntando():
			tm.apuntado._cancelar_apunte()
			_turno_atras = turno
			return "apunte: no sale"
		return "apunte: confirmado"
	var cast: Control = pelea.get("_cast_box")
	if cast != null and cast.visible:
		var botones := _botones(cast)
		var fuente: Node = sabe if sabe != null else pelea
		var sp = fuente.get("_cast_spell")
		var idx: int = int(fuente.get("_cast_index"))
		if sp != null and idx < sp.frases.size():
			var correcta: String = sp.frases[idx]
			for b in botones:
				if b.text.ends_with(correcta):
					b.pressed.emit()
					return "frase " + correcta
		for b in botones:
			if not b.text.begins_with("◄"):
				b.pressed.emit()
				return b.text
	for caja in ["_ability_box", "_objeto_box", "_spell_box"]:
		var c: Control = pelea.get(caja)
		if c != null and c.visible:
			for b in _botones(c):
				if not b.text.begins_with("◄") and not b.text.to_lower().contains("volver"):
					b.pressed.emit()
					return "%s: %s" % [caja, b.text]
			# Nada que elegir: atras, y en este turno ya no se vuelve a probar (se ataca). Se apunta POR QUE
			# no habia nada: es parte de la huella (si cambia la razon, cambia el juego).
			var motivos: Array = []
			for h in _todos_botones(c):
				if (h as BaseButton).disabled:
					motivos.append("%s [%s]" % [h.text, String(h.tooltip_text).get_slice("
", 0)])
			_turno_atras = turno
			for b in _botones(c):
				b.pressed.emit()
				return "%s: atras (apagados: %s)" % [caja, "; ".join(motivos)]
	var acciones: Dictionary = pelea.get("_action_buttons")
	var nombres: Array = POLITICA[escenario]
	var quiero: String = nombres[turno % nombres.size()]
	if _turno_atras == turno:
		quiero = "Atacar"
	# SIN CUERPO EN EL MAPA (aqui los bichos son falsos y no hay piso) no se puede apuntar nada: se pega.
	if tm != null and not is_instance_valid(tm.get("_cuerpo")) and quiero in ["Habilidad", "Magia"]:
		quiero = "Atacar"
	var ids := {"Atacar": 0, "Habilidad": 1, "Magia": 2, "Defender": 3, "Objeto": 4, "Huir": 5}
	var b: BaseButton = acciones.get(ids[quiero])
	if b == null or b.disabled or not b.is_visible_in_tree():
		quiero = "Atacar"
		b = acciones.get(0)
	# En el mapa puede que no llegue a nadie: entonces se defiende, y sin energia, pasa.
	if b == null or b.disabled or not b.is_visible_in_tree():
		quiero = "Defender"
		b = acciones.get(3)
	if b == null or b.disabled or not b.is_visible_in_tree():
		quiero = "Pasar"   # en el mapa el sexto boton es Pasar: siempre se puede ceder el turno
		b = acciones.get(5)
	if b != null and not b.disabled:
		b.pressed.emit()
		return quiero
	return ""


func _todos_botones(nodo: Node) -> Array:
	var out: Array = []
	for h in nodo.get_children():
		if h is BaseButton:
			out.append(h)
		out.append_array(_todos_botones(h))
	return out


func _botones(nodo: Node) -> Array:
	var out: Array = []
	for h in nodo.get_children():
		if h is BaseButton and not (h as BaseButton).disabled and (h as Control).is_visible_in_tree():
			out.append(h)
		out.append_array(_botones(h))
	return out


func _apuntar(pelea: Node, f: int) -> void:
	var lineas: Array = pelea.get("_log_lines")
	var ult: String = String(lineas[lineas.size() - 1]) if not lineas.is_empty() else ""
	if ult != _ultimo_log:
		_ultimo_log = ult
		_traza.append("f%d LOG %s" % [f, ult])
	for grupo in ["_aliados", "_enemies"]:
		for c in pelea.get(grupo):
			var e := "%s hp=%.3f mp=%.3f en=%.3f" % [c.nombre, c.current_hp, c.current_mp, c.current_energy]
			var clave := "%s:%s" % [grupo, c.nombre]
			if _ultimo_estado.get(clave, "") != e:
				_ultimo_estado[clave] = e
				_traza.append("f%d %s" % [f, e])


func _guardar_o_comparar(escenario: String, traza: PackedStringArray) -> int:
	var ruta := CARPETA.path_join(escenario + ".txt")
	if _modo == "grabar":
		var fw := FileAccess.open(ruta, FileAccess.WRITE)
		fw.store_string("\n".join(traza) + "\n")
		print("[huella] grabada %s: %d lineas" % [escenario, traza.size()])
		return 0
	var fr := FileAccess.open(ruta, FileAccess.READ)
	if fr == null:
		print("[huella] FALTA la referencia de %s: grabala primero" % escenario)
		return 1
	var ref := fr.get_as_text().strip_edges().split("\n")
	for i in maxi(ref.size(), traza.size()):
		var a: String = ref[i] if i < ref.size() else "(nada)"
		var b: String = traza[i] if i < traza.size() else "(nada)"
		if a != b:
			print("[huella] %s CAMBIA en la linea %d:\n   antes: %s\n   ahora: %s" % [escenario, i + 1, a, b])
			return 1
	print("[huella] %s igual (%d lineas)" % [escenario, traza.size()])
	return 0

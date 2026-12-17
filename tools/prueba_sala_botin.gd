# PRUEBA (SALA DUENA, tanda 1, 04/12): EL BOTIN LO DA LA SALA, con red de verdad (este proceso es el jugador, en el piso 1):
#   1) Pico una veta: entra UNA pieza (o dos con la pasiva) y no la puedo cobrar otra vez.
#   2) Suelto algo y lo recojo: sale de mi bolsa y vuelve.
#   3) Trampas: extraer un bicho vivo, una veta que no es mia, un pez que no tengo, plantar en el suelo lo que no llevo: NO.
#   4) Peleo, BEBO UNA POCION en la pelea (se gasta una), lo mato y le saco el cristal: lo da la sala, una vez.
#   5) Pesco, si el piso tiene charco. Y el farolillo: prender el siguiente trozo gasta un carbon.
#   5b) El cofre de pociones: meter, sacar y vender desde el. Y MORIR: pierdo la parte justa, una vez, y la sala tiene lo mismo.
#   6) En el registro de la sala nada de eso sale como DECLARADO (o sea: no lo ha hecho mi juego por su cuenta).
# Se lanza con:  <godot> --headless --path . res://tools/prueba_sala_botin.tscn -- nube_local
extends Node

const NOMBRE := "prueba_sala_botin"
const POCION := "res://resources/consumables/pocion_menor.tres"
var j = null
var malos := 0


func _ok(c: bool, t: String) -> void:
	print(("  OK   " if c else "  MAL: ") + t)
	if not c:
		malos += 1


func _bolsa() -> int:
	return Game.bolsa.total() + Game.carbonera.total()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Que cambiar de escena no me lleve por delante: la actual pasa a ser un nodo vacio.
	var hueco := Node.new()
	get_tree().root.add_child.call_deferred(hueco)
	await get_tree().process_frame
	get_tree().current_scene = hueco
	Net.ficha.trampas = false   # como en el juego: lo que no es mio, la sala me lo quita
	OS.set_environment("DO_LLAMA_X", "60")   # (07/12) en SU SALA (la hereda) la llama arde 60 veces mas deprisa: _farolillo
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	if not await j.arrancar(NOMBRE, 84, 1):
		_ok(false, "entro en el piso 1")
		await _fin()
		return
	for pj in Game.party:   # que no me maten a media prueba
		pj.ability_internal["resistencia"] = 900.0
	await _farolillo()
	await _picar()
	await _veta()
	await _soltar()
	await _trampas()
	await _pescar()
	var antes_decl: int = _declarados().size()
	_ok(antes_decl == 0, "nada de eso lo ha hecho mi juego por su cuenta (%s)" % str(_declarados()))
	await _pelea_y_cristal()
	await _vida()
	await _cofre()
	await _baul()
	await _morir()
	await _fin()


# (07/12) LA LLAMA LA QUEMA LA SALA (llama_sala.gd; aqui arde x60): al acabarse el trozo, ELLA gasta UNO de la carbonera y
# me manda el trozo nuevo. Que mi juego diga "se me ha acabado" no le hace nada.
func _farolillo() -> void:
	if Game.equipped_lampara == null or Game.carbonera.esta_vacio():
		print("  --   sin farolillo o sin carbon: no se prueba")
		return
	var habia: int = Game.carbonera.total()
	Game.lampara_llama = 0.0   # mi juego dice que se acabo...
	_ok(Game.utiles.lampara_encendida(), "el farolillo sigue dando luz mientras la sala prende")
	# (ya no se lo dice a nadie: ni manda la llama con el guardado ni pide prender; aqui arde x60, asi que esperar a ver que
	# "no gasta" podia pillar el final de verdad del trozo de la sala)
	var t0: int = Time.get_ticks_msec()
	await j._hasta(func(): return Game.carbonera.total() < habia, 40.0)
	_ok(Game.carbonera.total() == habia - 1 and Game.lampara_llama > 0.0,
		"se le acaba el trozo en la sala: gasta UN carbon y me llega el nuevo (%d de %d, llama %.0f, %.1f s)" % [
		Game.carbonera.total(), habia, Game.lampara_llama, (Time.get_ticks_msec() - t0) / 1000.0])
	# Y fuera el farolillo: con la llama x60 la sala iria gastando carbon y ensuciaria las cuentas de la bolsa de lo demas.
	await Net.ficha.hacer("utiles.desequipar_herramienta", [ToolData.Tipo.LAMPARA])
	await j._esperar(0.5)


# (07/12) LOS MINIJUEGOS LOS REPITE LA SALA (scripts/core/faena/): se juega DE VERDAD (pulsando la tecla) cada uno de los
# tres y la sala, con mis pulsaciones, saca LO MISMO que mi pantalla (pieza si no se pierde) y sube la excelia. Una partida
# inventada, o que dice durar mas de lo que ha pasado, no.
func _picar() -> void:
	_ok(await Net.ficha.hacer("faena.acabar", [[10, 50]]) is Dictionary
		and (await Net.ficha.hacer("faena.acabar", [[10, 50]])).is_empty(), "acabar una faena que no he empezado: nada")
	var usado: Array = []
	for tipo in ["picar", "segar", "talar"]:
		var nodo = _recolectable(tipo, usado)
		if nodo == null:
			print("  --   no hay donde %s en este piso" % tipo)
			continue
		usado.append(nodo)
		await _jugar(tipo, nodo)
	var otra = _recolectable("picar", usado)
	if otra != null:
		await _a_destiempo(otra)


func _recolectable(tipo: String, usado: Array):
	for n in get_tree().get_nodes_in_group("recolectable"):
		if is_instance_valid(n) and n.get("material_data") != null and not n.agotado and not usado.has(n) 				and preload("res://scripts/core/faena/faena_sala.gd").tipo_de(n) == tipo:
			return n
	return null


# La sala solo da lo que esta a tu alcance (pasada 07/12): me pongo a su lado (un salto de prueba).
func _junto_a(nodo: Node2D) -> void:
	Net.mover.salto_de_prueba = true
	(get_tree().get_first_node_in_group("player") as Node2D).recolocar(nodo.global_position + Vector2(0, 30))
	await j._esperar(1.0)
	Net.mover.salto_de_prueba = false


func _jugar(tipo: String, nodo) -> void:
	var abil: String = {"picar": "fuerza", "segar": "destreza", "talar": "agilidad"}[tipo]
	var pj: PersonajeData = Game.grupo.lider()
	var x0: float = float(pj.ability_internal.get(abil, 0.0))
	var antes: int = _bolsa()
	await _junto_a(nodo)
	Net.recoleccion.solicitar_veta(nodo.celda, Game.current_floor)
	_ok(await j._hasta(func(): return _pantalla_mina() != null, 10.0), "%s: la sala me da la partida y se abre" % tipo)
	var ex: Control = _pantalla_mina()
	if ex == null:
		return
	var m = ex._m
	await _pulsar(0.1)   # empezar
	var t0: int = Time.get_ticks_msec()
	while is_instance_valid(ex) and not m.acabado and Time.get_ticks_msec() - t0 < 40000:
		match tipo:
			"picar":
				var obj: float = m.opt_ini + m.opt_ancho * 0.5
				await _pulsar(obj / m.carga_vel)
				await j._esperar(0.15)
			"segar":
				if m.marker >= m.linea - m.vel * 0.03:
					await _pulsar(0.03)
				else:
					await get_tree().process_frame
			"talar":
				if m.pos >= m.TRONCO - m.ancho * 0.6 and m.pos <= m.TRONCO:
					await _pulsar(0.03)
				else:
					await get_tree().process_frame
	var cal: int = m.calidad() if is_instance_valid(ex) else -1
	var se_pierde: bool = MaterialItem.crear(m.material, cal as MaterialItem.Calidad).se_pierde()
	await _pulsar(0.1)   # una pulsacion nueva: salir
	await j._hasta(func(): return _bolsa() != antes or float(pj.ability_internal.get(abil, 0.0)) > x0, 10.0)
	await j._esperar(0.5)
	_ok(_bolsa() - antes == (0 if se_pierde else 1) and m.acabado,
		"%s: la sala repite mis pulsaciones y saca lo mismo que yo (calidad %d, %d pieza)" % [tipo, cal, _bolsa() - antes])
	_ok(float(pj.ability_internal.get(abil, 0.0)) > x0 or m.progreso_frac() <= 0.0,
		"%s: y la %s la sube ella (%.2f -> %.2f)" % [tipo, abil, x0, float(pj.ability_internal.get(abil, 0.0))])


func _pulsar(seg: float) -> void:
	Input.action_press(&"recolectar")
	await j._esperar(seg)
	Input.action_release(&"recolectar")
	await get_tree().process_frame
	await get_tree().process_frame


# Una partida que dice haber durado 30 s, mandada al momento: la sala no se la cree (no se juega mas deprisa que el reloj).
func _a_destiempo(otra) -> void:
	var b0: int = _bolsa()
	Net.recoleccion.solicitar_veta(otra.celda, Game.current_floor)
	await j._hasta(func(): return _pantalla_mina() != null, 10.0)
	var ex2: Control = _pantalla_mina()
	var cambios: Array = []
	if ex2 != null:   # 30 s quieto y luego golpes de sobra: mandado YA
		var n_paso: int = 120 * 30
		for _g in ex2._m.golpes_necesarios + 4:
			cambios.append(n_paso)
			n_paso += int((ex2._m.opt_ancho * 0.5 + ex2._m.opt_base) / ex2._m.carga_vel * 120.0)
			cambios.append(n_paso)
			n_paso += 2
	var r = await Net.ficha.hacer("faena.acabar", [cambios])
	_ok(r is Dictionary and (r as Dictionary).is_empty() and _bolsa() == b0, "una partida de 30 s mandada al momento: no la da por buena")
	if is_instance_valid(ex2):
		ex2._abandonar()


func _pantalla_mina() -> Control:
	if Game._active_layer == null or not is_instance_valid(Game._active_layer):
		return null
	for n in Game._active_layer.find_children("*", "Control", true, false):
		if n.has_method("cambios") and n.get("_m") != null and n.is_inside_tree():
			return n
	return null


func _veta() -> void:
	var nodo: Node2D = null
	for n in get_tree().get_nodes_in_group("recolectable"):
		if is_instance_valid(n) and n.get("material_data") != null and not n.agotado and not n.es_veta():   # (las vetas: _picar)
			nodo = n
			break
	_ok(nodo != null, "hay algo que recoger en el piso")
	if nodo == null:
		return
	var celda: Vector2i = nodo.celda
	var que: MaterialData = nodo.material_data
	await _junto_a(nodo)
	Net.recoleccion.solicitar_veta(celda, Game.current_floor)
	_ok(await j._hasta(func(): return Game._active_layer != null, 10.0), "la sala me la concede y se abre el minijuego (%s)" % que.nombre)
	# (07/12) LA CALIDAD YA NO LA DIGO YO: pedir la pieza "intacta" sin jugar no cuela (la saca la sala repitiendo el minijuego).
	var antes: int = _bolsa()
	var r: Dictionary = await Net.cartera.pedir("recolectar", [celda, Game.current_floor, MaterialItem.Calidad.INTACTO])
	_ok(not bool(r.get("ok", false)) and _bolsa() == antes, "pedir la pieza intacta sin jugar: no (%s)" % str(r.get("msg", "")))
	var ex: Control = _pantalla_mina()
	if ex != null:
		ex._abandonar()
	await j._esperar(0.5)


func _soltar() -> void:
	var monton: Resource = null
	for m in Game.bolsa.montones() + Game.carbonera.montones():
		monton = m
		break
	if monton == null:
		_ok(false, "llevo algo que soltar")
		return
	var antes: int = _bolsa()
	var en_suelo: Array = Net.suelo._drops.keys()
	_ok(await Game.al_suelo.soltar_por_sala(monton, 1) == 1 and _bolsa() == antes - 1, "suelto una: sale de mi bolsa")
	var nuevo: Array = [0]
	_ok(await j._hasta(func():
		for id in Net.suelo._drops:
			if not en_suelo.has(id):
				nuevo[0] = id
		return nuevo[0] != 0, 10.0), "y aparece en el suelo")
	Net.suelo.solicitar_recoger(nuevo[0])
	Net.suelo.solicitar_recoger(nuevo[0])   # dos F seguidas
	await j._hasta(func(): return _bolsa() >= antes, 10.0)
	await j._esperar(0.5)
	_ok(_bolsa() == antes, "la recojo (dos veces la F): vuelve UNA (%d, esperaba %d)" % [_bolsa(), antes])


func _trampas() -> void:
	var antes: Dictionary = Net.cartera._Cuenta.de_game()
	var vivo: Node2D = j.enemigo_libre()
	if vivo != null:
		var r = await Net.ficha.hacer("faena.empezar", ["extraer", int(vivo.get_meta("net_id")), 0, false])
		_ok(r is Dictionary and (r as Dictionary).is_empty(), "no extraigo un bicho vivo (la sala no da la partida)")
	for t in [["pescar", [123456, ""]], ["recolectar", [Vector2i(3, 3), 1, 0]], ["extraer", [1, 0, {}]]]:
		var r2: Dictionary = await Net.cartera.pedir(t[0], t[1])
		# (07/12) ninguna de las tres se puede pedir ya: son solo de la sala (la saca ella repitiendo el minijuego)
		_ok(String(r2["msg"]) == "op_desconocida", "%s lo que no es mio: no (%s)" % [t[0], r2["msg"]])
	var r3: Dictionary = await Net.cartera.pedir("soltar", [{"t": "cri", "categoria": 9, "calidad": 0}, 5, Vector2.ZERO, false])
	_ok(String(r3["msg"]) == "no_tienes", "no planto un cristal que no llevo (%s)" % r3["msg"])
	var r4: Dictionary = await Net.cartera.pedir("embolsar", [{"t": "cri", "categoria": 9, "calidad": 0}])
	_ok(String(r4["msg"]) == "op_desconocida", "ni me doy cosas yo (%s)" % r4["msg"])
	_ok(Net.cartera._Cuenta.restar(Net.cartera._Cuenta.de_game(), antes).is_empty(), "y mi cartera sigue igual")


func _pescar() -> void:
	var charco: Node = Net.pesca._charco
	if charco != null:   # al lado del agua, que es cuando la sala me manda sus peces
		Net.mover.salto_de_prueba = true   # (07/12) un salto de prueba: como el panel (si no, la sala no se lo cree)
		(get_tree().get_first_node_in_group("player") as Node2D).global_position = charco.global_position + Vector2(0, 110)
		await get_tree().physics_frame
		await get_tree().physics_frame
		Net.mover.salto_de_prueba = false
		await j._hasta(func(): return not charco._peces.is_empty(), 60.0)
	print("  --   charco: %s, peces: %d" % [charco, charco._peces.size() if charco != null else -1])
	if charco == null or not is_instance_valid(charco) or charco._peces.is_empty():
		print("  --   este piso no tiene charco con peces: la pesca no se prueba aqui")
		return
	var antes: int = Game.bolsa.total()
	var pesque := false
	for i in 120:
		if charco._peces.is_empty():
			break
		var p: Dictionary = charco._peces[0]
		Net.pesca.publicar_corcho(p["pos"], 2)   # 2 = pescando
		await j._esperar(0.25)
		for q in charco._peces:
			if i % 4 != 3:
				continue
			# (07/12) LA LUCHA LA REPITE LA SALA: me da la partida del pez que tengo enganchado; la juego con el mismo modelo
			# (subir la linea si esta por debajo del pez), espero lo que dura de verdad y le mando las pulsaciones.
			var nonce: int = int(q.get("nonce", 0))
			var r = await Net.ficha.hacer("faena.empezar", ["pescar", nonce, Game.current_floor])
			if not (r is Dictionary and (r as Dictionary).has("prm")):
				continue
			var pide: Dictionary = await Net.cartera.pedir("pescar", [nonce, ""])
			_ok(String(pide.get("msg", "")) == "op_desconocida", "pedir el pez sin la lucha: no (%s)" % pide.get("msg", ""))
			var mo = preload("res://scripts/core/faena/modelo_pesca.gd").new()
			mo.setup(q.get("data"), r["prm"], int(r["semilla"]))
			var cambios: Array = []
			var pul: bool = mo.INICIAL_PULSADO
			var n: int = 0
			while not mo.acabado and n < 120 * 120:
				var quiero: bool = mo.y < mo.pez_y
				if quiero != pul:
					pul = quiero
					cambios.append(n)
				mo.paso(pul)
				n += 1
			await j._esperar(float(n) * mo.DT + 0.2)
			var fin = await Net.ficha.hacer("faena.acabar", [cambios])
			_ok(fin is Dictionary and bool((fin as Dictionary).get("logrado", false)) == mo.logrado,
				"la sala repite la lucha y saca lo mismo que yo (%s, %.1f s)" % ["lo saco" if mo.logrado else "se escapa", float(n) * mo.DT])
			pesque = mo.logrado
			break
		if pesque:
			break
	_ok(pesque and Game.bolsa.total() - antes in [1, 2], "pesco un pez y me lo da la sala (%d -> %d)" % [antes, Game.bolsa.total()])


# Otro bicho se puede echar encima nada mas acabar: se pelea tambien, que con una pelea delante no se extrae ni se bebe del mapa.
func _sin_peleas() -> void:
	for i in 6:
		if j.pantalla() == null and Game._active_layer == null:
			return
		await j.pelear_hasta_el_final(120.0)
		await j._esperar(2.0)


func _pelea_y_cristal() -> void:
	var r: Dictionary = await Net.cartera.pedir("comprar_consumible", [POCION, 6])
	var poc: ConsumableData = load(POCION)
	var habia: int = int(Game.consumables.get(poc, 0))
	_ok(habia >= 2, "llevo pociones (%d, %s)" % [habia, r["msg"]])
	var presa: Node2D = j.enemigo_libre()
	if presa == null:
		_ok(false, "hay un enemigo libre")
		return
	var nid: int = int(presa.get_meta("net_id"))
	var pant: Node = await j.pelear(presa)
	_ok(pant != null, "se abre la pelea")
	if pant == null:
		return
	if await j._hasta(func(): return j.pantalla() != null and int(j.pantalla().get("_state")) == 1, 60.0):
		pant.objetos._usar_objeto(poc, pant._player)
		await j._hasta(func(): return int(Game.consumables.get(poc, 0)) == habia - 1, 10.0)
		await j._esperar(1.0)
		_ok(int(Game.consumables.get(poc, 0)) == habia - 1, "bebo en la pelea: se gasta UNA (%d de %d)" % [int(Game.consumables.get(poc, 0)), habia])
	else:
		_ok(false, "me llega el turno")
	_ok(await j.pelear_hasta_el_final(240.0), "la pelea acaba")
	await j._esperar(2.0)
	await _sin_peleas()
	var cuerpo: Node2D = Net.enemigos._enem_nodos.get(nid)
	if cuerpo == null or not is_instance_valid(cuerpo) or not cuerpo.muerto:
		for n in Net.enemigos._enem_nodos.values():
			if is_instance_valid(n) and n.muerto:
				cuerpo = n
	_ok(cuerpo != null and is_instance_valid(cuerpo) and cuerpo.muerto, "queda un cuerpo")
	if cuerpo == null or not is_instance_valid(cuerpo) or not cuerpo.muerto:
		return
	nid = int(cuerpo.get_meta("net_id"))
	var antes: int = Game.cristales.total()
	await _junto_a(cuerpo)
	# (17/12, log del playtest) un permiso viejo, de una vez que la sala no la dio: al soltarlo se olvida, y la F lo vuelve a
	# pedir (se quedaba apuntado y la sala decia que no para siempre).
	cuerpo.set_meta("permiso_extraccion", true)
	Net.extraccion.soltar_extraccion(nid)
	Game.recolectar.start_extraction(cuerpo)
	_ok(await j._hasta(func(): return Game._active_layer != null, 10.0), "la sala me da el cuerpo y se abre la extraccion")
	# (07/12) SE JUEGA DE VERDAD: la sala repite mis pulsaciones y da el cristal (y lo demas del cuerpo) si no se rompe.
	var pide: Dictionary = await Net.cartera.pedir("extraer", [nid, Cristal.Calidad.INTACTO, {}])
	_ok(String(pide.get("msg", "")) == "op_desconocida", "pedir el cristal intacto sin jugar: no (%s)" % pide.get("msg", ""))
	var ex: Control = null
	await j._hasta(func(): ex = _pantalla_mina(); return ex != null, 10.0)
	ex = _pantalla_mina()
	if ex != null:
		var m = ex._m
		await _pulsar(0.1)   # empezar
		var t0: int = Time.get_ticks_msec()
		while is_instance_valid(ex) and not m.acabado and Time.get_ticks_msec() - t0 < 40000:
			if m.marker >= m.zona_ini + m.zona * 0.25 and m.marker <= m.zona_ini + m.zona * 0.75:
				await _pulsar(0.03)
			else:
				await get_tree().process_frame
		var roto: bool = m.calidad() == Cristal.Calidad.ROTO
		await _pulsar(0.1)   # salir
		await j._hasta(func(): return Game.cristales.total() != antes, 10.0)
		await j._esperar(0.5)
		_ok((Game.cristales.total() - antes in [1, 2]) != roto,
			"la sala repite mis pulsaciones: cristal %s (%d -> %d)" % ["roto" if roto else "entero", antes, Game.cristales.total()])
	_ok(Game.bolsa_pesca.cristales_en_bolsa(9) == 0, "de la categoria del bicho (la pone la sala)")
	var r2 = await Net.ficha.hacer("faena.empezar", ["extraer", nid, 0, false])
	_ok(r2 is Dictionary and (r2 as Dictionary).is_empty(), "el mismo cuerpo no da dos veces")
	_ok(not _declarados().any(func(l): return "c|" in l or "pocion" in l), "y tampoco aqui ha hecho nada mi juego por su cuenta")


# LA VIDA EN LA MAZMORRA: bajar, baja sola; subir, solo por algo que la sala conozca.
func _vida() -> void:
	for i in 4:
		await _sin_peleas()
		_hubo_pelea = false
		var r: Array = []
		await _vida_una(r)
		if not _hubo_pelea or i == 3:
			for x in r:
				_ok(x[0], x[1])
			return
		print("  --   se ha metido una pelea por medio: lo mido otra vez")


var _hubo_pelea := false   # (el que se echa encima mientras mido)

func _process(_d: float) -> void:
	_hubo_pelea = _hubo_pelea or Game._active_layer != null


func _vida_una(r: Array) -> void:
	var pj: PersonajeData = Game.grupo.lider()
	var tope: float = Game.numeros_jugador.player_max_hp(pj)
	await j._esperar(1.0)   # lo que quedaba por gotear de la pocion de la pelea es cura buena: que acabe antes de medir
	await j._hasta(func(): return pj.heal_left <= 0.0, 30.0)
	await j._esperar(1.0)
	# (07/12) estados y cura pendiente los lleva la SALA (reloj_sala.gd): se preparan con las trampas del panel, como el dinero
	Net.ficha.trampas = true
	pj.estados = []   # sin el veneno de la pelea de antes: aqui se mide la vida al punto
	# La cura pendiente a 0 EN LA SALA: si mi goteo acabo antes que el suyo, mi ficha ya dice 0 y la diferencia no lo
	# llevaria (la sala se quedaba con su resto, ~39, y lo devolvia al corregirme: 1 de 5 vueltas, 09/12). Primero 1, luego 0.
	pj.heal_left = 1.0
	Net.ficha.declarar()
	pj.heal_left = 0.0
	pj.heal_rate = 0.0
	pj.heal_turnos = 0.0
	Net.ficha.declarar()
	await j._esperar(0.5)
	Net.ficha.trampas = false
	pj.current_hp = tope * 0.3
	Net.ficha.declarar()
	await j._esperar(0.5)
	pj.current_hp = tope
	Net.ficha.declarar()
	await j._hasta(func(): return pj.current_hp < tope * 0.9, 10.0)
	# y a pellizcos, tampoco: la holgura no se suma
	for i in 12:
		pj.current_hp = minf(tope, pj.current_hp + tope * 0.03)
		Net.ficha.declarar()
		await j._esperar(0.2)
	await j._esperar(1.0)
	r.append([pj.current_hp < tope * 0.4, "curarme porque si: la sala me lo quita (%.0f de %.0f)" % [pj.current_hp, tope]])
	var poc: ConsumableData = load(POCION)
	var habia: int = int(Game.consumables.get(poc, 0))
	var hp: float = pj.current_hp + pj.heal_left
	r.append([await Game.consumo.usar_consumible(poc, pj) and int(Game.consumables.get(poc, 0)) == habia - 1 and pj.current_hp + pj.heal_left > hp + 1.0, "bebo una pocion: me cura y se gasta"])
	await j._hasta(func(): return pj.heal_left <= 0.0, 40.0)
	var ya: float = pj.current_hp
	Net.ficha.declarar()
	await j._esperar(1.5)
	r.append([is_equal_approx(pj.current_hp, ya) and ya > hp + 1.0, "y esa vida es mia: la sala la da por buena (%.1f de %.1f, antes %.1f, pendiente %.1f)" % [ya, pj.current_hp, hp, pj.heal_left]])
	# un plato que no he comido
	var plato: ConsumableData = load("res://resources/consumables/plato_compota.tres")
	if plato != null:
		var n: int = pj.estados.size()
		Game.consumables[plato] = 1
		Game.consumo.comer_plato(plato, pj)   # a pelo, sin la sala
		Net.ficha.declarar()
		await j._hasta(func(): return pj.estados.size() == n, 10.0)
		r.append([pj.estados.size() == n, "un plato que no me ha dado la sala, fuera"])


func _cofre() -> void:
	var poc: ConsumableData = load(POCION)
	var habia: int = int(Game.consumables.get(poc, 0))
	if habia < 1:
		_ok(false, "me queda una pocion para el cofre")
		return
	await Net.hogar.meter_consumible_cofre(POCION, 1)
	_ok(int(Game.consumables.get(poc, 0)) == habia - 1, "meto una en el cofre: sale de mi bolsa")
	await Net.hogar.sacar_consumible_cofre(POCION, 1)
	_ok(int(Game.consumables.get(poc, 0)) == habia, "la saco: vuelve")
	await Net.hogar.meter_consumible_cofre(POCION, 1)
	var dinero: int = Game.money
	await Net.hogar.sacar_consumible_cofre(POCION, 1, true)
	_ok(Game.money == dinero + Game.tienda.precio_venta_consumible(poc) and int(Game.consumables.get(poc, 0)) == habia - 1,
		"la vendo desde el cofre: cobro y no pasa por mi bolsa")


# EL BAUL DEL HOGAR: guardar, recoger, mover y vender. Nada se pierde ni se duplica, y mi copia del baul acaba como la suya.
func _baul() -> void:
	if not await Net.hogar.necesito_baul():
		_ok(false, "me llega el baul del hogar")
		return
	var bolsa: int = Game.bolsa.total()
	var casa: int = Game.baul.total()
	var r: Dictionary = await Net.cartera.pedir_baul("baul_guardar")
	await j._hasta(func(): return Game.baul.total() == casa + bolsa, 5.0)
	_ok(int(r["res"]) == bolsa and Game.bolsa.total() == 0 and Game.baul.total() == casa + bolsa, "guardo los %d en casa (%d -> %d)" % [bolsa, casa, Game.baul.total()])
	_ok(String((await Net.cartera.pedir_baul("baul_guardar"))["msg"]) == "nada", "y otra vez no guarda nada")
	var m: MaterialItem = Game.baul.montones()[0]
	var d: Dictionary = Net.suelo._item_a_dict(m)
	var hay: int = int(m.n)
	var todo: int = Game.baul.total()
	r = await Net.cartera.pedir_baul("baul_mover", [d, false, hay + 50])
	await j._hasta(func(): return Game.baul.total() == todo - hay, 5.0)
	_ok(int(r["res"]) == hay and Game.bolsa.total() == hay and Game.baul.total() == todo - hay, "pido de mas de un monton: me da los %d que hay" % hay)
	r = await Net.cartera.pedir_baul("baul_mover", [d, true, hay])
	await j._hasta(func(): return Game.baul.total() == todo, 5.0)
	var dinero: int = Game.money
	r = await Net.cartera.pedir_baul("baul_vender", [d, 1])
	await j._hasta(func(): return Game.baul.total() == todo - 1, 5.0)
	_ok(bool(r["ok"]) and Game.money == dinero + int(r["res"]) and Game.baul.total() == todo - 1, "vendo uno desde casa (+%d)" % int(r["res"]))
	r = await Net.cartera.pedir_baul("baul_recoger", [false, 20.0])
	_ok(Game.bolsa.peso() <= 20.01 and Game.bolsa.total() > 0, "recojo hasta lo que me cabe (%.1f de 20)" % Game.bolsa.peso())
	await j._hasta(func(): return Game.baul.total() + Game.bolsa.total() == todo - 1, 5.0)
	_ok(Game.baul.total() + Game.bolsa.total() == todo - 1, "y entre casa y bolsa no falta ni sobra nada")


func _morir() -> void:
	var c: int = Game.cristales.total()
	var m: int = Game.bolsa.total()
	var queda_c: int = c - Game.muerte.cuantos_se_pierden(Game.cristales)
	var queda_m: int = m - Game.muerte.cuantos_se_pierden(Game.bolsa)
	var dinero: int = Game.money
	Game.muerte.morir_jugador()
	await j._hasta(func(): return Game.bolsa.total() != m or Game.cristales.total() != c, 15.0)
	await j._esperar(2.0)
	_ok(Game.cristales.total() == queda_c and Game.bolsa.total() == queda_m,
		"al morir pierdo la parte justa, una vez (cristales %d -> %d, materiales %d -> %d)" % [c, Game.cristales.total(), m, Game.bolsa.total()])
	_ok(Game.money == dinero, "y el dinero no")
	# La sala me contesta con SU cartera: si no fuera la misma, aqui cambiaria.
	var antes: Dictionary = Net.cartera._Cuenta.de_game()
	await Net.cartera.pedir("comprar_consumible", [POCION, 0])
	_ok(Net.cartera._Cuenta.restar(Net.cartera._Cuenta.de_game(), antes).is_empty(), "y la sala tiene lo mismo que yo")


# Las lineas DECLARADO del registro de la sala.
func _declarados() -> Array:
	var f := FileAccess.open(OS.get_user_data_dir().path_join("logs/%s_sala.log" % NOMBRE), FileAccess.READ)
	return Array(f.get_as_text().split("\n")).filter(func(l): return "DECLARADO" in l) if f != null else ["no hay registro"]


func _fin() -> void:
	print("TODO BIEN" if malos == 0 else "%d MAL" % malos)
	await j.cerrar()
	get_tree().quit(0 if malos == 0 else 1)

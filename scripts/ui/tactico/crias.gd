# ============================================================
# LAS CRIAS: de donde salen, donde caen y como nacen
# (tema de combat_tactico.gd: combat.turno_mapa.crias; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# (el avance va a EstoqueAire.V_DANZA, el compas de sus golpes)
var _deslices: Array = []   # {c, hasta (el nodo), modo, golpes, espera, tope, armado, t (-1 sin arrancar), desde}


# ------------------------------------------------------------
#  LAS CRIAS DEL BROTE (28/09): nacen con cuerpo, ENTRE EL REY Y LOS TUYOS (decision del usuario: son su
#  escudo). Quien lleva la pelea elige el sitio y se lo pide a Game (que lo crea, o se lo pide al dueño del
#  piso). Hasta que le cae encima la gota del Rey es un CHARCO quieto (el primer marco de 'nacer'); con la
#  gota se levanta y se hace slime. En las demas pantallas se levanta igual: un golpe de enemigo a enemigo
#  solo puede ser esto.
# ------------------------------------------------------------
const SEPARA_CRIA := 30.0
const T_NACER_MAX := 1.5              # si la gota no llega (o llego antes que su cuerpo), nace igual
var _sitios_cria: Array = []          # [[pos, t_msec]]: los ya pedidos, cuyo cuerpo aun puede no estar

# LAS CRIAS LANZADAS (09/10, el 14 del playtest 08/10: las del slime brotado salian invisibles o pegadas). Nacen en
# 'origen' (los pies de quien las suelta: el brotado que se divide, guardados ANTES de que su hueco cambie de dueño) y
# salen VOLANDO EN ARCO hasta 'hasta' (cria_con_cuerpo); al caer se levantan ('nacer'). No pregunta por el cuerpo del
# que las suelta: el brotado ya esta muerto y fuera de la lista (por eso antes no salia cuerpo y la cria era invisible).
const T_VUELO_CRIA := 0.45
const ALTO_VUELO_CRIA := 30.0
var _vuelo_cria: Dictionary = {}   # slot -> destino

# 'con_gota' = quien la lanza manda tambien su CombatFX.Estilo.CRIA_LANZADA (el Rey): se levanta con ese impacto, al caer,
# en todas las maquinas. Sin el (el brotado, que ya esta muerto), por tiempo: al acabar el vuelo.
# 'col' = el color de la bola de baba (el de quien la lanza; sin el, el del Rey cuando la escupe).
# 'de_grieta' (31/10, la Llamada del rey rata): no vuela ninguna bola; la rata espera escondida en la grieta y, al
# abrirse (su REY_LLAMADA), salta fuera ella misma, a la vista (T_SALTO_GRIETA, ALTO_GRIETA). Viaja como golpes = 2.
func lanzar_cria(cria: Combatant, data: EnemyData, origen: Vector2, hasta: Vector2, con_gota: bool = false,
		col: Color = Color(0, 0, 0, 0), de_grieta: bool = false, mutacion: StringName = &"") -> void:
	if _pantalla._espejo:
		return
	var slot: int = _pantalla._enemies.find(cria)
	if slot < 0:
		return
	_sitios_cria.append([hasta, _pantalla.reloj_ms])
	_vuelo_cria[slot] = [hasta, con_gota, col, de_grieta]
	# EL VUELO VIAJA YA (13/10, C3 del playtest 11/10), en el paquete de ESTA accion, delante del escupitajo del Rey.
	# Antes salia al ponerle cuerpo (cria_con_cuerpo), y en red el cuerpo lo crea el dueño del piso, que es otro
	# proceso: llegaba tras un viaje de ida y vuelta, con la accion ya enviada, y se iba en el paquete de la SIGUIENTE.
	# En el espejo la cria salia formada y andando y "caia" turnos despues; la del Rey se quedaba esperando un
	# escupitajo que ya habia pasado, escondida para siempre.
	if de_grieta:
		_pantalla.espejo.impactos_red._apuntar_desliz_red(cria, hasta, Mod.Desliz.CRIA, 2, T_SALTO_GRIETA, ALTO_GRIETA)
	else:
		_pantalla.espejo.impactos_red._apuntar_desliz_red(cria, hasta, Mod.Desliz.CRIA, 1 if con_gota else 0, T_VUELO_CRIA, ALTO_VUELO_CRIA)
	Game.en_pelea.dar_cuerpo_a_cria(slot, data, origen, 0.2, _pantalla.pelea, mutacion)


# LA GRIETA DE LA LLAMADA (31/10, los mutantes del rey rata): junto al rey, hacia los tuyos, a GRIETA_LEJOS px de su
# borde (en abanico si no cabe una rata); las ratas saltan de ahi a GRIETA_SALTO px (sitio_salida_grieta), cada una a
# un lado. T_SALTO_GRIETA y ALTO_GRIETA, su salto; la grieta (ReyRataAire.agujero) se dibuja en todas las pantallas.
const GRIETA_LEJOS := 14.0
const GRIETA_SALTO := 22.0
const T_SALTO_GRIETA := 0.3
const ALTO_GRIETA := 12.0
var _grietas_vistas: Array = []   # [[pos, msec]]: una grieta por Llamada aunque salgan dos

func sitio_grieta(rey: Combatant, data: EnemyData) -> Vector2:
	var hacia := Vector2.DOWN
	var pr: Vector2 = _tm.pies_de(rey)
	var d_mejor: float = INF
	for al in _pantalla._aliados:
		if al.is_alive() and _tm.cuerpo_de(al) != null and _tm.pies_de(al).distance_to(pr) < d_mejor:
			d_mejor = _tm.pies_de(al).distance_to(pr)
			hacia = _tm.pies_de(al) - pr
	if hacia.length_squared() < 0.01:
		hacia = Vector2.DOWN
	var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	for giro in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, PI]:
		var p: Vector2 = _a_hueco(_tm.bulto_de(rey), cc, hacia.normalized().rotated(float(giro)), GRIETA_LEJOS)
		if cabe_cria(p, data):
			return p
	return pr + hacia.normalized() * (_tm.radio_pisa(rey) + GRIETA_LEJOS)


func sitio_salida_grieta(hoyo: Vector2, data: EnemyData, k: int) -> Vector2:
	var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	var caja := Rect2(hoyo - Vector2(4.0, 4.0), Vector2(8.0, 8.0))
	var base: float = 0.6 + float(k) * 2.4
	for giro in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, PI]:
		var p: Vector2 = _a_hueco(caja, cc, Vector2.RIGHT.rotated(base + float(giro)), GRIETA_SALTO)
		if cabe_cria(p, data):
			return p
	return hoyo


# La rata 'c' de la Llamada: se abre su grieta (donde espera su cuerpo; si aun no lo tiene, en su sitio de llegada) y
# salta cuando la grieta ya esta abierta. Una sola grieta aunque salgan dos.
func _salir_de_grieta(c: Combatant, semilla: int) -> void:
	var d_c: Dictionary = {}
	for d in _deslices:
		if d["c"] == c and bool(d.get("cria", false)) and int(d["golpes"]) == 2 and float(d["t"]) < 0.0:
			d_c = d
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	var hoyo: Vector2 = cuerpo.global_position if cuerpo != null else Vector2(d_c.get("hasta", _tm.pos_de(c)))
	var ahora: int = _pantalla.reloj_ms
	var ya: bool = false
	for g in _grietas_vistas.duplicate():
		if ahora - int(g[1]) > 2500:
			_grietas_vistas.erase(g)
		elif Vector2(g[0]).distance_to(hoyo) < 16.0:
			ya = true
	var arena: ArenaCombate = _tm._arena()
	if not ya and arena != null:
		_grietas_vistas.append([hoyo, ahora])
		ReyRataAire.agujero(arena, hoyo, ReyRataAire.Version.GRIETA, semilla)
	if not d_c.is_empty():
		d_c["espera"] = 0.0
		d_c["tope"] = ReyRataAire.t_abierto()


# ¿Cabe una cria de 'data' con su nodo en 'p'? Su caja MARCADA (EnemyData.cuerpo) sobre suelo pisable, dentro de la
# arena, sin meterse en ningun cuerpo vivo (por sus cajas) ni en los sitios ya pedidos para otras crias.
func cabe_cria(p: Vector2, data: EnemyData, holgura: float = 4.0) -> bool:
	if not _tm._en_arena(p):
		return false
	var caja: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
	caja.position += p
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso != null and (piso.get("actores") != null):
		for esquina in [caja.position, Vector2(caja.end.x, caja.position.y), Vector2(caja.position.x, caja.end.y), caja.end]:
			if not piso.actores._pisable_px(esquina):
				return false
		if not Mod._TChoqueMapa.libre(piso, caja):
			return false
	for grupo in [_pantalla._enemies, _pantalla._aliados]:
		for c in grupo:
			var otro: Node2D = _tm.cuerpo_de(c)
			if (c as Combatant).is_alive() and otro != null:
				var co: Rect2 = Cuerpos.caja_de(otro)
				co.position += _tm.pos_de(c) - otro.global_position
				if Cuerpos.hueco_entre(caja, co) < holgura:
					return false
	var ahora: int = _pantalla.reloj_ms
	for sc in _sitios_cria:
		if ahora - int(sc[1]) <= 4000 and (sc[0] as Vector2).distance_to(p) < SEPARA_CRIA:
			return false
	return true


# EL SITIO DE UNA CRIA DEL REY (09/10, el 16 del playtest 08/10; lo eligio el: "detras de los jugadores, para
# acorralarlos"): DETRAS del de los tuyos mas cercano al Rey, a 40-70 px del borde de su cuerpo en la linea Rey -> el,
# abriendose en abanico a los lados; si no cabe, alrededor de el; y si tampoco, junto al BORDE del Rey (nunca dentro).
const ACORRALA_MIN := 40.0
const ACORRALA_MAX := 70.0

func sitio_cria_acorrala(rey: Combatant, data: EnemyData) -> Vector2:
	var pr: Vector2 = _tm.pies_de(rey)
	var mejor: Combatant = null
	for al in _pantalla._aliados:
		if al.is_alive() and _tm.cuerpo_de(al) != null and (mejor == null or _tm.pies_de(al).distance_to(pr) < _tm.pies_de(mejor).distance_to(pr)):
			mejor = al
	if mejor != null:
		var caja: Rect2 = _tm.bulto_de(mejor)
		var dir: Vector2 = _tm.pies_de(mejor) - pr
		if dir.length_squared() < 0.01:
			dir = Vector2.DOWN
		dir = dir.normalized()
		var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
		for giros in [[0.0, 0.4, -0.4, 0.8, -0.8], [1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.5, -2.5, PI]]:
			for lejos in [(ACORRALA_MIN + ACORRALA_MAX) * 0.5, ACORRALA_MIN, ACORRALA_MAX]:
				for giro in giros:
					var p: Vector2 = _a_hueco(caja, cc, dir.rotated(float(giro)), float(lejos))
					if cabe_cria(p, data):
						return p
	var hacia: Vector2 = (_tm.pies_de(mejor) - pr) if mejor != null else Vector2.DOWN
	return sitio_cria_lanzada(_tm.bulto_de(rey), data, hacia)


# EL SITIO DE UNA CRIA DEL BROTADO: a 50-80 px del BORDE de su cuerpo ('caja', en el mundo), hacia 'dir' (abriendose en
# abanico si no cabe) y, si no hay nada, mas lejos. 'lado' (+1/-1) = a que lado: las dos salen a lados opuestos.
const CRIA_LEJOS_MIN := 50.0
const CRIA_LEJOS_MAX := 80.0

func sitio_cria_lanzada(caja: Rect2, data: EnemyData, dir: Vector2) -> Vector2:
	var c: Vector2 = caja.get_center()
	var d0: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	for lejos in [CRIA_LEJOS_MIN + 10.0, CRIA_LEJOS_MAX, CRIA_LEJOS_MIN, CRIA_LEJOS_MAX + 30.0]:
		for giro in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4]:
			var cc: Rect2 = data.cuerpo_en() if data != null and data.tiene_cuerpo() else Rect2(-12, -8, 24, 16)
			var p: Vector2 = _a_hueco(caja, cc, d0.rotated(float(giro)), float(lejos))
			if cabe_cria(p, data):
				return p
	return c + d0 * (maxf(caja.size.x, caja.size.y) * 0.5 + CRIA_LEJOS_MIN)


# EL SITIO A 'lejos' PX DEL BORDE de 'caja' (en el mundo) hacia 'd', para una cria cuya caja respecto a su nodo es 'cc'.
# Medido COMO LO MIDE EL JUEGO, de rectangulo a rectangulo (Cuerpos.hueco_entre: el mayor de los huecos por ejes), no con
# una elipse: en diagonal la elipse se quedaba corta y "a 50 px" salian 35 (09/10, prueba_pasivas_mut). Se arranca de la
# elipse y se corrige hasta clavarlo.
func _a_hueco(caja: Rect2, cc: Rect2, d: Vector2, lejos: float) -> Vector2:
	var a: float = caja.size.x * 0.5
	var b: float = caja.size.y * 0.5
	var borde: float = sqrt(a * d.x * a * d.x + b * d.y * b * d.y)
	var su: float = sqrt(cc.size.x * 0.5 * d.x * cc.size.x * 0.5 * d.x + cc.size.y * 0.5 * d.y * cc.size.y * 0.5 * d.y)
	var p: Vector2 = caja.get_center() + d * (borde + lejos + su) - cc.get_center()
	# Andando por 'd', el hueco por ejes crece al ritmo del eje que manda: max(|dx|, |dy|) por px.
	var paso: float = maxf(maxf(absf(d.x), absf(d.y)), 0.1)
	for _i in 4:
		var h: float = Cuerpos.hueco_entre(Rect2(cc.position + p, cc.size), caja)
		if absf(h - lejos) < 0.5:
			break
		p += d * (lejos - h) / paso
	return p


# Game le acaba de poner cuerpo (el suyo, o el espejo que llego por red): charco quieto hasta la gota.
func cria_con_cuerpo(slot: int) -> void:
	if slot < 0 or slot >= _pantalla._enemies.size():
		return
	var c: Combatant = _pantalla._enemies[slot]
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return
	# LANZADA (ver lanzar_cria): sale volando en arco hasta su sitio y se levanta justo al caer.
	var vuela: bool = _vuelo_cria.has(slot)
	var con_gota: bool = false
	if vuela:
		var hasta: Vector2 = _vuelo_cria[slot][0]
		con_gota = bool(_vuelo_cria[slot][1])
		var col_bola: Color = _vuelo_cria[slot][2]
		var de_grieta: bool = (_vuelo_cria[slot] as Array).size() > 3 and bool(_vuelo_cria[slot][3])
		_vuelo_cria.erase(slot)
		_tm._pos[c] = cuerpo.global_position
		# LA DEL REY ESPERA A QUE LA ESCUPA (09/10, su prueba de la 16: "estaban dentro del Rey y de repente aparecieron
		# detras mio, como un teletransporte"). Salia volando al nacer, antes del gesto del Rey, y el tiron de crear su
		# cuerpo se comia el vuelo. Ahora espera ESCONDIDA dentro de el y sale con su CRIA_LANZADA (_on_dibujo_mapa),
		# volando lo que tarda ese efecto en caer. Lo que vuela es una BOLA DE BABA (SlimeAire.Modo.CRIA), no ella. El
		# desliz CRIA viaja al espejo, que hace lo mismo (anotar_desliz, _tick_deslices).
		if de_grieta:
			_tm.deslices.pedir_desliz(c, hasta, Mod.Desliz.CRIA, 2, T_SALTO_GRIETA, ALTO_GRIETA, false)
		else:
			_tm.deslices.pedir_desliz(c, hasta, Mod.Desliz.CRIA, 1 if con_gota else 0, T_VUELO_CRIA, ALTO_VUELO_CRIA, false)
		_esconder_cria(cuerpo, true)
		# La del brotado, de su color (aqui: el espejo no lo sabe y la pinta del de la cria, que es casi el mismo).
		if not con_gota and col_bola.a > 0.0:
			for d in _deslices:
				if d["c"] == c and bool(d.get("cria", false)):
					d["col"] = col_bola
	var rey_hacia := Vector2.DOWN
	for al in _pantalla._aliados:
		if al.is_alive() and _tm.cuerpo_de(al) != null:
			rey_hacia = _tm.pos_de(al) - cuerpo.global_position
			break
	_tm.gestos._animar(cuerpo, rey_hacia, false)
	if _tm.gestos._poner_anim_bicho(cuerpo, "nacer", -1.0, false) < 0.0:
		return
	(cuerpo.get("_sprite") as AnimatedSprite2D).pause()
	(cuerpo.get("_sprite") as AnimatedSprite2D).frame = 0
	cuerpo.set_meta("gesto_pelea", true)
	_tm.caidos._gestos_bicho[cuerpo] = {"t": 0.0, "dur": INF, "encaje": false, "cola": PackedStringArray(),
		"sostener": false}
	# La lanzada nace al caer (T_NACER_MAX - lo que vuela); la del Brote, cuando le cae la gota del Rey.
	_tm.caidos._por_nacer[c] = maxf(T_NACER_MAX - T_VUELO_CRIA - 0.05, 0.0) if vuela and not con_gota else 0.0


func _nacer_cria(c: Combatant) -> void:
	_tm.caidos._por_nacer.erase(c)
	var cu: Node2D = _tm.cuerpo_de(c)
	if cu != null and not cu.visible and not _aparece_cria.has(cu):
		var volando: bool = false
		for d in _deslices:
			volando = volando or (d["c"] == c and bool(d.get("cria", false)) and float(d["t"]) >= 0.0)
		if not volando:
			_esconder_cria(cu, false)
	_tm.gestos.gesto_bicho_en_mapa(c, &"nacer", -1.0)


# ¿Es una cria que aun no se ha formado en el suelo? Escondida, volando, en charco esperando o levantandose ('nacer').
# Lo pregunta su barra de vida (combat_figuras_mapa.seguir), que no sale hasta que esta formada.
func cria_sin_formar(cuerpo: Node2D) -> bool:
	if cuerpo == null or not cuerpo.has_meta("cria_brote"):
		return false
	if not cuerpo.visible:
		return true
	for c in _cria_red.keys():
		if _tm.cuerpo_de(c) == cuerpo:
			return true
	for c in _tm.caidos._por_nacer.keys():
		if _tm.cuerpo_de(c) == cuerpo:
			return true
	for d in _deslices:
		if bool(d.get("cria", false)) and _tm.cuerpo_de(d["c"]) == cuerpo:
			return true
	var sp = cuerpo.get("_sprite")
	# Levantandose: su gesto 'nacer' aun no ha acabado (el reloj del gesto, no el sprite, que puede seguir sonando).
	return _tm.caidos._gestos_bicho.has(cuerpo) and sp is AnimatedSprite2D \
		and String((sp as AnimatedSprite2D).animation).begins_with("nacer")


# La cria del Rey que esperaba escondida sale volando: 'vuelo' = lo que tarda en caer, en tiempo de la pelea (-1 = el
# suyo, T_VUELO_CRIA); 'desde' y 'col', de donde sale su bola y de que color (los del Rey). Si ya salio, no hace nada.
func _soltar_cria(c: Combatant, vuelo: float, desde: Vector2 = Vector2.INF, col: Color = Color(0, 0, 0, 0)) -> bool:
	for d in _deslices:
		if d["c"] == c and bool(d.get("cria", false)) and float(d["t"]) < 0.0 and float(d["tope"]) > 0.0:
			d["tope"] = 0.0
			if vuelo > 0.0:
				d["dur"] = vuelo
			if desde != Vector2.INF:
				d["desde_bola"] = desde
			if col.a > 0.0:
				d["col"] = col
			return true
	return false


# LA BOLA DE BABA que vuela en vez de la cria (su desliz 'd'): de 'desde' a sus pies de llegada, del color 'col', lo que
# dure su vuelo. La lanza _tick_deslices al arrancar el vuelo, en todas las pantallas.
func _bola_cria(c: Combatant, d: Dictionary, desde: Vector2, col: Color) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _tm.cuerpo_de(c) == null:
		return
	var caja: Rect2 = _tm.bulto_de(c)
	caja.position += Vector2(d["hasta"]) - _tm.pos_de(c)
	var dur: float = float(d.get("dur", T_VUELO_CRIA))
	SlimeAire.sobre_cuerpo(arena, SlimeAire.Modo.CRIA, desde, caja, col, int(Vector2(d["hasta"]).x * 13.0) | 1,
		dur if dur > 0.0 else T_VUELO_CRIA, _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)


# AL CAER sale de su gel: se enseña transparente y se hace opaca mientras el gel crece y se va (SlimeAire.T_CRECE).
var _aparece_cria: Dictionary = {}   # cuerpo -> segundos

func _cria_cae(c: Combatant) -> void:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return
	if not cuerpo.visible:
		_esconder_cria(cuerpo, false)
		cuerpo.modulate.a = 0.0
		_aparece_cria[cuerpo] = 0.0


# EN EL ESPEJO, LA CRIA QUE AUN NO TIENE SU VUELO (13/10, C3 del playtest 11/10): el alta llega al momento y su
# cuerpo enseguida (lo crea el dueño del piso), pero el vuelo va en el paquete de la accion, que sale al cerrarla. Hasta
# entonces va escondida; si el vuelo no llegara nunca, sale igual a los T_CRIA_RED.
const T_CRIA_RED := 4.0
var _cria_red: Dictionary = {}   # Combatant -> segundos esperando su vuelo

func cria_por_llegar(c: Combatant) -> void:
	_cria_red[c] = 0.0
	# YA, no en el proximo _tick_cria_red (etapa 3): con la sala ejecutando, su cuerpo y este aviso llegan casi a la vez,
	# y en ese fotograma la cria se veia formada antes de su vuelo (prueba_town_crias_red).
	var cu: Node2D = _tm.cuerpo_de(c)
	if cu != null:
		_esconder_cria(cu, true)


func _tick_cria_red(delta: float) -> void:
	for c in _cria_red.keys():
		_cria_red[c] = float(_cria_red[c]) + delta
		var tiene: bool = false
		for d in _deslices:
			tiene = tiene or (d["c"] == c and bool(d.get("cria", false)))
		var cu: Node2D = _tm.cuerpo_de(c)
		if tiene or not c.is_alive() or float(_cria_red[c]) >= T_CRIA_RED:
			_cria_red.erase(c)
			if not tiene and cu != null:
				_esconder_cria(cu, false)
			continue
		if cu != null:
			_esconder_cria(cu, true)

func _esconder_cria(cuerpo: Node2D, si: bool) -> void:
	cuerpo.visible = not si
	if si:
		cuerpo.set_meta(Mod.OCULTA_PELEA, true)
		_tm._crias_ocultas[cuerpo] = true
	else:
		cuerpo.remove_meta(Mod.OCULTA_PELEA)
		_tm._crias_ocultas.erase(cuerpo)


func _tick_crias(delta: float) -> void:
	_tick_cria_red(delta)
	var ritmo: float = _pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0
	for cu in _aparece_cria.keys():
		if not is_instance_valid(cu):
			_aparece_cria.erase(cu)
			continue
		_aparece_cria[cu] = float(_aparece_cria[cu]) + delta
		var k: float = clampf(float(_aparece_cria[cu]) * maxf(ritmo, 0.05) / SlimeAire.T_CRECE, 0.0, 1.0)
		(cu as Node2D).modulate.a = k
		if k >= 1.0:
			_aparece_cria.erase(cu)
	for c in _tm.caidos._por_nacer.keys():
		_tm.caidos._por_nacer[c] = float(_tm.caidos._por_nacer[c]) + delta
		# Si el escupitajo no llega, sale igual a tiempo de caer cuando toca nacer.
		if float(_tm.caidos._por_nacer[c]) >= T_NACER_MAX - T_VUELO_CRIA:
			_soltar_cria(c, -1.0)
		if float(_tm.caidos._por_nacer[c]) >= T_NACER_MAX or not c.is_alive():
			_nacer_cria(c)

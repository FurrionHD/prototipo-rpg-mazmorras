# ============================================================
# LO QUE SE QUEDA EN EL SUELO: charcos, nubes, burbujas, piezas, estrellas y rayos
# (tema de combat_tactico.gd: combat.turno_mapa.charcos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------
#  LA CARGA QUE PERSIGUE (29/09, el Ensarte de la segadora)
# ------------------------------------------------------------
# Una linea fina con la huella fija solo le daria a quien estuviera cargando tambien (lo vio el usuario), asi que
# esta marca a UNA PRESA y sale hacia donde este al soltar. La presa nunca es el de mas aggro si hay otro ("que
# evite siempre el que mas agro genere": va a por los blandos). La marca es un circulo rojo a sus pies que la
# sigue; viaja como la huella de su carga.
var _presas_carga: Dictionary = {}   # Combatant (quien carga) -> Combatant (su presa)
const CLASE_SAVIA := 3      # un CHARCO que se queda (ver poner_charco): su 'nucleo' es lo que le queda (1 = recien)
const CLASE_RASTRO := 5     # (06/10) un RASTRO que se queda: la linea recorrida (el Placaje del slime brotado)
# (06/10, el miasma y el pestilente) MAS CHARCOS A LA VEZ por enemigo: los HUECOS de AbilityData.charco_hueco (la
# nube del Escupitajo y la del Exhalar), la nube que deja al REVENTAR al morir y sus BURBUJAS flotantes (hasta 4).
const CLASE_HUECO_1 := 6
const CLASE_BURBUJA := 9    # 9..12
const BURBUJAS_MAX := 4
# (06/10, los mutantes del slime abisal) LAS ESTRELLAS que deja al moverse (hasta 6 por enemigo): charcos de estilo 8 que
# no se pisan (ver poner_estrella).
const CLASE_ESTRELLA := 13  # 13..18
const ESTRELLAS_MAX := 6
# (13/12) LAS ZONAS DEL JUGADOR, cada una en su hueco: 19..42 (zonas_jugador.gd)
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")
const CLASES_HUELLA := 43
var siguiente_zona: Dictionary = {}   # Combatant -> el hueco por el que va

static func es_clase_charco(clase: int) -> bool:
	return clase == CLASE_SAVIA or clase == CLASE_RASTRO or (clase >= CLASE_HUECO_1 and clase < CLASES_HUELLA)


# La clave de un charco (asi se guarda, viaja y se pinta): "savia_<cod>" y "rastro_<cod>" como siempre, y los nuevos
# por su clase.
static func clave_charco(clase: int, cod: int) -> String:
	if clase == CLASE_SAVIA:
		return "savia_%d" % cod
	if clase == CLASE_RASTRO:
		return "rastro_%d" % cod
	return "charco%d_%d" % [clase, cod]


# 'clase' = forzar el hueco (la nube de cuando revienta al morir: CLASE_MUERTE). -1 = el de la habilidad.
func poner_charco(e: Combatant, ab: AbilityData, f, clase: int = -1, turnos: int = -1) -> void:
	if _pantalla._espejo or ab == null or ab.charco_turnos <= 0 or f == null:
		return
	# COMO SE VE (la savia, la telaraña, la baba) va en la 'apertura' de una copia de la huella: el circulo y la linea no
	# la usan, y asi viaja con ella a los espejos sin tocar el paquete.
	var fc
	if ab.rastro and f.tipo == CombatFormas.Tipo.LINEA:
		# EL RASTRO: la linea que ha recorrido (de donde salio a donde llega).
		fc = CombatFormas.linea(f.origen, f.dir, f.largo, f.ancho)
		if clase < 0:
			clase = CLASE_RASTRO
	else:
		fc = CombatFormas.circulo(f.centro, ab.charco_radio if ab.charco_radio > 0.0 else f.radio)
		fc.dir = f.dir
	if clase < 0:
		clase = CLASE_SAVIA if ab.charco_hueco <= 0 else CLASE_HUECO_1 + mini(ab.charco_hueco, 2) - 1
	fc.apertura = float(ab.charco_estilo)
	var clave: String = clave_charco(clase, _tm.huellas_red._cod(e))
	var n_turnos: int = ab.charco_turnos if turnos <= 0 else turnos
	_tm._charcos[clave] = {"dueno": e, "f": fc, "turnos": n_turnos, "max": n_turnos, "ab": ab, "clase": clase}
	_tm.huellas_red._anotar_huella_red(e, clase, fc, 1.0)
	_tm.charcos_vista._charco_visible(clave, fc, 1.0, e)


# LA NUBE DE HUMO DEL JUGADOR (24/11, Humo espeso del arbol de Desaparecer): se queda donde estaba quien la uso, con el
# radio de su huella, ab.nube_turnos turnos SUYOS. Va con los charcos (se ve, viaja a los espejos y se seca igual) pero
# marcada "jugador": a los tuyos no les hace nada (ver _pisar_si) y al ENEMIGO que empieza su turno dentro le mete
# ab.nube_estado (ver charcos_turno_enemigo). Se pinta como la nube de ceniza (estilo 7): humo gris.
func poner_nube_jugador(p: Combatant, ab: AbilityData) -> void:
	if _pantalla._espejo or p == null or ab == null or ab.nube_turnos <= 0:
		return
	var fc = CombatFormas.circulo(_tm.pies_de(p), ab.forma_radio)
	fc.apertura = 7.0
	var clave: String = clave_charco(CLASE_SAVIA, _tm.huellas_red._cod(p))
	_tm._charcos[clave] = {"dueno": p, "f": fc, "turnos": ab.nube_turnos, "max": ab.nube_turnos, "ab": ab,
		"clase": CLASE_SAVIA, "jugador": true}
	_tm.huellas_red._anotar_huella_red(p, CLASE_SAVIA, fc, 1.0)
	_tm.charcos_vista._charco_visible(clave, fc, 1.0, p)


# (02/12) LAS ZONAS DEL MARTILLO (CombatArmasGrandes.tras_golpes): donde cayo su huella, como la nube del jugador (se ve, viaja
# a los espejos y se seca en los turnos de su dueño). "replica" (Golpe sismico, Temblor): al empezar el siguiente turno de su
# dueño, a los que sigan dentro, ab.replica del golpe, y se va (zonas_grandes_dueno). "temblor" (Temblor que sigue): el enemigo
# que empieza su turno dentro se lleva ab.temblor_sigue del golpe y el Lento otra vez (charcos_turno_enemigo).
# "lluvia" (el arco): el suelo de flechas. Su dibujo, ArbolAire.zona (estilos 12 a 14 de charcos_vista).
func poner_zona_grande(p: Combatant, ab: AbilityData, f, tipo: String, turnos: int) -> void:
	if _pantalla._espejo or p == null or ab == null or f == null or turnos <= 0:
		return
	var fc = CombatFormas.circulo(f.centro, f.radio)
	fc.apertura = {"replica": 12.0, "temblor": 13.0}.get(tipo, 14.0)
	var clave: String = clave_charco(CLASE_SAVIA, _tm.huellas_red._cod(p)) + "_" + tipo
	_quitar_pieza(clave)   # (13/12) la que hubiera de las mismas, fuera: la nueva, en su sitio
	var clase: int = _TZonas.clase(_tm, p)
	_tm._charcos[clave] = {"dueno": p, "f": fc, "turnos": turnos, "max": turnos, "ab": ab, "clase": clase,
		"jugador": true, "grande": tipo}
	_tm.huellas_red._anotar_huella_red(p, clase, fc, 1.0)
	_tm.charcos_vista._charco_visible(clave, fc, 1.0, p)


# La REPLICA de 'p': al empezar su turno, a los que sigan dentro. Devuelve lo que decir.
func zonas_grandes_dueno(p: Combatant) -> Array:
	var out: Array = []
	if _pantalla._espejo or p == null:
		return out
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if ch.is_empty() or ch["dueno"] != p or String(ch.get("grande", "")) != "replica":
			continue
		var ab: AbilityData = ch["ab"]
		for e in _pantalla._vivos():
			if (ch["f"]).toca(_tm.bulto_de(e)):
				out.append(_pantalla.habilidades.grandes.golpe_de_zona(p, ab, e, ab.replica, "réplica"))
		_tm._charcos.erase(clave)
		_tm.huellas_red._anotar_huella_red(p, int(ch["clase"]), null, 0.0)
		_tm.charcos_vista._secar_charco_vis(clave)
	return out


# LO VEN VENIR (Tajo del verdugo): a quien pilla la huella de la carga que tiene guardada 'c'.
func reparto_de_carga(c: Combatant) -> Array:
	var d: Array = _tm.caidos._cargas.get(c, [])
	if d.size() < 2 or d[0] == null:
		return []
	return _tm.formas_golpe._reparto_en(d[0], c, _tm.formas_golpe.forma_de(d[0], c, d[1]), true)


# LAS BURBUJAS FLOTANTES (06/10, idea del jefe para el slime pestilente, ver AbilityData.burbujas_max): entre min y max
# burbujas a sitios al azar alrededor de sus pies (sin pasar paredes ni salirse de la arena), cada una con sus turnos
# al azar. Son charcos de estilo BURBUJA (6): viajan y se pintan igual; las revienta _pisar_si o el secarse.
func poner_burbujas(e: Combatant, ab: AbilityData) -> int:
	if _pantalla._espejo or ab == null or ab.burbujas_max <= 0:
		return 0
	var desde: Vector2 = _tm.pies_de(e)
	var n: int = mini(randi_range(ab.burbujas_min, ab.burbujas_max), BURBUJAS_MAX)
	var puestas: Array = []
	for i in n:
		var p: Vector2 = desde
		for _intento in 12:
			var dir := Vector2.RIGHT.rotated(randf() * TAU)
			var dist: float = _tm.disparos._largo_hasta_pared(desde, dir, randf_range(ab.burbuja_cerca, ab.burbuja_lejos))
			p = desde + dir * dist
			# Que no se monten unas encima de otras y que caigan dentro de la arena.
			var lejos_de_otras: bool = true
			for q in puestas:
				if (q as Vector2).distance_to(p) < ab.burbuja_radio * 1.6:
					lejos_de_otras = false
			if dist >= ab.burbuja_cerca * 0.6 and lejos_de_otras and _tm._en_arena(p):
				break
		puestas.append(p)
		var f := CombatFormas.circulo(p, ab.burbuja_radio)
		# (de donde sale volando: sus pies; asi cada maquina la ve salir de el)
		f.origen = desde
		_poner_burbuja(e, ab, f, CLASE_BURBUJA + i, randi_range(ab.burbuja_turnos_min, ab.burbuja_turnos_max))
	return puestas.size()


func _poner_burbuja(e: Combatant, ab: AbilityData, f, clase: int, turnos: int) -> void:
	f.apertura = 6.0   # (su estilo: la BURBUJA, ver _charco_visible)
	var clave: String = clave_charco(clase, _tm.huellas_red._cod(e))
	_tm._charcos[clave] = {"dueno": e, "f": f, "turnos": turnos, "max": turnos, "ab": ab, "clase": clase, "burbuja": true}
	_tm.huellas_red._anotar_huella_red(e, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, e)


# LAS PIEZAS QUE SE QUEDAN (07/10, el Rey destronado, ver AbilityData.pieza): 'piezas' charquitos al azar dentro de la
# huella con la que pego (sin montarse ni salirse de la arena). PEDAZOS de la Escision (clases de burbuja, 9..12) o
# ESQUIRLAS de su corona clavadas (clases de estrella, 13..18: el destronado no tiene ni burbujas ni estrellas).
const PIEZA_ESTILO := {AbilityData.Pieza.PEDAZO: 10, AbilityData.Pieza.ESQUIRLA: 9}   # (ReyAire.pieza)

func poner_piezas(e: Combatant, ab: AbilityData, f) -> int:
	if _pantalla._espejo or ab == null or ab.piezas <= 0 or f == null:
		return 0
	var base: int = CLASE_BURBUJA if ab.pieza == AbilityData.Pieza.PEDAZO else CLASE_ESTRELLA
	var tope: int = BURBUJAS_MAX if ab.pieza == AbilityData.Pieza.PEDAZO else ESTRELLAS_MAX
	var r: float = ab.charco_radio if ab.charco_radio > 0.0 else 14.0
	var puestas: Array = []
	for i in mini(ab.piezas, tope):
		var p: Vector2 = Vector2.INF
		for _intento in 16:
			var q: Vector2 = _punto_en_forma(f)
			var libre: bool = _tm._en_arena(q)
			for o in puestas:
				if (o as Vector2).distance_to(q) < r * 1.7:
					libre = false
			if libre:
				p = q
				break
		if p == Vector2.INF:
			continue
		puestas.append(p)
		var fc := CombatFormas.circulo(p, r)
		fc.origen = _tm.pies_de(e)   # (de donde sale volando la esquirla: el; viaja con la huella)
		fc.apertura = float(PIEZA_ESTILO.get(ab.pieza, 10))
		var clase: int = base + i
		var clave: String = clave_charco(clase, _tm.huellas_red._cod(e))
		_tm._charcos[clave] = {"dueno": e, "f": fc, "turnos": ab.pieza_turnos, "max": ab.pieza_turnos, "ab": ab,
			"clase": clase, "pieza": ab.pieza}
		_tm.huellas_red._anotar_huella_red(e, clase, fc, 1.0)
		_tm.charcos_vista._charco_visible(clave, fc, 1.0, e)
	return puestas.size()


# Un punto al azar dentro de una forma (el circulo, el abanico o la linea con la que pego).
func _punto_en_forma(f) -> Vector2:
	match f.tipo:
		CombatFormas.Tipo.CONO:
			var a: float = deg_to_rad(randf_range(-f.apertura, f.apertura) * 0.5)
			return f.origen + f.dir.rotated(a) * f.radio * sqrt(randf_range(0.15, 1.0))
		CombatFormas.Tipo.LINEA:
			return f.origen + f.dir * f.largo * randf() + f.dir.orthogonal() * randf_range(-0.5, 0.5) * f.ancho
		_:
			return f.centro + Vector2.RIGHT.rotated(randf() * TAU) * f.radio * sqrt(randf())


# Quita una pieza del suelo (la has aplastado, o se le ha vuelto a juntar).
func _quitar_pieza(clave: String) -> void:
	var ch: Dictionary = _tm._charcos.get(clave, {})
	if ch.is_empty():
		return
	_tm._charcos.erase(clave)
	_tm.huellas_red._anotar_huella_red(ch["dueno"], int(ch["clase"]), null, 0.0)
	_tm.charcos_vista._secar_charco_vis(clave)


# UNA BURBUJA REVIENTA: encima del que la atraviesa ('a', solo a el) o sola al secarse (a todos los tuyos que pille su
# circulo de burbuja_estalla). burbuja_dano de su ataque y sus estados (con la resistencia de cada uno).
func _reventar_burbuja(clave: String, a: Combatant = null) -> void:
	var ch: Dictionary = _tm._charcos.get(clave, {})
	if ch.is_empty():
		return
	_tm._charcos.erase(clave)
	var dueno: Combatant = ch["dueno"]
	var ab: AbilityData = ch["ab"]
	var f = ch["f"]
	_tm.huellas_red._anotar_huella_red(dueno, int(ch["clase"]), null, 0.0)
	# Se ve reventar (la burbuja sabe hacerlo al secarse) y, sola, con su salpicon en el circulo.
	_tm.charcos_vista._secar_charco_vis(clave)
	var victimas: Array = []
	if a != null:
		victimas.append(a)
	else:
		for al in _pantalla._aliados:
			if (al as Combatant).is_alive() and _tm.pies_de(al).distance_to(f.centro) <= ab.burbuja_estalla + _tm.radio_pisa(al) * 0.5:
				victimas.append(al)
	var nombres: Array = []
	for v in victimas:
		var c: Combatant = v
		var dano: float = dueno.atk() * ab.burbuja_dano
		# MAGICA (08/10): contra su defensa magica, sin esquiva (revienta encima), y entrena la Voluntad.
		if ab.es_magico:
			var def_m: bool = _pantalla.enemigos.golpes_extra.defiende_de(c, dueno)
			var r_m: Dictionary = StatsMath.resolve_magico_enemigo(dueno, c, false, def_m)
			# Pararla defendiendo entrena la Voluntad (17/11), como en las habilidades magicas.
			if def_m and bool(_pantalla._defendiendo.get(c, false)):
				Game.excelia.ganar_voluntad_bloqueo_magico(_pantalla._reto(dueno, Game.estados_mapa.pj_de_combatant(c)), c, 1.0,
					Game.estados_mapa.pj_de_combatant(c))
			dano = float(r_m["damage"]) * ab.burbuja_dano
			Game.excelia.ganar_voluntad_golpe_magico(_pantalla._reto(dueno, Game.estados_mapa.pj_de_combatant(c)),
				float(r_m["dmg_sin_mitigar"]) * ab.burbuja_dano, float(c.max_hp), Game.estados_mapa.pj_de_combatant(c))
		c.take_damage(dano)
		var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(dueno, ab, c, 1.0, "objetivo")
		nombres.append("%s (%d%s)" % [c.nombre, roundi(dano), (": " + ", ".join(puestos)) if not puestos.is_empty() else ""])
	if nombres.is_empty():
		_pantalla._set_log("🫧 Una burbuja de %s revienta sin pillar a nadie." % _pantalla._etq(dueno))
	else:
		_pantalla._set_log("🫧 Una burbuja de %s revienta%s: %s." % [_pantalla._etq(dueno),
			" encima de " + a.nombre if a != null else "", ", ".join(nombres)])
	_pantalla._update_hp()
const R_ESTRELLA := 6.0

func poner_estrella(e: Combatant, p: Vector2) -> void:
	if _pantalla._espejo or e == null:
		return
	var orden: Array = _tm.charcos_vista._orden_estrellas.get(e, [])
	var tope: int = clampi(e.estrellas_max, 1, ESTRELLAS_MAX)
	var clase: int = -1
	if orden.size() >= tope:
		clase = int(orden[0])
		_quitar_estrella(e, clase)
		orden = _tm.charcos_vista._orden_estrellas.get(e, [])
	else:
		for k in ESTRELLAS_MAX:
			if not orden.has(CLASE_ESTRELLA + k):
				clase = CLASE_ESTRELLA + k
				break
	if clase < 0:
		return
	orden.append(clase)
	_tm.charcos_vista._orden_estrellas[e] = orden
	var f := CombatFormas.circulo(p, R_ESTRELLA)
	f.apertura = 8.0   # (su estilo: la ESTRELLA, ver _charco_visible)
	var clave: String = clave_charco(clase, _tm.huellas_red._cod(e))
	_tm._charcos[clave] = {"dueno": e, "f": f, "turnos": 1, "max": 1, "ab": null, "clase": clase, "estrella": true}
	_tm.huellas_red._anotar_huella_red(e, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, e)


func _quitar_estrella(e: Combatant, clase: int) -> void:
	var clave: String = clave_charco(clase, _tm.huellas_red._cod(e))
	_tm._charcos.erase(clave)
	_tm.huellas_red._anotar_huella_red(e, clase, null, 0.0)
	_tm.charcos_vista._secar_charco_vis(clave)
	var orden: Array = _tm.charcos_vista._orden_estrellas.get(e, [])
	orden.erase(clase)
	_tm.charcos_vista._orden_estrellas[e] = orden


# Sus estrellas (los puntos del suelo), de la mas vieja a la mas nueva.
func estrellas_de(e: Combatant) -> Array:
	var out: Array = []
	for clase in _tm.charcos_vista._orden_estrellas.get(e, []):
		var ch: Dictionary = _tm._charcos.get(clave_charco(int(clase), _tm.huellas_red._cod(e)), {})
		if not ch.is_empty():
			out.append((ch["f"] as CombatFormas.Forma).centro)
	return out


# LA LLUVIA DE ESTRELLAS (AbilityData.estrellas_fugaces): las fugaces caen en sus puntos del circulo que solto
# (ultima_forma_enemigo; los puntos salen de la forma, como los dibuja AbisalAire) y a cada uno de los tuyos le pega cada
# una que le caiga cerca. [{c, escala, golpes}], el que mas se lleva el primero.
func reparto_lluvia(e: Combatant, ab: AbilityData) -> Array:
	var f = _tm.tirones.ultima_forma_enemigo
	if f == null:
		return []
	f.tramos = ab.estrellas_fugaces   # (cuantas: el dibujo y el reparto las sacan de aqui)
	var pts: Array = AbisalAire.puntos_lluvia(f, ab.estrellas_fugaces)
	var out: Array = []
	for al in _pantalla._aliados_vivos():
		var caja: Rect2 = _tm.bulto_de(al)
		var n: int = 0
		for p in pts:
			var q := Vector2(clampf(p.x, caja.position.x, caja.end.x), clampf(p.y, caja.position.y, caja.end.y))
			if q.distance_to(p) <= ab.fugaz_radio:
				n += 1
		if n > 0:
			out.append({"c": al, "escala": 1.0, "golpes": n})
	out.sort_custom(func(a, b): return int(a["golpes"]) > int(b["golpes"]))
	return out


# ¿Toca el rayo de 'a' a 'b' (de 'ancho') el cuerpo de 'c'? (la misma regla que las huellas: su cuerpo tal como se ve)
func _rayo_toca(c: Combatant, a: Vector2, b: Vector2, ancho: float) -> bool:
	if a.distance_to(b) < 0.5:
		return false
	return CombatFormas.linea(a, (b - a).normalized(), a.distance_to(b), ancho).toca(_tm.bulto_de(c))


# Los rayos de la CONSTELACION: de cada estrella a la siguiente (de la mas vieja a la mas nueva) y de la ultima a sus pies.
# [] si no tiene estrellas bastantes.
func rayos_constelacion(e: Combatant, ab: AbilityData) -> Array:
	var pts: Array = estrellas_de(e)
	if pts.size() < maxi(2, ab.min_estrellas):
		return []
	pts.append(_tm.pies_de(e))
	var out: Array = []
	for i in pts.size() - 1:
		out.append([pts[i], pts[i + 1]])
	return out


# ¿Le sirve la Constelacion ahora? (tiene estrellas y algun rayo cruza a alguno de los tuyos)
func constelacion_pilla(e: Combatant, ab: AbilityData) -> bool:
	for r in rayos_constelacion(e, ab):
		for al in _pantalla._aliados_vivos():
			if _rayo_toca(al, r[0], r[1], ab.rayo_ancho):
				return true
	return false


# EL REPARTO DE LOS RAYOS (la Constelacion y la Mirada estelar), con su dibujo (un AbisalAire por rayo, en todas las
# maquinas). [{c, escala, golpes}], el principal el primero.
#  - CONSTELACION: a quien cruce un rayo, un golpe (aunque cruce varios).
#  - MIRADA: un rayo de el a su PRESA (la que fijo al cargar; si ya no esta, 'victima' o la mas cercana) y uno de cada
#    estrella a ella. La presa se lleva un golpe por rayo que le llega; el primero que se ponga DELANTE en el rayo
#    principal se lo come (golpe entero) y la presa no; los demas que crucen un rayo, rayo_otros de golpe por rayo.
func reparto_rayos(e: Combatant, ab: AbilityData, victima: Combatant = null) -> Array:
	var arena: ArenaCombate = _tm._arena()
	var rayos: Array = []   # [desde, hasta, es_principal]
	var presa: Combatant = null
	if ab.constelacion:
		for r in rayos_constelacion(e, ab):
			rayos.append([r[0], r[1], false])
	elif ab.mirada:
		presa = _presas_carga.get(e)
		_tm.ataque_enemigo.olvidar_carga(e)   # su marca se va con el disparo
		if presa == null or not presa.is_alive():
			presa = victima if victima != null and victima.is_alive() else null
		if presa == null:
			var mejor_d: float = INF
			for al in _pantalla._aliados_vivos():
				var d: float = _tm.pies_de(al).distance_to(_tm.pies_de(e))
				if d < mejor_d:
					mejor_d = d
					presa = al
		if presa == null:
			return []
		var meta: Vector2 = _tm.pies_de(presa)
		rayos.append([_tm.pies_de(e), meta, true])
		for p in estrellas_de(e):
			rayos.append([p, meta, false])
		_tm.ataque_enemigo._encarar(e, meta)
	var golpes: Dictionary = {}   # Combatant -> golpes enteros
	var escala: Dictionary = {}   # Combatant -> lo que se lleva de rayos ajenos
	for r in rayos:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		var hasta: Vector2 = b
		if ab.mirada and bool(r[2]):
			# EL RAYO PRINCIPAL se lo come el primero que se ponga en medio.
			var tapa: Combatant = null
			var tapa_d: float = INF
			for al in _pantalla._aliados_vivos():
				if al == presa:
					continue
				var d2: float = _tm.pies_de(al).distance_to(a)
				if d2 < a.distance_to(b) and d2 < tapa_d and _rayo_toca(al, a, b, ab.rayo_ancho):
					tapa = al
					tapa_d = d2
			var quien: Combatant = tapa if tapa != null else presa
			golpes[quien] = int(golpes.get(quien, 0)) + 1
			hasta = _tm.pies_de(quien)
		else:
			for al in _pantalla._aliados_vivos():
				if al == presa:
					continue
				if _rayo_toca(al, a, b, ab.rayo_ancho):
					if ab.constelacion:
						golpes[al] = 1
					else:
						escala[al] = float(escala.get(al, 0.0)) + ab.rayo_otros
			if presa != null:
				golpes[presa] = int(golpes.get(presa, 0)) + 1
		# EL DIBUJO del rayo (y a los espejos, como cualquier suelo).
		var f := CombatFormas.linea(a, (hasta - a).normalized(), maxf(a.distance_to(hasta), 1.0), ab.rayo_ancho)
		var tipo: int = SueloRoto.Tipo.ABISAL_MIRADA if ab.mirada else SueloRoto.Tipo.ABISAL_RAYO
		var sem: int = randi()
		if arena != null and _pantalla._fx != null:
			_pantalla._fx.suelo_fx.pedir_suelo(arena, f, tipo, sem, 0.0)
		_pantalla.espejo.impactos_red._apuntar_suelo_red(tipo, f, sem, 0.0)
	var out: Array = []
	if presa != null and golpes.has(presa):
		out.append({"c": presa, "escala": 1.0, "golpes": int(golpes[presa])})
	for c in golpes:
		if c != presa:
			out.append({"c": c, "escala": 1.0 + float(escala.get(c, 0.0)), "golpes": int(golpes[c])})
	for c in escala:
		if not golpes.has(c):
			out.append({"c": c, "escala": float(escala[c]), "golpes": 1})
	return out


# Al empezar el turno de un enemigo: SUS charcos se secan un turno (y los de los que ya cayeron, en el turno del primer
# enemigo vivo: si no, con tres en pie, la nube del que revento duraba un tercio).
func charcos_turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo:
		return
	_tm.muros.turno_de(e)   # (14/12) a sus muros les queda un turno menos
	_pantalla.magia.nodos_magia.poco.suelo.turno_enemigo(e)   # (10/12) el suelo que dejan las magias (suelo_magia.gd)
	_pantalla.magia.nodos_magia.poco.turno_enemigo(e)   # (10/12) la Grieta arcana se cierra
	_pantalla.magia.nodos_magia.venablo.turno_enemigo(e)   # (11/12) la chispa de la Lanza clavada
	_pantalla.magia.nodos_magia.estallido.turno_enemigo(e)   # (11/12) la Quemadura solar
	preload("res://scripts/ui/magia/nodos_mantos.gd").turno_enemigo(_pantalla, e)   # (11/12) el Aura de los Mantos
	_pantalla.magia.nodos_magia.filos.campo.turno_enemigo(e)   # (10/12) el campo de charcos de los Filos
	_pantalla.magia.nodos_magia.debilidad.turno_enemigo(e)   # (10/12) el campo de quebranto
	var primero_vivo: Combatant = null
	for x in _pantalla._enemies:
		if (x as Combatant).is_alive():
			primero_vivo = x
			break
	for clave in _tm._charcos.keys():
		if not _tm._charcos.has(clave):
			continue
		var ch: Dictionary = _tm._charcos[clave]
		var dueno: Combatant = ch["dueno"]
		# (24/11) LA NUBE DEL JUGADOR (Humo espeso): al enemigo que empieza su turno dentro, su estado (la Ceguera). Se
		# seca en el turno de su dueño (charcos_empezar_turno); aqui solo si su dueño ya cayo.
		# (02/12) TEMBLOR QUE SIGUE: al que empieza su turno dentro, su parte del golpe y el Lento otra vez.
		if String(ch.get("grande", "")) == "temblor" and e.is_alive() and dueno.is_alive() and (ch["f"]).toca(_tm.bulto_de(e)):
			var ab_t: AbilityData = ch["ab"]
			var dicho: String = _pantalla.habilidades.grandes.golpe_de_zona(dueno, ab_t, e, ab_t.temblor_sigue, "el suelo tiembla")
			if e.is_alive() and not e.es_inmune(StatusEffects.Id.LENTO):
				e.apply_status(StatusEffects.Id.LENTO)
			if dicho != "":
				_pantalla._set_log(dicho + " y le pesan las piernas.")
		# (03/12) SIGUE LLOVIENDO (Lluvia de flechas): al que empieza su turno dentro le cae otra flecha.
		if String(ch.get("grande", "")) == "lluvia" and (ch["ab"] as AbilityData).lluvia_turnos > 0 and e.is_alive() \
				and dueno.is_alive() and (ch["f"]).toca(_tm.bulto_de(e)):
			var ab_ll: AbilityData = ch["ab"]
			var cae: String = _pantalla.habilidades.grandes.golpe_de_zona(dueno, ab_ll, e,
				1.0 / float(maxi(1, ab_ll.num_golpes(1, 1))), "le cae otra flecha")
			_pantalla.habilidades.tiro.clavar(dueno, e)
			if cae != "":
				_pantalla._set_log(cae + ".")
		if ch.get("jugador", false):
			var ab_n: AbilityData = ch["ab"]
			if e.is_alive() and _tm.pies_de(e).distance_to(ch["f"].centro) <= float(ch["f"].radio) + _tm.radio_pisa(e) * 0.5 \
					and ab_n.nube_estado >= 0 and not e.es_inmune(ab_n.nube_estado) \
					and randf() < StatusEffects.prob_final(ab_n.nube_prob, dueno, e, ab_n.nube_estado):
				e.apply_status(ab_n.nube_estado)
				_pantalla._set_log("%s no ve nada entre el humo." % _pantalla._etq(e))
			if dueno.is_alive():
				continue
		# LAS ESTRELLAS duran la pelea; las de uno que ya cayo se apagan (eran suyas).
		if ch.get("estrella", false):
			if not dueno.is_alive():
				_quitar_estrella(dueno, int(ch["clase"]))
			continue
		if dueno != e and (dueno.is_alive() or e != primero_vivo):
			continue
		ch["turnos"] = int(ch["turnos"]) - 1
		if int(ch["turnos"]) <= 0:
			if ch.get("burbuja", false):
				_reventar_burbuja(clave)
				continue
			# (07/10) LOS PEDAZOS del destronado que nadie ha aplastado se le vuelven a juntar: le curan.
			if int(ch.get("pieza", 0)) == AbilityData.Pieza.PEDAZO and dueno.is_alive():
				_reabsorber_pedazo(clave)
				continue
			_tm._charcos.erase(clave)
			_tm.huellas_red._anotar_huella_red(dueno, int(ch["clase"]), null, 0.0)
			_tm.charcos_vista._secar_charco_vis(clave)
			continue
		var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
		_tm.huellas_red._anotar_huella_red(dueno, int(ch["clase"]), ch["f"], queda)
		_tm.charcos_vista._charco_visible(clave, ch["f"], queda, dueno)


# UN PEDAZO VUELVE A EL (07/10, el Rey destronado): se va del suelo y le cura pieza_cura de su vida (3 %), con su
# destello encima.
func _reabsorber_pedazo(clave: String) -> void:
	var ch: Dictionary = _tm._charcos.get(clave, {})
	if ch.is_empty():
		return
	var dueno: Combatant = ch["dueno"]
	var ab: AbilityData = ch["ab"]
	# Se le ve volver: se desliza hasta sus pies (y no se seca donde estaba).
	var vis = _tm.charcos_vista._charco_vis.get(clave)
	if vis != null and is_instance_valid(vis) and vis.has_method("volver_a"):
		vis.volver_a(_tm.pies_de(dueno))
		_tm.charcos_vista._charco_vis.erase(clave)
	_quitar_pieza(clave)
	var cura: float = dueno.max_hp * ab.pieza_cura
	dueno.heal(cura)
	_pantalla.efectos._fx_golpe(dueno, dueno, 0.0, false, false, Elementos.Elemento.NINGUNO,
		CombatFX.Estilo.PASIVA_DESTELLO, 0.6, true)
	_pantalla._log_extra("🫧 Un pedazo de %s se le vuelve a juntar y recupera %s de vida" % [_pantalla._etq(dueno), _pantalla._n(cura)])
	_pantalla._update_hp()


# Al empezar el turno de uno de los tuyos (en quien lleva la pelea): si empieza dentro, lo pisa.
func charcos_empezar_turno(c: Combatant) -> void:
	if _pantalla._espejo or c == null:
		return
	_tm.charcos_vista._pisado.erase(c)   # turno nuevo: cada charco se puede volver a pisar
	_tm.charcos_vista._segados.erase(c)  # y cada Zona de siega puede volver a cortarle
	_tm.charcos_vista._desde_charco[c] = _tm.pies_de(c)
	_tm.charcos_vista._pisar_si(c, _tm.pies_de(c), _tm.pies_de(c))
	# (24/11) SU NUBE DE HUMO (Humo espeso) se seca un turno en el suyo.
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if ch.is_empty() or not ch.get("jugador", false) or ch["dueno"] != c:
			continue
		ch["turnos"] = int(ch["turnos"]) - 1
		if int(ch["turnos"]) <= 0:
			_tm._charcos.erase(clave)
			_tm.huellas_red._anotar_huella_red(c, int(ch["clase"]), null, 0.0)
			_tm.charcos_vista._secar_charco_vis(clave)
		else:
			var queda: float = float(ch["turnos"]) / float(maxi(1, int(ch["max"])))
			_tm.huellas_red._anotar_huella_red(c, int(ch["clase"]), ch["f"], queda)
			_tm.charcos_vista._charco_visible(clave, ch["f"], queda, c)


# Al cerrar su accion: lo que ha andado desde el principio del turno (en linea recta), por encima de un charco.
func charcos_tras_andar(c: Combatant) -> void:
	if _pantalla._espejo or c == null or not _tm.charcos_vista._desde_charco.has(c):
		return
	_tm.charcos_vista._pisar_si(c, _tm.charcos_vista._desde_charco[c], _tm.pies_de(c))
	_zona_siega(c, _tm.charcos_vista._desde_charco[c], _tm.pies_de(c))
	_tm.charcos_vista._desde_charco[c] = _tm.pies_de(c)

func _zona_siega(c: Combatant, a: Vector2, b: Vector2) -> void:
	if not c.is_alive() or not _pantalla._aliados.has(c) or a.distance_to(b) < 2.0:
		return
	var ya: Dictionary = _tm.charcos_vista._segados.get(c, {})
	for e in _pantalla._enemies:
		var en: Combatant = e
		if en.zona_siega <= 0.0 or not en.is_alive() or ya.has(en) or _tm.cuerpo_de(en) == null or not en.puede_atacar():
			continue
		# El hueco de su cuerpo al camino, como el del alcance (borde a borde).
		var p: Vector2 = _tm.pies_de(en)
		var cerca: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
		var su_medio: float = maxf(_tm.bulto_de(en).size.x, _tm.bulto_de(en).size.y) * 0.5
		if cerca.distance_to(p) - su_medio - _tm.radio_pisa(c) * 0.5 > _tm.alcance_de(en):
			continue
		ya[en] = true
		_tm.charcos_vista._segados[c] = ya
		_pantalla.enemigos.golpes_extra.tajo_zona_siega(en, c)
		if not c.is_alive():
			return


# Los de los tuyos (vivos, sin contar a 't') que estan en la linea que SIGUE detras de 't' en la direccion del golpe de
# 'e': 'largo' px desde el borde de su cuerpo, 'ancho' de ancho. La usan los cortes de viento del Vendaval rojo.
func en_linea_detras(e: Combatant, t: Combatant, largo: float, ancho: float) -> Array:
	var out: Array = []
	if e == null or t == null or _tm.cuerpo_de(e) == null or _tm.cuerpo_de(t) == null:
		return out
	var dir: Vector2 = _tm.pies_de(t) - _tm.pies_de(e)
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	var r: Rect2 = _tm.bulto_de(t)
	var sale: float = maxf(r.size.x, r.size.y) * 0.5
	var f = CombatFormas.linea(_tm.pies_de(t) + dir * sale, dir, largo, ancho)
	var bando: Array = _pantalla._aliados if _pantalla._aliados.has(t) else _pantalla._enemies
	for o in bando:
		if o != t and (o as Combatant).is_alive() and _tm.cuerpo_de(o) != null and f.toca(_tm.bulto_de(o)):
			out.append(o)
	return out


# LA NUBE DE INFECCION (09/11, el Aventurero florecido): el enemigo que EMPIEZA SU TURNO dentro de una nube cuya habilidad
# infecta a los suyos (AbilityData.infecta_suyos) tira esa prob. de quedar INFECTADO. A los tuyos ya les llega por el
# charco de siempre (sus efectos).
func nube_infecta(c: Combatant) -> void:
	if _pantalla._espejo or c == null or not c.is_alive() or not _pantalla._enemies.has(c) or _tm.cuerpo_de(c) == null:
		return
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos[clave]
		var ab: AbilityData = ch.get("ab")
		if ab == null or ab.infecta_suyos <= 0.0 or ch.get("dueno") == c or not ch["f"].toca(_tm.bulto_de(c)):
			continue
		if _pantalla.enemigos.crias_costras.infectar(c, ab.infecta_suyos):
			_pantalla._log_extra("🦠 %s respira las esporas y se le meten dentro." % _pantalla._etq(c))
		return


# Un charco que acaba de aparecer (la nube de quien revienta al morir): lo respira ya quien este dentro, con la misma
# regla de una vez por turno y por charco. Desde donde esta: no lo cuenta como andado.
func charcos_al_nacer() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._aliados:
		if c.is_alive():
			_tm.charcos_vista._pisar_si(c, _tm.pies_de(c), _tm.pies_de(c))

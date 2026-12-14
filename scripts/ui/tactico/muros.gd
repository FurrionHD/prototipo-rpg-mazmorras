# ============================================================
#  muros.gd -- LOS MUROS DE LA PELEA (14/12/2026, el Señor del laberinto; memoria minotauro-mutante)
# ============================================================
#  Paredes que salen en mitad de una pelea y se van: la Encerrona (rompible: cada trozo es una ENTIDAD, como el Capullo
#  de ceniza), los Pasillos (no se rompen, caen a los 3 turnos), el Muro que para y las LOSAS bajas del Pisoton de piedra.
#  Cada muro es un SEGMENTO con grosor (a, b, grueso) en px del mapa.
#
#  LAS REGLAS (el jefe, 14/12):
#    - NO SE ANDA a traves de ninguno (ni de las losas): _sobre_suelo pregunta aqui, y por ahi pasan andar, tirones,
#      deslices y la IA.
#    - NADA PEGA A TRAVES de un muro ALTO, se rompa o no: ni cuerpo a cuerpo, ni flecha, ni area, ni magia. Un area pega a
#      cada enemigo SOLO SI LO VE el que la lanza (linea directa de pies a pies sin muro alto en medio). Asi en los
#      Pasillos solo se le pega desde las BOCAS, y el de dentro de la Encerrona si le pega.
#    - Las LOSAS son BAJAS: cortan el paso pero no la vista (por encima se tira y se lanza magia).
#  Un trozo que es entidad no se tapa a si mismo: el que le pega le ve aunque su propio muro este en la linea.
#  Solo los pone quien lleva la pelea; a los espejos les llegan por red (estado_red / aplicar_red).
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa

# id -> {a, b, grueso, alto, turnos, dueno, entidad, tipo}
var lista: Dictionary = {}
# COMO SE VE (muros_vista.gd): el muro de sillares (Encerrona, Pasillos), la losa baja del Pisoton y el Muro que para.
enum Tipo { LOSA, MURO, PARA, PINCHOS }   # (PINCHOS: los del nucleo del Pisoton; ni cortan el paso ni la vista)
var _siguiente: int = 1

const PASO := 3.0   # cada cuanto se mira una caja a lo largo del muro (px)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Pone un muro y devuelve su id. 'turnos' <= 0 = hasta que lo quiten (la entidad que se rompe, el dueño que cae).
# 'tipo' -1 = el de siempre segun sea alto (MURO) o no (LOSA).
func poner(a: Vector2, b: Vector2, grueso: float, alto: bool, turnos: int, dueno: Combatant,
		entidad: Combatant = null, tipo: int = -1) -> int:
	var id: int = _siguiente
	_siguiente += 1
	if tipo < 0:
		tipo = Tipo.MURO if alto else Tipo.LOSA
	lista[id] = {"a": a, "b": b, "grueso": grueso, "alto": alto, "turnos": turnos, "dueno": dueno, "entidad": entidad,
		"tipo": tipo}
	_avisar_red()
	return id


func quitar(id: int) -> void:
	if lista.erase(id):
		_avisar_red()


# Que salga YA en el siguiente paquete de huellas (sin esperar a la repeticion de medio segundo).
func _avisar_red() -> void:
	if not _pantalla._espejo:
		_tm.huellas_red._huellas_cambiadas = true
	# LA ARENA los conoce para pintar las huellas CORTADAS (ver visibles), aqui y en los jugadores.
	var arena = _tm._arena()
	if arena != null:
		arena.muros_ref = self
		arena.queue_redraw()


func hay() -> bool:
	return not lista.is_empty()


# ------------------------------------------------------------------ GEOMETRIA
static func _dist_punto_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _dist_seg_seg(p: Vector2, q: Vector2, a: Vector2, b: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(p, q, a, b) != null:
		return 0.0
	return minf(minf(_dist_punto_seg(p, a, b), _dist_punto_seg(q, a, b)),
		minf(_dist_punto_seg(a, p, q), _dist_punto_seg(b, p, q)))


static func _dist_rect_seg(r: Rect2, a: Vector2, b: Vector2) -> float:
	if r.has_point(a) or r.has_point(b):
		return 0.0
	var e: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var mejor: float = INF
	for i in 4:
		mejor = minf(mejor, _dist_seg_seg(e[i], e[(i + 1) % 4], a, b))
	return mejor


# ------------------------------------------------------------------ LO QUE PREGUNTA EL JUEGO
# ¿Esta caja (la huella de un cuerpo donde quiere estar) se mete en algun muro?
func tapa_caja(r: Rect2) -> bool:
	for id in lista:
		var m: Dictionary = lista[id]
		if int(m["tipo"]) != Tipo.PINCHOS and _dist_rect_seg(r, m["a"], m["b"]) < float(m["grueso"]) * 0.5:
			return true
	return false


# ¿Algun muro ALTO corta la linea de 'p' a 'q'? 'salvo' = las entidades cuyo propio muro no cuenta.
func corta(p: Vector2, q: Vector2, salvo: Array = []) -> bool:
	for id in lista:
		var m: Dictionary = lista[id]
		if not m["alto"] or (m["entidad"] != null and m["entidad"] in salvo):
			continue
		if _dist_seg_seg(p, q, m["a"], m["b"]) < float(m["grueso"]) * 0.5:
			return true
	return false


# ¿'a' VE a 'b'? De pies a pies, sin muro alto en medio (los suyos propios, si son trozos de muro, no tapan).
func ve(a: Combatant, b: Combatant) -> bool:
	if lista.is_empty() or a == null or b == null:
		return true
	if _tm.cuerpo_de(a) == null or _tm.cuerpo_de(b) == null:
		return true
	return not corta(_tm.pies_de(a), _tm.pies_de(b), [a, b])


# Cuanto se puede ir de 'desde' hacia 'dir' hasta DAR en un muro alto (hasta 'largo'): la flecha que pasa de largo y la
# linea apuntada. Se mete el grosor del muro: asi la linea TOCA el trozo (si es entidad, le pega) y no pasa de el.
func largo_hasta(desde: Vector2, dir: Vector2, largo: float) -> float:
	if lista.is_empty():
		return largo
	var s: float = PASO
	while s < largo:
		var p: Vector2 = desde + dir * s
		for id in lista:
			var m: Dictionary = lista[id]
			if m["alto"] and _dist_punto_seg(p, m["a"], m["b"]) < float(m["grueso"]) * 0.5:
				return minf(s + float(m["grueso"]) * 0.5, largo)
		s += PASO
	return largo


# LO QUE APUNTAS, CORTADO POR EL MURO (14/12, el jefe con dos dibujos: "imagina que tiro un estallido solar contra este
# muro: golpeara a las 4 [trozos] que he marcado pero no afectara a lo de dentro; eso se tiene que representar asi, con el
# circulo cortado pero golpeando a los muros y enemigos de fuera. Asi te deja moverlo y ves que es lo que golpea. Con el
# otro, el muro en linea, igual: se corta visualmente para que veas cual es la parte que hace daño"). Si no, tirar una
# magia que no hace nada "se siente injusto".
#   - El CIRCULO se mueve libre; se le apunta de donde sale (origen = tus pies) para que la arena lo pinte CORTADO (visibles)
#     aqui y en los demas (el origen ya viaja en la huella).
#   - La LINEA (rayo, lanza, disparo) se corta en el primer muro alto: lo toca (al trozo que es entidad le pega) y no pasa.
# Lo que pega es lo mismo que se ve: _reparto_en solo cuenta a quien VE el que la lanza (ve), y los trozos que toca si.
func recortar_forma(f, desde: Vector2) -> void:
	if f == null:
		return
	if f.tipo == CombatFormas.Tipo.CIRCULO or f.tipo == CombatFormas.Tipo.RECTANGULO:
		f.origen = desde
	if lista.is_empty():
		return
	if f.tipo == CombatFormas.Tipo.LINEA:
		var hasta: float = largo_hasta(f.origen, f.dir, f.largo)
		if hasta < f.largo:
			f.largo = hasta
			f.radio = hasta
			f.centro = f.origen + f.dir * hasta * 0.5


# LA PARTE DE UNA FORMA QUE SE VE desde su origen: la forma en poligono menos la SOMBRA de cada muro alto (el cuadrilatero
# del muro hacia atras, lejos del origen). null = no la corta ningun muro (se pinta entera, como siempre); [] = la tapa
# entera (no pega a nada: la arena pinta solo su borde, tenue).
const _SOMBRA_LARGO := 4000.0
const _LADOS_CIRCULO := 40

func visibles(f) -> Variant:
	if f == null or lista.is_empty() or f.origen == Vector2.ZERO:
		return null
	var poli: PackedVector2Array = _poligono_de(f)
	if poli.size() < 3:
		return null
	var trozos: Array = [poli]
	var cortada: bool = false
	for id in lista:
		var m: Dictionary = lista[id]
		if not m["alto"]:
			continue
		var a: Vector2 = m["a"]
		var b: Vector2 = m["b"]
		var sombra := PackedVector2Array([a, b, b + (b - f.origen).normalized() * _SOMBRA_LARGO,
			a + (a - f.origen).normalized() * _SOMBRA_LARGO])
		if Geometry2D.is_polygon_clockwise(sombra):
			sombra.reverse()
		var nuevos: Array = []
		for t in trozos:
			if Geometry2D.intersect_polygons(t, sombra).is_empty():
				nuevos.append(t)
				continue
			cortada = true
			for r in Geometry2D.clip_polygons(t, sombra):
				if not Geometry2D.is_polygon_clockwise(r):   # los agujeros salen al reves: fuera
					nuevos.append(r)
		trozos = nuevos
	return trozos if cortada else null


static func _poligono_de(f) -> PackedVector2Array:
	var out := PackedVector2Array()
	var T = CombatFormas.Tipo
	match f.tipo:
		T.CIRCULO, T.PUNTO:
			for k in _LADOS_CIRCULO:
				out.append(f.centro + Vector2.from_angle(TAU * k / _LADOS_CIRCULO) * maxf(f.radio, 2.0))
		T.CONO:
			out.append(f.origen)
			var a0: float = f.dir.angle() - deg_to_rad(f.apertura * 0.5)
			var a1: float = f.dir.angle() + deg_to_rad(f.apertura * 0.5)
			for k in 17:
				out.append(f.origen + Vector2.from_angle(lerpf(a0, a1, k / 16.0)) * f.radio)
		T.LINEA:
			var n: Vector2 = f.dir.orthogonal()
			var fin: float = f.ancho if f.ancho_fin < 0.0 else f.ancho_fin
			out.append_array([f.origen + n * f.ancho * 0.5, f.origen + f.dir * f.largo + n * fin * 0.5,
				f.origen + f.dir * f.largo - n * fin * 0.5, f.origen - n * f.ancho * 0.5])
	return out


# ------------------------------------------------------------------ LOS TROZOS QUE SON ENTIDAD
# El id del muro que ES este trozo (-1 = no es un trozo).
func de_entidad(e: Combatant) -> int:
	for id in lista:
		if lista[id]["entidad"] == e:
			return id
	return -1


# Lo que hay de 'p' al trozo: hasta su segmento, menos medio grosor (el cuerpo a cuerpo le llega por cualquier lado del muro
# que tenga delante, no solo por el centro).
func hueco_a(p: Vector2, e: Combatant) -> float:
	var m: Dictionary = lista.get(de_entidad(e), {})
	if m.is_empty():
		return INF
	return maxf(0.0, _dist_punto_seg(p, m["a"], m["b"]) - float(m["grueso"]) * 0.5)


# ¿La forma toca este trozo? Por su SEGMENTO (con su grosor), no por la caja de su cuerpo: un trozo en diagonal no cabe en una
# caja recta. El Estallido que pisa el borde de cuatro trozos les pega a los cuatro (el dibujo del jefe).
func toca_entidad(f, e: Combatant) -> bool:
	var m: Dictionary = lista.get(de_entidad(e), {})
	if m.is_empty() or f == null:
		return false
	var a: Vector2 = m["a"]
	var b: Vector2 = m["b"]
	var g: float = float(m["grueso"])
	var n: int = maxi(1, ceili(a.distance_to(b) / 6.0))
	for i in n + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(n))
		if f.toca(Rect2(p - Vector2(g, g) * 0.5, Vector2(g, g))):
			return true
	return false


# LA ENCERRONA (el Señor del laberinto): un anillo de 8 trozos de muro de RADIO_ENCERRONA alrededor de el y del jugador mas
# cercano (centrado entre los dos), 'turnos' turnos suyos. Cada trozo es una ENTIDAD (como el Capullo) con VIDA_TROZO de la
# vida maxima de quien la levanta. Devuelve cuantos trozos levanto. Solo quien lleva la pelea.
const RADIO_ENCERRONA := 115.0   # (los "100" de la lamina eran px de textura: x1,15 = el mapa)
const GRUESO_MURO := 14.0
const VIDA_TROZO := 0.04
const TROZO: EnemyData = preload("res://resources/enemigos_invocados/trozo_muro.tres")

func poner_encerrona(dueno: Combatant, turnos: int) -> int:
	if _pantalla._espejo or dueno == null or not dueno.is_alive():
		return 0
	var pd: Vector2 = _tm.pies_de(dueno)
	var cerca: Combatant = null
	for al in _pantalla._aliados_vivos():
		if _tm.cuerpo_de(al) != null and (cerca == null or _tm.pies_de(al).distance_to(pd) < _tm.pies_de(cerca).distance_to(pd)):
			cerca = al
	var centro: Vector2 = pd if cerca == null else (pd + _tm.pies_de(cerca)) * 0.5
	var hechos: int = 0
	for k in 8:
		var a: Vector2 = centro + Vector2.from_angle(TAU * k / 8.0) * RADIO_ENCERRONA
		var b: Vector2 = centro + Vector2.from_angle(TAU * (k + 1) / 8.0) * RADIO_ENCERRONA
		var c: Combatant = TROZO.crear_combatant(0.0, false, false, &"", _pantalla.altas._piso())
		c.max_hp = maxf(1.0, dueno.max_hp * VIDA_TROZO)
		c.current_hp = c.max_hp
		c.es_muro = true
		var slot: int = _pantalla.altas._meter_enemigo(c, true)
		if slot < 0:
			continue
		var medio: Vector2 = (a + b) * 0.5
		# EL CUERPO, YA EN SU SITIO (14/12, el jefe: "sale el charco de la bola negra de los que invocan slimes"): con
		# lanzar_cria volaba la bola de baba de las crias (y viajaba al espejo). El trozo no vuela: brota con su muro.
		Game.en_pelea.dar_cuerpo_a_cria(slot, TROZO, medio, 0.2, _pantalla.pelea)
		poner(a, b, GRUESO_MURO, true, turnos, dueno, c)
		hechos += 1
	_pantalla._update_hp()
	return hechos


# ------------------------------------------------------------------ LA VIDA DE LOS MUROS
# Al empezar el turno de un enemigo: a los muros que son suyos les queda un turno menos.
func turno_de(c: Combatant) -> void:
	if _pantalla._espejo:
		return
	_tm.muros_hab.turno_de(c)   # (el Muro que para vuelve a poder)
	for id in lista.keys():
		var m: Dictionary = lista[id]
		if m["dueno"] != c or int(m["turnos"]) <= 0:
			continue
		m["turnos"] = int(m["turnos"]) - 1
		if int(m["turnos"]) <= 0:
			_caer(id)


# Al morir alguien: se va el muro que ERA el (un trozo roto) y los de un dueño que cae (sin el no se sostienen).
func al_morir(c: Combatant) -> void:
	if _pantalla._espejo:
		return
	for id in lista.keys():
		var m: Dictionary = lista[id]
		if m["entidad"] == c:
			quitar(id)
		elif m["dueno"] == c:
			_caer(id)


# Un muro que se cae solo: si era una entidad, se muere con el (y con ella se va de la fila).
func _caer(id: int) -> void:
	var m: Dictionary = lista.get(id, {})
	quitar(id)
	var ent: Combatant = m.get("entidad")
	if ent != null and ent.is_alive():
		ent.current_hp = 0.0
		_pantalla.muertes._morir_enemigo(ent)


# ------------------------------------------------------------------ POR LA RED
# (protocolo 89) Van DELANTE en el paquete de las huellas (huellas_red.estado_huellas), que sale 12 veces por segundo y se
# repite cada medio: asi el jugador los tiene igual que la sala y su pantalla no le deja andar ni pegar a traves (y la sala,
# que es quien manda, tampoco). 7 floats por muro: a.x a.y b.x b.y grueso TIPO (LOSA = bajo) y el codigo de su ENTIDAD (-1 = sin ella):
# en el jugador un trozo tampoco se tapa a si mismo, asi que se le puede elegir y pegar.
const FLOATS_MURO := 7

func estado_red() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for id in lista:
		var m: Dictionary = lista[id]
		var cod: float = -1.0 if m["entidad"] == null else float(_tm.huellas_red._cod(m["entidad"]))
		out.append_array([m["a"].x, m["a"].y, m["b"].x, m["b"].y, float(m["grueso"]), float(m["tipo"]), cod])
	return out


var _ultimo_red := PackedFloat32Array()

func aplicar_red(d: PackedFloat32Array) -> void:
	if not _pantalla._espejo or d == _ultimo_red:
		return   # (llega 12 veces por segundo: solo se rehace si ha cambiado algo)
	_ultimo_red = d
	if d.is_empty():
		lista.clear()
		_avisar_red()
		return
	lista.clear()
	var i: int = 0
	while i + FLOATS_MURO <= d.size():
		var ent: Combatant = null if d[i + 6] < 0.0 else _pantalla.espejo.impactos_red._de_codigo(int(d[i + 6]))
		var tipo: int = int(d[i + 5])
		poner(Vector2(d[i], d[i + 1]), Vector2(d[i + 2], d[i + 3]), d[i + 4], tipo == Tipo.MURO or tipo == Tipo.PARA, 0, null, ent, tipo)
		i += FLOATS_MURO

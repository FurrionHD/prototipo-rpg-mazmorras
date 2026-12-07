# ============================================================
# EL TRAZADO DE CUEVA (07/12, el jefe: "que las mazmorras no sean cuadradas", con BUCLES; memoria
# mazmorras-organicas-y-mapa-bonito). Sobre la MISMA rejilla de celdas que DungeonGenerator (todo lo demas -zonas, partos,
# IA, red, arena- sigue leyendo celdas), pero:
#   - SALAS DE CUEVA: cada una es una mancha de varias elipses solapadas, redondeada con un automata celular (entrantes y
#     salientes, tamaños y formas distintos), no un rectangulo.
#   - BUCLES: las salas se unen con su arbol mas corto (todas quedan conectadas) y luego con algunas conexiones de mas entre
#     vecinas, para que a una sala se pueda llegar por varios caminos.
#   - PASILLOS CURVOS de ancho que varia un poco.
#   - UN CINTURON DE ROCA alrededor (margen) para las ZONAS SECRETAS VIVAS que se abriran hacia fuera (memoria
#     ideas-mazmorra-tras-optimizacion), y los tramos de pared exterior que sirven para abrirlas (anclas).
# Trabaja con datos puros, como DungeonGenerator. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

var ancho: int = 0
var alto: int = 0
var solido: PackedByteArray = PackedByteArray()      # 1 = roca, 0 = suelo
var zona_de: PackedInt32Array = PackedInt32Array()   # zona de cada celda; -1 = roca
var zonas: Array[Dictionary] = []                    # {tipo: "sala"/"pasillo", rect, celdas}
var salas: Array[Rect2i] = []                        # el rect de cada sala (sus celdas, en zonas)
var centros: Array[Vector2i] = []                    # una celda de suelo en el corazon de cada sala
var conexiones: Array = []                           # [i, j] entre salas (las del arbol y las de mas)
var bucles: int = 0                                  # cuantas conexiones de mas (cada una cierra un ciclo)
var anclas: Array[Vector2i] = []                     # celdas de pared exterior donde podria abrirse una zona secreta
var margen: int = 6                                  # el cinturon de roca de alrededor
var sala_jefe: int = -1                              # indice en salas de la del JEFE (la ultima), o -1

var _rng := RandomNumberGenerator.new()

const EXTRA_CONEXION := 0.45   # probabilidad de unir dos salas vecinas que ya estaban unidas por otro camino


func trazar(ancho_: int, alto_: int, semilla: int, max_salas: int = 14, sala_min: Vector2i = Vector2i(8, 6),
		sala_max: Vector2i = Vector2i(18, 12), ancho_pasillo: int = 3, jefe_mult: float = 0.0) -> void:
	ancho = ancho_
	alto = alto_
	_rng.seed = semilla
	solido = PackedByteArray()
	solido.resize(ancho * alto)
	solido.fill(1)
	zona_de = PackedInt32Array()
	zona_de.resize(ancho * alto)
	zona_de.fill(-1)
	zonas.clear()
	salas.clear()
	centros.clear()
	conexiones.clear()
	anclas.clear()
	bucles = 0
	sala_jefe = -1
	_salas(max_salas, sala_min, sala_max, jefe_mult)
	_unir(ancho_pasillo)
	_alisar()
	_sin_picos()
	_quitar_islas()
	_sin_pilares()
	_anclas()


# --- SALAS ---------------------------------------------------------------------------------------
func _salas(max_salas: int, sala_min: Vector2i, sala_max: Vector2i, jefe_mult: float = 0.0) -> void:
	var dentro := Rect2i(margen, margen, ancho - 2 * margen, alto - 2 * margen)
	# LA DEL JEFE (como DungeonGenerator): reservada la primera, en el centro y mas grande; al final se pasa a la ULTIMA de la
	# lista (salas[0] es la BOCA del piso para quien lo levanta).
	if jefe_mult > 0.0:
		var w: int = mini(roundi(float(sala_max.x) * jefe_mult), dentro.size.x - 4)
		var h: int = mini(roundi(float(sala_max.y) * jefe_mult), dentro.size.y - 4)
		if w >= sala_min.x and h >= sala_min.y:
			var n0: int = salas.size()
			_sala_de_cueva(Rect2i(Vector2i((ancho - w) / 2, (alto - h) / 2), Vector2i(w, h)))
			if salas.size() > n0:
				sala_jefe = n0
	for _i in max_salas * 120:
		if salas.size() >= max_salas:
			break
		var w: int = _rng.randi_range(sala_min.x, sala_max.x)
		var h: int = _rng.randi_range(sala_min.y, sala_max.y)
		if dentro.size.x - w < 2 or dentro.size.y - h < 2:
			continue
		var r := Rect2i(_rng.randi_range(dentro.position.x, dentro.end.x - w), _rng.randi_range(dentro.position.y, dentro.end.y - h), w, h)
		var choca := false
		for otra in salas:
			if otra.grow(SEPARACION).intersects(r):
				choca = true
				break
		if choca:
			continue
		_sala_de_cueva(r)
	if sala_jefe >= 0 and salas.size() > 1:
		salas.append(salas.pop_at(sala_jefe))
		centros.append(centros.pop_at(sala_jefe))
		sala_jefe = salas.size() - 1


# Una mancha dentro de 'r': 4-7 elipses solapadas (la primera, grande y centrada, casi del tamaño del rect), un borde ROTO
# (cada celda del borde se come o se añade al azar: entrantes y salientes) y un automata que lo deja de cueva, sin dientes.
func _sala_de_cueva(r: Rect2i) -> void:
	var mascara: Dictionary = {}
	var n: int = _rng.randi_range(4, 7)
	for k in n:
		var c: Vector2 = Vector2(r.get_center()) if k == 0 else Vector2(_rng.randf_range(r.position.x + 1, r.end.x - 1), _rng.randf_range(r.position.y + 1, r.end.y - 1))
		var rx: float = r.size.x * (0.58 if k == 0 else _rng.randf_range(0.25, 0.45))
		var ry: float = r.size.y * (0.58 if k == 0 else _rng.randf_range(0.25, 0.45))
		for y in range(r.position.y - 2, r.end.y + 2):
			for x in range(r.position.x - 2, r.end.x + 2):
				var d := Vector2((x + 0.5 - c.x) / rx, (y + 0.5 - c.y) / ry)
				if d.length_squared() <= 1.0:
					mascara[Vector2i(x, y)] = true
	# El borde roto: dos pasadas en las que cada celda del borde, con suerte, se va o arrastra a una vecina.
	for _b in 2:
		var borde: Array = []
		for c in mascara:
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not mascara.has(c + d):
					borde.append(c)
					break
		for c in borde:
			var tira: float = _rng.randf()
			if tira < 0.3:
				mascara.erase(c)
			elif tira > 0.75:
				var d2: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][_rng.randi_range(0, 3)]
				mascara[c + d2] = true
	# Automata: suelo si lo son 5 o mas de sus 8 vecinas (o 4 y ya lo era): quita dientes y deja el contorno de cueva.
	for _p in 2:
		var nueva: Dictionary = {}
		for y in range(r.position.y - 3, r.end.y + 3):
			for x in range(r.position.x - 3, r.end.x + 3):
				var v: int = 0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if (dx != 0 or dy != 0) and mascara.has(Vector2i(x + dx, y + dy)):
							v += 1
				var era: bool = mascara.has(Vector2i(x, y))
				if v >= 5 or (era and v >= 4):
					nueva[Vector2i(x, y)] = true
		mascara = nueva
	# (que no se salga del cinturon de roca)
	for c in mascara.keys():
		if c.x < margen or c.y < margen or c.x >= ancho - margen or c.y >= alto - margen:
			mascara.erase(c)
	if mascara.size() < 20:
		return
	var idx: int = _nueva_zona("sala", r)
	var suma := Vector2.ZERO
	for c in mascara:
		_excavar(c, idx)
		suma += Vector2(c)
	salas.append(r)
	# El corazon: la celda de la mancha mas cerca de su centro de masas.
	var cm: Vector2 = suma / float(mascara.size())
	var mejor: Vector2i = mascara.keys()[0]
	for c in mascara:
		if Vector2(c).distance_squared_to(cm) < Vector2(mejor).distance_squared_to(cm):
			mejor = c
	centros.append(mejor)


# --- CONEXIONES: el arbol mas corto (Prim) y unas cuantas de mas entre vecinas -----------------
func _unir(ancho_pasillo: int) -> void:
	var n: int = centros.size()
	if n < 2:
		return
	var en_arbol: Array = [0]
	var pares: Dictionary = {}
	while en_arbol.size() < n:
		var mejor := [-1, -1, INF]
		for a in en_arbol:
			for b in n:
				if en_arbol.has(b):
					continue
				var d: float = Vector2(centros[a]).distance_to(Vector2(centros[b]))
				if d < float(mejor[2]):
					mejor = [a, b, d]
		en_arbol.append(mejor[1])
		pares[_clave(mejor[0], mejor[1])] = true
		conexiones.append([mejor[0], mejor[1]])
	# De mas: cada sala con su 2.ª y 3.ª vecina mas cercana, con suerte, si no estaban ya unidas.
	for a in n:
		var vecinas: Array = range(n).filter(func(b): return b != a)
		vecinas.sort_custom(func(b1, b2): return Vector2(centros[a]).distance_squared_to(Vector2(centros[b1])) \
			< Vector2(centros[a]).distance_squared_to(Vector2(centros[b2])))
		for b in vecinas.slice(1, 3):
			if pares.has(_clave(a, b)) or _rng.randf() > EXTRA_CONEXION:
				continue
			pares[_clave(a, b)] = true
			conexiones.append([a, b])
			bucles += 1
	for par in conexiones:
		var al_jefe: bool = sala_jefe >= 0 and (int(par[0]) == sala_jefe or int(par[1]) == sala_jefe)
		_pasillo_curvo(centros[par[0]], centros[par[1]], ancho_pasillo + (1 if al_jefe else 0))   # (los accesos al jefe, +1)


func _clave(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]


# Un pasillo de 'a' a 'b' por una curva (bezier cuadratica con el punto de control apartado de la recta), de ancho que va
# y viene alrededor del suyo. Solo excava ROCA (lo que ya es sala sigue siendo de la sala).
func _pasillo_curvo(a: Vector2i, b: Vector2i, ancho_pasillo: int) -> void:
	var pa := Vector2(a) + Vector2(0.5, 0.5)
	var pb := Vector2(b) + Vector2(0.5, 0.5)
	var medio: Vector2 = (pa + pb) * 0.5
	var normal: Vector2 = (pb - pa).orthogonal().normalized()
	var ctrl: Vector2 = medio + normal * pa.distance_to(pb) * _rng.randf_range(-0.35, 0.35)
	var largo: float = pa.distance_to(pb)
	var pasos: int = maxi(8, int(largo * 2.0))
	var idx: int = _nueva_zona("pasillo", Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), (b - a).abs() + Vector2i.ONE))
	var fase: float = _rng.randf() * TAU
	for i in pasos + 1:
		var t: float = float(i) / float(pasos)
		var p: Vector2 = pa.lerp(ctrl, t).lerp(ctrl.lerp(pb, t), t)
		# (07/12, el jefe: "¿miden lo suficiente para que pasen los enemigos como antes?") El radio NUNCA baja de la mitad
		# del ancho de base (+ un poco, que el suavizado come el borde): de lado a lado mide como poco lo que los pasillos
		# rectos de antes, tambien en diagonal; la onda solo lo ENSANCHA.
		# (la distancia, del CENTRO de cada celda al punto exacto del camino: asi un radio de 2 son 4 celdas de lado a lado,
		# tambien en diagonal; midiendo desde la celda, de 2 a 3 salian siempre 5)
		var radio: float = float(ancho_pasillo) * 0.5 + 0.35 + 0.45 * (0.5 + 0.5 * sin(t * 9.0 + fase))
		var ri: int = ceili(radio) + 1
		for dy in range(-ri, ri + 1):
			for dx in range(-ri, ri + 1):
				var c := Vector2i(floori(p.x) + dx, floori(p.y) + dy)
				if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(p) <= radio and _dentro(c) and solido[_i(c)] == 1:
					_excavar(c, idx)


# --- EL ALISADO DE TODO: quita las celdas sueltas de roca dentro del suelo y los picos de una celda -------------------
func _alisar() -> void:
	for _p in 2:
		var cambios: Array = []
		for y in range(margen, alto - margen):
			for x in range(margen, ancho - margen):
				var c := Vector2i(x, y)
				var v: int = 0
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						if (dx != 0 or dy != 0) and solido[_i(c + Vector2i(dx, dy))] == 0:
							v += 1
				if solido[_i(c)] == 1 and v >= 6:
					cambios.append(c)   # roca casi rodeada de suelo: fuera
		for c in cambios:
			_excavar(c, _zona_vecina(c))


# SIN PICOS (07/12, el jefe: "esta todo lleno de picos"): la roca que asoma una celda en el suelo (3 o 4 vecinas en cruz de
# suelo) se va, y el suelo que se mete una celda en la roca (3 o 4 vecinas en cruz de roca) se cierra. Varias pasadas.
func _sin_picos() -> void:
	for _p in 3:
		var a_suelo: Array = []
		var a_roca: Array = []
		for y in range(margen, alto - margen):
			for x in range(margen, ancho - margen):
				var c := Vector2i(x, y)
				var n_suelo: int = 0
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if solido[_i(c + d)] == 0:
						n_suelo += 1
				if solido[_i(c)] == 1 and n_suelo >= 3:
					a_suelo.append(c)
				elif solido[_i(c)] == 0 and n_suelo <= 1:
					a_roca.append(c)
		for c in a_suelo:
			_excavar(c, _zona_vecina(c))
		for c in a_roca:
			solido[_i(c)] = 1
			zona_de[_i(c)] = -1


func _zona_vecina(c: Vector2i) -> int:
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var z: int = zona_de[_i(c + d)]
		if z >= 0:
			return z
	return 0


# Lo que no se alcanza desde la primera sala, a roca (una mancha que no toco ningun pasillo).
func _quitar_islas() -> void:
	if centros.is_empty():
		return
	var visto: Dictionary = {centros[0]: true}
	var cola: Array = [centros[0]]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v: Vector2i = c + d
			if _dentro(v) and solido[_i(v)] == 0 and not visto.has(v):
				visto[v] = true
				cola.append(v)
	for y in alto:
		for x in ancho:
			var c := Vector2i(x, y)
			if solido[_i(c)] == 0 and not visto.has(c):
				solido[_i(c)] = 1
				zona_de[_i(c)] = -1


# (07/12) Las salas, con al menos este hueco de roca entre ellas (eran 2: con las salas en mancha quedaban pegadas y los
# pasillos, cortos y estrechos).
const SEPARACION := 3

# (07/12) Los PILARES SUELTOS de roca de menos de PILAR_MIN celdas, a suelo: con el contorno suave salian como cuadraditos.
const PILAR_MIN := 12

func _sin_pilares() -> void:
	var visto: Dictionary = {}
	for y in range(margen, alto - margen):
		for x in range(margen, ancho - margen):
			var c0 := Vector2i(x, y)
			if solido[_i(c0)] == 0 or visto.has(c0):
				continue
			var grupo: Array = [c0]
			var toca_borde: bool = false
			visto[c0] = true
			var k: int = 0
			while k < grupo.size():
				var c: Vector2i = grupo[k]
				k += 1
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var v: Vector2i = c + d
					if v.x < margen or v.y < margen or v.x >= ancho - margen or v.y >= alto - margen:
						toca_borde = true
					elif solido[_i(v)] == 1 and not visto.has(v):
						visto[v] = true
						grupo.append(v)
			if grupo.size() < PILAR_MIN and not toca_borde:
				for c in grupo:
					_excavar(c, _zona_vecina(c))


# LAS ANCLAS: celdas de suelo de SALA pegadas a la roca por el lado que mira al borde del mapa, a no mas de 'margen' + 6
# celdas de el: desde ahi se abriria la zona secreta hacia el cinturon. Una por sala como mucho (la mas cercana al borde).
func _anclas() -> void:
	for z in zonas.size():
		if String(zonas[z]["tipo"]) != "sala":
			continue
		var mejor := Vector2i(-1, -1)
		var mejor_d: int = 99999
		for y in alto:
			for x in ancho:
				var c := Vector2i(x, y)
				if zona_de[_i(c)] != z:
					continue
				var d: int = mini(mini(x, ancho - 1 - x), mini(y, alto - 1 - y))
				if d < mejor_d:
					mejor_d = d
					mejor = c
		if mejor.x >= 0 and mejor_d <= margen + 6:
			anclas.append(mejor)


# --- utiles --------------------------------------------------------------------------------------
func _nueva_zona(tipo: String, rect: Rect2i) -> int:
	zonas.append({"tipo": tipo, "rect": rect, "celdas": []})
	return zonas.size() - 1


func _excavar(c: Vector2i, zona: int) -> void:
	if not _dentro(c):
		return
	solido[_i(c)] = 0
	if zona_de[_i(c)] < 0:
		zona_de[_i(c)] = zona


func _dentro(c: Vector2i) -> bool:
	return c.x >= 1 and c.y >= 1 and c.x < ancho - 1 and c.y < alto - 1


func _i(c: Vector2i) -> int:
	return c.y * ancho + c.x

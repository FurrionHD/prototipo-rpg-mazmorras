# ============================================================
# EL ARROYO DE LA CUEVA (07/12, el plan aprobado por el jefe; memoria agua-mantener-dibujo-pixel). Datos puros, como Decorado:
#   - EL CAUCE va por los pasillos ANCHOS: camino de menor COSTE (no el mas corto) desde el nacimiento, donde pasar por un
#     sitio estrecho cuesta mucho. Nace pegado a una pared (luego, el hueco en la roca) y muere en el lago (o se mete por otra
#     pared / un sumidero, como siempre).
#   - EL ANCHO: NACE ANCHO (3 celdas) si hay sitio, se ESTRECHA a 1 en los pasillos y se abre en las salas grandes.
#   - NO SE PISA (el choque lo pone choque_agua.gd); por eso hay PUENTES NATURALES de varios bloques: donde el agua deja una
#     parte del piso sin paso (se comprueba que todo el suelo sigue unido) y, ademas, de vez en cuando.
#   - LA CORRIENTE FRENA antes del lago, mas cuanto mas cerca: 'lento' (0 = corre, 3 = casi quieta) por celda.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const LADOS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const ANCHURA_TOPE := 15        # hasta donde se mide el ancho de paso de una celda
const ANCHO_SALA := 9           # con este ancho de paso, el arroyo se abre a 3 celdas
const ANCHO_NACE := 7           # y al nacer, con este
const NACE_LARGO := 5           # las celdas del principio que nacen anchas
const PUENTE_CADA := 24         # un puente de mas cada tantas celdas de cauce (con suerte)
const PUENTE_PROB := 0.45
const PUENTE_SEPARACION := 8   # celdas de cauce entre un cruce de adorno y cualquier otro
const PUENTE_LARGO := 3         # celdas de cauce que cubre un puente (su ANCHO de paso)
const FRENA_DESDE := 22         # celdas antes del lago en que la corriente empieza a frenar
const FRENO_NIVELES := 4        # escalones del freno (TerrenoSprites.FRENO: lo que se alarga la animacion en cada uno)
const RUMBO_VENTANA := 3        # celdas antes y despues que mira cada una para su rumbo
const ANCHO_VENTANA := 4        # celdas antes y despues con las que se hace la media del ancho
const PIEZA_MIN := 6            # un trozo de suelo mas pequeño que esto, cortado por el agua, no pide puente


# Lo que sale: {"agua": {celda: true}, "dir": {celda: Vector2i}, "puentes": {celda: true}, "lento": {celda: 0..3},
#               "sumidero": Vector2i o MAX, "camino": Array[Vector2i] (el eje, de nacimiento a final)}. Vacio si no cabe.
static func trazar(gen: DungeonGenerator, brotes: Array, lago: Dictionary, vetadas: Dictionary,
		rng: RandomNumberGenerator, largo_min: int) -> Dictionary:
	if brotes.is_empty():
		return {}
	var ancho: Dictionary = {}
	var anchura := func(c: Vector2i) -> int:
		if not ancho.has(c):
			ancho[c] = _anchura(gen, c)
		return int(ancho[c])
	# EL NACIMIENTO: mejor donde hay sitio para nacer ancho.
	var buenos: Array = brotes.filter(func(c): return anchura.call(c) >= ANCHO_NACE)
	var de: Array = buenos if not buenos.is_empty() else brotes
	var origen: Vector2i = de[rng.randi_range(0, de.size() - 1)]
	# --- Camino de menor coste (Dijkstra) por el suelo ---
	var coste: Dictionary = {origen: 0.0}
	var padre: Dictionary = {origen: origen}
	var abiertos: Array = [[0.0, origen]]   # monticulo de [coste, celda]
	var cerrado: Dictionary = {}
	var destino: Vector2i = Vector2i.MAX
	var lejano: Vector2i = origen
	while not abiertos.is_empty():
		var c: Vector2i = _sacar(abiertos)[1]
		if cerrado.has(c):
			continue
		cerrado[c] = true
		if float(coste[c]) > float(coste[lejano]):
			lejano = c
		if lago.has(c):
			destino = c
			break
		for l in LADOS:
			var v: Vector2i = c + l
			if cerrado.has(v) or not gen.es_suelo(v) or vetadas.has(v):
				continue
			var nc: float = float(coste[c]) + _paso(anchura.call(v))
			if not coste.has(v) or nc < float(coste[v]):
				coste[v] = nc
				padre[v] = c
				_meter(abiertos, [nc, v])
	var por_sumidero: bool = false
	if destino == Vector2i.MAX:
		destino = lejano
		por_sumidero = not _pega_a_roca(gen, destino)
	var camino: Array[Vector2i] = []
	var c2: Vector2i = destino
	for _g in 8192:
		camino.push_front(c2)
		if c2 == origen:
			break
		c2 = padre[c2]
	if lago.has(destino):
		camino.pop_back()   # (la ultima es ya el lago: el arroyo llega hasta su orilla)
	if camino.size() < largo_min:
		return {}
	# --- El ancho y el rumbo de cada celda ---
	var agua: Dictionary = {}
	var dir: Dictionary = {}
	var lento: Dictionary = {}
	var n: int = camino.size()
	var rumbos: Array = _rumbos(camino, destino if lago.has(destino) else Vector2i.MAX)
	# (07/12, el jefe: "las formas son feas") EL ANCHO, que cambia POCO A POCO: cada celda del eje quiere 1 o 3 de ancho, y se
	# hace la media con las de alrededor; el agua es lo que queda a esa distancia del eje. Antes se ensanchaba de golpe, en
	# cruz, celda a celda: bultos y muescas en la orilla.
	var quiere: Array = []
	for i in n:
		var a0: int = anchura.call(camino[i])
		quiere.append(1.45 if a0 >= ANCHO_SALA or (i < NACE_LARGO and a0 >= ANCHO_NACE) else 0.5)
	var radios: Array = []
	for i in n:
		var s: float = 0.0
		var k: int = 0
		for j in range(maxi(0, i - ANCHO_VENTANA), mini(n, i + ANCHO_VENTANA + 1)):
			s += float(quiere[j])
			k += 1
		radios.append(s / float(k))
	for i in n:
		var c: Vector2i = camino[i]
		var d: Vector2i = rumbos[i]
		var rad: float = radios[i]
		var r: int = ceili(rad)
		var frena: int = 0
		if lago.has(destino):
			var quedan: int = n - 1 - i
			# (07/12, el jefe: "que vaya frenando segun se acerca") 0 corre .. FRENO_NIVELES casi quieta, en escalones parejos
			frena = 0 if quedan >= FRENA_DESDE else clampi(ceili(float(FRENA_DESDE - quedan) * float(FRENO_NIVELES) / float(FRENA_DESDE)), 1, FRENO_NIVELES)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if Vector2(dx, dy).length() > rad:
					continue
				var v := c + Vector2i(dx, dy)
				if not gen.es_suelo(v) or vetadas.has(v) or lago.has(v) or agua.has(v) and v != c:
					continue
				agua[v] = true
				dir[v] = d
				lento[v] = frena
	var out: Dictionary = {"agua": agua, "dir": dir, "lento": lento, "camino": camino, "puentes": {}, "cruces": [],
		"sumidero": destino if por_sumidero else Vector2i.MAX}
	_puentes(gen, out, lago, rng)
	return out


# El monticulo (de menor coste arriba).
static func _meter(h: Array, e: Array) -> void:
	h.append(e)
	var i: int = h.size() - 1
	while i > 0:
		var p: int = (i - 1) / 2
		if float(h[p][0]) <= float(e[0]):
			break
		h[i] = h[p]
		i = p
	h[i] = e


static func _sacar(h: Array) -> Array:
	var top: Array = h[0]
	var ult: Array = h.pop_back()
	if h.is_empty():
		return top
	var i: int = 0
	var n: int = h.size()
	while true:
		var l: int = i * 2 + 1
		if l >= n:
			break
		var m: int = l
		if l + 1 < n and float(h[l + 1][0]) < float(h[l][0]):
			m = l + 1
		if float(h[m][0]) >= float(ult[0]):
			break
		h[i] = h[m]
		i = m
	h[i] = ult
	return top


# (07/12, el jefe: "las corrientes son solo derecha e izquierda, se ve feo de pelotitas") EL RUMBO DE CADA CELDA, SUAVIZADO:
# la suma de los pasos del camino a RUMBO_VENTANA celdas a cada lado, y de ahi el eje que manda. Y solo cambia cuando el giro
# es claro (el eje de antes se queda mientras pese al menos un tercio): en una diagonal ya no alterna derecha-abajo-derecha.
static func _rumbos(camino: Array, al_lago: Vector2i) -> Array:
	var n: int = camino.size()
	var pasos: Array = []
	for i in n:
		if i + 1 < n:
			pasos.append(Vector2(camino[i + 1] - camino[i]))
		elif al_lago != Vector2i.MAX:
			pasos.append(Vector2(al_lago - camino[i]).normalized())
		else:
			pasos.append(pasos[i - 1] if i > 0 else Vector2.DOWN)
	var out: Array = []
	var antes := Vector2i.ZERO
	for i in n:
		var s := Vector2.ZERO
		for j in range(maxi(0, i - RUMBO_VENTANA), mini(n, i + RUMBO_VENTANA + 1)):
			s += pasos[j]
		var r: Vector2i
		if absf(s.x) >= absf(s.y):
			r = Vector2i(signi(int(signf(s.x))), 0)
		else:
			r = Vector2i(0, signi(int(signf(s.y))))
		if antes != Vector2i.ZERO and Vector2(antes).dot(s) >= s.length() / 3.0:
			r = antes
		out.append(r)
		antes = r
	return out


# Lo que cuesta pisar una celda segun el ancho de paso que tiene: por las salas y pasillos anchos, casi nada; por los
# estrechos, mucho (solo si no hay otra).
static func _paso(a: int) -> float:
	if a >= 7:
		return 1.0
	if a >= 5:
		return 3.0
	if a >= 4:
		return 8.0
	return 30.0


# El ANCHO DE PASO de una celda: lo que mide el suelo en horizontal y en vertical a traves de ella; el menor de los dos.
static func _anchura(gen: DungeonGenerator, c: Vector2i) -> int:
	var h: int = 1
	var v: int = 1
	for s in [-1, 1]:
		for k in range(1, ANCHURA_TOPE):
			if not gen.es_suelo(c + Vector2i(s * k, 0)):
				break
			h += 1
		for k in range(1, ANCHURA_TOPE):
			if not gen.es_suelo(c + Vector2i(0, s * k)):
				break
			v += 1
	return mini(h, v)


static func _pega_a_roca(gen: DungeonGenerator, c: Vector2i) -> bool:
	for l in LADOS:
		if not gen.es_suelo(c + l):
			return true
	return false


# --- LOS PUENTES ------------------------------------------------------------------------------------------------------
# Un puente cubre PUENTE_LARGO celdas seguidas del eje (y el ancho del agua alli). Sitios buenos: tramo RECTO, con suelo a
# los dos lados, lejos del nacimiento y del lago. Primero los que hacen FALTA (el suelo partido en trozos grandes), luego
# los de adorno.
static func _puentes(gen: DungeonGenerator, out: Dictionary, lago: Dictionary, rng: RandomNumberGenerator) -> void:
	var camino: Array = out["camino"]
	var agua: Dictionary = out["agua"]
	var puentes: Dictionary = out["puentes"]
	var sitios: Array[int] = []
	for i in range(3, camino.size() - 4):
		var a: Vector2i = camino[i] - camino[i - 1]
		var b: Vector2i = camino[i + 1] - camino[i]
		# (08/12, el jefe: "¿este puente para quien es?": uno cayo en una curva, medio sobre tierra) RECTO DE VERDAD: el mismo
		# rumbo dos celdas antes y dos despues
		# (08/12, "tiene que haber diagonales tambien") o una ESCALERA regular: el mismo paso de dos celdas antes y despues
		var recto: bool = a == b and camino[i - 1] - camino[i - 2] == a and camino[i + 2] - camino[i + 1] == a
		var escalera: bool = camino[i] - camino[i - 2] == camino[i + 2] - camino[i] and a != b
		if not recto and not escalera:
			continue   # (07/12) en tramo recto; donde BAJA lleva ARCO y donde va de lado, PASADERAS (puente_sprites.gd)
		var lado := Vector2i(a.y, a.x)   # perpendicular
		if _orilla(gen, agua, lago, camino[i], lado) and _orilla(gen, agua, lago, camino[i], -lado):
			sitios.append(i)
	# Los que hacen falta.
	for _vuelta in 12:
		var trozos: Dictionary = _trozos(gen, agua, puentes, lago)
		if int(trozos["grandes"]) <= 1:
			break
		var puesto: bool = false
		# (si en ninguna recta se unen, vale cualquier sitio del cauce: antes un piso con el agua en curva quedaba partido)
		var todos: Array = sitios + range(2, camino.size() - 2)
		for i in todos:
			var cel: Array = _celdas_puente(camino, agua, i)
			if _une_trozos(cel, trozos["id"]):
				for c in cel:
					puentes[c] = true
				_apuntar_cruce(out, i)
				puesto = true
				break
		if not puesto:
			break
	# (08/12, el jefe: "¿no puedes hacer que salga uno en sitios asi?") UNO EN LA DESEMBOCADURA: en las ultimas celdas antes
	# del lago, en el primer tramo recto (aqui basta un paso igual a cada lado), si no hay ya otro cruce a menos de 4 celdas.
	if not lago.is_empty() and lago.has(camino[camino.size() - 1] + (camino[camino.size() - 1] - camino[camino.size() - 2])) or _toca_lago(camino[camino.size() - 1], lago):
		# (08/12, "esta en un sitio que no permite pasar") en la BOCA misma, justo antes del lago, aunque no sea recta
		for i in [camino.size() - 3]:
			if i < 2:
				break
			var cerca: bool = false
			for cr in out["cruces"]:
				if absi(camino.find(cr["centro"]) - i) < 4:
					cerca = true
			if not cerca:
				for c in _celdas_puente(camino, agua, i):
					puentes[c] = true
				_apuntar_cruce(out, i)
			break
	# Los de adorno: cada PUENTE_CADA celdas desde el ultimo, con suerte.
	var ultimo: int = 0
	for i in sitios:
		var cerca: bool = false
		for c in _celdas_puente(camino, agua, i):
			if puentes.has(c):
				cerca = true
		if cerca:
			ultimo = i
			continue
		var lejos: bool = true   # (los de adorno, a PUENTE_SEPARACION celdas de cualquier otro cruce)
		for cr in out["cruces"]:
			if absi(camino.find(cr["centro"]) - i) < PUENTE_SEPARACION:
				lejos = false
		if lejos and i - ultimo >= PUENTE_CADA and rng.randf() < PUENTE_PROB:
			for c in _celdas_puente(camino, agua, i):
				puentes[c] = true
			_apuntar_cruce(out, i)
			ultimo = i


# Cada cruce, para dibujarlo: su centro (celda del eje), si el arroyo ahi BAJA ("v": arco) o va de LADO ("h": pasaderas) y
# lo ancho que es el agua alli (celdas).
static func _apuntar_cruce(out: Dictionary, i: int) -> void:
	var camino: Array = out["camino"]
	var c: Vector2i = camino[i]
	var a: Vector2i = camino[i] - camino[i - 1] if i > 0 else camino[i + 1] - camino[i]
	# el RUMBO real del agua ahi (tambien en diagonal): de dos celdas antes a dos despues
	var rumbo := Vector2(camino[mini(i + 2, camino.size() - 1)] - camino[maxi(i - 2, 0)]).normalized()
	var baja: bool = a.x == 0 and absf(rumbo.x) < 0.1   # (el ARCO, solo donde baja recto)
	# (08/12, "no cubre todo el agua") EL ANCHO, medido a lo largo de la linea que CRUZA (perpendicular al rumbo), de orilla a
	# orilla; y el cruce, centrado entre las dos
	var cruza := Vector2(-rumbo.y, rumbo.x)
	var c0 := Vector2(c) + Vector2(0.5, 0.5)
	var lejos: Array = [0.0, 0.0]
	for k in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var d: float = 0.0
		while d < 7.0:
			var q: Vector2 = c0 + cruza * s * (d + 0.25)
			if not (out["agua"] as Dictionary).has(Vector2i(floori(q.x), floori(q.y))):
				break
			d += 0.25
		lejos[k] = d
	var ancho: float = float(lejos[0]) + float(lejos[1])
	var medio: Vector2 = c0 + cruza * (float(lejos[1]) - float(lejos[0])) * 0.5
	out["cruces"].append({"centro": c, "centro_f": medio, "orient": "v" if baja else "h", "ancho": ancho, "rumbo": rumbo})


static func _toca_lago(c: Vector2i, lago: Dictionary) -> bool:
	for l in LADOS:
		if lago.has(c + l):
			return true
	return false


static func _orilla(gen: DungeonGenerator, agua: Dictionary, lago: Dictionary, c: Vector2i, lado: Vector2i) -> bool:
	var v: Vector2i = c + lado
	while agua.has(v):
		v += lado
	return gen.es_suelo(v) and not lago.has(v)


# (08/12, el jefe: "no esta bien colocado": en una diagonal las piedras cruzaban el agua y lo pisable iba a lo largo) LAS
# CELDAS DEL CRUCE = las de agua que caen en la FRANJA que lo dibuja: perpendicular a la corriente, de orilla a orilla, y de
# PUENTE_LARGO celdas de ancho de paso. Lo mismo que pinta puente_sprites (centro y rumbo de _apuntar_cruce).
static func _celdas_puente(camino: Array, agua: Dictionary, i: int) -> Array:
	var c0 := Vector2(camino[i]) + Vector2(0.5, 0.5)
	var rumbo := Vector2(camino[mini(i + 2, camino.size() - 1)] - camino[maxi(i - 2, 0)]).normalized()
	var cruza := Vector2(-rumbo.y, rumbo.x)
	var out: Array = []
	var r: int = 4
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c: Vector2i = camino[i] + Vector2i(dx, dy)
			if not agua.has(c):
				continue
			var d: Vector2 = Vector2(c) + Vector2(0.5, 0.5) - c0
			if absf(d.dot(rumbo)) <= float(PUENTE_LARGO) * 0.5 and absf(d.dot(cruza)) <= 3.0:
				out.append(c)
	return out


# El suelo pisable en trozos (4 vecinas): el agua sin puente y el lago no se pisan. "grandes" = cuantos trozos de al
# menos PIEZA_MIN celdas hay (uno = todo unido).
static func _trozos(gen: DungeonGenerator, agua: Dictionary, puentes: Dictionary, lago: Dictionary) -> Dictionary:
	var id: Dictionary = {}
	var grandes: int = 0
	var n: int = 0
	for y in gen.alto:
		for x in gen.ancho:
			var c0 := Vector2i(x, y)
			if id.has(c0) or not _pisable(gen, agua, puentes, lago, c0):
				continue
			var cola: Array = [c0]
			id[c0] = n
			var k: int = 0
			while k < cola.size():
				var c: Vector2i = cola[k]
				k += 1
				for l in LADOS:
					var v: Vector2i = c + l
					if not id.has(v) and _pisable(gen, agua, puentes, lago, v):
						id[v] = n
						cola.append(v)
			if cola.size() >= PIEZA_MIN:
				grandes += 1
			n += 1
	return {"id": id, "grandes": grandes}


static func _pisable(gen: DungeonGenerator, agua: Dictionary, puentes: Dictionary, lago: Dictionary, c: Vector2i) -> bool:
	return gen.es_suelo(c) and not lago.has(c) and (not agua.has(c) or puentes.has(c))


# ¿Este puente toca suelo de dos trozos distintos?
static func _une_trozos(celdas: Array, id: Dictionary) -> bool:
	var vistos: Dictionary = {}
	for c in celdas:
		for l in LADOS:
			var v: Vector2i = c + l
			if id.has(v) and not celdas.has(v):
				vistos[id[v]] = true
	return vistos.size() >= 2

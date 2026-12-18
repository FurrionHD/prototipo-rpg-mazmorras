# ============================================================
#  subida_hilos.gd -- LOS HILOS QUE TEJEN EL CAPULLO de la subida de nivel (18/12).
#  El jefe: "como se crea la crisalida se ve feo porque es una linea recta subiendo; pueden salir unos hilos bien guapos
#  desde las runas que lo empiezan a envolver".
#  De cada runa del suelo sale un hilo (morado, como su runa, y dorado en cuanto llega a el) que va hasta sus pies y sube
#  ENROSCANDOSE alrededor del capullo. El capullo se cierra por donde ya han pasado (llenado), a trozos, no en raya.
#  Todo en celdas de P. Lo usa subida_mundo.gd. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const LLEGA := 0.24          # el tramo del hilo que va de la runa a sus pies (del total 0..1)
const VUELTAS := 1.35        # vueltas que da subiendo
const C_MORADO := Color(0.78, 0.50, 1.0)
const C_HILO := [Color(1.0, 0.97, 0.80), Color(0.95, 0.72, 0.30)]   # delante / por detras


# Media anchura del capullo a una altura (y desde arriba, 0..alto).
static func ancho(y: float, alto: float, medio: float) -> float:
	var yy: float = (y - alto * 0.5) / (alto * 0.5)
	return medio * pow(maxf(0.0, 1.0 - yy * yy), 0.6)


# Un punto del hilo i en s (0..1). 'base' = la punta de abajo del capullo (local); 'runa' = su runa (local).
# Devuelve [punto, delante (bool), h (0..1 de altura subida; -1 si aun va por el suelo)].
static func punto(i: int, n: int, s: float, runa: Vector2, base: Vector2, alto: float, medio: float) -> Array:
	var fase: float = TAU * float(i) / float(n)
	if s < LLEGA:
		var u: float = s / LLEGA
		var llegada: Vector2 = base + Vector2(sin(fase) * medio * 0.5, 0)
		var arco: float = -sin(u * PI) * 22.0   # se levanta del suelo, en arco
		return [runa.lerp(llegada, u) + Vector2(0, arco), true, -1.0]
	var h: float = (s - LLEGA) / (1.0 - LLEGA)
	var y: float = alto * (1.0 - h)           # desde arriba
	var a: float = fase + h * VUELTAS * TAU
	var x: float = sin(a) * (ancho(y, alto, medio) + 1.0)
	return [base + Vector2(x, -alto * h), cos(a) > 0.0, h]


# Cuanto ha subido el capullo (0..1) con los hilos en 'avance'.
static func altura(avance: float) -> float:
	return clampf((avance - LLEGA) / (1.0 - LLEGA), 0.0, 1.0)


# ¿Esta ya tejida esta celda? Se cierra por detras de los hilos, con un poco de azar por celda (a trozos).
static func tejida(ix: int, iy: int, filas: int, avance: float) -> bool:
	var desde_abajo: float = 1.0 - float(iy) / float(filas)
	var azar: float = float(absi(ix * 92837111 ^ iy * 689287499) % 100) / 100.0
	return desde_abajo < altura(avance) * 1.17 - 0.05 - azar * 0.12   # (el 1,17: al acabar, entera)


# Los hilos hasta 'avance' (0..1). 'q' = la funcion que encaja en la rejilla. 'brillo' 0..1 (despues de cerrado se quedan
# tenues por encima, como costuras).
static func dibujar(ci: CanvasItem, avance: float, runas: Array, base: Vector2, alto: float, medio: float, p: float,
		q: Callable, brillo: float) -> void:
	var n: int = runas.size()
	var pasos: int = 160
	for i in n:
		var hechos: Dictionary = {}
		var hasta: int = int(clampf(avance, 0.0, 1.0) * float(pasos))
		for k in hasta + 1:
			var s: float = float(k) / float(pasos)
			var r: Array = punto(i, n, s, runas[i], base, alto, medio)
			var pt: Vector2 = q.call(r[0])
			if hechos.has(pt):
				continue
			hechos[pt] = true
			# por detras de el no se ve (asi son hebras limpias por delante, no un muelle)
			if not bool(r[1]):
				continue
			var col: Color
			if float(r[2]) < 0.0:
				# de la runa, morado, y dorado segun llega (a escalones)
				col = C_MORADO.lerp(C_HILO[1], floorf(s / LLEGA * 3.0) / 3.0)
			else:
				col = C_HILO[0]
			col.a *= brillo
			ci.draw_rect(Rect2(pt, Vector2(p, p)), col)
			# la punta del hilo: una chispa
			if k == hasta and avance < 1.0:
				ci.draw_rect(Rect2(pt - Vector2(p, p) * 0.5, Vector2(p, p) * 2.0), Color(1, 1, 1, brillo))

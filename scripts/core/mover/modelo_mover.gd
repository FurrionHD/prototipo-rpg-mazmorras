# ============================================================
# EL MOVIMIENTO DEL JUGADOR SIN NODO (posicion como los competitivos, PASO 1, 07/12; memoria posicion-competitiva-plan).
# Las cuentas que hacia player._physics_process: con que velocidad anda (andar, correr, sigilo, agotado, y lo que frena:
# peso, armadura, Agilidad, estados, el suelo, el golpe) y como se gasta y se recupera el aguante. Sin leer teclas ni el
# mundo: todo le llega. Asi la SALA podra mover el cuerpo de cada jugador con esto mismo (paso 2) y su juego predecir con
# el mismo resultado (paso 3). Los choques con las paredes siguen siendo los del cuerpo (move_and_slide), en los dos lados.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

enum Modo { SIGILO, ANDAR, CORRER }

# LAS VELOCIDADES BASE (las de player.gd: walk_speed, sneak_multiplier, run_multiplier). La sala usa ESTAS, no las que diga
# un juego (paso 3: si no, bastaba con mandarle otra para correr mas).
const WALK := 100.0
const SNEAK := 0.45
const RUN := 1.7


# La velocidad de este paso. 'dir' como la da el mando (largo <= 1). p: {walk, sneak, run, mult (peso * armadura * Agilidad
# * estados), freno (el del suelo aqui), golpeando}. Devuelve {vel, modo, corre}.
static func velocidad(dir: Vector2, correr: bool, sigilo: bool, agotado: bool, p: Dictionary) -> Dictionary:
	var moviendo: bool = dir != Vector2.ZERO
	var corre: bool = correr and not sigilo and moviendo and not agotado
	var walk: float = float(p.get("walk", 0.0))
	var speed: float = walk
	var modo: int = Modo.ANDAR
	if agotado or sigilo:
		speed = walk * float(p.get("sneak", 1.0))
		modo = Modo.SIGILO
	elif corre:
		speed = walk * float(p.get("run", 1.0))
		modo = Modo.CORRER
	speed *= float(p.get("mult", 1.0))
	speed *= float(p.get("freno", 1.0))
	if bool(p.get("golpeando", false)):
		dir = Vector2.ZERO   # al golpear no se anda
	return {"vel": dir * speed, "modo": modo, "corre": corre}


# EL AGUANTE de un paso: corriendo con alguien detras (o a la vista) se gasta; si no, se recupera. Al vaciarse quedas
# agotado hasta recuperar una parte. p: {max, gasto, regen, recupera}. Devuelve [aguante, agotado].
static func aguante(actual: float, agotado: bool, gastando: bool, delta: float, p: Dictionary) -> Array:
	var maxv: float = float(p.get("max", 100.0))
	if gastando:
		actual -= float(p.get("gasto", 0.0)) * delta
		if actual <= 0.0:
			actual = 0.0
			agotado = true   # nos quedamos sin fuelle
	else:
		actual = minf(maxv, actual + float(p.get("regen", 0.0)) * delta)
		if agotado and actual >= maxv * float(p.get("recupera", 1.0)):
			agotado = false
	return [actual, agotado]

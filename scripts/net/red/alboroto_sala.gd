# ============================================================
# EL RUIDO QUE CUENTA CADA JUEGO, CON TOPE EN LA SALA (pasada del 07/12; memoria posicion-competitiva-plan).
# net_pisos._pedir_alboroto trae "cuanto" ruido ha hecho (correr, sigilo, cantar, picar): antes se sumaba tal cual. Con un
# numero enorme se le llenaba el medidor al piso (brote encima de los demas); con uno negativo, nunca habia brote.
# Ahora: lo que SUBE sale de un cubo (CUBO de golpe, se rellena a RELLENO por segundo: de sobra para correr, cantar y
# picar); lo que BAJA, como mucho lo del sigilo en el tiempo que ha pasado. Y el ruido es SUYO: no puede achacarselo a
# otro (causante). Las peleas las lleva la sala: su ruido no pasa por aqui. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const CUBO := 60.0
const RELLENO := 12.0   # por segundo (correr son 6)
const HUECO_MAX := 5.0  # segundos que cuentan para bajar de una vez

static var _de: Dictionary = {}   # peer -> [cubo, ms de la ultima]


static func limitar(peer: int, cuanto: float) -> float:
	if not Net.soy_sala or peer == 1:
		return cuanto
	var ahora: int = Time.get_ticks_msec()
	var s: Array = _de.get(peer, [CUBO, ahora])
	var dt: float = maxf(0.0, float(ahora - int(s[1])) / 1000.0)
	var cubo: float = minf(CUBO, float(s[0]) + RELLENO * dt)
	var c: float = cuanto
	if c >= 0.0:
		c = minf(c, cubo)
		cubo -= c
	else:
		c = maxf(c, Game.reloj_pisos.ALBOROTO_SIGILO * minf(dt, HUECO_MAX) * 1.2)
	_de[peer] = [cubo, ahora]
	if not is_equal_approx(c, cuanto):
		print("[alboroto] %d dice %.1f de ruido: cuenta %.1f" % [peer, cuanto, c])
	return c


static func olvidar(peer: int) -> void:
	_de.erase(peer)

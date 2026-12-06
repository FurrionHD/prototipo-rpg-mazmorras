# ============================================================
# LA SEMILLA FIJA DE LAS PRUEBAS (06/12, el jefe: "las que usen efectos con prob de entrar, con una semilla fija").
# tools/pasar_pruebas.py pone DO_SEMILLA en el entorno de cada prueba (y la heredan la sala y el jugador B que lance). Con ella
# el azar del juego sale igual en cada pasada; sin ella (el juego de verdad), azar de siempre.
# OJO: la semilla fija los dados, pero si el orden de las cosas depende del ritmo (fotogramas, red), una tirada puede caer en
# otra cosa. Para mirar que un nodo hace lo suyo, ademas, probabilidad 1 y StatusEffects.techo = 1.
# NO para lo que tiene que ser distinto en cada proceso (identidad, numeros de sesion): esos siguen con randomize().
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted


static func semilla() -> int:
	return int(OS.get_environment("DO_SEMILLA")) if OS.has_environment("DO_SEMILLA") else -1


# El azar de todo el juego (randf, randi, pick_random, shuffle...): fijo en las pruebas, al azar en el juego.
static func azar() -> void:
	var s: int = semilla()
	if s >= 0:
		seed(s)
	else:
		randomize()


# Al arrancar (Game._ready). En las pruebas, ademas del azar fijo, SIN EL TECHO DEL 95 % de los estados (StatusEffects.techo):
# una prueba que pone "prob 1" para mirar que un nodo haga lo suyo fallaba 1 de cada 20 (prueba_arbol_pulso, _rocio...).
# Ninguna prueba mira el techo en si; la que quiera, que lo ponga ella (StatusEffects.techo = StatusEffects.PROB_TECHO).
static func al_arrancar() -> void:
	azar()
	if semilla() >= 0:
		StatusEffects.techo = 1.0


# Un RandomNumberGenerator propio: fijo en las pruebas (con 'extra' para que dos generadores no saquen lo mismo).
static func azar_rng(rng: RandomNumberGenerator, extra: int = 0) -> void:
	var s: int = semilla()
	if s >= 0:
		rng.seed = s + extra
	else:
		rng.randomize()

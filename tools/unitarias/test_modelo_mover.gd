extends "res://tools/unitarias/caso.gd"
# Cubre: res://scripts/core/mover/modelo_mover.gd
# EL MOVIMIENTO SIN NODO (07/12, paso 1 de la posicion como los competitivos): las mismas cuentas que hacia player.gd, para
# que la sala pueda mover el cuerpo de cada jugador igual que su juego.

const M := preload("res://scripts/core/mover/modelo_mover.gd")
const P := {"walk": 100.0, "sneak": 0.5, "run": 1.6, "mult": 1.0, "freno": 1.0, "golpeando": false}


func test_andar_correr_y_sigilo() -> void:
	var d := Vector2.RIGHT
	igual(M.velocidad(d, false, false, false, P)["vel"], Vector2(100, 0), "andando, a su paso")
	igual(M.velocidad(d, true, false, false, P)["vel"], Vector2(160, 0), "corriendo, x1,6")
	igual(int(M.velocidad(d, true, false, false, P)["modo"]), M.Modo.CORRER, "y en modo correr")
	igual(M.velocidad(d, true, true, false, P)["vel"], Vector2(50, 0), "con sigilo no se corre aunque pulses correr")
	igual(M.velocidad(d, true, false, true, P)["vel"], Vector2(50, 0), "agotado, el grupo se arrastra")
	cierto(not bool(M.velocidad(Vector2.ZERO, true, false, false, P)["corre"]), "quieto no corre")


func test_lo_que_frena_va_en_la_cola() -> void:
	var p: Dictionary = P.duplicate()
	p["mult"] = 0.8
	p["freno"] = 0.5
	igual(M.velocidad(Vector2.RIGHT, true, false, false, p)["vel"], Vector2(64, 0), "correr x peso x suelo")
	cierto(float(M.velocidad(Vector2.RIGHT, true, false, false, p)["vel"].x) > float(M.velocidad(Vector2.RIGHT, false, false, false, p)["vel"].x),
		"correr sigue siendo mas rapido que andar")
	p["golpeando"] = true
	igual(M.velocidad(Vector2.RIGHT, true, false, false, p)["vel"], Vector2.ZERO, "dando un espadazo, plantado")


func test_el_aguante() -> void:
	var p := {"max": 100.0, "gasto": 50.0, "regen": 10.0, "recupera": 0.5}
	var a: Array = M.aguante(100.0, false, true, 1.0, p)
	igual(a, [50.0, false], "corriendo con peligro gasta")
	a = M.aguante(10.0, false, true, 1.0, p)
	igual(a, [0.0, true], "al vaciarse, agotado")
	a = M.aguante(40.0, true, false, 1.0, p)
	igual(a, [50.0, false], "se sale de agotado al recuperar la mitad")
	a = M.aguante(30.0, true, false, 1.0, p)
	igual(a, [40.0, true], "antes, aun agotado")
	igual(M.aguante(95.0, false, false, 1.0, p), [100.0, false], "no pasa del maximo")

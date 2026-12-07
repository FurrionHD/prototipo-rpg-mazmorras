extends "res://tools/unitarias/caso.gd"
# Cubre: res://scripts/actors/player/interpolar_red.gd
# A LOS DEMAS SE LES VE ~100 ms EN EL PASADO, entre las dos posiciones que rodean ese instante (07/12, paso 5 de la posicion).

const I := preload("res://scripts/actors/player/interpolar_red.gd")


func test_entre_dos_puntos() -> void:
	var i = I.new()
	igual(i.donde(1000), Vector2.INF, "sin nada, en ningun sitio")
	i.meter(Vector2(0, 0), 1000)
	i.meter(Vector2(100, 0), 1100)
	igual(i.donde(1150), Vector2(50, 0), "100 ms en el pasado: a mitad de camino")
	igual(i.donde(1100), Vector2(0, 0), "justo en el primero")
	igual(i.donde(1300), Vector2(100, 0), "si no llega nada nuevo, se queda en el ultimo (no adivina)")


func test_paquete_tarde() -> void:
	var i = I.new()
	i.meter(Vector2(0, 0), 1000)
	i.meter(Vector2(10, 0), 1016)
	i.meter(Vector2(20, 0), 1032)
	# llega tarde el siguiente: mientras tanto sigue andando por lo que ya tenia
	var a: Vector2 = i.donde(1120)
	var b: Vector2 = i.donde(1128)
	cierto(b.x >= a.x and b.x <= 20.0, "sigue avanzando sin saltar (%s -> %s)" % [a, b])
	i.meter(Vector2(40, 0), 1200)
	cierto(i.donde(1250).x > 20.0, "y al llegar, continua desde alli")


func test_vaciar_tras_un_salto() -> void:
	var i = I.new()
	i.meter(Vector2(0, 0), 1000)
	i.vaciar()
	i.meter(Vector2(500, 0), 1010)
	igual(i.donde(1200), Vector2(500, 0), "tras vaciar, solo cuenta lo nuevo")

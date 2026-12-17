# Guion de B: entra y sale por las escaleras cuando A lo dice (prueba_escaleras_dos_guion.gd). Con la pantalla de carga
# puesta aunque no haya ventana: es la que hace que tarde lo que tarda de verdad.
extends "res://tools/prueba_town_dos_comun.gd"


func _ready() -> void:
	prefijo = "[B] "
	Cargando.forzar_sin_ventana = true
	await _esperar(0.5)
	if (await entrar_en_la_sala()).is_empty():
		print("[B] RESULTADO: FALLAN %d" % maxi(1, fallos.size()))
		get_tree().quit(1)
		return
	await esperar_fase(1, 180.0)
	await _a("piso:1")
	await esperar_fase(2, 180.0)
	await _a("pueblo")
	await esperar_fase(3, 180.0)
	await _a("piso:1")
	await esperar_fase(4, 180.0)
	await _a("pueblo")
	await esperar_fase(9, 60.0)
	print("[B] RESULTADO: ", "TODO PASA" if fallos.is_empty() else "FALLAN %d" % fallos.size())
	Net.desconectar()
	await _esperar(1.0)
	get_tree().quit(0 if fallos.is_empty() else 1)


func _a(lugar: String) -> void:
	if lugar == "pueblo":
		Net.pisos.viajar_al_pueblo(true)
	else:
		Net.pisos.solicitar_entrar(1)
	var t := 0.0
	while (Net._mi_lugar != lugar or Cargando.visible_ahora()) and t < 40.0:
		await _esperar(0.25)
		t += 0.25
	_ok(Net._mi_lugar == lugar, "llego a " + lugar)
	await _esperar(1.5)

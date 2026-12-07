# EL ESCUDO DE LUZ POR RED, guion del JUGADOR B (ver prueba_escudo_luz_red_guion.gd).
extends "res://tools/prueba_town_dos_comun.gd"


func _ready() -> void:
	prefijo = "[B] "
	await _esperar(0.5)
	if (await entrar_en_la_sala()).is_empty():
		print("[B] RESULTADO: FALLAN %d" % maxi(1, fallos.size()))
		get_tree().quit(1)
		return
	await esperar_fase(1, 120.0)
	var yo: PersonajeData = Game.grupo.lider()
	yo.current_hp = -1.0   # la vida llena: toda la cura sobra
	yo.escudo_luz = 0.0
	print("[B] dato listo=1")
	var t := 0.0
	while yo.escudo_luz <= 0.0 and t < 25.0:
		await _esperar(0.25)
		t += 0.25
	print("[B] dato escudo=%d" % int(yo.escudo_luz))
	# El dibujo de la cura que manda la sala (net_ficha._pinta_apoyo -> CuraEnCurso sobre mi cuerpo)
	var t0 := 0.0
	var aviso := false
	while t0 < 5.0 and not aviso:
		aviso = preload("res://scripts/core/game/magia_mapa.gd").pintadas > 0
		await _esperar(0.1)
		t0 += 0.1
	print("[B] dato aviso=%d" % (1 if aviso else 0))
	print("[B] dato tope=%d" % int(ceilf(yo.escudo_luz_max)))
	var jugador: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	t = 0.0
	var halo := false
	while t < 8.0 and not halo:
		halo = jugador != null and CapaPixel.hijo_de(jugador, "EscudoLuzMapa") != null
		await _esperar(0.25)
		t += 0.25
	print("[B] dato halo=%d" % (1 if halo else 0))
	await esperar_fase(9, 120.0)
	print("[B] RESULTADO: %s" % ("TODO PASA" if fallos.is_empty() else "FALLAN %d" % fallos.size()))
	get_tree().quit()

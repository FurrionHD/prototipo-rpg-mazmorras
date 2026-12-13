# HERRAMIENTA (CON VENTANA). LO QUE SE LLEVA PUESTO SE MUEVE CON EL CUERPO (13/12): corona y capa del Vacio, halo y alas de la luz, alas y
# cuernos de la sombra, los tres a la vez haciendo los MISMOS gestos del juego (sujecion.gd).
#   python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 60 res://tools/lamina_puestos.tscn
extends "res://tools/lamina_ataques_vacio.gd"

const LUZ := preload("res://scripts/fx/escudo_luz.gd")
const SOMBRA := preload("res://scripts/fx/escudo_sombra.gd")


func _tres(mira: Vector2, arma: String) -> Array:
	var out: Array = []
	for i in 3:
		var d: Dictionary = _heraldo(Vector2(-84 + 84 * i, 20), mira, arma, i == 0)
		if i > 0:
			var caja := Rect2(-11, PoseJugador.PIES_BAJO_NODO - 42, 22, 43)
			(LUZ if i == 1 else SOMBRA).poner(d["n"], caja, i)
		out.append(d)
	return out


func _video() -> void:
	seed(7)
	var cam: Camera2D = get_viewport().get_camera_2d()
	cam.zoom = Vector2(4.8, 4.8)
	await _s(0.3)
	# 1) andando y corriendo, en las cuatro direcciones
	for par in [[Vector2.DOWN, "de frente"], [Vector2.RIGHT, "de lado"], [Vector2(-1, 1), "en diagonal"], [Vector2.UP, "de espaldas"]]:
		var ds: Array = _tres(par[0], "espada_larga")
		_texto.text = "Quieto, andando y corriendo, %s" % par[1]
		await _s(0.9)
		for modo in [1, 2]:
			for d in ds:
				d["m"].animar(PoseJugador.animacion(par[0], modo, true, false, true))
			await _s(1.2)
		_limpia()
	# 2) los gestos de verdad
	for g in [["espada_larga", "pesado_larga", "Tajo pesado"], ["mandoble", "molinete", "Molinete"], ["hacha_grande", "hendedura_2m", "Hendedura"],
			["martillo_grande", "clavar", "Temblor"], ["estoque", "estocada_honda", "Estocada penetrante"], ["mandoble", "grito", "Grito de guerra"]]:
		for mira in [Vector2.RIGHT, Vector2.DOWN]:
			var ds2: Array = _tres(mira, g[0])
			await _s(0.35)
			for k in 2:
				Engine.time_scale = 0.35 if k == 1 else 1.0
				_texto.text = str(g[2]) + ("   (despacio)" if k == 1 else "")
				for d in ds2:
					_gesticular(d, g[1])
				await _s(1.1 if g[1] != "molinete" else 1.5)
			Engine.time_scale = 1.0
			_limpia()
	get_tree().quit(0)

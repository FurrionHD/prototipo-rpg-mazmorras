# PRUEBA: el suelo del mapa (M) horneado en una imagen (optimizacion 1D, 16/10/2026; ver map_menu._textura_suelo).
#  1) La imagen tiene K px por celda (mapa_plano.K) y el suelo explorado en su sitio, y nada mas.
#  2) Se recuerda: mismo piso y misma libreta = la misma textura.
#  4) La rueda acerca a lo que apuntas, arrastrando se mueve sin salirse, y al cambiar de piso vuelve entero.
#  3) Al cartografiar otra vez (Array nuevo, con mas celdas) se rehace.
extends Node

const Plano := preload("res://scripts/ui/mapa_plano.gd")

var fallos := 0

func _ok(c: bool, t: String) -> void:
	print(("[PASA] " if c else "[FALLA] ") + t)
	if not c:
		fallos += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var men = load("res://scripts/ui/map_menu.gd").new()
	add_child.call_deferred(men)
	await get_tree().process_frame
	await get_tree().process_frame
	var suelo: Array = []
	for x in range(3, 40):
		for y in range(5, 9):
			suelo.append(Vector2i(x, y))
	suelo.append(Vector2i(0, 0))
	suelo.append(Vector2i(59, 44))
	var snap := {"ancho": 60, "alto": 45, "suelo": suelo, "vivos": [], "agotados": {}}
	var tex: Texture2D = men._textura_suelo(3, snap)
	var img: Image = tex.get_image()
	# (09/12) Desde el 08/12 el plano va en pergamino y pixel art (scripts/ui/mapa_plano.gd): K px por celda y el contorno
	# SUAVE de la cueva, asi que se mira el CENTRO de cada celda: dentro del suelo, color de suelo; lejos, papel.
	var K: int = Plano.K
	var centro := func(im: Image, c: Vector2i) -> Color: return im.get_pixel(c.x * K + K / 2, c.y * K + K / 2)
	var es_suelo := func(col: Color) -> bool:
		for k in ["suelo", "suelo_borde"]:
			var c: Color = Plano.PERGAMINO[k]
			if absf(col.r - c.r) < 0.01 and absf(col.g - c.g) < 0.01 and absf(col.b - c.b) < 0.01 and col.a > 0.99:
				return true
		return false
	_ok(img.get_size() == Vector2i(60 * K, 45 * K), "%d px por celda (%s)" % [K, str(img.get_size())])
	var dentro_bien := true
	for x in range(5, 38):   # el interior del bloque de suelo (sin sus bordes, que el contorno suaviza)
		for y in range(6, 8):
			if not es_suelo.call(centro.call(img, Vector2i(x, y))):
				dentro_bien = false
	_ok(dentro_bien, "el suelo explorado, con su color de suelo")
	var fuera_bien := true
	for c in [Vector2i(50, 20), Vector2i(20, 30), Vector2i(55, 5)]:
		if es_suelo.call(centro.call(img, c)):
			fuera_bien = false
	_ok(fuera_bien, "y lo no explorado, sin suelo")
	_ok(men._textura_suelo(3, snap) == tex, "la misma libreta: la misma textura (recordada)")
	var nuevo: Array = suelo.duplicate()
	for x in range(40, 47):
		for y in range(5, 9):
			nuevo.append(Vector2i(x, y))
	var snap2 := {"ancho": 60, "alto": 45, "suelo": nuevo, "vivos": [], "agotados": {}}
	var tex2: Texture2D = men._textura_suelo(3, snap2)
	_ok(tex2 != tex and es_suelo.call(centro.call(tex2.get_image(), Vector2i(43, 6))), "libreta nueva: textura rehecha con las celdas nuevas")
	# 4) por los eventos de verdad, desde la ventana
	Game.mapa_visto.mapa_visible()[3] = snap
	men._toggle()
	men._ver_piso(3)
	await get_tree().process_frame
	await get_tree().process_frame
	var punto: Vector2 = men._zoom.ventana.get_global_rect().get_center() + Vector2(60, 40)
	var bajo := func() -> Vector2:
		var g: Array = men._geometria(snap)
		return (punto - g[0]) / float(g[1])
	var entero: Array = men._geometria(snap)
	var antes: Vector2 = bajo.call()
	for i in 3:
		_boton(MOUSE_BUTTON_WHEEL_UP, true, punto)
		await get_tree().process_frame
	_ok(float(men._geometria(snap)[1]) > float(entero[1]) * 1.5, "la rueda acerca (%.1f -> %.1f px por celda)" % [entero[1], men._geometria(snap)[1]])
	# (por el lado en que sobra hoja se queda centrado: se mira el otro)
	var llena: Vector2 = Plano.explorado(snap).size * float(entero[1]) / men._zoom.ventana.size
	var eje: int = 0 if llena.x > llena.y else 1
	_ok(absf(antes[eje] - (bajo.call() as Vector2)[eje]) < 0.1, "y lo que apuntas se queda bajo el raton")
	_boton(MOUSE_BUTTON_LEFT, true, punto)
	var o1: Vector2 = men._geometria(snap)[0]
	_mover(punto + Vector2(-30, 0), Vector2(-30, 0))
	await get_tree().process_frame
	_ok((men._geometria(snap)[0] - o1).is_equal_approx(Vector2(-30, 0)), "arrastrando se mueve con el raton")
	for i in 40:
		_mover(punto, Vector2(-300, 0))
		await get_tree().process_frame
	var fin: Array = men._geometria(snap)
	var borde: float = fin[0].x + Plano.explorado(snap).end.x * float(fin[1])
	_ok(borde >= men._zoom.ventana.get_global_rect().end.x - 1.0, "y no se puede sacar de la hoja")
	_boton(MOUSE_BUTTON_LEFT, false, punto)
	var o2: Vector2 = men._geometria(snap)[0]
	_mover(punto + Vector2(50, 0), Vector2(50, 0))
	await get_tree().process_frame
	_ok(men._geometria(snap)[0] == o2, "al soltar, quieto")
	men._ver_piso(3)
	_ok(men._geometria(snap) == entero, "al cambiar de piso, otra vez entero")
	print("[mapa] RESULTADO: ", "FIN: TODO BIEN" if fallos == 0 else "FALLAN %d" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)


func _boton(b: int, pulsado: bool, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = pulsado
	e.position = p
	e.global_position = p
	get_viewport().push_input(e, true)


func _mover(p: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(e, true)

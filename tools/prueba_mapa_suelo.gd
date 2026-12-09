# PRUEBA: el suelo del mapa (M) horneado en una imagen (optimizacion 1D, 16/10/2026; ver map_menu._textura_suelo).
#  1) La imagen tiene K px por celda (mapa_plano.K) y el suelo explorado en su sitio, y nada mas.
#  2) Se recuerda: mismo piso y misma libreta = la misma textura.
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
	print("[mapa] RESULTADO: ", "FIN: TODO BIEN" if fallos == 0 else "FALLAN %d" % fallos)
	get_tree().quit(0 if fallos == 0 else 1)

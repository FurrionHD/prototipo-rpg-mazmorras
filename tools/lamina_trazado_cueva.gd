# HERRAMIENTA (sin ventana): la LAMINA DEL TRAZADO NUEVO (07/12; memoria mazmorras-organicas-y-mapa-bonito). Tres pisos, cada
# uno con el trazado de AHORA (DungeonGenerator, izquierda) y el de CUEVA (scripts/world/trazado_cueva.gd, derecha), con la
# misma semilla y tamaño. Roca oscura, salas claras (un tono por sala), pasillos mas apagados, la BOCA (primera sala) en
# verde y las ANCLAS de las zonas secretas (pared exterior) en rojo.
#   godot --headless --path . res://tools/lamina_trazado_cueva.tscn   (sale en <proyecto>/material/mazmorra/trazado)
extends Node

const _TCueva := preload("res://scripts/world/trazado_cueva.gd")
const PX := 8
# [semilla, ancho, alto, salas, sala_min, sala_max, pasillo] (piso 1 y dos mas hondos, que crecen)
const PISOS := [[1234, 100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3],
	[777, 116, 70, 18, Vector2i(9, 7), Vector2i(18, 12), 3],
	[4242, 134, 80, 24, Vector2i(10, 8), Vector2i(18, 12), 4]]


func _ready() -> void:
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/trazado")
	DirAccess.make_dir_recursive_absolute(salida)
	var filas: Array = []
	for p in PISOS:
		var viejo := DungeonGenerator.new()
		viejo.generar(p[1], p[2], p[0], p[3], p[4], p[5], p[6])
		var nuevo = _TCueva.new()
		nuevo.trazar(p[1], p[2], p[0], p[3], p[4], p[5], p[6])
		print("[trazado] semilla %d: ahora %d salas; cueva %d salas, %d conexiones (%d bucles), %d anclas" % [
			p[0], viejo.salas.size(), nuevo.salas.size(), nuevo.conexiones.size(), nuevo.bucles, nuevo.anclas.size()])
		filas.append([_pintar(nuevo.ancho, nuevo.alto, nuevo.solido, nuevo.zona_de, nuevo.zonas, nuevo.anclas,
				nuevo.centros[0] if not nuevo.centros.is_empty() else Vector2i(-1, -1)),
			_suave(nuevo.ancho, nuevo.alto, nuevo.solido)])
	var w: int = 0
	var h: int = 0
	for f in filas:
		w = maxi(w, (f[0] as Image).get_width() + (f[1] as Image).get_width() + 3 * PX * 2)
		h += (f[0] as Image).get_height() + PX * 2
	var hoja := Image.create(w, h, false, Image.FORMAT_RGBA8)
	hoja.fill(Color(0.1, 0.1, 0.12))
	var y: int = 0
	for f in filas:
		hoja.blit_rect(f[0], Rect2i(Vector2i.ZERO, (f[0] as Image).get_size()), Vector2i(PX * 2, y))
		hoja.blit_rect(f[1], Rect2i(Vector2i.ZERO, (f[1] as Image).get_size()), Vector2i((f[0] as Image).get_width() + PX * 4, y))
		y += (f[0] as Image).get_height() + PX * 2
	hoja.save_png(salida + "/hoja.png")
	print("[trazado] FIN en ", salida)
	get_tree().quit(0)


func _pintar(an: int, al: int, solido: PackedByteArray, zona_de: PackedInt32Array, zonas: Array, anclas: Array, boca: Vector2i) -> Image:
	var img := Image.create(an * PX, al * PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.14, 0.13))
	for yy in al:
		for xx in an:
			var i: int = yy * an + xx
			if solido[i] == 1:
				continue
			var z: int = zona_de[i]
			var col := Color(0.55, 0.5, 0.42)
			if z >= 0 and String(zonas[z]["tipo"]) == "sala":
				col = Color.from_hsv(fmod(float(z) * 0.137, 1.0), 0.25, 0.78)
			img.fill_rect(Rect2i(xx * PX, yy * PX, PX, PX), col)
	if boca.x >= 0:
		img.fill_rect(Rect2i(boca.x * PX - PX, boca.y * PX - PX, PX * 3, PX * 3), Color(0.3, 0.9, 0.35))
	for a in anclas:
		img.fill_rect(Rect2i((a as Vector2i).x * PX - PX, (a as Vector2i).y * PX - PX, PX * 3, PX * 3), Color(0.95, 0.25, 0.25))
	return img


# (07/12) EL CONTORNO FINO, SIN ESCALONES DE CELDA (el jefe: "va escalonado igualmente"): el suelo es un campo (1 suelo,
# 0 roca) en el centro de cada celda, SUAVIZADO con pesos que bajan con la distancia (radio ~1,5 celdas) y con un poco de
# ruido; el borde es donde ese campo cruza 0,5: una curva que pasa entre las celdas, dibujada a escalones de un pixel.
const SUAVE_R := 1.5
const SUAVE_RUIDO := 0.12

func _suave(an: int, al: int, solido: PackedByteArray) -> Image:
	var img := Image.create(an * PX, al * PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.14, 0.13))
	var ruido := FastNoiseLite.new()
	ruido.seed = 99
	ruido.frequency = 0.08
	var rad: int = ceili(SUAVE_R) + 1
	for py in al * PX:
		for px in an * PX:
			var fx: float = (float(px) + 0.5) / float(PX) - 0.5
			var fy: float = (float(py) + 0.5) / float(PX) - 0.5
			var cx: int = roundi(fx)
			var cy: int = roundi(fy)
			var suma: float = 0.0
			var pesos: float = 0.0
			for dy in range(-rad, rad + 1):
				for dx in range(-rad, rad + 1):
					var x: int = cx + dx
					var y: int = cy + dy
					var d2: float = (float(x) - fx) * (float(x) - fx) + (float(y) - fy) * (float(y) - fy)
					var w: float = exp(-d2 / (SUAVE_R * SUAVE_R * 0.5))
					var v: float = 0.0
					if x >= 0 and y >= 0 and x < an and y < al and solido[y * an + x] == 0:
						v = 1.0
					suma += v * w
					pesos += w
			var f: float = suma / pesos + ruido.get_noise_2d(float(px), float(py)) * SUAVE_RUIDO
			if f > 0.5:
				img.set_pixel(px, py, Color(0.62, 0.56, 0.47))
	return img

# HERRAMIENTA (sin ventana): EL PLANO DE LAS RUINAS (09/12, fase 1 de las zonas secretas; scripts/world/ruinas_trazado.gd).
# Varios pisos con DungeonGenerator de verdad y las ruinas encendidas: la roca oscura, la cueva clara (un tono por sala),
# las ruinas del color de su estilo (A gris azulado, B arena, C verde musgo), su pasillo inicial mas apagado y el TAPON en
# rojo. Las franjas nuevas se ven porque el mapa crece por esos lados.
#   godot --headless --path . res://tools/lamina_ruinas_trazado.tscn   (sale en <proyecto>/material/mazmorra/ruinas)
extends Node

const _TRuinas := preload("res://scripts/world/ruinas_trazado.gd")
const PX := 5
# [semilla, ancho, alto, salas, sala_min, sala_max, pasillo] (los de la lamina del trazado de cueva)
const PISOS := [[1234, 100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3],
	[777, 116, 70, 18, Vector2i(9, 7), Vector2i(18, 12), 3],
	[4242, 134, 80, 24, Vector2i(10, 8), Vector2i(18, 12), 4],
	[99, 100, 60, 14, Vector2i(8, 6), Vector2i(18, 12), 3]]
const ESTILO := [Color(0.62, 0.66, 0.8), Color(0.86, 0.72, 0.5), Color(0.45, 0.66, 0.45)]


func _ready() -> void:
	_TRuinas.encendidas = true
	var salida: String = ProjectSettings.globalize_path("res://material/mazmorra/ruinas")
	DirAccess.make_dir_recursive_absolute(salida)
	var imgs: Array = []
	for p in PISOS:
		var g := DungeonGenerator.new()
		g.generar(p[1], p[2], p[0], p[3], p[4], p[5], p[6])
		var txt: Array = []
		for r in g.ruinas:
			txt.append("%s: %d salas, %d celdas, estilo %s" % [r["lado"], (r["salas"] as Array).size(), (r["celdas"] as Array).size(), "ABC"[int(r["estilo"])]])
		print("[ruinas] semilla %d: %dx%d -> %dx%d, %d ruinas  %s" % [p[0], p[1], p[2], g.ancho, g.alto, g.ruinas.size(), str(txt)])
		imgs.append(_pintar(g))
	var w: int = 0
	var h: int = 0
	for im in imgs:
		w = maxi(w, (im as Image).get_width())
		h += (im as Image).get_height() + PX * 4
	var hoja := Image.create(w + PX * 4, h, false, Image.FORMAT_RGBA8)
	hoja.fill(Color(0.08, 0.08, 0.1))
	var y: int = 0
	for im in imgs:
		hoja.blit_rect(im, Rect2i(Vector2i.ZERO, (im as Image).get_size()), Vector2i(PX * 2, y))
		y += (im as Image).get_height() + PX * 4
	hoja.save_png(salida + "/plano_ruinas.png")
	print("[ruinas] FIN en ", salida)
	get_tree().quit(0)


func _pintar(g: DungeonGenerator) -> Image:
	var img := Image.create(g.ancho * PX, g.alto * PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.14, 0.13))
	for yy in g.alto:
		for xx in g.ancho:
			var i: int = yy * g.ancho + xx
			if g.solido[i] == 1:
				continue
			var z: int = g.zona_de[i]
			var col := Color(0.5, 0.47, 0.42)
			if z >= 0 and String(g.zonas[z]["tipo"]) == "sala":
				col = Color.from_hsv(fmod(float(z) * 0.137, 1.0), 0.2, 0.7)
			img.fill_rect(Rect2i(xx * PX, yy * PX, PX, PX), col)
	for r in g.ruinas:
		var col: Color = ESTILO[int(r["estilo"])]
		for c in r["celdas"]:
			img.fill_rect(Rect2i((c as Vector2i) * PX, Vector2i(PX, PX)), col)
		for c in r["pasillo"]:
			img.fill_rect(Rect2i((c as Vector2i) * PX, Vector2i(PX, PX)), col.darkened(0.35))
		for c in r["tapon"]:
			img.fill_rect(Rect2i((c as Vector2i) * PX, Vector2i(PX, PX)), Color(0.95, 0.2, 0.2))
	return img

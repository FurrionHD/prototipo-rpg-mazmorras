# HERRAMIENTA (CON VENTANA). La lamina del VIENTO DE ESCARCHA de la Barrida helada (06/12) para su visto bueno: el Rocio
# de siempre (la lluvia) y, al acabar, el viento que barre la misma franja; tu en azul, tres enemigos en rojo en la linea.
# Dos direcciones (a la derecha y en diagonal hacia abajo). Saca una foto por momento y la hoja entera (hoja_<dir>.png).
#   LAMINA_SALIDA=C:/Users/dasui/Desktop/ataques_mapa/viento_hielo godot --path . res://tools/lamina_viento_hielo.tscn
extends Node2D

const LARGO := 200.0
const ANCHO := 40.0
const FOTOS := [0.3, 0.9, 1.3, 1.45, 1.6, 1.75, 1.9, 2.05, 2.25, 2.5, 2.9, 3.6]
const COLS := 4
const ZOOM := 5.0
const RECORTE := Vector2(128, 72)   # lo que se queda de cada foto alrededor del centro (en px del mundo)
const _TViento := preload("res://scripts/fx/magia_aire/viento_hielo.gd")   # sale cuando dice el juego (t_espera)
const DIRS := {"este": Vector2(1, 0), "sureste": Vector2(1, 0.6)}

var _pj: Vector2 = Vector2(-100, 0)
var _enes: Array = []


class Escena extends Node2D:
	var pj: Vector2
	var enes: Array = []

	func _draw() -> void:
		for x in range(-30, 30):
			for y in range(-20, 20):
				var c: Color = Color(0.2, 0.19, 0.21) if (x + y) % 2 == 0 else Color(0.17, 0.16, 0.18)
				draw_rect(Rect2(Vector2(x, y) * 16.0, Vector2(16, 16)), c)
		for e in enes:
			_cuerpo(e, Color(0.8, 0.25, 0.25))
		_cuerpo(pj, Color(0.3, 0.5, 0.95))

	func _cuerpo(pie: Vector2, col: Color) -> void:
		draw_rect(Rect2(pie - Vector2(7, 22), Vector2(14, 22)), col)
		draw_rect(Rect2(pie - Vector2(5, 30), Vector2(10, 9)), col.lightened(0.2))


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(ZOOM, ZOOM)
	cam.position = Vector2(0, 10)
	add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _correr() -> void:
	var salida: String = OS.get_environment("LAMINA_SALIDA")
	if salida == "":
		salida = "C:/Users/dasui/Desktop/ataques_mapa/viento_hielo"
	DirAccess.make_dir_recursive_absolute(salida)
	for nombre in DIRS:
		var dir: Vector2 = (DIRS[nombre] as Vector2).normalized()
		var esc := Escena.new()
		esc.z_index = -100
		esc.pj = _pj
		for d in [55.0, 110.0, 170.0]:
			esc.enes.append(_pj + dir * d)
		add_child(esc)
		var f := CombatFormas.linea(_pj, dir, LARGO, ANCHO)
		var fv := CombatFormas.linea(_pj, dir, LARGO, ANCHO)
		fv.puntos = esc.enes.duplicate()
		# como en la pelea (SueloRoto MAGIA_LLUVIA_VIENTO): la lluvia y el viento detras, que se lleva su nube
		var lluvia := _TViento.lanzar(self, fv, 11, 0.0)
		var viento = null
		var fotos: Array = []
		var t0: int = Time.get_ticks_msec()
		for k in FOTOS.size():
			while (Time.get_ticks_msec() - t0) / 1000.0 < FOTOS[k]:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = _recorte(get_viewport().get_texture().get_image())
			img.save_png("%s/%s_%02d.png" % [salida, nombre, k])
			fotos.append(img)
		_hoja(fotos, "%s/hoja_%s.png" % [salida, nombre])
		for n in [lluvia, viento, esc]:
			if is_instance_valid(n):
				n.queue_free()
		await get_tree().create_timer(0.3).timeout
	print("[lamina] FIN en ", salida)
	get_tree().quit(0)


# Solo el trozo de la franja (la ventana es mucho mas grande que el efecto).
func _recorte(img: Image) -> Image:
	var c: Vector2 = Vector2(img.get_width(), img.get_height()) * 0.5
	var med: Vector2 = RECORTE * ZOOM
	return img.get_region(Rect2i(Vector2i(c - med), Vector2i(med * 2.0)))


# La hoja: las fotos en filas de COLS, en el orden en que pasan, con el segundo escrito encima.
func _hoja(fotos: Array, ruta: String) -> void:
	var w: int = (fotos[0] as Image).get_width()
	var h: int = (fotos[0] as Image).get_height()
	var filas: int = ceili(float(fotos.size()) / float(COLS))
	var hoja := Image.create(w * COLS, h * filas, false, Image.FORMAT_RGBA8)
	for i in fotos.size():
		var img: Image = fotos[i]
		img.convert(Image.FORMAT_RGBA8)
		hoja.blit_rect(img, Rect2i(0, 0, w, h), Vector2i((i % COLS) * w, (i / COLS) * h))
	hoja.save_png(ruta)

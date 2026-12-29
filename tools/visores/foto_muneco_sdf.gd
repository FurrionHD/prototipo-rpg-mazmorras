# HERRAMIENTA (27/12). No forma parte del juego. Fuera de pantalla:
#   python tools/fuera_de_pantalla.py 240 log.txt --path . res://tools/visores/foto_muneco_sdf.tscn
# EL MUÑECO DEL JUEGO, VIEJO CONTRA NUEVO (pasos 2 y 3 del plan de meter los personajes SDF): monta varios personajes con
# MunecoJugador, con las capas viejas (CapasSdf.activo = false) y con las nuevas, y los fotografia en las 8 direcciones en
# guardia, andando y quieto. Pinta tambien los puntos del esqueleto nuevo (cabeza, hombros, manos) para ver que caen bien.
# Deja tools/salida/sdf/juego_prueba/<caso>.png  (fila de arriba: viejo; abajo: nuevo).
extends Node2D

const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")
const Anclas = preload("res://scripts/fx/anclas_muneco.gd")
const CARPETA := "res://tools/salida/sdf/juego_prueba/"
const CELDA := 128         # pixeles de cada foto
const ESC := 1.6           # el muñeco, ampliado (ventana pequeña: no hace falta mas)
const ANIMS := ["guardia", "guardia_and", "idle"]

var _vista: SubViewport


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	_vista = SubViewport.new()
	_vista.size = Vector2i(CELDA, CELDA)
	_vista.transparent_bg = false
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vista)
	var casos := [
		["punos_ropa", "", "", []],
		["espada_corta", "espada_corta", "", []],
		["espada_corta_escudo_hierro", "espada_corta", "escudo_normal", ["hierro_casco", "hierro_pecho", "hierro_manos", "hierro_pantalones", "hierro_botas"]],
		["mandoble_cuero", "mandobles", "", ["cuero_pecho", "cuero_pantalones", "cuero_botas"]],
		["dagas", "daga", "daga", []],
		["arco", "arco", "", []],
	]
	for c in casos:
		await _caso(c[0], c[1], c[2], c[3])
	print("FOTOS HECHAS")
	get_tree().quit()


func _personaje(arma: String, off: String, armadura: Array) -> PersonajeData:
	var pj := PersonajeData.new()
	pj.poner_pieza("pelo", "corto", Color(0.45, 0.28, 0.15))
	pj.poner_pieza("torso", "camisa", Color(0.25, 0.45, 0.70))
	pj.poner_pieza("piernas", "pantalon", Color(0.35, 0.30, 0.25))
	if arma != "":
		pj.equipped_main = load("res://resources/weapons/%s.tres" % arma)
	if off.begins_with("escudo"):
		pj.equipped_off = load("res://resources/shields/%s.tres" % off)
	elif off != "":
		pj.equipped_off = load("res://resources/weapons/%s.tres" % off)
	for a in armadura:
		var r: ArmorData = load("res://resources/armor/%s.tres" % a)
		pj.set("equipped_" + ["casco", "pecho", "manos", "pantalones", "botas"][int(r.slot)], r)
	return pj


func _caso(nombre: String, arma: String, off: String, armadura: Array) -> void:
	var filas: Array = []
	for nuevo in [false, true]:
		CapasSdf.activo = nuevo
		CapasSdf._hay_cache = -1
		var m := MunecoJugador.new()
		m.scale = Vector2.ONE * ESC
		m.position = Vector2(CELDA * 0.5, CELDA * 0.66)
		_vista.add_child(m)
		m.montar(_personaje(arma, off, armadura))
		var fila: Array = []
		for an in ANIMS:
			for d in 8:
				m.fijar("%s_%d" % [an, d], 1)
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var img: Image = _vista.get_texture().get_image()
				if nuevo:
					_marcar(img, m)
				fila.append(img)
		m.queue_free()
		filas.append(fila)
	var n: int = (filas[0] as Array).size()
	var hoja := Image.create(CELDA * n, CELDA * 2, false, Image.FORMAT_RGBA8)
	for f in 2:
		for k in n:
			var im: Image = filas[f][k]
			im.convert(Image.FORMAT_RGBA8)
			hoja.blit_rect(im, Rect2i(0, 0, CELDA, CELDA), Vector2i(k * CELDA, f * CELDA))
	hoja.save_png(ProjectSettings.globalize_path(CARPETA + nombre + ".png"))
	print("caso ", nombre, " config ", CapasSdf.config_de(_personaje(arma, off, armadura)))


# Los puntos del esqueleto nuevo encima de la foto (cabeza roja, hombros verdes, manos azules)
func _marcar(img: Image, m: MunecoJugador) -> void:
	var cfg: String = CapasSdf.config_del_muneco(m)
	var e: Dictionary = CapasSdf.puntos(cfg, m.anim_actual(), m._marco_actual())
	var cols := {"cabeza": Color.RED, "hombro_izq": Color.GREEN, "hombro_der": Color.GREEN, "mano_izq": Color.BLUE, "mano_der": Color.BLUE}
	for k in cols:
		if not e.has(k):
			continue
		var p: Vector2 = m.position + Vector2(e[k].x, e[k].y) * m.scale
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				var q := Vector2i(int(p.x) + dx, int(p.y) + dy)
				if q.x >= 0 and q.y >= 0 and q.x < CELDA and q.y < CELDA:
					img.set_pixelv(q, cols[k])

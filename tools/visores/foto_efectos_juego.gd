# ============================================================
#  foto_efectos_juego.gd -- HERRAMIENTA, no parte del juego (27/12, paso 5).
#  Los EFECTOS NUEVOS tal como salen en el juego: un muñeco de verdad con las capas nuevas hace su gesto y el modulo del
#  juego (scripts/fx/efectos_sdf.gd) lanza sus efectos a sus pies. Una tira de fotos por caso en
#  tools/salida/sdf/juego_prueba/efectos_<caso>.png. Fuera de pantalla:
#    python tools/fuera_de_pantalla.py 200 <log> --path . res://tools/visores/foto_efectos_juego.tscn
# ============================================================
extends Node2D

const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")
const EfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")
const CARPETA := "res://tools/salida/sdf/juego_prueba/"
var LADO := 200          # pixeles de cada foto (escala del juego x2 al guardar)
const FOTOS := 10
const PASO := 0.11         # segundos entre fotos

var _vista: SubViewport


func _ready() -> void:
	if OS.get_environment("CASO").begins_with("desgarro"):   # (29/12) el hacha vuela 149-190: foto mas grande
		LADO = 460
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CARPETA))
	_vista = SubViewport.new()
	_vista.size = Vector2i(LADO, LADO)
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vista)
	var fondo := ColorRect.new()
	fondo.color = Color8(46, 44, 52)
	fondo.size = Vector2(LADO, LADO)
	fondo.z_index = -100
	_vista.add_child(fondo)
	CapaPixel.de_vista(_vista)
	# [caso, arma, mano izquierda, gesto, direccion, elemento]
	var solo: String = OS.get_environment("CASO")   # uno solo, para mirarlo
	var casos := [
		["doble", "espada_corta", "", "doble", 1, 0],
		["doble_dual_fuego", "espada_corta", "espada_corta", "doble", 2, 1],
		["danza", "estoque", "", "danza", 2, 0],
		["demoledor_rayo", "maza_peq", "", "demoledor", 0, 3],
		["cruz_vacio", "espada_larga", "", "cruz", 3, 8],
		["perforante", "arco", "", "perforante", 2, 0],
		["h_alzar", "baston", "", "h_alzar", 1, 0],
		["senalar", "espada_corta", "", "senalar", 1, 0, 0.27],
		["desgarro", "hacha_grande", "", "desgarro", 2, 0, 0.17],
		["desgarro_sur", "hacha_grande", "", "desgarro", 1, 0, 0.17],
	]
	for c in casos:
		if solo != "" and c[0] != solo:
			continue
		await _caso(c[0], c[1], c[2], c[3], c[4], c[5], c[6] if c.size() > 6 else PASO)
	print("FOTOS HECHAS")
	get_tree().quit()


func _caso(nombre: String, arma: String, off: String, gesto: String, d: int, elem: int, paso: float) -> void:
	var pj := PersonajeData.new()
	pj.poner_pieza("pelo", "corto", Color(0.45, 0.28, 0.15))
	pj.poner_pieza("torso", "camisa", Color(0.25, 0.45, 0.70))
	pj.poner_pieza("piernas", "pantalon", Color(0.35, 0.30, 0.25))
	pj.equipped_main = load("res://resources/weapons/%s.tres" % arma)
	if off != "":
		pj.equipped_off = load("res://resources/weapons/%s.tres" % off)
	var m := MunecoJugador.new()
	m.position = Vector2(LADO * 0.5, LADO * 0.55)
	m.z_index = Game.Z_PERSONAJES
	m.z_as_relative = false
	_vista.add_child(m)
	m.montar(pj)
	var cfg: String = CapasSdf.config_del_muneco(m)
	await get_tree().process_frame
	m.animar("%s_%d" % [gesto, d])
	var dura: float = EfectosSdf.lanzar(_vista, m if gesto.begins_with("desgarro") else null, cfg, gesto, m.position + Vector2(0.0, PoseJugador.PIES_BAJO_NODO), d, elem)
	print("caso ", nombre, " config ", cfg, " anim ", m.anim_actual(), " efectos ", dura)
	var tira := Image.create(LADO * FOTOS, LADO, false, Image.FORMAT_RGBA8)
	for i in FOTOS:
		await get_tree().create_timer(paso).timeout
		await RenderingServer.frame_post_draw
		var im: Image = _vista.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		tira.blit_rect(im, Rect2i(0, 0, LADO, LADO), Vector2i(i * LADO, 0))
	tira.resize(LADO * FOTOS * 2, LADO * 2, Image.INTERPOLATE_NEAREST)
	tira.save_png(ProjectSettings.globalize_path(CARPETA + "efectos_" + nombre + ".png"))
	m.queue_free()
	await get_tree().create_timer(1.5).timeout   # que se borren los efectos de este caso

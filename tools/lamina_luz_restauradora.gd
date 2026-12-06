# HERRAMIENTA (CON VENTANA). La lamina de la LUZ RESTAURADORA con sus nodos nuevos (06/12) para su visto bueno, con los
# MUÑECOS DE VERDAD (tu personaje y tus compañeros, MunecoJugador) y slimes de verdad (SpritesEnemigo), no cuadrados (el
# jefe). No va por la sala: la sala solo calcula y manda la informacion al jugador, no pinta nada. Sale: la Luz de siempre
# (pilar y onda), el SUELO QUE SE QUEDA (luz_queda.gd: dos turnos en los que los tuyos que empiezan dentro se curan y se
# apaga del borde al centro) y el ESCUDO DE LUZ (escudo_luz.gd: halo y alas; para un golpe y al final se rompe).
#   LAMINA_SALIDA=C:/Users/dasui/Desktop/ataques_mapa/luz_restauradora godot --path . res://tools/lamina_luz_restauradora.tscn
extends Node2D

const Tactico = preload("res://scripts/ui/combat_tactico.gd")
const _TQueda := preload("res://scripts/fx/magia_mayor/luz_queda.gd")
const _TEscudo := preload("res://scripts/fx/escudo_luz.gd")
const SLIME := "res://scenes/actors/enemy/slime.tres"
const RADIO := 200.0
const COLS := 4
const ZOOM := 1.6
const RECORTE := Vector2(400, 225)
const FOTOS := [0.25, 0.6, 1.0, 1.5, 1.95, 2.15, 2.5, 2.65, 3.15, 3.5, 4.05, 4.5]
const SITIOS := [Vector2(-110, -40), Vector2(-50, 70), Vector2(120, 10)]

var _pies_tuyos: Array = []   # [pies, nodo del muñeco]


class Suelo extends Node2D:
	func _draw() -> void:
		for x in range(-40, 40):
			for y in range(-25, 25):
				var c: Color = Color(0.24, 0.22, 0.2) if (x + y) % 2 == 0 else Color(0.21, 0.19, 0.18)
				draw_rect(Rect2(Vector2(x, y) * 16.0, Vector2(16, 16)), c)


func _ready() -> void:
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	var cam := Camera2D.new()
	cam.zoom = Vector2(ZOOM, ZOOM)
	add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _muneco(pies: Vector2, pj: PersonajeData) -> Node2D:
	var n := Node2D.new()
	n.global_position = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	add_child(n)
	var m := MunecoJugador.new()
	n.add_child(m)
	m.montar(pj)
	m.tenir(pj.color if pj != Game.grupo.lider() else Game.player_color, Game.player_metalico)
	m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(Vector2.DOWN, 0, false))
	return m


func _slime(pies: Vector2) -> void:
	var ed: EnemyData = load(SLIME)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5)
	var sur: String = SpritesEnemigo.animacion(Vector2.DOWN, false, false)
	spr.animation = StringName(sur) if spr.sprite_frames.has_animation(sur) else spr.sprite_frames.get_animation_names()[0]
	spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.global_position = pies - Vector2(0, 8)
	add_child(spr)
	spr.play()


func _correr() -> void:
	var salida: String = OS.get_environment("LAMINA_SALIDA")
	if salida == "":
		salida = "C:/Users/dasui/Desktop/ataques_mapa/luz_restauradora"
	DirAccess.make_dir_recursive_absolute(salida)
	var lider: PersonajeData = Game.grupo.lider()
	var comp: Array = Game.grupo.companeros()
	_pies_tuyos.append([Vector2.ZERO, _muneco(Vector2.ZERO, lider)])
	for k in SITIOS.size():
		var pj: PersonajeData = comp[k] if k < comp.size() else lider
		_pies_tuyos.append([SITIOS[k], _muneco(SITIOS[k], pj)])
	for k in 2:
		_slime(Vector2(260 + 45 * k, -110 + 30 * k))
	for _i in 8:
		await get_tree().process_frame

	MagiaMayor.area(self, CombatFormas.circulo(Vector2.ZERO, RADIO), MagiaMayor.Modo.LUZ, 7, 0.0)
	var con_escudo: Array = _pies_tuyos.back()
	var zona = null
	var escudo = null
	var hecho: Dictionary = {}
	var fotos: Array = []
	var t0: int = Time.get_ticks_msec()
	for k in FOTOS.size():
		while true:
			var s: float = (Time.get_ticks_msec() - t0) / 1000.0
			if s >= 0.8 and not hecho.has("zona"):
				hecho["zona"] = true
				zona = _TQueda.crear(self, Vector2.ZERO, RADIO, 3, 0.0)
			if s >= 1.0 and not hecho.has("escudo"):
				hecho["escudo"] = true
				var caja: Rect2 = Tactico._TFormasGolpe.rect_dibujo_entero(con_escudo[1])
				caja.position -= con_escudo[0]
				escudo = _TEscudo.poner(self, caja, 5)
				escudo.global_position = con_escudo[0]
			if s >= 1.85 and not hecho.has("t1"):
				hecho["t1"] = true
				for par in _pies_tuyos.slice(1, 3):
					zona.pulso(par[0])
			if s >= 2.45 and not hecho.has("golpe"):
				hecho["golpe"] = true
				escudo.fuerza = 0.5
				escudo.golpe()
			if s >= 3.05 and not hecho.has("t2"):
				hecho["t2"] = true
				for par in _pies_tuyos:
					zona.pulso(par[0])
			if s >= 3.4 and not hecho.has("rompe"):
				hecho["rompe"] = true
				escudo.romper()
			if s >= 3.9 and not hecho.has("seca"):
				hecho["seca"] = true
				zona.secar()
			if s >= float(FOTOS[k]):
				break
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = _recorte(get_viewport().get_texture().get_image())
		img.save_png("%s/%02d.png" % [salida, k])
		fotos.append(img)
	_hoja(fotos, "%s/hoja.png" % salida)
	print("[lamina] FIN en ", salida)
	get_tree().quit(0)


func _recorte(img: Image) -> Image:
	var c: Vector2 = Vector2(img.get_width(), img.get_height()) * 0.5
	var med: Vector2 = RECORTE * ZOOM
	var rec := Rect2i(Vector2i(c - med), Vector2i(med * 2.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	return img.get_region(rec)


func _hoja(fotos: Array, ruta: String) -> void:
	var w: int = (fotos[0] as Image).get_width()
	var h: int = (fotos[0] as Image).get_height()
	var filas: int = ceili(float(fotos.size()) / float(COLS))
	var hoja := Image.create(w * COLS, h * filas, false, Image.FORMAT_RGBA8)
	for i in fotos.size():
		var img: Image = fotos[i]
		img.convert(Image.FORMAT_RGBA8)
		hoja.blit_rect(img, Rect2i(0, 0, mini(w, img.get_width()), mini(h, img.get_height())), Vector2i((i % COLS) * w, (i / COLS) * h))
	hoja.save_png(ruta)

# HERRAMIENTA (CON VENTANA). La lamina del SELLO ARCANO (nodo Nv5 del Pulso menor, 07/12) para su visto bueno, con los
# MUÑECOS DE VERDAD (tu personaje y un compañero, MunecoJugador) y slimes de verdad (SpritesEnemigo), no cuadrados.
# Sale la CORONA DE RUNAS (scripts/fx/corona_runas.gd) sobre el slime del medio: cada golpe le pone una runa (de quien sea),
# con 5 se cierra (gira y palpita) y el siguiente golpe la hace ESTALLAR: la onda alcanza al slime de al lado (dentro del
# radio, 60) y no al de lejos.
#   godot --path . res://tools/lamina_sello_arcano.tscn      (sale en <proyecto>/material/efectos/ataques_mapa/sello_arcano)
extends Node2D

const Tactico = preload("res://scripts/ui/combat_tactico.gd")
const _TCorona := preload("res://scripts/fx/corona_runas.gd")
const SLIME := "res://scenes/actors/enemy/slime.tres"
const COLS := 4
const ZOOM := 1.6
const RECORTE := Vector2(260, 150)
const RADIO := 60.0
# Cuando cae cada golpe (s) y las fotos (s): 5 marcas, la corona cerrada un rato, el golpe que la hace estallar.
const GOLPES := [0.4, 0.9, 1.4, 1.9, 2.4]
const ESTALLA := 3.6
const FOTOS := [0.3, 0.55, 1.05, 1.55, 2.05, 2.55, 2.9, 3.3, 3.65, 3.8, 3.95, 4.25]
const SLIMES := [Vector2(-15, -5), Vector2(30, 22), Vector2(110, -25)]   # el del sello, el de al lado (dentro) y el de lejos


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
	cam.zoom = Vector2(ZOOM, ZOOM)   # (en el origen: la capa de pixel sigue a la camara desde ahi)
	add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _muneco(pies: Vector2, pj: PersonajeData, mira: Vector2) -> Node2D:
	var n := Node2D.new()
	n.global_position = pies - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	add_child(n)
	var m := MunecoJugador.new()
	n.add_child(m)
	m.montar(pj)
	m.tenir(pj.color if pj != Game.grupo.lider() else Game.player_color, Game.player_metalico)
	m.poner_cara(Game.caras.textura_cuerpo())
	m.animar(PoseJugador.animacion(mira, 0, false))
	return m


func _slime(pies: Vector2) -> AnimatedSprite2D:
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
	return spr


func _correr() -> void:
	var salida: String = OS.get_environment("LAMINA_SALIDA")
	if salida == "":
		salida = ProjectSettings.globalize_path("res://material/efectos/ataques_mapa/sello_arcano")
	DirAccess.make_dir_recursive_absolute(salida)
	var lider: PersonajeData = Game.grupo.lider()
	var comp: Array = Game.grupo.companeros()
	_muneco(Vector2(-95, 0), lider, Vector2.RIGHT)
	_muneco(Vector2(-85, 45), comp[0] if not comp.is_empty() else lider, Vector2.RIGHT)
	var sprs: Array = []
	for p in SLIMES:
		sprs.append(_slime(p))
	for _i in 8:
		await get_tree().process_frame
	# La caja del dibujo del slime del sello, en local a sus pies.
	var spr0: AnimatedSprite2D = sprs[0]
	var tex: Texture2D = spr0.sprite_frames.get_frame_texture(spr0.animation, 0)
	# Lo que SE VE del slime (sin el hueco transparente de su hoja), en local a sus pies (el sprite va centrado 8 px arriba).
	# Centrada en el slime (se dibuja centrado 8 px sobre sus pies) con el tamaño de lo que se ve de el: medida en la hoja
	# del atlas salia corrida 12 px a la izquierda.
	var usado: Rect2i = tex.get_image().get_used_rect()
	var tam: Vector2 = Vector2(usado.size) * spr0.scale
	var caja := Rect2(Vector2(-tam.x * 0.5, -8.0 - tam.y * 0.5), tam)
	print("[lamina] caja del slime: %s" % str(caja))
	var corona = _TCorona.poner(self, caja, RADIO)
	corona.global_position = SLIMES[0]
	var hecho: Dictionary = {}
	var fotos: Array = []
	var t0: int = Time.get_ticks_msec()
	for k in FOTOS.size():
		while true:
			var s: float = (Time.get_ticks_msec() - t0) / 1000.0
			for g in GOLPES.size():
				if s >= float(GOLPES[g]) and not hecho.has(g):
					hecho[g] = true
					corona.marcar()
					_chispa(SLIMES[0])
			if s >= ESTALLA and not hecho.has("estalla"):
				hecho["estalla"] = true
				corona.estallar()
				_chispa(SLIMES[0])
				_chispa(SLIMES[1])   # el de al lado, dentro del radio: tambien se lo lleva (el de lejos, no)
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


# Un golpe que le llega (para que se vea cuando cae cada uno): un fogonazo blanco breve en su cuerpo.
func _chispa(pies: Vector2) -> void:
	var n := Node2D.new()
	n.global_position = pies - Vector2(0, 8)
	n.z_index = 5
	add_child(n)
	var t := create_tween()
	n.draw.connect(func(): BarridoAire.brillo(n, Vector2.ZERO, 10.0, Color(1, 1, 1, n.modulate.a * 0.8)))
	n.queue_redraw()
	t.tween_property(n, "modulate:a", 0.0, 0.2)
	t.tween_callback(n.queue_free)


# El trozo de la escena (en fraccion de la imagen: la ventana va escalada y asi no depende de su tamaño).
func _recorte(img: Image) -> Image:
	var s: Vector2 = Vector2(img.get_size())
	var rec := Rect2i(Vector2i(s * Vector2(0.34, 0.27)), Vector2i(s * Vector2(0.34, 0.36)))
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

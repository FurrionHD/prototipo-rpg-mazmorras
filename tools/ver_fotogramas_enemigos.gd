# (08/12) TODOS LOS FOTOGRAMAS DE TODOS LOS ENEMIGOS, pintados como en el juego (su escala x3, sin filtro), sin lamina
# limpia: el jefe vio un slime de veneno "desfasado, se cuelan dos lineas enteras de pixeles" y la lamina de cuerpos no lo
# enseñaba. Cada enemigo: hasta 4 animaciones (andar y quieto de lado y alguna de ataque), 8 marcos, paginas que caben.
# VER_ENEMIGOS=gargola,trent (por la ruta de la ficha) y VER_ANIMS=muerte,picar (de lado) para mirar solo eso.
# CON VENTANA:  godot --path . --resolution 2400x1350 res://tools/ver_fotogramas_enemigos.tscn
# Sale en material/enemigos_fotogramas/pagina_N.png
extends Node2D

const ESCALA := 1.5   # sobre la del juego
const CARPETAS := ["res://scenes/actors/enemy/", "res://resources/enemigos_invocados/"]


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.15, 0.15, 0.18))
	var salida: String = ProjectSettings.globalize_path("res://material/enemigos_fotogramas")
	DirAccess.make_dir_recursive_absolute(salida)
	var fichas: Array = []
	for c in CARPETAS:
		for f in DirAccess.get_files_at(c):
			if f.ends_with(".tres"):
				var ed = load(c + f)
				if ed is EnemyData and _pasa(c + f):
					fichas.append(ed)
	var pagina: int = 0
	var y: float = 0.0
	var tam: Vector2 = get_viewport().get_visible_rect().size
	for ed in fichas:
		# (09/12) VER_MUTACION=pina: el mutante de esa ficha (la Piña negra del chillon).
		var mut: String = OS.get_environment("VER_MUTACION")
		var sf: SpriteFrames = SpritesEnemigo.frames_de(ed, 0.37, mut != "", StringName(mut))
		if sf == null:
			continue
		var esc: float = SpritesEnemigo.escala_de(ed) * ESCALA
		var anims: Array = _anims(sf)
		var caja: Vector2 = (sf.get_frame_texture(anims[0], 0) as Texture2D).get_size() * esc if not anims.is_empty() else Vector2(64, 64)
		var paso: Vector2 = caja + Vector2(12, 6)
		var alto: float = 22.0 + paso.y * anims.size()
		if y + alto > tam.y and get_child_count() > 0:
			pagina += 1
			await _foto(salida, pagina)
			y = 0.0
		var l := Label.new()
		l.text = String(ed.resource_path.get_file().get_basename())
		l.position = Vector2(8, y)
		add_child(l)
		for k in anims.size():
			for f in mini(8, sf.get_frame_count(anims[k])):
				var s := Sprite2D.new()
				s.texture = sf.get_frame_texture(anims[k], f)
				s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				s.scale = Vector2.ONE * esc
				s.position = Vector2(paso.x * (f + 0.5), y + 22.0 + paso.y * (k + 0.5)) + Vector2(0.37, 0.61) * float(f % 3)
				add_child(s)
		y += alto
	pagina += 1
	await _foto(salida, pagina)
	print("[fotogramas] %d enemigos en %d paginas" % [fichas.size(), pagina])
	get_tree().quit()


func _foto(salida: String, pagina: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/pagina_%d.png" % [salida, pagina])
	for h in get_children():
		h.queue_free()
	await get_tree().process_frame


# Andar y quieto en dos direcciones (la 2 y la 6: de lado, donde mas ancho es el dibujo) y lo que quede hasta 4 tiras.
func _anims(sf: SpriteFrames) -> Array:
	var out: Array = []
	# (09/12) VER_ANIMS=muerte,derribar: esas, de lado (_2), en vez de las de siempre.
	var pedidas: String = OS.get_environment("VER_ANIMS")
	if pedidas != "":
		for n in pedidas.split(","):
			if sf.has_animation(n + "_2"):
				out.append(n + "_2")
		return out
	for n in ["walk_2", "walk_6", "idle_2", "idle_1"]:
		if sf.has_animation(n):
			out.append(n)
	for n in sf.get_animation_names():
		if out.size() >= 4:
			break
		if not out.has(n) and not String(n).begins_with("walk") and not String(n).begins_with("idle") and String(n).ends_with("_2"):
			out.append(n)
	return out.slice(0, 4)


# (09/12) VER_ENEMIGOS=gargola,coloso: solo las fichas cuya ruta lleve alguna de esas palabras.
func _pasa(ruta: String) -> bool:
	var filtro: String = OS.get_environment("VER_ENEMIGOS")
	if filtro == "":
		return true
	for w in filtro.split(","):
		if ruta.to_lower().contains(w):
			return true
	return false

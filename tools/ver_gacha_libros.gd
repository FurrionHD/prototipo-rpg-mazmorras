# FOTOS DE LA ANIMACION DEL GACHA DE LOS LIBROS (scripts/ui/gacha_ritual.gd, en pixel): una tira con los momentos clave
# en material/maestro/ritual_<rareza>.png (el reloj clavado con plantar). Ventana fuera de pantalla:
#   <godot> --path . --position -4000,0 --resolution 1280x720 res://tools/ver_gacha_libros.tscn [-- 5]   (la rareza)
# Para verla EN BUCLE: tools/visores/dev_ritual.tscn.
extends Control

const GachaRitual := preload("res://scripts/ui/gacha_ritual.gd")
const MOMENTOS := [0.2, 0.6, 1.0, 1.4, 1.8, 2.15, 2.5, 2.7, 2.95, 3.25, 3.6, 4.0, 4.3, 4.6, 4.85]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var r: int = int(args[0]) if args.size() > 0 else Upgrades.Rareza.MITICO
	await get_tree().process_frame
	var g = GachaRitual.new()
	g.montar(self, Upgrades.rareza_color(r), func(): pass)
	g.set_process(false)
	var fotos: Array = []
	for m in MOMENTOS:
		g.plantar(m)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_NEAREST)
		fotos.append(img)
	var w: int = fotos[0].get_width()
	var h: int = fotos[0].get_height()
	var tira := Image.create(w * 3, h * 5, false, fotos[0].get_format())
	for i in fotos.size():
		tira.blit_rect(fotos[i], Rect2i(0, 0, w, h), Vector2i((i % 3) * w, (i / 3) * h))
	var ruta: String = ProjectSettings.globalize_path("res://material/maestro/ritual_%d.png" % r)
	tira.save_png(ruta)
	print("foto: ", ruta)
	get_tree().quit()

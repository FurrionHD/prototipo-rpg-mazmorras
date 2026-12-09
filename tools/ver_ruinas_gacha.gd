# FOTOS DE LA ANIMACION DEL BOTIN DE LAS RUINAS (scripts/ui/ruinas_gacha.gd, fase 6d): una tira con los momentos clave
# en material/mazmorra/ruinas/gacha_<rareza>.png. Uso (ventana fuera de pantalla):
#   <godot> --path . --position -4000,0 --resolution 1280x720 res://tools/ver_ruinas_gacha.tscn [-- 5]   (la rareza)
extends Node

const _Gacha := preload("res://scripts/ui/ruinas_gacha.gd")
const _Sala := preload("res://scripts/net/red/ruinas_cofres_sala.gd")
const MOMENTOS := [0.3, 0.9, 1.6, 2.4, 3.2, 4.0, 4.6, 5.4, 6.4, 8.5]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var r: int = int(args[0]) if args.size() > 0 else Upgrades.Rareza.MITICO
	await get_tree().process_frame
	var item: Resource = Game.objetos.crear_item(load("res://resources/weapons/espada_larga.tres"), 2, r, {}, false)
	_Gacha.lanzar(get_tree(), item, r, _Sala.bases())
	var t0: float = Time.get_ticks_msec() / 1000.0
	var fotos: Array = []
	for m in MOMENTOS:
		while Time.get_ticks_msec() / 1000.0 - t0 < m:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var w0: int = img.get_width()
		var h0: int = img.get_height()
		fotos.append(img.get_region(Rect2i(w0 / 2 - 320, h0 / 2 - 260, 640, 520)))   # el medio, sin reducir (pixel)
	var w: int = fotos[0].get_width()
	var h: int = fotos[0].get_height()
	var tira := Image.create(w * 5, h * 2, false, fotos[0].get_format())
	for i in fotos.size():
		tira.blit_rect(fotos[i], Rect2i(0, 0, w, h), Vector2i((i % 5) * w, (i / 5) * h))
	var ruta: String = ProjectSettings.globalize_path("res://material/mazmorra/ruinas/gacha_%d.png" % r)
	tira.save_png(ruta)
	print("foto: ", ruta)
	get_tree().quit()

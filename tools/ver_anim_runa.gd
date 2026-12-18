# ============================================================
#  ver_anim_runa.gd -- VER la animacion de poner y quitar el set de runas (scripts/ui/taller/anim_runa.gd, 18/12).
#  Activa un set en un arma, lo desencanta de una armadura, y otra vez con otros sets.
#   RUNA_FOTOS=<carpeta>   fotos en los momentos clave y se cierra
#   RUNA_SALIR=1           una vuelta y se cierra (para --write-movie: tools/video_runa.py)
# ============================================================
extends Control

const AnimRuna := preload("res://scripts/ui/taller/anim_runa.gd")
# [pieza, tier, rareza, set, desencantar]
const CASOS := [["weapons/espada_larga", 2, 3, "fuego", false], ["armor/placas_pecho", 3, 4, "rey", true],
	["shields/escudo_normal", 2, 2, "profundo", false], ["weapons/arco", 3, 5, "trent", true]]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.22, 0.28)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	for i in 5:
		await get_tree().process_frame
	var fotos: String = OS.get_environment("RUNA_FOTOS")
	var una: bool = fotos != "" or OS.get_environment("RUNA_SALIR") != ""
	for vuelta in (1 if una else 999):
		for k in CASOS.size():
			var c: Array = CASOS[k]
			var item: Resource = Game.objetos.crear_item(load("res://resources/%s.tres" % c[0]), int(c[1]), int(c[2]), {}, false)
			var s: RunaSetData = load("res://resources/runas/set_%s.tres" % c[3])
			var a: Control = AnimRuna.lanzar(self, item, s, bool(c[4]))
			var dura: float = a.fin() + 1.4
			var t: float = 0.0
			for momento in ([0.6, 1.1, 1.45, 2.3, 3.1] if fotos != "" else []):
				await get_tree().create_timer(momento - t).timeout
				t = momento
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/runa_%d_%03d.png" % [fotos, k, int(t * 100)])
			await get_tree().create_timer(maxf(0.1, dura - t)).timeout
			a.queue_free()
			await get_tree().create_timer(0.4).timeout
	if una:
		get_tree().quit()

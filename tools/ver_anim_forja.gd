# HERRAMIENTA. La animacion de forjar, sola, una detras de otra (rarezas y piezas distintas).
#   godot --path . res://tools/ver_anim_forja.tscn            en bucle, para mirarla (clic = saltar / siguiente)
#   FORJA_FOTOS=<carpeta>                                      fotos en los momentos clave y se cierra
#   FORJA_SALIR=1                                              una vuelta y se cierra (para --write-movie)
extends Control

const AnimForja = preload("res://scripts/ui/taller/anim_forja.gd")
const CASOS := [
	["res://resources/weapons/espada_larga.tres", 1, [0]],
	["res://resources/weapons/mandobles.tres", 2, [2]],
	["res://resources/shields/escudo_normal.tres", 2, [3]],
	["res://resources/weapons/daga.tres", 3, [4, 1, 1, 0, 0, 2]],
	["", 3, [5]],   # la coraza
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.22, 0.28)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	for i in 5:
		await get_tree().process_frame
	var fotos: String = OS.get_environment("FORJA_FOTOS")
	while true:
		for n in CASOS.size():
			var a: Control = AnimForja.lanzar(self, _piezas(CASOS[n]))
			if fotos != "":
				a.set_process(false)
				for t in [0.35, 0.52, 1.2, 1.5, 2.0, 2.3, 2.6, 2.83, 3.6]:
					a._t = t
					a._hito = 5
					a._colocar()
					a._lienzo.queue_redraw()
					a._encima.queue_redraw()
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/forja_%d_%03d.png" % [fotos, n, int(t * 100)])
				a.queue_free()
				await get_tree().process_frame
				continue
			var reloj := 0.0
			while is_instance_valid(a) and reloj < 5.2:
				reloj += get_process_delta_time()
				await get_tree().process_frame
			if is_instance_valid(a):
				a.queue_free()
				await get_tree().process_frame
		if fotos != "" or OS.get_environment("FORJA_SALIR") != "":
			break
	get_tree().quit()


func _piezas(caso: Array) -> Array:
	var ruta: String = caso[0]
	if ruta == "":
		for f in DirAccess.get_files_at("res://resources/armor"):
			if "placas" in f and ("pecho" in f or "peto" in f or "coraza" in f):
				ruta = "res://resources/armor/" + f
	var out: Array = []
	for r in caso[2]:
		out.append(Game.objetos.crear_item(load(ruta), int(caso[1]), int(r), {}, false))
	return out

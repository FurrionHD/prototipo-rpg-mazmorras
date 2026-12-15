# HERRAMIENTA. La animacion de crear una pieza, sola, una detras de otra (rarezas y piezas distintas de cada taller).
#   godot --path . res://tools/ver_anim_crear.tscn            en bucle, para mirarla (clic = saltar / siguiente)
#   CREAR_SOLO=forja|carpinteria|costura                       solo ese taller
#   CREAR_SOLO=refinar                                         lo que sale de refinar, cocinar y mezclar
#   CREAR_DESDE=4                                              solo de esa rareza para arriba
#   CREAR_SONIDOS=1                                            la misma pieza con cada sonido distinto (dos veces si tiene variantes)
#   CREAR_CASOS=<json>                                         otra lista en vez de la de aqui (los videos: tools/videos_crear.py)
#   CREAR_FOTOS=<carpeta>                                      fotos en los momentos clave y se cierra
#   CREAR_SALIR=1                                              una vuelta y se cierra (para --write-movie)
extends Control

const AnimCrear = preload("res://scripts/ui/taller/anim_crear.gd")
const CASOS := [
	["forja", "weapons/espada_larga", 1, [0]],
	["forja", "weapons/mandobles", 2, [2]],
	["forja", "shields/escudo_normal", 2, [3]],
	["forja", "weapons/daga", 3, [4, 1, 1, 0, 0, 2]],
	["forja", "armor/placas_pecho", 3, [5]],
	["forja", "tools/pico_basico", 2, [2]],
	["forja", "weapons/espada_larga", 3, [7]],
	["carpinteria", "weapons/baston", 1, [1]],
	["carpinteria", "weapons/arco", 2, [3]],
	["carpinteria", "wands/varita", 3, [5]],
	["costura", "armor/cuero_pecho", 1, [1]],
	["costura", "armor/cuero_botas", 2, [3]],
	["costura", "backpacks/mochila_basica", 3, [4]],
	["carpinteria", "weapons/arco", 3, [7]],
	["costura", "armor/cuero_pecho", 3, [7]],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.22, 0.28)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	for i in 5:
		await get_tree().process_frame
	var fotos: String = OS.get_environment("CREAR_FOTOS")
	var solo: String = OS.get_environment("CREAR_SOLO")
	var casos: Array = CASOS
	var pedidos: String = OS.get_environment("CREAR_CASOS")
	if pedidos != "" and solo != "refinar":
		casos = JSON.parse_string(pedidos)
	if solo == "refinar":
		await _refinar(fotos)
		get_tree().quit()
		return
	if OS.get_environment("CREAR_SONIDOS") != "":
		casos = [0, 2, 3, 4, 4, 5, 5, 7, 7].map(func(r): return ["forja", "weapons/espada_larga", 3, [r]])
	while true:
		for n in casos.size():
			var caso: Array = casos[n]
			if (solo != "" and not caso[0] in solo) or int(caso[3].max()) < int(OS.get_environment("CREAR_DESDE")):
				continue
			var a: Control = AnimCrear.lanzar(caso[0], self, _piezas(caso))
			if fotos != "":
				await _fotos(a, caso, n, fotos)
				continue
			var reloj := 0.0
			while is_instance_valid(a) and reloj < a.fogonazo() + 2.4:
				reloj += get_process_delta_time()
				await get_tree().process_frame
			if is_instance_valid(a):
				a.queue_free()
				await get_tree().process_frame
		if fotos != "" or OS.get_environment("CREAR_SALIR") != "":
			break
	get_tree().quit()


func _refinar(fotos: String) -> void:
	const Salida = preload("res://scripts/ui/taller/anim_salida.gd")
	var salen: Array = [["lingote_hierro", 3, "taller_prep_fundir", "taller_cae_metal"], ["tablon_comun", 5, "taller_prep_serrar", "taller_cae_madera"], ["chapa_acero", 1, "taller_prep_batir", "taller_cae_metal"],
				["cuero_curtido", 12, "taller_prep_coser", "taller_cae_cuero"], ["plato_bagre_guisado", 2, "taller_prep_cocinar", "taller_cae_plato"], ["antidoto_1", 4, "taller_prep_mezclar", "taller_cae_cristal"]]
	if OS.get_environment("CREAR_CASOS") != "":
		salen = JSON.parse_string(OS.get_environment("CREAR_CASOS"))
		(get_child(0) as ColorRect).color = Color(0.11, 0.09, 0.10)
	var vueltas: int = 1 if fotos != "" or OS.get_environment("CREAR_SALIR") != "" else 999
	for v in vueltas:
		for c in salen:
			var item: Resource = null
			if ResourceLoader.exists("res://resources/recipes/%s.tres" % c[0]):
				item = load("res://resources/recipes/%s.tres" % c[0]).resultado
			elif ResourceLoader.exists("res://resources/materials/%s.tres" % c[0]):
				item = MaterialItem.crear(load("res://resources/materials/%s.tres" % c[0]), MaterialItem.Calidad.INTACTO)
			if item == null:
				print("no existe: ", c[0])
				continue
			var a: Control = Salida.lanzar(self, item, c[1], "Calidad: intacto" if item is MaterialItem else "Está en tu bolsa", c[2], c[3])
			if fotos == "":
				await get_tree().create_timer(3.0).timeout
				continue
			a.set_process(false)
			for t in [0.12, 0.25, 0.4, 0.8, 1.75]:
				a._t = t
				a._process(0.0)
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/refinar_%s_%03d.png" % [fotos, c[0], int(t * 100)])
			a.queue_free()


func _fotos(a: Control, caso: Array, n: int, carpeta: String) -> void:
	a.set_process(false)
	var momentos: Array = [0.2, 0.65, 1.0]
	for g in a._golpes:   # cada golpe, despues de el, y el final
		momentos = momentos + [g - 0.04, g + 0.02, g + 0.14]
	momentos = momentos + [a._t_carga + 0.27, a.t_sube + 0.2, a.t_sube + 0.4, a.t_sube + 0.6, a.fogonazo() + 0.1, a.fogonazo() + 1.0]
	for t in momentos:
		a._t = t
		a._hito = 99
		a._colocar()
		a._lienzo.queue_redraw()
		a._encima.queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%03d.png" % [carpeta, caso[0], n, int(t * 100)])
	a.queue_free()
	await get_tree().process_frame


func _piezas(caso: Array) -> Array:
	var out: Array = []
	for r in caso[3]:
		out.append(Game.objetos.crear_item(load("res://resources/%s.tres" % caso[1]), int(caso[2]), int(r), {}, false))
	return out

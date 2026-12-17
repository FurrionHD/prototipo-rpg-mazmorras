# HERRAMIENTA. La animacion de mandar una expedicion, sola y con un grupo inventado.
#   godot --path . res://tools/ver_anim_expedicion.tscn     en bucle, para mirarla (clic = saltar)
#   EXP_CUANTOS=1..4        cuantos van (4 si no se dice)
#   EXP_FOTOS=<carpeta>     fotos en los momentos clave y se cierra
#   EXP_SALIR=1             una vuelta y se cierra (para --write-movie)
#   EXP_HORA=800,1620,2000  la de ENTRAR en la mazmorra a esas horas del ciclo (dia, atardecer, noche)
#   EXP_GESTOS=a_4,b_4      hoja con los fotogramas de esos gestos (con EXP_FOTOS)
extends Control

const GRUPO := [["Nora", "espada_corta", "hierro", Color(0.80, 0.34, 0.30)], ["Teo", "arco", "cuero", Color(0.36, 0.62, 0.40)],
	["Iris", "baston", "tela", Color(0.46, 0.44, 0.80)], ["Bruno", "martillo_grande", "placas", Color(0.78, 0.62, 0.32)]]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Color(0.2, 0.22, 0.28)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	for i in 5:
		await get_tree().process_frame
	var fotos: String = OS.get_environment("EXP_FOTOS")
	if OS.get_environment("EXP_GESTOS") != "":
		await _gestos(OS.get_environment("EXP_GESTOS").split(","), fotos)
		get_tree().quit()
		return
	if OS.get_environment("EXP_HORA") != "":
		await _bajada(OS.get_environment("EXP_HORA").split(","), int(OS.get_environment("EXP_CUANTOS")))
		get_tree().quit()
		return
	var Anim = load("res://scripts/ui/encargos/anim_expedicion.gd")
	var n: int = int(OS.get_environment("EXP_CUANTOS")) if OS.get_environment("EXP_CUANTOS") != "" else GRUPO.size()
	while true:
		var a: Control = Anim.lanzar(self, grupo(n), "Piso 7", "4 horas", "En marcha. Vuelven en 4 h.")
		if fotos != "":
			await _fotos(a, fotos)
			break
		while is_instance_valid(a):
			await get_tree().process_frame
		if OS.get_environment("EXP_SALIR") != "":
			break
	get_tree().quit()


# La de ENTRAR en la mazmorra a varias horas, seguidas (segundos del ciclo de CicloDia), con una carga de 2,2 s.
func _bajada(horas: PackedStringArray, cuantos: int) -> void:
	for h in horas:
		CicloDia.hora_forzada = float(h)
		var a: Control = load("res://scripts/ui/viaje/anim_bajada.gd").poner(self, grupo(cuantos if cuantos > 0 else 4))
		var t0: float = a._t
		while a._t < t0 + 2.2 * a.RITMO:
			await get_tree().process_frame
		await a.terminar()
		a.queue_free()
		for i in 6:
			await get_tree().process_frame


static func grupo(n: int) -> Array:
	var out: Array = []
	for i in n:
		var g: Array = GRUPO[i]
		var pj := PersonajeData.new()
		pj.nombre = g[0]
		pj.color = g[3]
		pj.equipped_main = Game.objetos.crear_item(load("res://resources/weapons/%s.tres" % g[1]), 1, 0, {})
		for p in ["casco", "pecho", "manos", "pantalones", "botas"]:
			if p != "casco" or i % 2 == 1:
				pj.set("equipped_" + p, Game.objetos.crear_item(load("res://resources/armor/%s_%s.tres" % [g[2], p]), 3, 0, {}))
		for k in ["main", "casco", "pecho", "manos", "pantalones", "botas"]:
			pj.equip_meta[k] = {"tier": 2 + i % 2, "rareza": 0, "mejoras": {}}
		out.append(pj)
	return out


func _fotos(a: Control, carpeta: String) -> void:
	a.set_process(false)
	for t in a.momentos():
		a.plantar(t)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/exp_%04d.png" % [carpeta, int(t * 100)])


func _gestos(cuales: PackedStringArray, carpeta: String) -> void:
	var gente: Array = grupo(4)
	for f in cuales.size():
		for k in 8:
			var mu := MunecoJugador.new()
			add_child(mu)
			var pj: PersonajeData = gente[f % 4]
			mu.montar(pj)
			mu.tenir(pj.color, 0.0)
			mu.scale = Vector2.ONE * 2.0
			mu.position = Vector2(90 + k * 150, 110 + f * 140)
			mu.fijar(cuales[f], k)
	for i in 60:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta + "/gestos.png")

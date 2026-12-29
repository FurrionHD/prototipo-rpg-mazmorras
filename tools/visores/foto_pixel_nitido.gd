extends Node2D
# ============================================================
#  foto_pixel_nitido.gd -- (27/12) LOS PIXELES DEL MUÑECO A ZOOM NO EXACTO, con y sin 'nitido'
#  El mismo fotograma (Señalar de 3/4) a la escala del combate (zoom 3: 3,45 pixeles de pantalla por pixel), movido
#  fracciones de pixel como al andar. Arriba sin el filtro (filas de 3 y de 4: los ojos bailan), abajo con el.
#  Salida: tools/salida/sdf/juego_prueba/pixel_nitido.png
# ============================================================
const CapasSdf = preload("res://scripts/fx/capas_sdf.gd")
const LADO := 120
const ZOOM := 3.0
const DESPLAZA := [0.0, 0.15, 0.3, 0.45, 0.6]


func _ready() -> void:
	CapasSdf.activo = true
	var hoja := Image.create(LADO * DESPLAZA.size(), LADO * 2, false, Image.FORMAT_RGBA8)
	for fila in 2:
		for k in DESPLAZA.size():
			var v := SubViewport.new()
			v.size = Vector2i(LADO, LADO)
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(v)
			var fondo := ColorRect.new()
			fondo.color = Color8(46, 44, 52)
			fondo.size = Vector2(LADO, LADO)
			v.add_child(fondo)
			var pj := PersonajeData.new()
			pj.poner_pieza("pelo", "corto", Color(0.45, 0.28, 0.15))
			pj.poner_pieza("torso", "camisa", Color(0.25, 0.45, 0.70))
			pj.poner_pieza("piernas", "pantalon", Color(0.35, 0.30, 0.25))
			pj.equipped_main = load("res://resources/weapons/espada_corta.tres")
			if OS.get_environment("ARMADURA") != "":
				pj.equipped_off = load("res://resources/shields/escudo_normal.tres")
				for a in ["hierro_casco", "hierro_pecho", "hierro_manos", "hierro_pantalones", "hierro_botas"]:
					var r: ArmorData = load("res://resources/armor/%s.tres" % a)
					pj.set("equipped_" + ["casco", "pecho", "manos", "pantalones", "botas"][int(r.slot)], r)
			var m := MunecoJugador.new()
			v.add_child(m)
			m.montar(pj)
			m.scale = Vector2.ONE * (1.5 if OS.get_environment("ARMADURA") != "" else ZOOM)
			m.position = Vector2(LADO * 0.5 + DESPLAZA[k] * 3.45, LADO * (0.9 if OS.get_environment("ARMADURA") != "" else 1.2) + DESPLAZA[k] * 2.0)
			m.animar("senalar_1")
			m.set_process(false)
			for c in m._capas:
				(c["nodo"].material as ShaderMaterial).set_shader_parameter("nitido", fila == 1)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			hoja.blit_rect(v.get_texture().get_image(), Rect2i(0, 0, LADO, LADO), Vector2i(k * LADO, fila * LADO))
			v.queue_free()
	hoja.save_png(ProjectSettings.globalize_path("res://tools/salida/sdf/juego_prueba/pixel_nitido.png"))
	print("FOTO HECHA")
	get_tree().quit()

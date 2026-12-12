extends Node2D
# (11/12) Lamina: la barra de vida DE VERDAD (HudEstilo) con el escudo de cada Manto, en los 4 estilos de
# tramo_escudo_dibujos (1 Particulas, 2 Patron, 3 Brillo, 4 Marco). Filas = brasas, centellas, marea.
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const SALIDA := "res://material/efectos/mantos/barra_escudo.png"
var _barras: Array = []
var _t: float = 0.0


# cada 2,5 s le quitan un trozo de escudo (para ver el golpe) y luego se rellena
func _process(d: float) -> void:
	_t += d
	var esc: float = 35.0 if fmod(_t, 2.5) < 1.25 else 20.0
	for par in _barras:
		if par.size() > 3:   # (TODOS=1)
			if par[2]:
				TramoEscudo.poner_costra(par[0], 55.0, 100.0, 14.0)
			if par[3]:
				TramoEscudo.poner(par[0], 55.0, 100.0, esc, true)
			elif par[1] == Elementos.Elemento.LUZ:
				TramoEscudo.poner(par[0], 55.0, 100.0, esc, false, true)
			else:
				TramoEscudo.poner(par[0], 55.0, 100.0, esc, false, false, par[1])
			continue
		if par.size() > 2:   # (LUZ=1) la de luz, y la de luz con costra
			if par[2]:
				TramoEscudo.poner_costra(par[0], 55.0, 100.0, 12.0)
			TramoEscudo.poner(par[0], 55.0, 100.0, esc, false, true)
			continue
		TramoEscudo.poner(par[0], 55.0, 100.0, esc, false, false, par[1])


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.16, 0.15, 0.15))
	var ui := Control.new()
	ui.scale = Vector2(3, 3)
	add_child(ui)
	if OS.get_environment("TODOS") == "1":   # (12/12) TODOS los escudos, solos y con costra (la frontera fundida)
		var E := Elementos.Elemento
		var filas := [["agua (set Marea / Filo de agua / Manto de marea)", E.AGUA, false], ["fuego (Manto de brasas)", E.FUEGO, false],
			["rayo (Manto de centellas)", E.RAYO, false], ["luz (Escudo de luz / Manto aureo)", E.LUZ, false],
			["jaula de Faraday (RAYO)", -1, true], ["OSCURIDAD (Manto umbrio): almas", E.OSCURIDAD, false]]
		for j in filas.size():
			var et := Label.new()
			et.text = filas[j][0]
			et.position = Vector2(6, 2 + j * 28)
			et.add_theme_font_size_override("font_size", 7)
			ui.add_child(et)
			for k in 2:
				var bl := ProgressBar.new()
				bl.show_percentage = false
				bl.position = Vector2(6 + k * 120, 12 + j * 28)
				bl.size = Vector2(110, 14)
				bl.max_value = 100
				bl.value = 55
				HudEstilo.vestir_barra(bl, HudEstilo.VIDA)
				ui.add_child(bl)
				_barras.append([bl, filas[j][1], k == 1, filas[j][2]])
		get_window().content_scale_factor = 1.0
		get_window().size = Vector2i(740, 520)
		if OS.get_environment("BUCLE") != "1":
			await get_tree().create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SALIDA))
			print("LAMINA ", SALIDA)
			get_tree().quit()
		return
	if OS.get_environment("LUZ") == "1":   # (12/12) el ESCUDO DE LUZ en la barra: sola, con costra y la costra sola
		var rot := ["escudo de luz", "luz + costra de ambar", "costra sola (para comparar)"]
		for j in 3:
			var et := Label.new()
			et.text = rot[j]
			et.position = Vector2(6, 4 + j * 30)
			et.add_theme_font_size_override("font_size", 7)
			ui.add_child(et)
			var bl := ProgressBar.new()
			bl.show_percentage = false
			bl.position = Vector2(6, 15 + j * 30)
			bl.size = Vector2(110, 14)
			bl.max_value = 100
			bl.value = 55
			HudEstilo.vestir_barra(bl, HudEstilo.VIDA)
			ui.add_child(bl)
			if j == 2:
				TramoEscudo.poner_costra(bl, 55.0, 100.0, 20.0)
			else:
				_barras.append([bl, Elementos.Elemento.LUZ, j == 1])
		get_window().content_scale_factor = 1.0
		get_window().size = Vector2i(400, 300)
		return
	var estilos := ["1 Particulas", "2 Patron", "3 Brillo", "4 Marco", "5 Cristal", "6 Vivo"]
	var nombres := ["brasas", "centellas", "marea"]
	var elems := [Elementos.Elemento.FUEGO, Elementos.Elemento.RAYO, Elementos.Elemento.AGUA]
	var solo: int = int(OS.get_environment("ESTILO")) if OS.get_environment("ESTILO") != "" else 0
	for v in 6:
		var elegidos: Array = [2, 6] if solo < 0 else []
		if solo > 0 and v + 1 != solo or (solo < 0 and not (v + 1) in elegidos):
			continue
		var col: int = 0 if solo > 0 else (elegidos.find(v + 1) if solo < 0 else v)
		var tit := Label.new()
		tit.text = estilos[v]
		tit.position = Vector2(6 + col * 92, 2)
		tit.add_theme_font_size_override("font_size", 8)
		ui.add_child(tit)
		for i in 3:
			var b := ProgressBar.new()
			b.show_percentage = false
			b.position = Vector2(6 + col * 92, 26 + i * 30)
			b.size = Vector2(84, 14)
			b.max_value = 100
			b.value = 55
			HudEstilo.vestir_barra(b, HudEstilo.VIDA)
			ui.add_child(b)
			TramoEscudo.poner(b, 55.0, 100.0, 35.0, false, false, elems[i])
			_barras.append([b, elems[i]])
			(b.get_node("TramoEscudo") as TramoEscudo).version_lamina = v + 1
			if col == 0:
				var et := Label.new()
				et.text = nombres[i]
				et.position = Vector2(6, 15 + i * 30)
				et.add_theme_font_size_override("font_size", 7)
				ui.add_child(et)
	# (11/12) la regla de todos los escudos: agua, jaula y luz tambien encima de la vida; y costra + escudo seguidos
	for j in 4:
		var b2 := ProgressBar.new()
		b2.show_percentage = false
		b2.position = Vector2(200, 26 + j * 30)
		b2.size = Vector2(84, 14)
		b2.max_value = 100
		b2.value = 55
		HudEstilo.vestir_barra(b2, HudEstilo.VIDA)
		ui.add_child(b2)
		if j == 3:
			TramoEscudo.poner_costra(b2, 55.0, 100.0, 15.0)
		TramoEscudo.poner(b2, 55.0, 100.0, 30.0, j == 1, j == 2)
	get_window().size = Vector2i(1140, 330)
	await get_tree().create_timer(0.5).timeout
	if OS.get_environment("BUCLE") == "1":
		get_window().content_scale_factor = 2.0
		get_window().size = Vector2i(1260, 320) if solo == 0 else (Vector2i(640, 470) if solo < 0 else Vector2i(380, 470))   # que quepan las tres barras enteras
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(SALIDA))
	print("LAMINA ", SALIDA)
	get_tree().quit()

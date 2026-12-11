# HERRAMIENTA (CON VENTANA). EL ESTALLIDO SOLAR DE PRINCIPIO A FIN (11/12, el jefe: "un video del personaje casteando el
# estallido solar de nivel 4 con lo de la luna, el proceso completo"). Como las laminas (la sala no pinta: memoria
# servidor-no-pinta-laminas), con MUÑECOS DE VERDAD y los MISMOS dibujos del juego, en el orden de una pelea:
#   1 recita las 4 frases (el circulo magico crece capa a capa)  2 el Estallido de siempre (MagiaMayor SOL)
#   3 se aprieta en el sol y sube al cielo (sol_cielo.nacer)      4 tu turno: el sol estalla (HALOS)
#   5 recita la Luna de mediodia (2 frases) y la luna lo tapa: ECLIPSE   6 dos turnos de eclipse (halos de luz y sombra)
#   7 el sol se pone: la luna sola (halos de noche)
#   godot --path . --write-movie <ruta>.avi --fixed-fps 30 --resolution 1280x720 res://tools/video_estallido.tscn
#   (sin --write-movie se ve en la ventana; se cierra sola al acabar)
extends "res://tools/lamina_suelos_magia.gd"

const _TSol := preload("res://scripts/fx/sol_cielo.gd")
const _TGolpe := preload("res://scripts/fx/golpe_cielo.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")
const EST := "res://resources/spells/estallido_solar.tres"
const LUNA := "res://resources/spells/derivadas/luna_de_mediodia.tres"
const YO := Vector2(-170, 20)
const CENTRO := Vector2(40, 20)
const OBJ := [Vector2(-25, 0), Vector2(20, -18), Vector2(15, 22), Vector2(50, 4)]
const ALTO := 70.0

var _texto: Label
var _muneco_n: Node2D


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(2.6, 2.6)
	cam.position = Vector2(-55, -10)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	var capa := CanvasLayer.new()
	add_child(capa)
	_texto = Label.new()
	_texto.position = Vector2(30, 20)
	_texto.add_theme_font_size_override("font_size", 30)
	_texto.add_theme_color_override("font_outline_color", Color.BLACK)
	_texto.add_theme_constant_override("outline_size", 8)
	capa.add_child(_texto)
	_correr_video.call_deferred()


func _decir(t: String) -> void:
	_texto.text = t


func _esperar_s(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _recitar(spell: SpellData, titulo: String) -> CirculoMagico:
	var c: CirculoMagico = CirculoMagico.crear(_muneco_n, spell, Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	for i in spell.longitud():
		_decir("%s — frase %d/%d\n«%s»" % [titulo, i + 1, spell.longitud(), spell.frases[i]])
		c.a_la_frase(i + 1)
		await _esperar_s(1.4)
	return c


func _halos(sol, clase: int, que: String) -> void:
	_decir(que)
	var objetivos: Array = []
	for o in OBJ:
		objetivos.append(o)
	_TGolpe.crear(self, CENTRO, sol.position - CENTRO, objetivos, clase, 5, randi())
	await _esperar_s(2.2)


func _correr_video() -> void:
	_muneco_n = _muneco(YO, Vector2.RIGHT)
	for o in OBJ:
		_slime(CENTRO + o)
	await _esperar_s(0.6)
	var spell: SpellData = Mejoras.montar(load(EST), ["segundo_amanecer", "quemadura_solar", "luna_de_mediodia"]) as SpellData
	# 1-2: las 4 frases y el Estallido de siempre.
	var c := await _recitar(spell, "ESTALLIDO SOLAR con Segundo amanecer")
	_decir("¡Estallido solar!")
	c.disparar()
	var f := CombatFormas.circulo(CENTRO, spell.forma_radio)
	f.dir = (CENTRO - YO).normalized()
	f.ancho = YO.distance_to(CENTRO)
	MagiaMayor.area(self, f, MagiaMayor.Modo.SOL, 7, 0.0)
	var t_est: float = (MagiaMayor.t_llega(f) + MagiaMayor.T_CRECE + MagiaMayor.T_APRIETA + MagiaMayor.T_ONDA_SOL) \
		* MagiaMayor.lento(MagiaMayor.Modo.SOL) / maxf(BarridoAire.ritmo, 0.05)
	# 3: se aprieta en el sol y sube.
	var sol = _TSol.crear(self, CENTRO - Vector2(0, ALTO), 1, 1)
	sol.tira_sol = "res://assets/sprites/efectos/estallido_solar/sol_corona.png"
	sol.tira_eclipse = "res://assets/sprites/efectos/estallido_solar/eclipse_anillo.png"
	sol.nacer(CENTRO - sol.position, t_est)
	await _esperar_s(t_est)
	_decir("El sol se aprieta y se queda en el cielo (3 turnos)")
	await _esperar_s(1.6)
	# 4: tu turno siguiente: el sol estalla.
	await _halos(sol, _TGolpe.Clase.SOL, "Tu turno: el sol vuelve a estallar (40 %)\ny cura a los tuyos de dentro")
	# 5: la Luna de mediodia.
	var luna: SpellData = load(LUNA)
	var c2 := await _recitar(luna, "Con el sol arriba, el hechizo es LUNA DE MEDIODÍA")
	c2.disparar()
	_decir("La luna se pone delante del sol...")
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1700:
		sol.eclipse((Time.get_ticks_msec() - t0) / 1600.0)
		await get_tree().process_frame
	sol.eclipse(1.0)
	_decir("¡ECLIPSE! (3 turnos)")
	await _esperar_s(1.4)
	# 6: dos turnos de eclipse.
	await _halos(sol, _TGolpe.Clase.ECLIPSE, "Turno de eclipse: 30 % de luz + 30 % de oscuridad\ny los tuyos se curan y esquivan más")
	await _halos(sol, _TGolpe.Clase.ECLIPSE, "Otro turno de eclipse")
	# 7: el sol se pone; queda la luna sola.
	_decir("El sol se pone: queda la luna sola")
	sol.eclipse(0.0)
	sol.solo_luna = true
	await _esperar_s(1.2)
	await _halos(sol, _TGolpe.Clase.LUNA, "Luna sola: golpe de noche (30 % de oscuridad)\ny los tuyos de dentro esquivan más")
	_decir("Fin")
	await _esperar_s(0.8)
	get_tree().quit(0)

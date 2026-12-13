# HERRAMIENTA (CON VENTANA). EL AREA DE VERDAD DEL ESTALLIDO SOLAR (11/12, el jefe: "que area tiene el sol realmente, lo quiero
# ver"): a la escala del mapa, el muñeco, su ALCANCE (180, donde puede poner el sol) y el CIRCULO del sol (radio 100) con lo
# que pega cada anillo (x1,4 en el centro -> x0,1 en el borde), con slimes de verdad dentro y fuera para ver el tamaño.
# Tambien el Sol concentrado (radio 60) y el Sol mas grande (radio 125), en raya fina.
#   python tools/fuera_de_pantalla.py 200 x.log --path . res://tools/lamina_area_sol.tscn   (sale en <proyecto>/material/efectos/estallido_solar/area_sol.png)
extends "res://tools/lamina_suelos_magia.gd"

const _TSol := preload("res://scripts/fx/sol_cielo.gd")
const YO := Vector2(-170, 0)
const SOL := Vector2(10, 0)   # a 180 del muñeco: lo mas lejos que llega


class Area extends Node2D:
	var yo: Vector2
	var sol: Vector2
	func _draw() -> void:
		# El alcance (180), en raya.
		for i in 72:
			if i % 2 == 0:
				var a: float = TAU * i / 72.0
				draw_line(yo + Vector2.from_angle(a) * 180.0, yo + Vector2.from_angle(a + TAU / 72.0) * 180.0, Color(0.7, 0.7, 0.8), 1.5)
		# El sol: anillos de lo que pega (x1,4 en el centro -> x0,1 en el borde), de fuera a dentro.
		for k in range(5, 0, -1):
			var r: float = 100.0 * k / 5.0
			var f: float = lerpf(1.4, 0.1, (r - 10.0) / 100.0)
			draw_circle(sol, r, Color(1.0, 0.8, 0.25).darkened(0.12 * (k - 1)))   # el centro, que pega mas, mas claro
		draw_arc(sol, 100.0, 0.0, TAU, 96, Color(1.0, 0.85, 0.3), 2.0)
		draw_arc(sol, 60.0, 0.0, TAU, 72, Color(1.0, 1.0, 1.0, 0.8), 1.0)
		draw_arc(sol, 125.0, 0.0, TAU, 96, Color(1.0, 1.0, 1.0, 0.6), 1.0)


func _ready() -> void:
	var cam := Camera2D.new()
	cam.zoom = Vector2(1.6, 1.6)
	cam.position = Vector2(-50, -10)
	add_child(cam)
	cam.make_current()
	var suelo := Suelo.new()
	suelo.z_index = -100
	add_child(suelo)
	_correr_area.call_deferred()


func _correr_area() -> void:
	var a := Area.new()
	a.yo = YO
	a.sol = SOL
	a.z_index = -60
	add_child(a)
	_muneco(YO, Vector2.RIGHT)
	for p in [Vector2(0, 0), Vector2(30, -20), Vector2(-40, 30), Vector2(70, 40), Vector2(85, -40), Vector2(-75, -50), Vector2(130, 10)]:
		_slime(SOL + p)
	var s = _TSol.crear(self, SOL + Vector2(0, -80), 1, 1)
	s.tira_sol = ProjectSettings.globalize_path("res://material/efectos/estallido_solar/sol_tira.png")
	_rotulo("x1,4 centro", SOL + Vector2(-20, 10))
	_rotulo("x0,1 borde (r100)", SOL + Vector2(55, 75))
	_rotulo("Sol concentrado r60", SOL + Vector2(-38, 48))
	_rotulo("Sol mas grande r125", SOL + Vector2(60, 110))
	_rotulo("tu alcance 180", YO + Vector2(-30, 160))
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var dir: String = ProjectSettings.globalize_path("res://material/efectos/estallido_solar")
	get_viewport().get_texture().get_image().save_png(dir + "/area_sol.png")
	print("LAMINA: ", dir + "/area_sol.png")
	get_tree().quit(0)

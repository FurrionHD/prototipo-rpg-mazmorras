# HERRAMIENTA (CON VENTANA): LAMINA DE IDEAS DE AMBIENTACION (08/12, el jefe: "que la mazmorra no este vacia"; "un hueso en
# un suelo con musgo tendra musgo, si no sera normal"; "que tengan que ver con lo que vive en el piso"). Una sala de la cueva
# de verdad (roca suave) con los objetos de tools/arte_ambiente_ideas.py: a la IZQUIERDA en suelo limpio, a la DERECHA
# sobre la capa de MUSGO de verdad del suelo, con su version musgosa; raices colgando de la pared de arriba y (en T2) la
# telaraña con su capullo en la esquina.
#   py -3.14 tools/arte_ambiente_ideas.py
#   godot --path . res://tools/lamina_ambiente.tscn [-- t2]   (sale en <proyecto>/material/recolectables)
extends Node2D

const C := preload("res://tools/lamina_comun.gd")
const ANCHO := 34
const ALTO := 31
const RUTA := "res://material/recolectables/cand/ambiente/%s/%s.png"
const MUSGO_DESDE := 17   # columnas de aqui a la derecha: suelo con musgo
const CON_MUSGO := ["piedras", "estalagmita", "restos_rata", "restos_aventurero", "caparazon", "arma_rota",
	"cofre_podrido", "columna_rota", "losa", "escombros"]
# (08/12, el jefe) sueltos: lo que tiene sentido en cualquier sitio. El rodal de setas y los cristales van con SU suelo
# (humus / su piedra) y NO sobre el musgo ("quedan raro"); las RUINAS, solo en su zona (abajo), sobre su enlosado.
const DE_T1 := ["piedras", "estalagmita", "restos_rata", "restos_aventurero", "arma_rota", "cofre_podrido",
	"rodal_setas", "cristales_roca", "helecho"]
const DE_T2 := ["piedras", "estalagmita", "caparazon", "restos_aventurero", "arma_rota", "cofre_podrido",
	"rodal_setas", "cristales_roca", "helecho"]
const NO_EN_MUSGO := ["rodal_setas", "cristales_roca"]
const RUINAS := [["columna_rota", -110.0, -20.0], ["columna_rota", 70.0, -50.0], ["losa", 40.0, 40.0], ["escombros", -60.0, 80.0], ["escombros", 130.0, 60.0]]


func _ready() -> void:
	_correr.call_deferred()


func _es_muro(c: Vector2i) -> bool:
	return c.y < 3 or c.x < 2 or c.x >= ANCHO - 2 or c.y >= ALTO - 1


func _correr() -> void:
	var t2: bool = OS.get_cmdline_user_args().has("t2")
	var tramo: String = "cueva" if t2 else "roca"
	C.cueva(self, ANCHO, ALTO, _es_muro, 4321, tramo)
	_musgo_del_suelo(tramo)
	var lista: Array = DE_T2 if t2 else DE_T1
	for lado in 2:
		for i in lista.size():
			var n: String = lista[i]
			if lado == 1 and NO_EN_MUSGO.has(n):
				continue
			var nombre: String = n + ("_musgo" if lado == 1 and CON_MUSGO.has(n) else "")
			var pies := Vector2((3.6 + (i % 3) * 4.3 + lado * 15.0) * C.CEL, (6.4 + (i / 3) * 3.6) * C.CEL)
			var s := C.dibujo(self, RUTA % [tramo, nombre], pies, false, 3.0)
			s.z_index = int(pies.y)
			C.rotulo(self, nombre.replace("_", " "), pies + Vector2(0.0, 6.0))
	# la ZONA DE RUINAS: su enlosado y encima lo suyo (a la derecha, en el musgo, todo musgoso)
	for lado in 2:
		var centro := Vector2((8.5 + lado * 15.5) * C.CEL, 24.0 * C.CEL)
		C.dibujo(self, RUTA % [tramo, "suelo_ruinas" + ("_musgo" if lado == 1 else "")], centro, true).z_index = 1
		for r in RUINAS:
			var pies: Vector2 = centro + Vector2(r[1], r[2])
			var s3 := C.dibujo(self, RUTA % [tramo, String(r[0]) + ("_musgo" if lado == 1 else "")], pies, false, 3.0)
			s3.z_index = int(pies.y)
		C.rotulo(self, "zona de ruinas" + (" con musgo" if lado == 1 else ""), centro + Vector2(0.0, 124.0))
	# raices colgando de la pared de arriba: el lienzo, pegado por arriba al contorno de la roca
	for x in [5.0, 13.0, 24.0]:
		var p: Vector2 = C.borde(Vector2(x * C.CEL, 4.5 * C.CEL), Vector2(0, 1))
		C.dibujo(self, RUTA % [tramo, "raices_pared"], p + Vector2(0.0, 30.0 * C.ARTE - 6.0), false, 0.0)
	if t2:   # la telaraña en la esquina de arriba a la izquierda
		var e: Vector2 = C.borde(Vector2(4.0, 5.0) * C.CEL, Vector2(1, 1))
		var s2 := C.dibujo(self, RUTA % [tramo, "capullo_telarana"], e - Vector2(14.0, 14.0), true)
		s2.centered = false
		s2.position = e - Vector2(14.0, 14.0)
	C.muneco(self, Vector2(16.3 * C.CEL, 11.0 * C.CEL))
	var salida: String = ProjectSettings.globalize_path("res://material/recolectables")
	await C.fotos(self, Vector2(ANCHO, ALTO) * C.CEL,
		[Vector2(8.5, 8.5) * C.CEL, Vector2(23.5, 8.5) * C.CEL, Vector2(8.5, 15.0) * C.CEL, Vector2(8.5, 24.0) * C.CEL, Vector2(24.0, 24.0) * C.CEL],
		salida, "lamina_ambiente_t2" if t2 else "lamina_ambiente_t1")
	get_tree().quit(0)


# La capa de MUSGO de verdad (TerrenoSprites "musgo", la del piso) en la mitad derecha.
func _musgo_del_suelo(tramo: String) -> void:
	var capa := TileMapLayer.new()
	capa.tile_set = TerrenoSprites.tileset_de_tramos(PackedStringArray([tramo]))
	capa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	capa.z_index = 1
	add_child(capa)
	var hay := func(v: Vector2i) -> bool: return v.x >= MUSGO_DESDE and v.x < ANCHO - 2 and v.y >= 3 and v.y < ALTO - 1
	for y in ALTO:
		for x in ANCHO:
			var c := Vector2i(x, y)
			if hay.call(c):
				capa.set_cell(c, 0, TerrenoSprites.celda_para("musgo", c, TerrenoSprites.mascara(c, hay), 4321))

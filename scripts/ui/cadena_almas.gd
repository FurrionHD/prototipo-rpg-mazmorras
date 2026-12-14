extends Control
# ============================================================
#  cadena_almas.gd -- LA BARRA DE ALMAS DEL REY INMORTAL (14/12/2026; el jefe: "me mola mucho el concepto visual")
# ============================================================
#  Cinco calaveras de toro encadenadas ENCIMA de la vida: cada una, un quinto del alma. Se apagan de derecha a izquierda; al
#  romperse, la cadena se parte y las calaveras caen y se quedan apagadas. Lo que pinta es lo que se VE (alma.gd.vista: espera a
#  su golpe). Los mismos pixeles que su lamina (tools/sprites_sdf/minotauro_almas_lamina.py).

const _TAlma = preload("res://scripts/core/combatant/alma.gd")
const N := 5
const CAL := ["c.........c", "cc.......cc", ".cchhhhhcc.", "..hhhhhhh..", "..hoohooh..", "..hoohooh..", "...hhhhh...", "...shhhs...", "....shs...."]
const VIVA := {"c": Color8(150, 138, 112), "h": Color8(230, 222, 196), "s": Color8(170, 158, 130), "o": Color8(90, 255, 190)}
const MUERTA := {"c": Color8(62, 60, 64), "h": Color8(88, 86, 90), "s": Color8(66, 64, 68), "o": Color8(24, 22, 28)}
const ESLABON := Color8(70, 235, 175)
const ESLABON_MUERTO := Color8(74, 70, 72)
const LLAMA := Color8(60, 220, 160)
const LLAMA_CLARA := Color8(190, 255, 230)
const ANCHO_CAL := 11
const ALTO := 15             # 5 de llama y caida, 9 de calavera y uno de aire
const T_ROTA := 0.7

var c: Combatant = null
var _visto: float = -1.0
var _rota: float = -1.0      # s desde que se partio (-1 = entera)
var _lat: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size.y = ALTO * _px()


# Cuanto mide un pixel de la calavera (entero): que quepan las cinco.
func _px() -> int:
	return maxi(1, int(size.x / float(N * ANCHO_CAL + (N - 1) * 2)))   # (con un eslabon entre cada dos, por lo menos)


func _process(delta: float) -> void:
	if c == null:
		return
	var k: float = _TAlma.vista(c) if c.is_alive() else 0.0
	if k <= 0.0 and _visto > 0.0:
		_rota = 0.0
	elif k <= 0.0 and _visto < 0.0:
		_rota = T_ROTA
	if _rota >= 0.0 and _rota < T_ROTA:
		_rota += delta
		queue_redraw()
	var lat: int = int(Time.get_ticks_msec() / 220) % 2
	if not is_equal_approx(k, _visto) or lat != _lat:
		queue_redraw()
	_visto = k
	_lat = lat
	var alto: float = ALTO * _px()
	if custom_minimum_size.y != alto:
		custom_minimum_size.y = alto


func _draw() -> void:
	if c == null:
		return
	var px: float = _px()
	var ancho: float = size.x / px
	var paso: float = (ancho - ANCHO_CAL) / float(N - 1)
	var vivas: float = maxf(_visto, 0.0) * N
	var rota: float = clampf(_rota / T_ROTA, 0.0, 1.0) if _rota >= 0.0 else 0.0
	for k in N:
		var x0: float = roundf(k * paso)
		var lleno: float = clampf(vivas - k, 0.0, 1.0)
		if k < N - 1:   # los eslabones: sueltos y caidos si esta rota
			var j: int = 0
			var x: float = x0 + ANCHO_CAL + 1.0
			while x + 2.0 <= roundf((k + 1) * paso) - 1.0:
				var y: float = 9.0 + float(j % 2)
				if rota > 0.0:
					y = minf(13.0, y + rota * (2.0 + absf(sin(k * 2.3 + j)) * 4.0))
				if rota <= 0.0 or j != 1:
					draw_rect(Rect2(Vector2(x, y) * px, Vector2(2, 2) * px), ESLABON if vivas > k + 1 else ESLABON_MUERTO)
				x += 3.0
				j += 1
		var cae: float = roundf(rota * rota * (2.0 if k % 2 == 1 else 0.0))
		for yy in CAL.size():
			var fila: String = CAL[yy]
			for xx in fila.length():
				var ch: String = fila[xx]
				if ch != ".":
					var col: Color = (VIVA if lleno > 0.0 and (xx + 0.5) / ANCHO_CAL <= lleno + 0.001 else MUERTA)[ch]
					draw_rect(Rect2(Vector2(x0 + xx, 4.0 + yy + cae) * px, Vector2(px, px)), col)
		if lleno > 0.0:
			for p in [[5, 3, LLAMA], [4, 4, LLAMA], [6, 4, LLAMA], [5, 4, LLAMA_CLARA], [5 + (k + _lat) % 2, 2, LLAMA], [5 - (k + _lat) % 2, 1, Color(LLAMA, 0.6)]]:
				draw_rect(Rect2(Vector2(x0 + p[0], p[1]) * px, Vector2(px, px)), p[2])

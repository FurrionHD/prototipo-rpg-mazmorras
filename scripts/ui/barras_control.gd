extends Control
# ============================================================
#  LAS BARRAS DE CONTROL bajo la vida (01/12, la lamina B que eligio el jefe)
# ============================================================
# Una barrita fina por control, partida en tantos trozos como cargas pide (Combatant.umbral_control), con el glifo de su
# estado a la izquierda y SU color: Aturdido (el Mareo) amarillo, Miedo morado, Paralisis celeste. La del Aturdido se ve
# SIEMPRE; las demas, solo mientras tienen alguna carga. En el modo MINI del mapa (la barrita sobre la cabeza) solo va la
# del Aturdido, sin glifo: no cabe mas.
#
# El alto es FIJO (dos filas; si un dia hay mas, se aprietan): como los chips, que entre o salga una barra no mueve nada.

const ORDEN := [StatusEffects.Id.ATURDIDO, StatusEffects.Id.MIEDO, StatusEffects.Id.PARALISIS, StatusEffects.Id.DERRIBADO, StatusEffects.Id.CONGELADO]
const COLOR := {
	StatusEffects.Id.ATURDIDO: Color8(240, 200, 70),
	StatusEffects.Id.MIEDO: Color8(172, 112, 242),
	StatusEffects.Id.PARALISIS: Color8(90, 200, 230),
	StatusEffects.Id.DERRIBADO: Color8(220, 130, 60),
	StatusEffects.Id.CONGELADO: Color8(170, 226, 255),
}
const ICONO := {
	StatusEffects.Id.ATURDIDO: "res://assets/ui/estados/aturdido.png",
	StatusEffects.Id.MIEDO: "res://assets/ui/estados/miedo.png",
	StatusEffects.Id.PARALISIS: "res://assets/ui/estados/paralisis.png",
	StatusEffects.Id.DERRIBADO: "res://assets/ui/estados/derribado.png",
	StatusEffects.Id.CONGELADO: "res://assets/ui/estados/congelado.png",
}
const VACIO := Color8(66, 62, 80)
const ALTO := 24.0        # dos filas de 12
const ALTO_MINI := 5.0
const HUECO := 1.0        # entre trozo y trozo: la raya NEGRA que marca el corte
const BORDE := Color8(16, 16, 24)   # (01/12, el jefe) el negro del borde de la vida, alrededor y entre trozos

var c: Combatant = null
var modo_mini: bool = false:
	set(v):
		modo_mini = v
		custom_minimum_size.y = ALTO_MINI if v else ALTO
		queue_redraw()

var _firma: String = ""
var _tex: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = ALTO_MINI if modo_mini else ALTO
	for id in ICONO:
		_tex[id] = load(ICONO[id])


# Solo se repinta cuando cambia algo (cargas o lo que pide).
func _process(_delta: float) -> void:
	if c == null:
		return
	var f: String = "%d|%s|" % [c.get_instance_id(), size]   # (otro combatiente u otro tamaño: tambien se repinta)
	for id in ORDEN:
		f += "%d/%d," % [c.cargas_control(id), c.umbral_control(id)]
	if f != _firma:
		_firma = f
		queue_redraw()


func filas() -> Array:
	var out: Array = []
	for id in ORDEN:
		if id == StatusEffects.Id.ATURDIDO or c.cargas_control(id) > 0:
			out.append(id)
	return out


func _draw() -> void:
	if c == null:
		return
	var ids: Array = [StatusEffects.Id.ATURDIDO] if modo_mini else filas()
	var alto_fila: float = size.y if modo_mini else size.y / float(maxi(ids.size(), 2))
	for i in ids.size():
		var id: int = ids[i]
		var y: float = alto_fila * i
		var x0: float = 0.0
		var alto_barra: float = alto_fila
		if not modo_mini:
			var lado: float = minf(alto_fila - 1.0, 11.0)
			var tex: Texture2D = _tex.get(id)
			if tex != null:
				draw_texture_rect(tex, Rect2(0.0, y + (alto_fila - lado) * 0.5, lado, lado), false)
			x0 = lado + 3.0
			alto_barra = maxf(6.0, roundf(alto_fila * 0.7))
		var yb: float = roundf(y + (alto_fila - alto_barra) * 0.5)
		var total: int = maxi(1, c.umbral_control(id))
		var llenas: int = mini(c.cargas_control(id), total)
		var ancho: float = size.x - x0
		# Fondo negro (el borde) y los trozos por dentro, separados por rayas negras: el corte de cada carga se ve.
		draw_rect(Rect2(x0, yb, ancho, alto_barra), BORDE)
		var dentro := Rect2(x0 + 1.0, yb + 1.0, ancho - 2.0, alto_barra - 2.0)
		var hueco: float = HUECO if modo_mini else 2.0   # en la ficha, el corte mas gordo: se ve de lejos
		var trozo: float = (dentro.size.x - hueco * float(total - 1)) / float(total)
		for k in total:
			var tx: float = roundf(dentro.position.x + float(k) * (trozo + hueco))
			var tx2: float = roundf(dentro.position.x + float(k) * (trozo + hueco) + trozo)
			draw_rect(Rect2(tx, dentro.position.y, maxf(1.0, tx2 - tx), dentro.size.y), COLOR[id] if k < llenas else VACIO)

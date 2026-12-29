# ============================================================
#  ver_expedicion_nuevos.gd  --  HERRAMIENTA, no parte del juego (21/12).
#  LA ANIMACION DE MANDAR UNA EXPEDICION CON LOS PERSONAJES NUEVOS y sus gestos: el primero arranca el papel de un tiron, lo
#  coge con las dos manos, se gira con el y lo lee. La escena es la de verdad (anim_expedicion.gd); aqui solo cambian el
#  gesto y el papel, que ahora va en la mano. Una vuelta y se cierra (para --write-movie). EXP_HORA=800 fija la hora.
# ============================================================
extends Control

const Nuevo = preload("res://tools/visores/muneco_nuevo.gd")
const Grupo = preload("res://tools/ver_anim_expedicion.gd")


class Escena extends "res://scripts/ui/encargos/anim_expedicion.gd":
	const T_TIRA := 0.52          # en que parte del gesto esta el tiron

	func montar_con_nuevos(padre: Control, gente: Array) -> void:
		_montar(padre, gente, "En marcha. Vuelven en 4 h.")
		for a in _gente:
			var s: Sprite2D = Nuevo.poner(a["mu"], a["i"])
			if int(a["i"]) == 0:
				s.guion = _gesto
		_poner()

	func _gesto(_mu: Node) -> Array:
		if _t >= T_SELLO or _t < LLEGAN:
			return []
		if _t < SE_VUELVE:
			var u: float = remap(_t, LLEGAN, ARRANCA, 0.0, T_TIRA) if _t < ARRANCA else remap(_t, ARRANCA, SE_VUELVE, T_TIRA, 1.0)
			return ["arrancar", NORTE, int(u * 11.0)]
		if _t < SE_VUELVE + 0.4:
			return ["girarse", NORTE, int((_t - SE_VUELVE) / 0.4 * 7.99)]
		return ["leer", SUR, -1]

	# el papel ya no vuela suelto: lo lleva en la mano. Quedan las virutas del tiron
	func _dibujar_papel_arrancado() -> void:
		var d: float = _t - ARRANCA
		if d < 0.0 or d > 0.75:
			return
		for k in 5:
			var v := Vector2(-14.0 + 9.0 * k, -26.0 - 7.0 * ((k * 3) % 4))
			var q: Vector2 = TABLON + HUECO + Vector2(7, 2) + v * d + Vector2(0, 70.0 * d * d)
			_delante.draw_rect(Rect2(q.round(), Vector2(1 + k % 2, 1)), Color(0.93, 0.84, 0.65))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 5:
		await get_tree().process_frame
	CicloDia.hora_forzada = float(OS.get_environment("EXP_HORA")) if OS.get_environment("EXP_HORA") != "" else 1625.0
	var a := Escena.new()
	a._piso = "Piso 7"
	a._tiempo = "4 horas"
	a.montar_con_nuevos(self, Grupo.grupo(4))
	while is_instance_valid(a):
		await get_tree().process_frame
	get_tree().quit()

# ============================================================
# LA PALANCA DE LAS RUINAS (fase 6b, 09/12): se usa con F (grupo "interactable", como la escalera) y le PIDE a la sala que
# hunda los barrotes de la sala del cofre (net_ruinas.tirar_palanca); su juego no cambia nada hasta que ella contesta.
# Se tira una vez por cada apertura de la ruina, y vale para todos. La monta scripts/world/piso/ruinas_barrotes.gd.
# Sin class_name: por preload.
# ============================================================
extends Node2D

const RUTA := "res://assets/sprites/ambiente/ruinas/"

var ruina: int = -1
var bajada: bool = false
var radio_extra: float = 8.0
var _spr: Sprite2D
var _est: String = "A"
var _arte: float = 2.0
var _pies: int = 3


func montar(est: String, arte: float, pies: int) -> void:
	_est = est
	_arte = arte
	_pies = pies
	_spr = Sprite2D.new()
	_spr.centered = false
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(arte, arte)
	add_child(_spr)
	var cuerpo := StaticBody2D.new()   # el bloque choca (como los grandes del ambiente)
	var forma := CollisionShape2D.new()
	var caja := RectangleShape2D.new()
	caja.size = Vector2(24, 12)
	forma.shape = caja
	forma.position = Vector2(0, 4)
	cuerpo.add_child(forma)
	add_child(cuerpo)
	bajar(false)


func bajar(si: bool) -> void:
	bajada = si
	if si:
		remove_from_group("interactable")   # tirada: ya no hay nada que hacer con ella
	else:
		add_to_group("interactable")
	var tex: Texture2D = load(RUTA + "palanca_%s_%s.png" % ["bajada" if si else "arriba", _est])
	_spr.texture = tex
	# los pies, en el medio de la celda y un poco por debajo (como ambiente.PIES)
	_spr.position = Vector2(-tex.get_width() * _arte * 0.5, 10.0 - (tex.get_height() - _pies) * _arte)


func texto_interaccion() -> String:
	return "" if bajada or not is_visible_in_tree() else "Tirar de la palanca"


func interact_with_player() -> void:
	if bajada or not is_visible_in_tree():
		return
	Net.ruinas.tirar_palanca(ruina)

# ============================================================
# UN COFRE DE LAS RUINAS (fase 6d, 09/12): se abre con F (grupo "interactable", como la palanca) y le PIDE a la sala que te
# lo deje abrir (net_ruinas.abrir_cofre); su juego no cambia nada hasta que ella contesta. Cada cofre lo abre UNO, que se
# lleva todo lo de dentro, y cada uno abre como mucho uno por apertura de la ruina. Los monta piso/ruinas_cofres.gd.
# Sin class_name: por preload.
# ============================================================
extends Node2D

const RUTA := "res://assets/sprites/ambiente/ruinas/"

var ruina: int = -1
var k: int = 0
var abierto: bool = false
var radio_extra: float = 12.0
var _spr: Sprite2D
var _cuerpo: StaticBody2D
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
	_cuerpo = StaticBody2D.new()   # el cofre choca (como la palanca)
	var forma := CollisionShape2D.new()
	var caja := RectangleShape2D.new()
	caja.size = Vector2(52, 14)
	forma.shape = caja
	forma.position = Vector2(0, 3)
	_cuerpo.add_child(forma)
	add_child(_cuerpo)
	poner(false, false)


# visto: si esta en la ruina esta vez (la sala dice cuantos hay); si: abierto.
func poner(visto: bool, si: bool) -> void:
	visible = visto
	abierto = si
	(_cuerpo.get_child(0) as CollisionShape2D).set_deferred("disabled", not visto)
	if visto and not si:
		add_to_group("interactable")
	else:
		remove_from_group("interactable")   # abierto o fuera: ya no hay nada que hacer con el
	var tex: Texture2D = load(RUTA + "cofre_%s_%s.png" % ["abierto" if si else "cerrado", _est])
	_spr.texture = tex
	# los pies, en el medio de la celda y un poco por debajo (como la palanca)
	_spr.position = Vector2(-tex.get_width() * _arte * 0.5, 10.0 - (tex.get_height() - _pies) * _arte)


func texto_interaccion() -> String:
	return "" if abierto or not is_visible_in_tree() else "Abrir el cofre"


func interact_with_player() -> void:
	if abierto or not is_visible_in_tree():
		return
	Net.ruinas.abrir_cofre(ruina, k)

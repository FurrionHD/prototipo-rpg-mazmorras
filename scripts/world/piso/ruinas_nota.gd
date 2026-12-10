# ============================================================
# LA NOTA DEL ACERTIJO DE LAS RUINAS (10/12, el jefe: "en otra sala, se lee en pantalla"). Un pergamino en el suelo; con F
# sale su texto en grande (scripts/ui/nota_ruinas.gd). El texto lo arma scripts/world/ruinas_acertijo.gd con el orden que
# manda la sala; sin texto (modo de un solo mecanismo) no sale. Lo monta scripts/world/piso/ruinas_mecanismos.gd.
# Sin class_name: por preload.
# ============================================================
extends Node2D

const _Panel := preload("res://scripts/ui/nota_ruinas.gd")

var texto: String = ""
var _spr: Sprite2D


func montar(arte: float) -> void:
	_spr = Sprite2D.new()
	_spr.texture = load("res://assets/sprites/ambiente/ruinas/nota.png")
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(arte, arte)
	add_child(_spr)
	poner("")


func poner(t: String) -> void:
	texto = t
	visible = not t.is_empty()
	if visible:
		add_to_group("interactable")
	else:
		remove_from_group("interactable")
		_Panel.cerrar(get_tree() if is_inside_tree() else null)


func texto_interaccion() -> String:
	return "Leer la nota" if visible and is_visible_in_tree() else ""


func interact_with_player() -> void:
	if texto.is_empty() or not is_visible_in_tree():
		return
	_Panel.abrir(self, texto)

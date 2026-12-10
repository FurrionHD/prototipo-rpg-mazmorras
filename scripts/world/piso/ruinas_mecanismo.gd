# ============================================================
# UN MECANISMO DEL PUZLE DE LAS RUINAS (10/12): uno de la PARED (antorcha, espada, libro, palanquita: se usa con F) o una
# PLACA del suelo (se pisa: la mira la sala por tu sombra). Su juego no decide nada: con F le PIDE a la sala que lo tire
# (Net.ruinas.puzle.tirar) y se pinta abajo o arriba cuando ella lo dice. Lo montan scripts/world/piso/ruinas_mecanismos.gd.
# Arte: tools/hornear_ruinas_mecanismos.py (mec_<tipo>_<0|1>_<E>, placa_<glifo>_<0|1>_<E>). Sin class_name: por preload.
# ============================================================
extends Node2D

const RUTA := "res://assets/sprites/ambiente/ruinas/"

var ruina: int = -1
var id: int = -1          # 0..9 los sitios de pared, 10..12 las placas, 20..23 las palanquitas (como en la sala)
var placa: bool = false
var nombre: String = ""   # el tipo (pared) o el glifo (placa)
var activo: bool = false  # sale en esta apertura
var abajo: bool = false
var fijo: bool = false    # resuelto: ya no se toca (las palanquitas se suben y bajan hasta entonces)
var _spr: Sprite2D
var _est: String = "A"
var _arte: float = 2.0


func montar(est: String, arte: float, es_placa: bool, cual: String) -> void:
	_est = est
	_arte = arte
	placa = es_placa
	nombre = cual
	_spr = Sprite2D.new()
	_spr.centered = false
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(arte, arte)
	add_child(_spr)
	poner(false, false)


# La sala dice si sale en esta apertura, si esta tirado / pisado y (los sitios de pared) que es esta vez.
func poner(si: bool, baja: bool, tipo: String = "", resuelto: bool = false) -> void:
	activo = si
	abajo = baja
	fijo = resuelto
	if tipo != "":
		nombre = tipo
	visible = si
	if _se_toca():
		add_to_group("interactable")
	else:
		remove_from_group("interactable")
	var cel: float = float(DungeonGenerator.CELDA)
	var k: String
	if placa:   # la baldosa de SU fila (las losas al tresbolillo cambian de fila a fila: ruinas_vista)
		k = "placa_%s_%d_%s_%d" % [nombre, int(baja), _est, posmod(int(floor(position.y / cel)), 2)]
	else:
		k = "mec_%s_%d_%s" % [nombre, int(baja), _est]
	var tex: Texture2D = load(RUTA + k + ".png")
	_spr.texture = tex
	if placa:
		_spr.position = Vector2(-cel * 0.5, -cel * 0.5)   # (el nodo esta en el centro de su celda)
	else:
		# la ultima fila del dibujo (la de los de pared lleva debajo una de sombra) en el pie del muro + PIES
		# (tools/hornear_ruinas_mecanismos.py: la estanteria es un mueble de pie, mas abajo)
		var ultima: int = tex.get_height() - (1 if nombre == "libro" else 2)
		var pie: int = 7 if nombre == "libro" else 1
		_spr.position = Vector2(-tex.get_width() * _arte * 0.5, -cel * 0.5 + (pie - 1 - ultima) * _arte)
	_choque_mueble(si and nombre == "libro")


# La estanteria es un mueble de pie: choca (como el cofre); lo de la pared no.
var _cuerpo: StaticBody2D


func _choque_mueble(si: bool) -> void:
	if si and _cuerpo == null:
		_cuerpo = StaticBody2D.new()
		var forma := CollisionShape2D.new()
		var caja := RectangleShape2D.new()
		caja.size = Vector2(16.0 * _arte, 6.0 * _arte)
		forma.shape = caja
		forma.position = Vector2(0, -float(DungeonGenerator.CELDA) * 0.5 + 3.0 * _arte)
		_cuerpo.add_child(forma)
		add_child(_cuerpo)
	if _cuerpo != null:
		(_cuerpo.get_child(0) as CollisionShape2D).set_deferred("disabled", not si)


const TEXTOS := {"antorcha": "Tirar de la antorcha", "espada": "Tirar de la espada", "libro": "Sacar el libro",
	"palanquita": "Bajar la palanca"}


# Las placas se pisan; lo tirado ya no (menos las palanquitas, que suben y bajan hasta que se resuelve).
func _se_toca() -> bool:
	return activo and not placa and not fijo and (not abajo or nombre == "palanquita")


func texto_interaccion() -> String:
	if not _se_toca() or not is_visible_in_tree():
		return ""
	return "Subir la palanca" if (nombre == "palanquita" and abajo) else String(TEXTOS.get(nombre, "Tirar"))


func interact_with_player() -> void:
	if not _se_toca() or not is_visible_in_tree():
		return
	Net.ruinas.puzle.tirar(ruina, id)

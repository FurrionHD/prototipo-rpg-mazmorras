# ============================================================
#  cartera_ops_baul.gd  (sin class_name: lo usa cartera_ops.gd por preload)
#  EL BAUL DE MATERIALES DEL HOGAR, por la SALA (SALA DUENA, tanda 2, 04/12): guardar, recoger, mover un monton y vender
#  desde casa. El baul es del MUNDO (Game.baul de la sala) y la bolsa, tuya (montada en Game): la operacion toca las dos
#  cosas JUNTAS. Antes tu juego cogia el permiso, lo hacia en su copia y mandaba la diferencia del baul por un lado y la de
#  la bolsa por otro.
#
#  EL PERMISO DEL TALLER sigue mientras quede una accion de taller en el juego del jugador (net_hogar.abrir_taller): si otro
#  esta a mitad, la sala contesta "ocupado" y el cliente lo reintenta un rato (net_cartera.pedir_baul).
# ============================================================
extends RefCounted

const _R := preload("res://scripts/core/game/cartera_datos.gd")


# Hace 'accion' con el baul cogido y reparte lo que cambie a quien lo tenga a la vista.
static func con_baul(accion: Callable) -> Dictionary:
	if not Net.activo:
		return accion.call()
	if not Net.hogar.abrir_taller_host_ya():
		return _R.no("ocupado")
	var r: Variant = accion.call()
	Net.hogar.cerrar_taller()
	return r if r is Dictionary else _R.no("error")


static func _hecho(n: int) -> Dictionary:
	return _R.si(n) if n > 0 else _R.no("nada")


# [] Todos los materiales de la bolsa, a casa.
static func guardar(_a: Array) -> Dictionary:
	return con_baul(func() -> Dictionary: return _hecho(Game.escaparate.guardar_materiales_en_hogar()))


# [todo, peso que le cabe sin ir lento]. El peso lo dice el: pasarse no es trampa, la sobrecarga solo le frena a el.
static func recoger(a: Array) -> Dictionary:
	if a.size() < 2 or not (a[0] is bool) or not (a[1] is float) or not is_finite(a[1]):
		return _R.no("datos")
	return con_baul(func() -> Dictionary: return _hecho(Game.escaparate.recoger_materiales_del_hogar(a[0], a[1])))


# [el material como viaja por la red, a casa (o a la bolsa), cuantos]
static func mover(a: Array) -> Dictionary:
	var m: MaterialItem = _material(a)
	var n: int = _R.entero(a, 2, 1, 999999)
	if m == null or n < 0 or not (a[1] is bool):
		return _R.no("datos")
	return con_baul(func() -> Dictionary: return _hecho(Game.escaparate.mover_monton_material(m, a[1], n)))


# [el material, cuantos]. res = lo cobrado.
static func vender(a: Array) -> Dictionary:
	var m: MaterialItem = _material(a)
	var n: int = _R.entero(a, 1, 1, 999999)
	if m == null or n < 0:
		return _R.no("datos")
	return con_baul(func() -> Dictionary: return _hecho(Game.tienda.vender_item(m, n, true)))


static func _material(a: Array) -> MaterialItem:
	return Net.suelo._item_de_dict(a[0]) as MaterialItem if not a.is_empty() and a[0] is Dictionary else null

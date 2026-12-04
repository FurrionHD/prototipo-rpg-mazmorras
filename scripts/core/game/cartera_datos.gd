# ============================================================
#  cartera_datos.gd  (sin class_name: las operaciones de la cartera lo usan por preload)
#  COMPROBAR LO QUE LLEGA a la sala y la forma de sus respuestas {"ok", "msg", "res"}.  (SALA DUENA, 04/12)
# ============================================================
extends RefCounted


# Un recurso del juego por su ruta: solo de res://resources/ (nada de rutas raras) y que exista.
static func recurso(a: Array, i: int) -> Resource:
	if i >= a.size() or not (a[i] is String):
		return null
	var ruta: String = a[i]
	if not ruta.begins_with("res://resources/") or ".." in ruta or not ResourceLoader.exists(ruta):
		return null
	return load(ruta)


# Un entero dentro de [lo, hi]; -1 si falta, no es numero o se sale.
static func entero(a: Array, i: int, lo: int, hi: int) -> int:
	if i >= a.size() or not (a[i] is int or a[i] is float):
		return -1
	var v: float = float(a[i])
	if v != floorf(v) or v < lo or v > hi:
		return -1
	return int(v)


static func si(res: Variant = null) -> Dictionary:
	return {"ok": true, "msg": "", "res": res}


static func no(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg, "res": null}

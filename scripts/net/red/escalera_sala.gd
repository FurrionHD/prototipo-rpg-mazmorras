# ============================================================
# DE PISO EN PISO, POR LA ESCALERA (la pasada del 07/12). Su juego pide el viaje al usar una escalera (stairs.gd: el de al
# lado, arriba o abajo) y la sala se lo daba a cualquier piso abierto desde cualquier sitio. Ahora: solo al de al lado, y
# estando (su sombra) a alcance de una escalera de ese piso que vaya en esa direccion. La ARENA, solo con el panel; y desde
# el PUEBLO no se viaja por aqui (se entra por la puerta: Net.pisos._pedir_entrar). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Alcance := preload("res://scripts/net/red/alcance_sala.gd")
const EXTRA := 32.0   # (la escalera ocupa su celda)


static func vale(quien: int, viejo: int, nuevo: int) -> bool:
	var arena: int = Game.reloj_pisos.PISO_ARENA
	if not Net.soy_sala or quien == 1 or viejo == arena:
		return true
	if nuevo == arena:   # (07/12) la arena de pruebas es del panel
		if not preload("res://scripts/net/vale_sala.gd").desarrollo():
			print("[pisos] %d pide la arena sin el panel" % quien)
			return false
		return true
	if viejo < 1:   # (07/12) desde el pueblo se entra por la puerta (Net.pisos._pedir_entrar), no por aqui
		print("[pisos] %d pide el piso %d desde el pueblo sin pasar por la puerta" % [quien, nuevo])
		return false
	if absi(nuevo - viejo) != 1:
		print("[pisos] %d pide ir del piso %d al %d: solo al de al lado" % [quien, viejo, nuevo])
		return false
	var sube: bool = nuevo < viejo
	var pv: PisoVivo = PisoVivo.del_lugar("piso:%d" % viejo)
	if pv == null:
		return false
	for e in pv.nodos(&"escalera"):
		if is_instance_valid(e) and bool(e.get("sube")) == sube \
				and _Alcance.llega(quien, "piso:%d" % viejo, (e as Node2D).global_position, EXTRA):
			return true
	print("[pisos] %d pide %s sin estar en la escalera" % [quien, "subir" if sube else "bajar"])
	return false

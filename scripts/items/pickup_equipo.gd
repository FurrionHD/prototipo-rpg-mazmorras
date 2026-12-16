# ============================================================
#  pickup_equipo.gd  (por preload, lo usa drop_pickup.gd)
#  UNA PIEZA DE EQUIPO EN EL SUELO: su mismo dibujo de la rejilla (RetratoPieza: con los colores de su tier y sus mejoras)
#  y los destellos de su RAREZA.
# ============================================================
extends RefCounted

const _Suelo := preload("res://scripts/core/game/suelo_equipo.gd")
const _Retrato := preload("res://scripts/ui/retrato_pieza.gd")
const LADO := 24.0


# Devuelve si era una pieza con dibujo (entonces el drop no pinta su icono).
static func poner(drop: Node2D, item: Resource) -> bool:
	if not _Suelo.se_suelta(item):
		return false
	Particulas.destellos(drop, Game.escaparate.color_rareza_de(item), Vector2(LADO, LADO),
		Game.escaparate.intensidad_rareza_de(item))
	var tr: TextureRect = _Retrato.nodo()
	drop.add_child(tr)
	if not _Retrato.poner(tr, item, _Retrato.ESC_CELDA):
		tr.queue_free()
		return false
	_Retrato.encajar(tr, Vector2.ZERO, LADO)
	return true

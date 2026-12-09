# ============================================================
# EL AGUA DEL ARROYO NO SE PISA (07/12, el jefe: "se hace raro que se pueda pisar el agua"; "quizas la orilla si, pero lo
# demas no"). Una caja por celda de agua (sin las de PUENTE), metida ORILLA px solo por los lados que dan a SECO: la orilla
# se pisa y entre dos celdas de agua no queda rendija. Del lado del lago no se mete (el lago ya choca entero).
# Lo monta geometria._decorar, en la SALA igual que en cada espejo (el piso se construye en los dos): el choque es el mismo
# sin mandar nada por la red. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const ORILLA := 6.0   # px de la orilla que se pisan

static func poner(geo: Node, agua: Dictionary, puentes: Dictionary, lago: Dictionary) -> StaticBody2D:
	var cel: float = float(DungeonGenerator.CELDA)
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "ChoqueAgua"
	var bloquea := func(v: Vector2i) -> bool: return (agua.has(v) and not puentes.has(v)) or lago.has(v)
	for c in agua:
		if puentes.has(c):
			continue
		var izq: float = 0.0 if bloquea.call(c + Vector2i.LEFT) else ORILLA
		var der: float = 0.0 if bloquea.call(c + Vector2i.RIGHT) else ORILLA
		var arr: float = 0.0 if bloquea.call(c + Vector2i.UP) else ORILLA
		var aba: float = 0.0 if bloquea.call(c + Vector2i.DOWN) else ORILLA
		var forma := RectangleShape2D.new()
		forma.size = Vector2(cel - izq - der, cel - arr - aba)
		var col := CollisionShape2D.new()
		col.shape = forma
		col.position = Vector2(c) * cel + Vector2(izq + forma.size.x * 0.5, arr + forma.size.y * 0.5)
		cuerpo.add_child(col)
	geo.add_child(cuerpo)
	return cuerpo

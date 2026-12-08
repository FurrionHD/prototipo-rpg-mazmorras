extends RefCounted
# (08/12) LA LUZ ENTRA EN LAS ESCALERAS DE LA PARED. La vision (world/vision.gd) cuenta por celdas de roca, y la escalera
# esta tallada DENTRO de la roca: sin esto solo se alumbraba la cara del muro y el hueco quedaba a oscuras, como pared
# (el jefe: "al estar dentro de la pared no le sirve la iluminacion, funciona como cualquier otra pared").
# Aqui se abren a la luz las subceldas del hueco: lo ancho de la boca y hacia dentro de la roca.

const ANCHO_PX := 34.0     # medio ancho del hueco, a cada lado del centro de la boca
const HONDO_PX := 56.0     # cuanto entra en la roca desde la boca


static func abrir(vision, infos: Array) -> void:
	var sub: int = vision.SUB
	var lado_px: float = float(DungeonGenerator.CELDA) / float(sub)
	for info in infos:
		if not (info is Dictionary) or info.is_empty() or not info.has("boca"):
			continue
		var boca: Vector2 = Vector2(info["boca"])
		var normal: Vector2 = Vector2(info["normal"]).normalized()   # hacia el suelo
		var dentro: Vector2 = -normal
		var lado: Vector2 = Vector2(-normal.y, normal.x)
		var a: float = -ANCHO_PX
		while a <= ANCHO_PX:
			var h: float = -lado_px
			while h <= HONDO_PX:
				var p: Vector2 = boca + lado * a + dentro * h
				var x: int = int(floor(p.x / lado_px))
				var y: int = int(floor(p.y / lado_px))
				if x >= 0 and y >= 0 and x < vision.ancho and y < vision.alto:
					vision._solido[y * vision.ancho + x] = 0
				h += lado_px * 0.5
			a += lado_px * 0.5

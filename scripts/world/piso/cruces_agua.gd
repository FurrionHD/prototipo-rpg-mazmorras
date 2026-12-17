# ============================================================
# LOS CRUCES DEL ARROYO EN EL PISO (07/12; los datos, scripts/world/arroyo.gd; el dibujo, scripts/fx/puente_sprites.gd): un
# ARCO de roca donde el arroyo baja y PASADERAS donde va de lado. El agua se pinta entera por debajo; esto va encima. Solo en
# los espejos: la SALA no dibuja (el choque ya deja pasar por las celdas de cruce, choque_agua.gd).
# El lomo del arco es el SUELO de verdad (de la baldosa del atlas que hay en cada sitio): casa con el de alrededor.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")
const _TPuente := preload("res://scripts/fx/puente_sprites.gd")


static func poner(geo: Node, cruces: Array, tramo: String, sem: int, agua: Dictionary = {}) -> void:
	if cruces.is_empty() or DisplayServer.get_name() == "headless":
		return
	var cel: float = float(DungeonGenerator.CELDA)
	var atlas: Image = TerrenoSprites.atlas_de(tramo).get_image()
	if atlas.is_compressed():
		atlas.decompress()
	var rampa: Array = TerrenoSprites._rampa(tramo, "muro")
	for cr in cruces:
		var c: Vector2i = cr["centro"]
		var orient: String = cr["orient"]
		var ancho: float = float(cr["ancho"]) + 0.6   # (un poco mas: que las piedras pisen las dos orillas)
		# el centro del cruce: en medio del agua (de lado a lado) y de la celda del eje
		var centro: Vector2 = (cr["centro_f"] if cr.has("centro_f") else Vector2(c) + Vector2(0.5, 0.5)) * cel
		var color_suelo := func(dx: float, dy: float) -> Color:
			var w: Vector2 = centro + Vector2(dx, dy)
			var cc := Vector2i(floori(w.x / cel), floori(w.y / cel))
			var at: Vector2i = TerrenoSprites.celda_para("suelo", cc, 0, sem)
			return atlas.get_pixel(at.x * int(cel) + posmod(int(w.x), int(cel)), at.y * int(cel) + posmod(int(w.y), int(cel)))
		# (17/12) medio segundo de cuentas en GDScript: en otro hilo mientras se monta el piso
		var r: Dictionary = await _Trozos.aparte(_TPuente.imagen.bind(orient, ancho * cel, 3.0 * cel, rampa, color_suelo,
			"" if orient == "v" else "piedras", hash([sem, c]), cr.get("rumbo", Vector2.ZERO),
			func(d: Vector2) -> bool:
				var w: Vector2 = centro + d
				return agua.is_empty() or agua.has(Vector2i(floori(w.x / cel), floori(w.y / cel)))))
		var s := Sprite2D.new()
		s.name = "Cruce"
		s.texture = ImageTexture.create_from_image(r["img"])
		s.centered = false
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = centro - (r["origen"] as Vector2)
		geo.add_child(s)

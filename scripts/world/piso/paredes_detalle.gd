# ============================================================
# LAS PAREDES CON ALGO DE VEZ EN CUANDO (08/12, el jefe: "necesitamos tambien paredes musgosas o asi, para que no sean
# todas las paredes planas; que tengan de vez en cuando alguna cosa"). Encima de la roca suave, pegado a su borde y SOLO
# sobre la roca (el campo de la roca suave; nunca tapa la raya del contorno ni se sale al suelo):
#   MUSGO que trepa por la roca desde el borde (sobre todo donde el suelo de al lado ya tiene musgo: sigue al de abajo),
#     a grumos y deshaciendose a cuadros hacia dentro, con los colores del musgo del piso;
#   GRIETAS que se meten en la roca, con su labio de luz;
#   PIEDRAS incrustadas, sueltas en la pared.
# Pocas y separadas. Todo sale de la semilla: el invitado y la sala ven las mismas paredes.
# (tema de piso/ambiente.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TMena := preload("res://scripts/world/mena_aspecto.gd")   # (su _suelo_en: el campo de la roca suave)
const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")

const LADO := 44           # px de arte de cada detalle (x2 en el mundo: unas 2,7 celdas)
const SEPARA := 4          # celdas entre detalle y detalle
const PROB_MUSGO_VERDE := 0.55   # en el borde de una pared con musgo en el suelo de al lado
const PROB_OTRO := 0.07          # en cualquier otro trozo de borde: grieta o piedras
const DENTRO := 0.42       # el campo por debajo de esto es roca de verdad (la raya del contorno va en 0,5)
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


static func pintar(piso) -> void:
	var gen: DungeonGenerator = piso.gen
	var campo: Image = _TRoca._ultimo_campo
	if gen == null or piso._geo == null or campo == null or campo.get_width() != gen.ancho * _TRoca.PUNTOS \
			or campo.get_height() != gen.alto * _TRoca.PUNTOS:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = piso.geometria._semilla_del_piso() + 7727
	var tramo_real: String = TerrenoSprites.tramo_de(piso._piso_estilo())
	var musgo_r: Array = TerrenoSprites._rampa(tramo_real, "musgo")
	var muro_r: Array = TerrenoSprites._rampa(tramo_real, "muro")
	var musgo: Dictionary = piso.geometria._celdas_musgo
	# los bordes: celda de suelo con pared al lado (y hacia donde queda la pared)
	var bordes: Array = []
	for y in range(1, gen.alto - 1):
		for x in range(1, gen.ancho - 1):
			var c := Vector2i(x, y)
			if gen.es_solido(c) or gen.ruina_de.has(c):   # (09/12) las ruinas llevan su ladrillo, no roca de cueva
				continue
			for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
				if gen.es_solido(c + d) and not piso._es_formacion.has(c + d):
					bordes.append([c, d])
					break
	var puestos: Array = []
	for b in bordes:
		await preload("res://scripts/world/piso/a_trozos.gd").pausa()
		var c: Vector2i = b[0]
		var verde: bool = musgo.has(c)
		var tira: float = rng.randf()
		var que: String = ""
		if verde and tira < PROB_MUSGO_VERDE:
			que = "musgo"
		elif tira < PROB_OTRO:
			que = ["grieta", "piedras", "musgo"][rng.randi_range(0, 2)]
		if que == "":
			continue
		var lejos: bool = true
		for q in puestos:
			if maxi(absi(q.x - c.x), absi(q.y - c.y)) < SEPARA:
				lejos = false
				break
		if not lejos:
			continue
		puestos.append(c)
		var d: Vector2i = b[1]
		var p: Vector2 = gen.centro_px(c) + _TMena._borde(gen, c, Vector2(d))   # donde empieza la roca
		_detalle(piso, campo, que, p, Vector2(d), musgo_r, muro_r, rng.randi())


# Un detalle, centrado un poco DENTRO de la roca desde el punto del borde 'p' (hacia 'dir').
static func _detalle(piso, campo: Image, que: String, p: Vector2, dir: Vector2, musgo_r: Array, muro_r: Array, sem: int) -> void:
	var img := Image.create(LADO, LADO, false, Image.FORMAT_RGBA8)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = sem
	var ruido := FastNoiseLite.new()
	ruido.seed = sem
	ruido.frequency = 0.14
	var centro: Vector2 = p + dir * 18.0
	var origen: Vector2 = centro - Vector2(LADO, LADO)   # px de mundo (el arte va a x2)
	var roca := func(x: int, y: int) -> float:   # 0 en el contorno, 1 bien dentro de la roca
		var s: float = _TMena._suelo_en(campo, origen + Vector2(x + 0.5, y + 0.5) * 2.0)
		return clampf((DENTRO - s) / DENTRO, 0.0, 1.0) if s < DENTRO else -1.0
	match que:
		"musgo":
			for y in LADO:
				for x in LADO:
					var r: float = roca.call(x, y)
					if r < 0.0:
						continue
					var w: Vector2 = origen + Vector2(x + 0.5, y + 0.5) * 2.0
					var cerca: float = 1.0 - clampf((w - p).length() / (LADO * 0.95), 0.0, 1.0)   # se acaba a los lados
					var v: float = (1.0 - r * 1.6) * cerca * 1.6 + ruido.get_noise_2d(x, y) * 0.45
					var umbral: float = (float(BAYER[(y % 4) * 4 + (x % 4)]) + 0.5) / 16.0
					if v > 0.35 + umbral * 0.35:
						var k: int = clampi(int((ruido.get_noise_2d(x * 2.3, y * 2.3) * 0.5 + 0.5) * 3.0 + (1.0 - r) * 1.2), 0, musgo_r.size() - 1)
						img.set_pixel(x, y, musgo_r[k])
		"grieta":
			var q := Vector2(LADO, LADO) * 0.5 - dir * 8.0   # desde cerca del borde hacia dentro
			var ang: float = atan2(dir.y, dir.x) + rnd.randf_range(-0.7, 0.7)
			for i in rnd.randi_range(14, 22):
				var xi: int = int(q.x)
				var yi: int = int(q.y)
				if xi < 1 or yi < 2 or xi >= LADO - 1 or yi >= LADO - 1:
					break
				if roca.call(xi, yi) >= 0.05:
					img.set_pixel(xi, yi, muro_r[0])
					if roca.call(xi, yi - 1) >= 0.05 and img.get_pixel(xi, yi - 1).a == 0.0:
						img.set_pixel(xi, yi - 1, muro_r[mini(3, muro_r.size() - 1)])   # el labio de arriba, con luz
				ang += rnd.randf_range(-0.45, 0.45)
				q += Vector2(cos(ang), sin(ang))
				if i == 8 and rnd.randf() < 0.6:   # una rama
					ang += rnd.randf_range(-0.9, 0.9)
		"piedras":
			for _i in rnd.randi_range(2, 4):
				var cx: float = LADO * 0.5 + rnd.randf_range(-9.0, 9.0)
				var cy: float = LADO * 0.5 + rnd.randf_range(-9.0, 9.0)
				var rr: float = rnd.randf_range(1.6, 3.2)
				for y in range(int(cy - rr - 1), int(cy + rr + 2)):
					for x in range(int(cx - rr - 1), int(cx + rr + 2)):
						if x < 0 or y < 0 or x >= LADO or y >= LADO or roca.call(x, y) < 0.1:
							continue
						var d: float = Vector2(x - cx, y - cy).length()
						if d <= rr + 0.6:
							var c: Color = muro_r[0]
							if d <= rr - 0.4:
								var luz: float = -((x - cx) * 0.6 + (y - cy) * 0.8) / rr
								c = muro_r[clampi(2 + int(round(luz * 1.5)), 1, muro_r.size() - 1)]
							img.set_pixel(x, y, c)
	var s := Sprite2D.new()
	s.name = "ParedDetalle"
	s.set_meta("pared_detalle", que)   # (para tools/ver_piso_cosas.gd)
	s.texture = ImageTexture.create_from_image(img)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.scale = Vector2(2, 2)
	s.position = origen
	piso._geo.add_child(s)

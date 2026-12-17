# ============================================================
# EL AGUA CON LA FORMA DE LA CUEVA (07/12, el jefe: "prepara el agua para que funcione con las formas de la mazmorra nueva" y
# "la forma del lago"). El agua se sigue pintando con SUS BALDOSAS de siempre (el dibujo de pixel, animado, con su corriente:
# memoria agua-mantener-dibujo-pixel), pero RECORTADA por un contorno suave, como la roca (roca_suave.gd): un campo de las
# celdas de agua difuminado y cortado a 0,5 en la tarjeta agua_forma.gdshader, a pixeles gordos; la ORILLA clara va por
# esa curva y no por los bordes cuadrados de las celdas. Para que la curva tenga agua debajo donde se sale de las celdas, se
# pintan tambien las celdas de alrededor (con baldosa de dentro: la orilla la pone la tarjeta).
# Solo el dibujo: el cauce, el lago y el choque siguen siendo las celdas de Decorado. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")
const SIGMA_AGUA := 0.45     # el difuminado, en celdas: solo redondea las esquinas (a 0,8 salian "pelotitas")
const ESPUMA := Color(0.78, 0.88, 0.95)   # la de las baldosas (TerrenoSprites._pintar_agua): la orilla de siempre
const ALREDEDOR := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]


# {"rio": celdas a pintar con la capa del arroyo, "lago": las del lago, "todo": la union (contra ella la mascara: todas de
#  dentro), "dirs": rumbo de cada celda del arroyo (las de alrededor, el de su vecina), "material": la tarjeta}
static func preparar(gen: DungeonGenerator, agua: Dictionary, lago: Dictionary, dirs: Dictionary, lento: Dictionary, rampa: Array, tierra: Array = []) -> Dictionary:
	var rio: Dictionary = agua.duplicate()
	var charco: Dictionary = lago.duplicate()
	var d2: Dictionary = dirs.duplicate()
	var f2: Dictionary = lento.duplicate()
	for capa in [[agua, rio], [lago, charco]]:
		for c in capa[0]:
			for v in ALREDEDOR:
				var n: Vector2i = c + v
				if agua.has(n) or lago.has(n) or not gen.es_suelo(n):
					continue
				capa[1][n] = true
				if dirs.has(c) and not d2.has(n):
					d2[n] = dirs[c]
				if lento.has(c) and not f2.has(n):
					f2[n] = lento[c]
	var todo: Dictionary = rio.duplicate()
	todo.merge(charco)
	var flujo: Image = _flujo(gen, agua, lago, dirs, lento)
	var hondura: Image = _hondura(gen, agua, lago)
	# El campo: el agua es "suelo" (0) y lo demas "roca" (1) para la funcion de la roca.
	var s := PackedByteArray()
	s.resize(gen.ancho * gen.alto)
	s.fill(1)
	for c in agua:
		s[c.y * gen.ancho + c.x] = 0
	for c in lago:
		s[c.y * gen.ancho + c.x] = 0
	var img: Image = await preload("res://scripts/world/piso/a_trozos.gd").aparte(_TRoca.campo.bind(gen.ancho, gen.alto, s, SIGMA_AGUA))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/world/piso/agua_forma.gdshader")
	mat.set_shader_parameter("campo", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("tam_px", Vector2(gen.ancho, gen.alto) * float(DungeonGenerator.CELDA))
	mat.set_shader_parameter("grano", float(preload("res://scripts/fx/terreno_grueso.gd").grano()))
	mat.set_shader_parameter("orilla", ESPUMA)
	mat.set_shader_parameter("flujo", ImageTexture.create_from_image(flujo))
	mat.set_shader_parameter("hondura", ImageTexture.create_from_image(hondura))
	mat.set_shader_parameter("luz_agua", rampa[4])
	for k in 5:
		mat.set_shader_parameter("tono%d" % k, rampa[k])
	if not tierra.is_empty():
		for k in [0, 1, 3]:
			mat.set_shader_parameter("tierra%d" % k, tierra[k])
	mat.set_shader_parameter("banco", 4.0 * float(preload("res://scripts/fx/terreno_grueso.gd").grano()))
	# El hondo del lago va con su baldosa (un velo oscuro): la misma tarjeta, sin fondo.
	var mat_hondo: ShaderMaterial = mat.duplicate()
	mat_hondo.set_shader_parameter("fondo", false)
	return {"rio": rio, "lago": charco, "todo": todo, "dirs": d2, "freno": f2, "material": mat, "material_hondo": mat_hondo,
		"campo": img}


# ¿El punto 'mundo' (px) esta dentro del agua que se VE? El mismo campo que corta la tarjeta, leido con interpolacion, con un
# margen (DENTRO_MARGEN) para que un pez no roce la orilla.
const DENTRO_MARGEN := 0.62

static func dentro(campo: Image, mundo: Vector2) -> bool:
	var q: Vector2 = mundo / float(DungeonGenerator.CELDA) * float(_TRoca.PUNTOS) - Vector2(0.5, 0.5)
	var x0: int = floori(q.x)
	var y0: int = floori(q.y)
	var fx: float = q.x - float(x0)
	var fy: float = q.y - float(y0)
	var w: int = campo.get_width()
	var h: int = campo.get_height()
	var v := func(x: int, y: int) -> float: return campo.get_pixel(clampi(x, 0, w - 1), clampi(y, 0, h - 1)).r
	var s: float = lerpf(lerpf(v.call(x0, y0), v.call(x0 + 1, y0), fx), lerpf(v.call(x0, y0 + 1), v.call(x0 + 1, y0 + 1), fx), fy)
	return s >= DENTRO_MARGEN


# --- EL MAPA DE LA CORRIENTE (07/12, el jefe: "el agua no parece que se junte desde una corriente"; lo que hacen los juegos:
# el fondo quieto y unas RAYITAS que corren). Una imagen de una celda por pixel, leida con filtro (suave entre celdas):
#   RG = el rumbo (x, y de -1..1 a 0..1), suavizado con el de las vecinas; B = la velocidad (baja con el freno del arroyo);
#   A = cuanta corriente hay: 1 en el arroyo; en el lago, la del arroyo ENTRA unas celdas abriendose y se apaga.
const VELOCIDAD_FRENO := [1.0, 0.74, 0.55, 0.38, 0.25]
const ENTRA_EN_LAGO := 5      # celdas que la corriente se mete en el lago antes de apagarse

static func _flujo(gen: DungeonGenerator, agua: Dictionary, lago: Dictionary, dirs: Dictionary, lento: Dictionary) -> Image:
	var img := Image.create(gen.ancho, gen.alto, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.0, 0.0))
	var rumbo: Dictionary = {}
	for c in agua:
		var s := Vector2.ZERO
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var v: Vector2i = c + Vector2i(dx, dy)
				if dirs.has(v):
					s += Vector2(dirs[v])
		rumbo[c] = s.normalized() if s.length() > 0.01 else Vector2(dirs.get(c, Vector2i.DOWN))
	for c in agua:
		var r: Vector2 = rumbo[c]
		var vel: float = VELOCIDAD_FRENO[clampi(int(lento.get(c, 0)), 0, VELOCIDAD_FRENO.size() - 1)]
		img.set_pixel(c.x, c.y, Color(r.x * 0.5 + 0.5, r.y * 0.5 + 0.5, vel, 1.0))
	# En el lago: desde las celdas del arroyo que lo tocan, hacia dentro, con el rumbo de la desembocadura.
	var cola: Array = []
	var dist: Dictionary = {}
	var de: Dictionary = {}
	for c in agua:
		for l in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v: Vector2i = c + l
			if lago.has(v) and not dist.has(v):
				dist[v] = 1
				de[v] = rumbo[c]
				cola.append(v)
	var k: int = 0
	while k < cola.size():
		var c: Vector2i = cola[k]
		k += 1
		var d: int = int(dist[c])
		var peso: float = 1.0 - float(d) / float(ENTRA_EN_LAGO + 1)
		var r: Vector2 = de[c]
		img.set_pixel(c.x, c.y, Color(r.x * 0.5 + 0.5, r.y * 0.5 + 0.5, 0.25 * peso, peso))
		if d >= ENTRA_EN_LAGO:
			continue
		for l in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v: Vector2i = c + l
			if lago.has(v) and not dist.has(v):
				dist[v] = d + 1
				de[v] = (r + Vector2(l) * 0.35).normalized()   # (se abre en abanico)
				cola.append(v)
	return img


# --- LA PROFUNDIDAD (08/12, el jefe: orilla, medio y profundo): a cuantas celdas esta cada celda de agua de la tierra
# (0 = pegada a la orilla .. 1 = HONDO_CELDAS o mas), leida con filtro en la tarjeta.
const HONDO_CELDAS := 3.5

static func _hondura(gen: DungeonGenerator, agua: Dictionary, lago: Dictionary) -> Image:
	var img := Image.create(gen.ancho, gen.alto, false, Image.FORMAT_L8)
	var dist: Dictionary = {}
	var cola: Array = []
	for d in [agua, lago]:
		for c in d:
			for l in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var v: Vector2i = c + l
				if not agua.has(v) and not lago.has(v) and not dist.has(c):
					dist[c] = 1
					cola.append(c)
	var k: int = 0
	while k < cola.size():
		var c: Vector2i = cola[k]
		k += 1
		for l in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var v: Vector2i = c + l
			if (agua.has(v) or lago.has(v)) and not dist.has(v):
				dist[v] = int(dist[c]) + 1
				cola.append(v)
	for c in dist:
		var h: float = clampf(float(int(dist[c]) - 1) / HONDO_CELDAS, 0.0, 1.0)
		img.set_pixel(c.x, c.y, Color(h, h, h))
	return img

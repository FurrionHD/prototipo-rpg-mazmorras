# ============================================================
# LA ROCA CON EL CONTORNO SUAVE (07/12, el jefe: "no pueden ser por cuadrados las formas", "va escalonado"; memoria
# mazmorras-organicas-y-mapa-bonito). El piso sigue siendo una rejilla de celdas para la logica, pero la roca no se dibuja
# celda a celda: se hace un CAMPO (suelo 1 / roca 0) a PUNTOS por celda, se suaviza (gaussiana de radio ~1,5 celdas) y el
# shader (roca_suave.gdshader) corta donde vale 0,5 con un poco de ruido: una curva entre las celdas, en escalones de un
# pixel. En la tarjeta: el procesador solo hace el campo (unas decenas de miles de cifras). Sin class_name: por preload.
# ============================================================
extends RefCounted

const SHADER := preload("res://scripts/world/piso/roca_suave.gdshader")
const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")   # (17/12) montar repartido entre fotogramas
const PUNTOS := 2         # puntos del campo por celda
const SIGMA := 1.5        # el suavizado, en celdas
const MARGEN_SUELO := 0.62   # lo que vale, como poco, el centro de una celda de suelo (y como mucho 1 - esto el de roca)

static var _ultimo_campo: Image = null   # (para la colision y las pruebas: el ultimo campo hecho)


# El campo suavizado de un piso (ancho x alto celdas, 'solido' como DungeonGenerator: 1 roca, 0 suelo).
static func campo(ancho: int, alto: int, solido: PackedByteArray, sigma: float = SIGMA) -> Image:
	var w: int = ancho * PUNTOS
	var h: int = alto * PUNTOS
	var a := PackedFloat32Array()
	a.resize(w * h)
	for y in h:
		for x in w:
			a[y * w + x] = 1.0 if solido[(y / PUNTOS) * ancho + (x / PUNTOS)] == 0 else 0.0
	# Gaussiana separable (radio 3 sigma, en puntos).
	var s: float = sigma * float(PUNTOS)   # (el agua lo pide mas fino: agua_forma.gd)
	var r: int = ceili(s * 2.5)
	var k := PackedFloat32Array()
	var tot: float = 0.0
	for i in range(-r, r + 1):
		var v: float = exp(-float(i * i) / (2.0 * s * s))
		k.append(v)
		tot += v
	for i in k.size():
		k[i] /= tot
	var b := PackedFloat32Array()
	b.resize(w * h)
	for y in h:
		for x in w:
			var acc: float = 0.0
			for i in range(-r, r + 1):
				acc += a[y * w + clampi(x + i, 0, w - 1)] * k[i + r]
			b[y * w + x] = acc
	var f := PackedFloat32Array()
	f.resize(w * h)
	for y in h:
		for x in w:
			var acc: float = 0.0
			for i in range(-r, r + 1):
				acc += b[clampi(y + i, 0, h - 1) * w + x] * k[i + r]
			f[y * w + x] = acc
	# (07/12, el jefe: "algunos caminos salen bloqueados") QUE LO QUE SE VE CASE CON LA REJILLA: el centro de cada celda de
	# suelo tiene que quedar suelo (si el suavizado lo cerro -un pasillo estrecho-, se suben sus cuatro puntos) y el de cada
	# celda de roca, roca. Asi ningun camino se tapa y los bichos y tu pisais lo mismo. Con margen para el ruido del shader.
	for _vuelta in 5:
		for cy in alto:
			for cx in ancho:
				var x0: int = cx * PUNTOS
				var y0: int = cy * PUNTOS
				var m: float = (f[y0 * w + x0] + f[y0 * w + x0 + 1] + f[(y0 + 1) * w + x0] + f[(y0 + 1) * w + x0 + 1]) * 0.25
				var es_suelo: bool = solido[cy * ancho + cx] == 0
				var delta: float = 0.0
				if es_suelo and m < MARGEN_SUELO:
					delta = MARGEN_SUELO - m
				elif not es_suelo and m > 1.0 - MARGEN_SUELO:
					delta = (1.0 - MARGEN_SUELO) - m
				if delta != 0.0:
					# (07/12, "se notan las escalonaciones") repartida en MANCHA alrededor de la celda, no a sus 4 puntos de
					# golpe: a golpes, el contorno volvia a marcar la rejilla.
					var centro := Vector2(cx + 0.5, cy + 0.5)
					for py in range(maxi(0, y0 - 2 * PUNTOS), mini(h, y0 + 3 * PUNTOS)):
						for px in range(maxi(0, x0 - 2 * PUNTOS), mini(w, x0 + 3 * PUNTOS)):
							var d2: float = (Vector2(px + 0.5, py + 0.5) / float(PUNTOS)).distance_squared_to(centro)
							var i2: int = py * w + px
							f[i2] = clampf(f[i2] + delta * 1.15 * exp(-d2 / (2.0 * 0.75 * 0.75)), 0.0, 1.0)
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(f[y * w + x], f[y * w + x], f[y * w + x]))
	if sigma == SIGMA:
		_ultimo_campo = img
	return img


# Pone la roca suave sobre 'padre': un rectangulo del tamaño del piso con el shader. 'rampa' = los cinco tonos de la pared
# del tramo (TerrenoSprites._rampa(tramo, "muro")).
static func poner(padre: Node, ancho: int, alto: int, solido: PackedByteArray, rampa: Array, semilla: int) -> Node2D:
	return poner_campo(padre, ancho, alto, campo(ancho, alto, solido), rampa, semilla)


static func poner_campo(padre: Node, ancho: int, alto: int, img: Image, rampa: Array, semilla: int) -> Node2D:
	var tam := Vector2(ancho, alto) * float(DungeonGenerator.CELDA)
	var rect := ColorRect.new()
	rect.name = "RocaSuave"
	rect.size = tam
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("campo", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("tam_px", tam)
	var cols: Array = []
	for i in 5:
		cols.append(rampa[mini(i, rampa.size() - 1)] if not rampa.is_empty() else Color(0.3, 0.3, 0.3))
	mat.set_shader_parameter("rampa", PackedColorArray(cols))
	mat.set_shader_parameter("semilla", float(semilla % 1000))
	mat.set_shader_parameter("grano", float(preload("res://scripts/fx/terreno_grueso.gd").grano()))
	rect.material = mat
	rect.set_meta(&"campo", img)   # (los partos: roca_parto.filtro)
	var nodo := Node2D.new()
	nodo.name = "RocaSuaveNodo"
	nodo.add_child(rect)
	padre.add_child(nodo)
	return nodo


# EN EL PISO DE VERDAD (07/12, con DungeonGenerator.CUEVA): la roca de todo el piso con la rampa de muro de su tramo. Las
# FORMACIONES (estalagmitas: roca en el generador pero dibujadas como piedra suelta) cuentan como suelo, que si no salian
# como pilares cuadrados.
static func en_piso(geo: Node, gen: DungeonGenerator, tramo: String, formaciones: Dictionary, semilla: int) -> Node2D:
	var s: PackedByteArray = gen.solido.duplicate()
	for c in formaciones:
		s[c.y * gen.ancho + c.x] = 0
	for c in gen.ruina_de:   # (09/12) las ruinas empiezan CERRADAS: roca (las abre piso/ruinas_tapon.gd)
		s[c.y * gen.ancho + c.x] = 1
	var img: Image = await _Trozos.aparte(campo.bind(gen.ancho, gen.alto, s))
	return poner_campo(geo, gen.ancho, gen.alto, img, TerrenoSprites._rampa(tramo, "muro"), semilla)

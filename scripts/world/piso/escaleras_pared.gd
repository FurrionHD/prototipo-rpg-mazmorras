# ============================================================
# LAS ESCALERAS EN LA PARED DE LA CUEVA (08/12, el jefe: "esculpidas en la pared, en cualquier pared, cada una con su
# dibujo"; "no parecen naturales: parecen artificiales" -> pasos naturales; "la del pueblo, la luz segun la hora de fuera";
# "probemos en varios pisos"; "puede que salgan en zonas diagonales, no se si estara bien preparado").
# buscar(): en una sala, una celda de suelo pegada a la pared con sitio para el hueco (roca detras y a los lados, suelo
# delante y a los lados) y con el borde de la roca RECTO en todo el ancho de la boca (se mide el contorno de la roca suave
# en cinco puntos): nunca en una diagonal ni en una esquina torcida. Se queda con la mas cercana al centro de la sala.
# Si la sala no tiene ningun tramo recto devuelve {} y quien llama deja la escalera de suelo de siempre.
# montar(): el dibujo horneado (tools/hornear_escaleras.py) en la boca, y en la del pueblo su luz con la hora.
# Todo sale del piso: el invitado y la sala la ven en el mismo sitio.
# (tema de piso/actores.gd, stairs.gd y town/door.gd; sin class_name, por preload)
# ============================================================
extends RefCounted

const _TMena := preload("res://scripts/world/mena_aspecto.gd")   # (su _suelo_en: el campo de la roca suave)
const _TRoca := preload("res://scripts/world/piso/roca_suave.gd")
const _TLuz := preload("res://scripts/world/piso/luz_de_fuera.gd")
const RUTA := "res://assets/sprites/escaleras_cueva/%s_%s_%s.png"
const LADOS := {"arriba": Vector2i.UP, "izq": Vector2i.LEFT, "der": Vector2i.RIGHT, "abajo": Vector2i.DOWN}
const MEDIO_PX := 26.0      # medio ancho de la boca que tiene que ser recto (px de mundo)
const TOLERA := 4.0         # cuanto puede variar el contorno a lo ancho de la boca (px de mundo)
const DELANTE := 12.0       # el nodo (lo que se pulsa) va un poco hacia el suelo desde la boca
const ARTE := 2.0


# {boca: Vector2, lado: String, normal: Vector2 (hacia el suelo), pos: Vector2 (donde va el nodo)} o {} si no hay sitio.
# 'lejos_de' = puntos de los que separarse (otra escalera de la misma sala), al menos 4 celdas.
static func buscar(gen: DungeonGenerator, sala: Rect2i, lejos_de: Array = []) -> Dictionary:
	var campo: Image = _TRoca._ultimo_campo
	if gen == null or campo == null or campo.get_width() != gen.ancho * _TRoca.PUNTOS or campo.get_height() != gen.alto * _TRoca.PUNTOS:
		return {}
	var cel: float = float(DungeonGenerator.CELDA)
	var medio: Vector2 = gen.centro_px(sala.get_center())
	var mejor: Dictionary = {}
	var mejor_d: float = INF
	for y in range(sala.position.y - 1, sala.end.y + 1):
		for x in range(sala.position.x - 1, sala.end.x + 1):
			var c := Vector2i(x, y)
			if gen.es_solido(c):
				continue
			for lado in LADOS:
				var d: Vector2i = LADOS[lado]
				var perp := Vector2i(-d.y, d.x)
				# sitio para el hueco: roca detras (dos hondo) y a los lados de la de detras; suelo delante y a los lados
				if not (gen.es_solido(c + d) and gen.es_solido(c + d * 2) and gen.es_solido(c + d + perp) and gen.es_solido(c + d - perp)):
					continue
				if gen.es_solido(c - d) or gen.es_solido(c + perp) or gen.es_solido(c - perp):
					continue
				var p0: Vector2 = gen.centro_px(c)
				var dv := Vector2(d)
				var pv := Vector2(perp)
				var cortes: Array = []
				for k in [-MEDIO_PX, -MEDIO_PX * 0.5, 0.0, MEDIO_PX * 0.5, MEDIO_PX]:
					var q: float = _corte(campo, p0 + pv * k, dv, cel * 1.8)
					if q == INF:
						break
					cortes.append(q)
				if cortes.size() < 5 or (cortes.max() as float) - (cortes.min() as float) > TOLERA:
					continue
				var boca: Vector2 = p0 + dv * float(cortes[2])
				var aparte: bool = true
				for e in lejos_de:
					if boca.distance_to(e) < 4.0 * cel:
						aparte = false
						break
				if not aparte:
					continue
				var dist: float = boca.distance_to(medio)
				if dist < mejor_d:
					mejor_d = dist
					mejor = {"boca": boca, "lado": lado, "normal": -dv, "pos": boca - dv * DELANTE}
	return mejor


# Cuanto se anda desde 'p' hacia 'dir' hasta entrar en la roca (el contorno: campo < 0,5). INF si no llega en 'max'.
static func _corte(campo: Image, p: Vector2, dir: Vector2, maximo: float) -> float:
	var i: float = 0.0
	while i <= maximo:
		if _TMena._suelo_en(campo, p + dir * i) < 0.5:
			return i
		i += 1.0
	return INF


# El dibujo de la escalera ('tipo': bajar, subir, pueblo) colgado de 'nodo', con la boca donde dice 'info'.
static func montar(nodo: Node2D, tipo: String, info: Dictionary, tramo: String) -> void:
	var t: String = "cueva" if tramo == "cueva" else "roca"
	var boca_local: Vector2 = Vector2(info["boca"]) - Vector2(info["pos"])
	var s := _sprite(RUTA % [t, tipo, String(info["lado"])], boca_local)
	if s != null:
		s.name = "EscaleraPared"
		nodo.add_child(s)
	if tipo == "pueblo":
		var l := _sprite(RUTA % [t, tipo, String(info["lado"]) + "_luz"], boca_local)
		if l != null:
			l.set_script(_TLuz)
			l.name = "LuzDeFuera"
			nodo.add_child(l)


static func _sprite(ruta: String, pos: Vector2) -> Sprite2D:
	if not ResourceLoader.exists(ruta):
		return null
	var s := Sprite2D.new()
	s.texture = load(ruta)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2(ARTE, ARTE)
	s.centered = true
	s.position = pos
	return s


# LA SUBIDA AL PUEBLO del piso 1 es un nodo de la escena (town/door.gd) que ya se vistio de caracol: se le quita lo suyo
# (menos el letrero, que cuelga de "Sprite") y se le pone la escalera de la pared con su luz de fuera.
static func vestir_puerta(puerta: Node2D, info: Dictionary, tramo: String) -> void:
	for ch in puerta.get_children():
		if ch.name != "Sprite":
			puerta.remove_child(ch)
			ch.queue_free()
	if "radio_extra" in puerta:
		puerta.set("radio_extra", 0.0)
	var viejo: Control = puerta.get_node_or_null("Sprite") as Control
	if viejo != null:   # sin letrero ("← PUEBLO"): lo dice el boton de interactuar (08/12, el jefe: "no con un texto guarro")
		viejo.visible = false
	montar(puerta, "pueblo", info, tramo)


# La celda de SUELO mas cercana a 'p' (su centro), buscando en anillos de hasta 6 celdas; 'p' tal cual si ya es suelo.
# (08/12) donde aparece el que llega por una escalera: nunca dentro de la roca.
static func suelo_cerca(gen: DungeonGenerator, p: Vector2) -> Vector2:
	var c := Vector2i((p / float(DungeonGenerator.CELDA)).floor())
	if not gen.es_solido(c):
		return p
	for r in range(1, 7):
		var mejor := Vector2i.MAX
		var mejor_d: float = INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var v := c + Vector2i(dx, dy)
				if not gen.es_solido(v) and gen.centro_px(v).distance_to(p) < mejor_d:
					mejor_d = gen.centro_px(v).distance_to(p)
					mejor = v
		if mejor != Vector2i.MAX:
			return gen.centro_px(mejor)
	return p

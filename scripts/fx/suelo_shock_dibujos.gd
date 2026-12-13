# ============================================================
# LA OBSIDIANA Y EL VAPOR del Shock termico fulminante (13/12), el suelo que se queda (suelo_magia.gd). Los pinta
# magia_suelo_zona.gd (Tipo.OBSIDIANA, Tipo.VAPOR), en la capa de pixel como el resto del suelo de las magias.
#   OBSIDIANA (Obsidiana que corta): el suelo hecho cristal negro: lajas con su cara violeta que coge la luz, algun
#     destello que recorre una arista y grietas al rojo (lo que queda del fuego) que laten y se apagan.
#   VAPOR (Vapor): bocanadas blancas que nacen del suelo, suben despacio meciendose, se agrandan y se deshacen.
# Sin class_name: se usa por preload. Lo que guarda cada zona va en su diccionario 'v' (z._v).
# ============================================================
extends RefCounted

const OBSIDIANA := Color(0.07, 0.05, 0.1)
const OBSIDIANA_CARA := Color(0.42, 0.36, 0.62)
const OBSIDIANA_BRILLO := Color(0.82, 0.78, 1.0)
const BRASA := Color(1.0, 0.38, 0.14)
const VAPOR := Color(0.78, 0.8, 0.84)
const VAPOR_CLARO := Color(0.96, 0.97, 0.99)


static func _al_azar_en(z, rng: RandomNumberGenerator, dentro: float) -> Vector2:
	var old = z._rng
	z._rng = rng
	var p: Vector2 = z._punto_dentro(dentro)
	z._rng = old
	return p


# --- OBSIDIANA ---
# (13/12, el jefe: "parece un charco de alquitran") SIN mancha de base: el suelo de cristal son LAJAS CLAVADAS, puntiagudas
# (como los pinchos del golpe, llamas_shock.gd), con su cara oscura y la cara que coge la luz, el filo claro y un destello que
# corre por la arista; entre ellas, lascas planas y grietas finas al rojo.
static func obsidiana(z, capa: CanvasItem, a: float) -> void:
	if capa != z._suelo:
		return
	var v: Dictionary = z._v
	if not v.has("lajas"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 55
		v["lajas"] = []
		for i in clampi(int(z._area() / 520.0), 5, 26):   # las clavadas
			var c: Vector2 = _al_azar_en(z, rng, 0.85)
			v["lajas"].append({"c": c.round(), "ancho": rng.randf_range(3.0, 6.0), "alto": rng.randf_range(6.0, 13.0),
				"inc": rng.randf_range(-3.0, 3.0), "f": rng.randf_range(0.0, TAU)})
		v["lajas"].sort_custom(func(x, y): return (x["c"] as Vector2).y < (y["c"] as Vector2).y)   # las de atras primero
		v["lascas"] = []
		for i in clampi(int(z._area() / 300.0), 6, 40):   # las planas, en el suelo
			var c2: Vector2 = _al_azar_en(z, rng, 0.9)
			var ang: float = rng.randf_range(0.0, TAU)
			var r: float = rng.randf_range(2.0, 4.0)
			v["lascas"].append(PackedVector2Array([(c2 + Vector2(cos(ang), sin(ang) * 0.5) * r).round(),
				(c2 + Vector2(cos(ang + 2.2), sin(ang + 2.2) * 0.5) * r).round(), (c2 + Vector2(cos(ang + 4.0), sin(ang + 4.0) * 0.5) * r).round()]))
		v["grietas"] = []
		for i in clampi(int(z._area() / 1500.0), 2, 8):
			var p0: Vector2 = _al_azar_en(z, rng, 0.7)
			var ruta := [p0]
			for k in 4:
				ruta.append(ruta[-1] + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-3.0, 3.0)))
			v["grietas"].append({"ruta": ruta, "f": rng.randf_range(0.0, TAU)})
	var t: float = z._t
	for g in v["grietas"]:   # lo que queda del fuego: grietas finas al rojo que laten
		var late: float = 0.25 + 0.3 * sin(t * 2.4 + float(g["f"]))
		var ruta: Array = g["ruta"]
		for k in ruta.size() - 1:
			var paso: Vector2 = ruta[k + 1] - ruta[k]
			for st in 4:
				z._cuadro(capa, ruta[k] + paso * float(st) / 4.0, 1.0, Color(BRASA, late * a))
	for l in v["lascas"]:
		capa.draw_colored_polygon(l, Color(OBSIDIANA_CARA, 0.7 * a))
		capa.draw_line(l[0], l[1], Color(OBSIDIANA_BRILLO, 0.5 * a), 1.0)
	for l in v["lajas"]:
		var c: Vector2 = l["c"]
		var w: float = float(l["ancho"])
		var punta: Vector2 = (c + Vector2(float(l["inc"]), -float(l["alto"]))).round()
		var izq: Vector2 = c + Vector2(-w, 0)
		var der: Vector2 = c + Vector2(w, 0)
		var med: Vector2 = c + Vector2(w * 0.2, 1)
		capa.draw_colored_polygon(PackedVector2Array([izq, punta, med]), Color(OBSIDIANA, 0.95 * a))       # la cara a la sombra
		capa.draw_colored_polygon(PackedVector2Array([med, punta, der]), Color(OBSIDIANA_CARA, 0.95 * a))  # la que coge la luz
		capa.draw_line(punta, der, Color(OBSIDIANA_BRILLO, 0.85 * a), 1.0)   # el filo
		var brilla: float = clampf(sin(t * 1.4 + float(l["f"])) * 3.0 - 2.0, 0.0, 1.0)   # un destello que corre por la arista
		if brilla > 0.0:
			z._cuadro(capa, punta.lerp(der, 1.0 - brilla), 1.0, Color(1, 1, 1, brilla * a))


# --- VAPOR ---
static func vapor(z, capa: CanvasItem, a: float) -> void:
	var t: float = z._t
	var n: int = clampi(int(z._area() / 420.0), 6, 30)
	var en_suelo: bool = capa == z._suelo
	for i in n:
		var periodo: float = 2.2 + 1.2 * float((i * 37) % 10) / 10.0
		var vuelta: float = t / periodo + float((i * 53) % 100) / 100.0
		var u: float = fmod(vuelta, 1.0)
		var r := RandomNumberGenerator.new()
		r.seed = hash(i * 7919 + int(floor(vuelta)) * 104729)
		var base: Vector2 = _al_azar_en(z, r, 0.85)
		var alto: float = 22.0 * u
		var p: Vector2 = base + Vector2(sin(u * 4.0 + float(i)) * 3.0, -alto)
		var lado: float = 5.0 + 8.0 * u
		var al: float = a * 0.55 * sin(u * PI)   # nace, se ve y se deshace
		# lo bajo, en el suelo; lo que ya ha subido, por encima de los personajes (tapa un poco: no se ve nada)
		if en_suelo != (u < 0.45):
			continue
		var col: Color = VAPOR_CLARO if (i % 3) == 0 else VAPOR
		for k in 3:   # una bocanada: tres bolas juntas que se van separando al subir
			var off: Vector2 = Vector2((float(k) - 1.0) * lado * 0.55, (0.5 if k == 1 else 0.0) * -lado * 0.4) * (0.8 + u * 0.6)
			capa.draw_circle((p + off).round(), lado * (0.55 if k == 1 else 0.42), Color(col, al * (1.0 if k == 1 else 0.8)))

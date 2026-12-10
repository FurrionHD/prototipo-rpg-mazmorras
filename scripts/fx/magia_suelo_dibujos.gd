# ============================================================
# EL FUEGO Y EL AGUA del suelo de las magias (10/12; elegidos por el jefe entre varias versiones en bucle: "el fuego 5" y
# "el agua el 1"). Los pinta magia_suelo_zona.gd.
#   FUEGO, el FUEGO RASTRERO: el suelo chamuscado y muchas llamitas BAJAS, pegadas al suelo, como PARTICULAS que nacen
#     blancas, pasan a amarillo, naranja y rojo, encogen, suben un poco y acaban en humo; mas en el centro que en el borde.
#     (Sale de buscar como lo hace la gente: el fuego del suelo es bajo y no una llama en el aire.)
#   AGUA, el CHARCO: charcos de forma organica (circulos que se juntan, por pasadas opacas), oscuros y apagados para que se
#     vea el suelo, con el borde que coge la luz, los brillos que titilan y alguna onda.
# Sin class_name: se usa por preload. Lo que guarda cada zona va en su diccionario 'v' (z._v).
# ============================================================
extends RefCounted

const CHAMUSCADO := Color(0.16, 0.09, 0.07)
const BRASA := Color(1.0, 0.66, 0.22)
const CICLO := [Color(1.0, 0.98, 0.85), Color(1.0, 0.86, 0.32), Color(1.0, 0.52, 0.12), Color(0.78, 0.18, 0.06)]
const HUMO := Color(0.22, 0.2, 0.2)
const AGUA_BORDE := Color(0.36, 0.5, 0.64)
const AGUA_MEDIA := Color(0.13, 0.2, 0.32)
const AGUA_REFLEJO := Color(0.2, 0.3, 0.45)
const AGUA_BRILLO := Color(0.9, 0.97, 1.0)


static func _al_azar_en(z, rng: RandomNumberGenerator, dentro: float) -> Vector2:
	var old = z._rng
	z._rng = rng
	var p: Vector2 = z._punto_dentro(dentro)
	z._rng = old
	return p


# --- FUEGO ---
# Las llamitas como PARTICULAS: cada una nace en un sitio (otro en cada vuelta), sube un poco, encoge y cambia de color.
static func _particulas(z, capa: CanvasItem, a: float, n: int, dentro: float, alto: float) -> void:
	var t: float = z._t
	for i in n:
		var periodo: float = 0.55 + 0.35 * float((i * 37) % 10) / 10.0
		var fase: float = float((i * 53) % 100) / 100.0
		var vuelta: float = t / periodo + fase
		var u: float = fmod(vuelta, 1.0)
		var r := RandomNumberGenerator.new()
		r.seed = hash(i * 7919 + int(floor(vuelta)) * 104729)
		var base: Vector2 = _al_azar_en(z, r, dentro)
		var lado: float = 4.0 * (1.0 - u) + 1.0
		var p: Vector2 = base + Vector2(sin(u * 5.0 + float(i)) * 1.5, -alto * u)
		var col: Color = HUMO if u > 0.85 else CICLO[mini(int(u / 0.85 * 4.0), 3)]
		var al: float = a * (0.5 if u > 0.85 else 1.0) * (1.0 - maxf(u - 0.85, 0.0) / 0.15)
		capa.draw_rect(Rect2((p - Vector2(lado, lado) * 0.5).round(), Vector2(lado, lado)), Color(col, al))


static func fuego(z, capa: CanvasItem, a: float) -> void:
	if capa == z._suelo:
		for m in z._manchas:
			capa.draw_circle(m["p"], 7.0 * float(m["tam"]), Color(CHAMUSCADO, 0.5 * a))
		_particulas(z, capa, a, clampi(int(z._area() / 110.0), 12, 90), 0.85, 13.0)
	else:
		BarridoAire.brillo(capa, z._f.centro if not z._es_linea() else z._f.origen, 22.0, Color(BRASA, 0.15 * a))


# --- AGUA ---
static func agua(z, capa: CanvasItem, a: float) -> void:
	if capa != z._suelo:
		return
	var v: Dictionary = z._v
	if not v.has("ok"):
		v["ok"] = true
		var rng := RandomNumberGenerator.new()
		rng.seed = 91
		v["charcos"] = []
		for i in clampi(int(z._area() / 1400.0), 2, 12):
			var c: Vector2 = _al_azar_en(z, rng, 0.7)
			var bolas: Array = []
			for k in rng.randi_range(4, 7):
				bolas.append({"p": c + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-6.0, 6.0)),
					"r": rng.randf_range(6.0, 12.0)})
			v["charcos"].append({"bolas": bolas, "c": c, "f": rng.randf_range(0.0, TAU)})
	var t: float = z._t
	capa.modulate.a = 0.8 * a
	# por PASADAS opacas (la capa entera lleva la transparencia): asi los circulos se juntan en un solo charco
	for pasada in 3:
		for ch in v["charcos"]:
			for b in ch["bolas"]:
				var p: Vector2 = b["p"]
				var r: float = float(b["r"])
				match pasada:
					0:
						capa.draw_circle(p, r + 2.0, AGUA_BORDE)
					1:
						capa.draw_circle(p, r, AGUA_MEDIA)
					2:
						capa.draw_circle(p + Vector2(-r * 0.2, -r * 0.25), r * 0.55, AGUA_REFLEJO)
	for ch in v["charcos"]:
		var c2: Vector2 = ch["c"]
		var brilla: float = 0.5 + 0.5 * sin(t * 2.2 + float(ch["f"]))
		capa.draw_rect(Rect2((c2 + Vector2(-9, -6)).round(), Vector2(6, 2)), Color(AGUA_BRILLO, brilla))
		capa.draw_rect(Rect2((c2 + Vector2(2, -4)).round(), Vector2(3, 1)), Color(AGUA_BRILLO, 1.0 - brilla))
		var onda: float = fmod(t * 0.45 + float(ch["f"]) / TAU, 1.0) / 0.5
		if onda < 1.0:
			var r2: float = 2.0 + 12.0 * onda
			for k in 12:
				var ang: float = TAU * float(k) / 12.0
				z._cuadro(capa, c2 + Vector2(4, 0) + Vector2(cos(ang) * r2, sin(ang) * r2 * 0.5), 1.0,
					Color(AGUA_BRILLO, 1.0 - onda))

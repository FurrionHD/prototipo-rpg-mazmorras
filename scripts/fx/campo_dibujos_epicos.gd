# ============================================================
# LOS CAMPOS DE LOS FILOS EPICOS (11/12, A ENSEÑAR: lamina y bucle, tools/lamina_suelos_magia.gd con CAMPOS=1). Los pinta
# magia_suelo_zona.gd (el borde y las marcas, campo_dibujos.gd). Lo del suelo, DEBAJO de los bichos; lo de encima, sutil.
#   CLARIDAD (Filo radiante: dentro no hay donde esconderse): un charco de luz palida en el suelo con destellos.
#     v1 RAYOS: manchas de sol que pasan despacio por el suelo. v2 POLVO: motas de luz que flotan.
#   SOMBRAS (Filo umbrio: cada golpe mete miedo): el suelo se oscurece.
#     v1 ZARCILLOS: brazos de sombra que reptan desde el borde. v2 OJOS: pares de ojos que se abren y se cierran en lo oscuro.
# VERSION: la que se ve en el juego (la lamina pone a cada zona la suya con la meta "version").
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

static var version_claridad: int = 1   # (11/12) elegida por el jefe
static var version_sombras: int = 2   # (11/12, el jefe: la 1 de luz y la 2 de sombra)

const LUZ := Color(1.0, 0.94, 0.7)
const LUZ_BLANCA := Color(1.0, 1.0, 0.92)
const OSCURO := Color(0.05, 0.03, 0.1)
const VIOLETA := Color(0.32, 0.2, 0.52)
const OJO := Color(0.86, 0.8, 1.0)


static func claridad(z, capa: CanvasItem, a: float, v: int = -1) -> void:
	var ver: int = v if v > 0 else int(z.get_meta(&"version", version_claridad))
	var c: Vector2 = z._f.centro
	var r: float = float(z._f.radio)
	if capa == z._suelo:
		# el charco de luz: discos que se suman y se aclaran poco a poco hacia dentro (llena todo el campo)
		# (lo muy transparente se pierde al pasarlo a pixel, pixelar.gdshader: por ESCALONES que se vean, como el de sombras)
		# (11/12) SIN LATIR: al bajar, el shader lo borraba entero y el charco se encendia y se apagaba
		# y de UN tono: con escalones, las manchas de sol cambiaban de color a mitad al cruzarlos
		capa.draw_circle(c, r * 0.94, Color(LUZ, 0.3 * a))
		# destellos en el suelo: cruces que se encienden y se apagan
		for m in z._manchas:
			var on: float = maxf(0.0, sin(z._t * 2.2 + float(m["fase"]) * 3.0))
			if on < 0.55:
				continue
			var p: Vector2 = m["p"]
			var al: float = a * (on - 0.55) / 0.45
			z._cuadro(capa, p, 2.0, Color(LUZ_BLANCA, al))
			for d in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 2), Vector2(0, -2)]:
				z._cuadro(capa, p + d, 1.0, Color(LUZ, al * 0.7))
		if ver == 1:
			# RAYOS: donde cae el sol, manchas mas claras en el suelo que pasan despacio (en el suelo: no tapan a nadie)
			for i in 3:
				var x: float = fmod(float(i) / 3.0 + z._t * 0.05, 1.0) * 2.0 - 1.0
				var p: Vector2 = c + Vector2(x * r * 0.7, r * 0.35 * sin(float(i) * 2.3))
				# (11/12, el jefe: "tiene cosas raras") floja, solo se veia donde pisaba el disco claro y salia cortada en recto: ahora
				# siempre con fuerza para verse entera, y al acercarse al borde ENCOGE en vez de apagarse
				var borde: float = clampf((1.0 - absf(x)) * 1.6, 0.0, 1.0)
				if borde < 0.15:
					continue
				var tam: Vector2 = Vector2(r * 0.3, r * 0.19) * borde
				var pts := PackedVector2Array()   # (una pieza: con dos, el shader hacia un anillo raro)
				for q in 20:
					var ang: float = TAU * float(q) / 20.0
					pts.append(p + Vector2(cos(ang) * tam.x, sin(ang) * tam.y))
				capa.draw_colored_polygon(pts, Color(LUZ_BLANCA, 0.16 * a))
		return
	if ver == 2:
		# POLVO: motas de luz que suben despacio y titilan (pequeñas: encima, pero sin tapar)
		for m in z._manchas:
			var ciclo: float = fmod(z._t * 0.25 + float(m["fase"]) / TAU, 1.0)
			var p: Vector2 = (m["p"] as Vector2) + Vector2(4.0 * sin(z._t + float(m["fase"])), -30.0 * ciclo)
			var tit: float = 0.7 + 0.3 * sin(z._t * 5.0 + float(m["fase"]) * 7.0)
			z._cuadro(capa, p, 2.0, Color(LUZ_BLANCA, a * tit * sin(ciclo * PI)))


static func sombras(z, capa: CanvasItem, a: float, v: int = -1) -> void:
	var ver: int = v if v > 0 else int(z.get_meta(&"version", version_sombras))
	var c: Vector2 = z._f.centro
	var r: float = float(z._f.radio)
	var vd: Dictionary = z._v
	if capa == z._suelo:
		# el suelo oscuro: discos que se suman (mas negro hacia dentro) y, en la orilla, manchas que respiran (el borde no es liso)
		for k in 5:
			capa.draw_circle(c, r * (0.92 - 0.17 * float(k)), Color(OSCURO, 0.16 * a))
		for m in z._manchas:
			if ((m["p"] as Vector2) - c).length() < r * 0.55:
				continue
			var resp: float = 0.85 + 0.15 * sin(z._t * 1.2 + float(m["fase"]))
			capa.draw_circle(m["p"], 9.0 * float(m["tam"]) * resp, Color(OSCURO, 0.2 * a))
		if ver == 1:
			_zarcillos(z, capa, a, c, r, vd)
		else:
			_ojos(z, capa, a, vd)
		return
	# ENCIMA: jirones de sombra que suben muy poco, casi nada (para no tapar a los bichos)
	for m in z._manchas:
		var ciclo: float = fmod(z._t * 0.3 + float(m["fase"]) / TAU, 1.0)
		var p: Vector2 = (m["p"] as Vector2) + Vector2(0, -14.0 * ciclo)
		z._cuadro(capa, p, 3.0, Color(VIOLETA, a * 0.35 * sin(ciclo * PI)))


# ZARCILLOS: desde el borde hacia dentro, ondulando, con el filo violeta.
static func _zarcillos(z, capa: CanvasItem, a: float, c: Vector2, r: float, vd: Dictionary) -> void:
	if not vd.has("zarcillos"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 717
		vd["zarcillos"] = []
		for i in 9:
			vd["zarcillos"].append({"ang": TAU * float(i) / 9.0 + rng.randf_range(-0.25, 0.25), "largo": rng.randf_range(0.35, 0.6),
				"fase": rng.randf_range(0.0, TAU)})
	for zc in vd["zarcillos"]:
		var ang: float = float(zc["ang"])
		var dir := Vector2(cos(ang), sin(ang) * 0.7)
		var normal := Vector2(-dir.y, dir.x)
		var estira: float = 0.85 + 0.15 * sin(z._t * 0.9 + float(zc["fase"]))
		var pts: Array = []
		for k in 8:
			var t: float = float(k) / 7.0
			var d: float = r * (1.0 - float(zc["largo"]) * estira * t)
			pts.append(c + dir * d + normal * sin(z._t * 1.7 + t * 5.0 + float(zc["fase"])) * 6.0 * t)
		for k in pts.size() - 1:
			var grosor: float = 5.0 * (1.0 - float(k) / 7.0) + 1.0
			capa.draw_line(pts[k], pts[k + 1], Color(OSCURO, 0.75 * a), grosor + 2.0)
			capa.draw_line(pts[k], pts[k + 1], Color(VIOLETA, 0.55 * a), maxf(1.0, grosor * 0.4))


# OJOS: pares de ojos que se abren, miran y se cierran, cada uno a su ritmo.
static func _ojos(z, capa: CanvasItem, a: float, vd: Dictionary) -> void:
	if not vd.has("ojos"):
		vd["ojos"] = []
		for i in mini(7, z._manchas.size()):
			vd["ojos"].append({"p": z._punto_dentro(0.75), "fase": float(i) * 1.37, "lento": 0.18 + 0.05 * float(i % 3)})
	for o in vd["ojos"]:
		var ciclo: float = fmod(z._t * float(o["lento"]) + float(o["fase"]), 1.0)
		var abre: float = clampf(minf(ciclo, 0.6 - ciclo) * 10.0, 0.0, 1.0) if ciclo < 0.6 else 0.0
		if abre <= 0.0:
			continue
		var p: Vector2 = o["p"]
		var parpadeo: bool = absf(ciclo - 0.3) < 0.015
		var alto: float = 1.0 if parpadeo else maxf(1.0, 3.0 * abre)
		for lado in [-5.0, 5.0]:
			var q: Vector2 = p + Vector2(lado, 0)
			BarridoAire.brillo(capa, q, 7.0, Color(VIOLETA, 0.45 * a * abre))
			capa.draw_rect(Rect2((q - Vector2(2.5, alto * 0.5)).round(), Vector2(5, alto)), Color(OJO, a * abre))
			if alto >= 2.0:   # la pupila, mirando al centro
				capa.draw_rect(Rect2((q - Vector2(0.5, alto * 0.5)).round(), Vector2(1, alto)), Color(OSCURO, a * abre))

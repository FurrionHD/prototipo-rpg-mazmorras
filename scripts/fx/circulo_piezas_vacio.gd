# ============================================================
#  circulo_piezas_vacio.gd -- LAS PIEZAS PROPIAS DEL CIRCULO DEL VACIO (13/12, el jefe: "un circulo magico unico por ser de
#  vacio, con color propio y formas nuevas"). El lenguaje de las brechas del hechizo: nada entero ni redondo del todo.
#    anillo_roto  el anillo partido en trozos, con las puntas melladas y cada trozo algo corrido (como cristal roto)
#    raja         la brecha en el centro: un huso de labios mellados
#    fracturas    grietas que salen hacia fuera, en zigzag, con su rama
#    esquirlas    trocitos sueltos alrededor (donde las demas magias de ataque llevan dientes pegados)
#  Las usa CirculoMagico._paths_de (piezas que no conoce) y las recetas, SellosVacio. Mismo formato: {pts, cerrado, suave}.
# ============================================================
extends RefCounted


static func paths(pz: Dictionary) -> Array:
	var out: Array = []
	var r: float = float(pz.get("r", 0.0))
	var n: int = int(pz.get("n", 1))
	var rot: float = float(pz.get("rot", 0.0))
	var g := RandomNumberGenerator.new()
	g.seed = int(pz.get("sem", 1))
	match str(pz["p"]):
		"anillo_roto":
			var hueco: float = float(pz.get("hueco", 0.2))
			for i in n:
				var a0: float = rot + TAU * float(i) / float(n) + hueco * 0.5
				var a1: float = rot + TAU * float(i + 1) / float(n) - hueco * 0.5
				var rr: float = r + (0.8 if i % 2 == 0 else -0.8)
				var pts := PackedVector2Array()
				# la punta mellada de salida, el arco, y la de llegada
				pts.append(_polar(rr + g.randf_range(-2.0, 2.0), a0 - 0.05))
				var segs: int = maxi(4, int(rr * (a1 - a0) / 2.5))
				for k in segs + 1:
					pts.append(_polar(rr, lerpf(a0, a1, float(k) / float(segs))))
				pts.append(_polar(rr + g.randf_range(-2.0, 2.0), a1 + 0.05))
				out.append({"pts": pts, "cerrado": false, "suave": false})
		"raja":
			var w: float = float(pz.get("w", r * 0.35))
			var izq := PackedVector2Array()
			var der := PackedVector2Array()
			for k in 9:
				var s: float = -1.0 + 2.0 * float(k) / 8.0
				var ancho: float = w * pow(maxf(cos(s * PI * 0.5), 0.0), 0.8)
				izq.append(Vector2(-ancho * g.randf_range(0.7, 1.15), s * r).rotated(rot))
				der.append(Vector2(ancho * g.randf_range(0.7, 1.15), s * r).rotated(rot))
			der.reverse()
			izq.append_array(der)
			out.append({"pts": izq, "cerrado": true, "suave": false})
		"fracturas":
			var r0: float = float(pz.get("r0", 0.0))
			var r1: float = float(pz.get("r1", r))
			for i in n:
				var a: float = rot + TAU * (float(i) + g.randf_range(-0.2, 0.2)) / float(n)
				var pts := PackedVector2Array([_polar(r0, a)])
				for k in 3:
					pts.append(_polar(lerpf(r0, r1, float(k + 1) / 3.0), a + g.randf_range(-0.16, 0.16)))
				out.append({"pts": pts, "cerrado": false, "suave": false})
				if g.randf() < 0.6:   # su rama
					var b: Vector2 = pts[1]
					var ab: float = a + g.randf_range(0.35, 0.6) * (-1.0 if g.randf() < 0.5 else 1.0)
					out.append({"pts": PackedVector2Array([b, b + _polar((r1 - r0) * 0.3, ab)]), "cerrado": false, "suave": false})
		"esquirlas":
			var h: float = float(pz.get("h", 3.0))
			for i in n:
				var a: float = rot + TAU * (float(i) + g.randf_range(-0.15, 0.15)) / float(n)
				var rr: float = r + g.randf_range(0.5, 2.0)
				var tg: Vector2 = _polar(1.0, a).orthogonal()
				var base: Vector2 = _polar(rr, a)
				out.append({"pts": PackedVector2Array([base - tg * 1.3, _polar(rr + h * g.randf_range(0.7, 1.2), a + g.randf_range(-0.08, 0.08)),
					base + tg * 1.3]), "cerrado": true, "suave": false})
	return out


static func _polar(r: float, a: float) -> Vector2:
	return Vector2(cos(a), sin(a)) * r

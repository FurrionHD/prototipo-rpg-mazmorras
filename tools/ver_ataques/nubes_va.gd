# ============================================================
# NUBES, RAYOS Y BURBUJAS
# (tema de ver_ataques_dirs.gd; llega a la capa por _va)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/ver_ataques_dirs.gd")

var _va   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_va = capa


# Las hojas de la nube que se queda (como SlimeAire.nube_pixel y nube_ceniza_pixel).
func _base_nube(estilo: int, radio: float) -> String:
	if estilo == 7:
		return "nubec_50"
	return "nube_65" if radio > 57.0 else "nube_50"


# LAS BURBUJAS PESTILENTES (06/10, el slime pestilente): no tienen huella; se ven salir volando de el a sus sitios al
# azar, flotar, temblar cuando les queda poco y reventar. Una fila por direccion (el slime mirando a ella), con las
# mismas burbujas: 3 momentos del vuelo, flotando, temblando (ultimo turno) y 2 del reventon.
# LOS RAYOS DEL ABISAL (06/10): la Constelacion y la Mirada estelar salen de SUS ESTRELLAS, asi que aqui se le ponen
# cinco (repartidas segun la direccion) y se ven antes (columna 0) y en cada momento. La Constelacion las une en orden y
# la ultima con el; la Mirada tira un rayo de el y de cada estrella a la figura de delante.
func _hoja_rayos(salida: String, carpeta_s: String, ed: EnemyData, ab: AbilityData, yo: Vector2,
		spr: AnimatedSprite2D) -> void:
	var momentos: Array = [0.03, 0.08, 0.16, 0.3, 0.5, 0.7]
	var medida: float = 130.0
	_va._cam.zoom = Vector2.ONE * float(_va.LADO) / (2.0 * (medida + 30.0))
	_va._cam.global_position = yo
	var hoja := Image.create(_va.LADO * (1 + momentos.size()), _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
	for fila in Mod.DIRS.size():
		var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
		var perp: Vector2 = dvec.orthogonal()
		var dir_n: String = Mod.DIRS[fila][0]
		spr.animation = StringName("idle_%d" % SpriteLienzo.dir8(dvec))
		var estrellas: Array = [yo - dvec * 45.0 + perp * 55.0, yo + dvec * 25.0 + perp * 100.0,
			yo + dvec * 100.0 + perp * 45.0, yo + dvec * 110.0 - perp * 50.0, yo + dvec * 20.0 - perp * 95.0]
		var rayos: Array = []
		if ab.constelacion:
			var pts: Array = estrellas.duplicate()
			pts.append(yo)
			for i in pts.size() - 1:
				rayos.append([pts[i], pts[i + 1]])
		else:
			var meta: Vector2 = _va._enemigos[0]
			for p in _va._enemigos:
				if (p as Vector2).distance_to(yo + dvec * 62.0) < meta.distance_to(yo + dvec * 62.0):
					meta = p
			rayos.append([yo, meta])
			for p in estrellas:
				rayos.append([p, meta])
		var fijas: Array = []
		for i in estrellas.size():
			var st: EfectoPixel = EfectoPixel.lanzar(_va, "slime", "estrella_dura", estrellas[i])
			st.set_process(false)
			st.avanzar_a(2.0 + 0.4 * float(i))
			fijas.append(st)
		await _va.magia_va._viñeta(hoja, 0, fila, "%s · %s · %s · sus estrellas" % [ed.enemy_name, ab.nombre, dir_n])
		var piezas: Array = []
		for r in rayos:
			var a: Vector2 = r[0]
			var b: Vector2 = r[1]
			var fr := CombatFormas.linea(a, (b - a).normalized(), a.distance_to(b), ab.rayo_ancho)
			var n: Node2D = AbisalAire.area(_va, fr, AbisalAire.Modo.MIRADA if ab.mirada else AbisalAire.Modo.RAYO,
				400 + piezas.size(), 0.0)
			n.set_process(false)
			piezas.append(n)
		for c in momentos.size():
			for n in piezas:
				n.set("_t", float(momentos[c]))
			await _va.magia_va._viñeta(hoja, c + 1, fila, "%s · %s · %s · %.2f s" % [ed.enemy_name, ab.nombre, dir_n, momentos[c]])
		for n in piezas + fijas:
			(n as Node).queue_free()
		await _va.get_tree().process_frame
	var carpeta: String = "%s/enemigos/slimes/%s" % [salida, carpeta_s]
	DirAccess.make_dir_recursive_absolute(carpeta)
	var ruta: String = "%s/%s.png" % [carpeta, ab.resource_path.get_file().get_basename()]
	hoja.save_png(ruta)
	print("[hoja] ", ruta)


func _hoja_burbujas(salida: String, carpeta_s: String, ed: EnemyData, ab: AbilityData, col: Color, yo: Vector2,
		_bulto: Rect2) -> void:
	var momentos: Array = [["sale", 0.12, 1.0, -1.0], ["vuela", 0.25, 1.0, -1.0], ["llega", 0.42, 1.0, -1.0],
		["flota", 1.5, 1.0, -1.0], ["le queda poco", 1.7, 0.1, -1.0], ["revienta", 1.9, 0.1, 0.1], ["", 1.9, 0.1, 0.35]]
	var medida: float = ab.burbuja_lejos + 10.0
	_va._cam.zoom = Vector2.ONE * float(_va.LADO) / (2.0 * (medida + 30.0))
	_va._cam.global_position = yo
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var sitios: Array = []
	for i in ab.burbujas_max:
		var a: float = TAU * float(i) / float(ab.burbujas_max) + rng.randf_range(-0.5, 0.5)
		sitios.append(yo + Vector2.RIGHT.rotated(a) * rng.randf_range(ab.burbuja_cerca, ab.burbuja_lejos))
	var hoja := Image.create(_va.LADO * momentos.size(), _va.LADO * Mod.DIRS.size(), false, Image.FORMAT_RGBA8)
	for fila in Mod.DIRS.size():
		var dvec: Vector2 = (Mod.DIRS[fila][1] as Vector2).normalized()
		var dir_n: String = Mod.DIRS[fila][0]
		for c in momentos.size():
			var m: Array = momentos[c]
			var piezas: Array = []
			for i in sitios.size():
				var fb := CombatFormas.circulo(sitios[i], ab.burbuja_radio)
				fb.origen = yo
				var b: SlimeBurbuja = SlimeBurbuja.crear(_va, fb, col, 500 + i)
				b.set_process(false)
				b.queda = float(m[2])
				b.set("_t", float(m[1]))
				if float(m[3]) >= 0.0:
					b.set("_secando", float(m[1]) - float(m[3]))
				for hijo in ["_suelo", "_delante"]:
					(b.get(hijo) as Node2D).queue_redraw()
				piezas.append(b)
			await _va.magia_va._viñeta(hoja, c, fila, "%s · %s · %s · %s" % [ed.enemy_name, ab.nombre, dir_n, m[0]])
			for b in piezas:
				b.queue_free()
			await _va.get_tree().process_frame
	var carpeta: String = "%s/enemigos/slimes/%s" % [salida, carpeta_s]
	DirAccess.make_dir_recursive_absolute(carpeta)
	var ruta: String = "%s/slime_burbujas_pestilentes.png" % carpeta
	hoja.save_png(ruta)
	print("[hoja] ", ruta)

# foto_tajos.gd -- LOS EFECTOS DE LOS GESTOS NUEVOS, en lienzo transparente (21/12). Los pone encima del personaje
# tools/sprites_sdf/personaje_efectos.py, que es quien da el camino de la hoja (camino.json). Las 8 direcciones a la vez y dos
# fotos por fotograma: lo que va por detras del personaje y lo que va por delante.
#   TAJOS=hacha_hachazo,dos_segar python tools/fuera_de_pantalla.py 100 <log> --path . res://tools/visores/foto_tajos.tscn
extends Node2D

const TAJO := preload("res://scripts/fx/tajo_hoja.gd")
const MARCA := preload("res://scripts/fx/marca_hueco.gd")
const ESCUDAZO := preload("res://scripts/fx/escudazo_sdf.gd")
const ESTOCADA := preload("res://scripts/fx/estocada_sdf.gd")
const MAZA_FX := preload("res://scripts/fx/maza_sdf.gd")
const FLECHA := preload("res://scripts/fx/flecha_sdf.gd")
const BASTON := preload("res://scripts/fx/baston_sdf.gd")   # (25/12) los efectos del baston
const PREPARAR := preload("res://scripts/fx/preparar_sdf.gd")   # (25/12) pisoton, Cargar y Untar   # (24/12) el demoledor, el grito y el muro nuevos
const ALCANCE := preload("res://scripts/fx/alcance_sdf.gd")   # (23/12) el efecto que llega al borde del alcance
const CARPETA := "res://tools/salida/sdf/efectos/"
const CELDA := 1.15
var LADO: int = int(OS.get_environment("LADO")) if OS.get_environment("LADO") != "" else 340   # (24/12) el arco, mas grande: sus flechas llegan lejos (LADO=560)
const PX := 2   # pixeles por celda en la foto
const DIRS := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(1, -1), Vector2(0, -1), Vector2(-1, -1), Vector2(-1, 0), Vector2(-1, 1)]

var _vista: SubViewport
var _mundo: Node2D


func _ready() -> void:
	_vista = SubViewport.new()
	_vista.size = Vector2i(LADO * 4, LADO * 2) * PX
	_vista.transparent_bg = true
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vista)
	_mundo = Node2D.new()
	_vista.add_child(_mundo)
	var cam := Camera2D.new()
	cam.zoom = Vector2.ONE * float(PX) / CELDA
	cam.position = Vector2(LADO * 2, LADO) * CELDA
	_mundo.add_child(cam)
	cam.make_current()
	_correr.call_deferred()


func _correr() -> void:
	CapaPixel.de_vista(_vista)
	for _i in 5:
		await get_tree().process_frame
	var pedidos: PackedStringArray = OS.get_environment("TAJOS").split(",", false)
	for g in JSON.parse_string(FileAccess.get_file_as_string(CARPETA + "camino.json")):
		if pedidos.is_empty() or String(g["nombre"]) in pedidos:
			if int(g.get("lado", 340)) != LADO:
				print("OJO: ", g["nombre"], " pide LADO=", g.get("lado", 340), " (este va con ", LADO, "): saltado")
				continue
			await _gesto(g)
	print("FOTOS HECHAS")
	get_tree().quit(0)


func _v3(l: Array) -> Array:
	return l.map(func(q): return Vector3(q[0], q[1], q[2]))


func _gesto(g: Dictionary) -> void:
	var tajos: Array = []
	var suelos: Array = []
	var cortes: Array = []
	var ponzonas: Array = []
	var sombras: Array = []
	var marcas: Array = []
	var escudazos: Array = []
	var modo_esc: String = OS.get_environment("ESCUDAZO")   # (22/12, para elegir) estela, onda, ambas o viejo (el EscudoAire del juego)
	var viento: bool = OS.get_environment("VIENTO") == "1"   # solo para mirarlo
	for c in g["cortes"]:
		cortes.append({"t": c["t"], "f": _v3(c["f"]), "d": _v3(c["d"]), "hacha": c["hacha"], "golpes": c["golpes"], "cola": c["cola"], "queda": c.get("queda", -1.0), "aplana": c.get("aplana", 1.0)})
	for d in 8:
		var yo: Vector2 = (Vector2(d % 4, d / 4) + Vector2(0.5, 0.5)) * float(LADO) * CELDA
		var dir: Vector2 = (DIRS[d] as Vector2).normalized()
		var salto: float = float(g["salto"]["d"]) if g.get("salto") != null else 0.0   # (el Oportunista: clava ya al otro lado)
		if salto > 0.0:
			var sm: Node2D = DagaAire.sombra(_mundo, yo, yo + dir * salto, 1234, 1.0)
			sm.set_process(false)
			sombras.append(sm)
		if not cortes.is_empty():
			var sitio := Node2D.new()
			sitio.position = yo + dir * salto
			_mundo.add_child(sitio)
			if viento:   # el set Filo de aire: la misma, alargada y de viento, detras
				CapaPixel.tinte = CapaPixel.TINTE_VIENTO
				var largos: Array = cortes.map(func(c): return c.merged({"f": (c["f"] as Array).map(func(p): return Vector3(p.x * 1.3, p.y * 1.3, p.z))}, true))
				var tv: Node2D = TAJO.poner(sitio, dir, largos)
				CapaPixel.tinte = Color.WHITE
				tv.mover_solo = false
				tajos.append(tv)
			var t: Node2D = TAJO.poner(sitio, dir, cortes, 0.0, int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else 0)   # (26/12) el arma imbuida
			t.mover_solo = false
			tajos.append(t)
		if g["suelo"] != null:
			var s: Dictionary = g["suelo"]
			var m: Array = s["med"]
			var desde: Vector2 = yo + dir * float(m[3]) if m.size() > 3 else yo   # (el cono de la Onda: desde donde da el martillo)
			var f: CombatFormas.Forma = CombatFormas.linea(yo, dir, m[0], m[1]) if s["forma"] == "linea" else CombatFormas.cono(desde, dir, m[0], m[1])
			if s["forma"] == "circulo":   # (21/12, el martillo) radio y a cuanto por delante cae el centro (donde da la cabeza)
				f = CombatFormas.circulo(yo + dir * float(m[1]), m[0])
				f.dir = dir
			if float(m[2]) > 0.0:
				f.ancho_fin = m[2]
			var n: Node2D = SueloRoto.lanzar(_mundo, f, SueloRoto.Tipo[s["tipo"]], 1234)
			preload("res://scripts/fx/suelo_vacio.gd").color_suelo = Color8(46, 44, 52)   # (26/12) el suelo de los GIF (personaje_prueba_sdf: el fondo)
			if OS.get_environment("ELEM") != "":   # (26/12) el suelo roto con el arma imbuida
				preload("res://scripts/fx/suelo_elemento.gd").poner(n, int(OS.get_environment("ELEM")))
				if s["forma"] == "linea" and OS.get_environment("ELEM") == "8":   # el Vacio: no la grieta gris, la raja al vacio
					for h in n.get_children():   # lo del elemento va aparte, y el efecto del arma se esconde entero
						if h.get_script() == preload("res://scripts/fx/suelo_elemento.gd"):
							h.fuente = n
							h.top_level = true
							n.remove_child(h)
							_mundo.add_child(h)
							h.global_position = n.global_position
					n.visible = false
					if n.get("_aire") is CanvasItem:   # la cuchilla blanca del verdugo vive aparte (en la capa de pixel)
						(n.get("_aire") as CanvasItem).visible = false
				elif s["forma"] == "linea":   # la cuchilla y la raja, del color del elemento
					var tn: Color = preload("res://scripts/fx/tajo_elemento.gd").tono(int(OS.get_environment("ELEM")))
					n.self_modulate *= tn   # (solo lo suyo: lo del elemento, hijo, va con sus colores)
					for h in n.get_children():
						if h is CanvasItem and h.get_script() != preload("res://scripts/fx/suelo_elemento.gd"):
							h.modulate *= tn
			n.set_process(false)
			suelos.append(n)
		if g.get("marca") != null:   # (22/12, la espada corta) Señalar el hueco: la marca donde atraviesa la X
			var mk: Array = g["marca"]["p"]
			var mh: Node2D = MARCA.poner(_mundo, yo + Vector2(mk[0], mk[1]).rotated(dir.angle() - PI * 0.5), mk[2], dir)
			mh.set_process(false)
			marcas.append(mh)
		if g.get("escudazos") != null:   # (22/12, la larga con escudo) el escudazo que sigue al escudo
			var eg: Array = (g["escudazos"] as Array).map(func(e): return {"t": e["t"], "c": _v3(e["c"]), "lat": _v3(e["lat"]), "up": _v3(e["up"]), "golpe": e["golpe"]})
			if modo_esc == "viejo":
				for e in eg:
					var ve: Node2D = EscudoAire.golpe(_mundo, EscudoAire.Modo.ESCUDAZO, yo, Rect2(yo + dir * 34.0 - Vector2(7, 18), Vector2(14, 18)), false, false, 0, 1234, 0.0, 1.0, true)
					ve.set_process(false)
					ve.set_meta("golpe", float(e["golpe"]))
					escudazos.append(ve)
			else:
				var sitio_e := Node2D.new()
				sitio_e.position = yo
				_mundo.add_child(sitio_e)
				var m_e: int = {"estela": 0, "onda": 1}.get(modo_esc, 2)
				var es: Node2D = ESCUDAZO.poner(sitio_e, dir, eg, m_e)
				es.elem = int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else 0   # (26/12) el arma imbuida
				es.mover_solo = false
				escudazos.append(es)
		if g.get("estocadas") != null or g.get("amagos") != null:   # (22/12, el estoque) la estocada que se ve y el baiteo de las fintas
			var em := func(l): return (l as Array).map(func(e): return e.merged({"f": _v3(e["f"]), "d": _v3(e["d"])}, true))
			var sitio_s := Node2D.new()
			sitio_s.position = yo
			_mundo.add_child(sitio_s)
			var st: Node2D = ESTOCADA.poner(sitio_s, dir, em.call(g.get("estocadas", [])), em.call(g.get("amagos", [])))
			st.elem = int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else 0   # (26/12) el arma imbuida
			st.mover_solo = false
			escudazos.append(st)
		if g.get("alcance") != null:   # (23/12) el efecto que llega al borde del alcance
			var ob: Array = (g["alcance"] as Array).map(func(e): return e.merged({"f": _v3(e["f"]), "d": _v3(e.get("d", e["f"]))}, true))
			var sitio_o := Node2D.new()
			sitio_o.position = yo
			_mundo.add_child(sitio_o)
			var on: Node2D = ALCANCE.poner(sitio_o, dir, ob)
			if OS.get_environment("ELEM") != "":   # (26/12) con el arma imbuida, el aire del alcance del color del elemento
				on.modulate *= preload("res://scripts/fx/tajo_elemento.gd").tono(int(OS.get_environment("ELEM")))
				if OS.get_environment("ELEM") == "8":   # el Vacio: la raja ya llega al alcance (dos aros no)
					on.modulate.a = 0.0
			on.mover_solo = false
			escudazos.append(on)
		if g.get("flechas") != null:   # (24/12) las flechas del arco
			var fl: Array = (g["flechas"] as Array).map(func(e):
				var x: Dictionary = e.duplicate()
				for k in ["o", "dir", "centro"]:
					if x.has(k):
						x[k] = Vector3(x[k][0], x[k][1], x[k][2])
				return x)
			var sitio_f := Node2D.new()
			sitio_f.position = yo
			_mundo.add_child(sitio_f)
			var ff: Node2D = FLECHA.poner(sitio_f, dir, fl)
			ff.elem = int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else 0   # (26/12) el arma imbuida
			ff.mover_solo = false
			escudazos.append(ff)
		if g.get("baston_fx") != null:   # (25/12) los del baston: la ruta del cristal y los sitios, a Vector3
			var bf: Array = (g["baston_fx"] as Array).map(func(e):
				var x: Dictionary = e.duplicate()
				if x.has("c"):
					x["c"] = Vector3(x["c"][0], x["c"][1], x["c"][2])
				if x.has("ruta"):
					x["ruta"] = (x["ruta"] as Array).map(func(q): return Vector3(q[0], q[1], q[2]))
				if x.has("color"):
					x["color"] = Color(x["color"][0], x["color"][1], x["color"][2])
				return x)
			var sitio_b := Node2D.new()
			sitio_b.position = yo
			_mundo.add_child(sitio_b)
			var bb: Node2D = BASTON.poner(sitio_b, dir, bf)
			bb.mover_solo = false
			escudazos.append(bb)
		if g.get("preparar") != null:   # (25/12) el pisoton de la ballesta, Cargar y Untar
			var pr: Array = (g["preparar"] as Array).map(func(e):
				var x: Dictionary = e.duplicate()
				for k in ["c", "desde"]:
					if x.has(k):
						x[k] = Vector3(x[k][0], x[k][1], x[k][2])
				if x.has("color"):
					x["color"] = Color(x["color"][0], x["color"][1], x["color"][2])
				return x)
			var sitio_p := Node2D.new()
			sitio_p.position = yo
			_mundo.add_child(sitio_p)
			var pp: Node2D = PREPARAR.poner(sitio_p, dir, pr)
			pp.mover_solo = false
			escudazos.append(pp)
		if g.get("maza_fx") != null:   # (24/12) los efectos nuevos de la maza
			var mf: Array = (g["maza_fx"] as Array).map(func(e):
				var x: Dictionary = e.duplicate()
				for k in ["c", "boca"]:
					if x.has(k) and x[k] is Array and (x[k] as Array).size() == 3 and not (x[k][0] is Array):
						x[k] = Vector3(x[k][0], x[k][1], x[k][2])
				for k in ["c", "maza"]:
					if x.has(k) and x[k] is Array and (x[k] as Array).size() > 0 and x[k][0] is Array:
						x[k] = _v3(x[k])
				return x)
			var sitio_m := Node2D.new()
			sitio_m.position = yo
			_mundo.add_child(sitio_m)
			var mz: Node2D = MAZA_FX.poner(sitio_m, dir, mf)
			mz.elem = int(OS.get_environment("ELEM")) if OS.get_environment("ELEM") != "" else 0   # (26/12) el arma imbuida
			mz.mover_solo = false
			escudazos.append(mz)
		if g.get("ponzona") != null:   # (21/12, la daga) el Filo emponzoñado del juego, en la mano de cada fotograma
			var pz: Node2D = DagaAire.ponzona(_mundo, null, 1234, 0.0, 1.0, yo)
			pz.set_process(false)
			pz.set_meta("yo", yo)
			pz.set_meta("giro", dir.angle() - PI * 0.5)
			ponzonas.append(pz)
	for _i in 2:
		await get_tree().process_frame
	var todos: Array = tajos + suelos + ponzonas + sombras + marcas + escudazos
	for i in int(g["n"]) + int(g.get("extra", 0)):   # (24/12) y los fotogramas de mas, hasta que acaba el efecto
		var t: float = float(i) * float(g["ms"]) / 1000.0
		for x in tajos:
			x._t = t
		for x in suelos:
			var s: Dictionary = g["suelo"]
			# el tajo del juego sale a su velocidad: se estira a lo que tarda la hoja nueva y, al acabar, sigue a la suya
			var tr: float = t - float(s["t"])
			var k: float = float(s["estira"])
			x._t = minf(tr / k, 0.12) + maxf(tr - 0.12 * k, 0.0) if k > 1.0 else tr + (HachaAire.T_CAE if s["tipo"] == "HENDEDURA" else 0.0)
		for x in escudazos:
			x._t = t - float(x.get_meta("golpe")) if x.has_meta("golpe") else t
		for x in marcas:
			x._t = t - float(g["marca"]["t"])
		for x in sombras:
			x._t = t - float(g["salto"]["t"])
		for x in ponzonas:
			var m: Array = g["ponzona"]["manos"][i]
			x._t = t - float(g["ponzona"]["t"])
			x._punto_fijo = (x.get_meta("yo") as Vector2) + Vector2(m[0], m[1]).rotated(x.get_meta("giro")) - Vector2(0.0, m[2])
		for capa in ["atras", "delante"]:
			for x in todos:
				# aun no ha salido o ya se ha ido: el juego lo habria borrado
				x.visible = x._t >= 0.0 and (not x.has_method("duracion") or x._t < x.duracion())
				_enseñar(x, capa == "atras")
				if capa == "delante" and g["suelo"] != null and g["suelo"]["tipo"] == "HENDEDURA" and x in suelos and x._t < 0.21:
					x._delante.self_modulate.a = 0.0   # su caida de antes: ahora la pinta el tajo que sigue al hacha
			await get_tree().process_frame   # dos: el lienzo del pixel va un fotograma por detras
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im: Image = _vista.get_texture().get_image()
			im.resize(LADO * 4, LADO * 2, Image.INTERPOLATE_NEAREST)
			im.save_png(CARPETA + ("viento_" if viento else "") + "%s_%s_%02d.png" % [g["nombre"], capa, i])
	for x in todos:
		x.queue_free()
	print(g["nombre"])
	await get_tree().process_frame


# De un efecto (y lo que cuelga de el), solo lo que va por debajo del personaje, o solo lo que va por encima.
func _enseñar(n: Node, abajo: bool) -> void:
	if n is CanvasItem:
		var ci := n as CanvasItem
		ci.self_modulate.a = 1.0 if (ci.z_index < Game.Z_PERSONAJES) == abajo else 0.0
		ci.queue_redraw()
	for h in n.get_children():
		_enseñar(h, abajo)

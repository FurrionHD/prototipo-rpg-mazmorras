extends Node2D
# ============================================================
#  imbuido_sdf.gd -- LA IMBUICION DEL JUEGO SOBRE EL MUÑECO NUEVO (26/12)
#  Pinta con shaders/aura_imbue.gdshader (el mismo que MunecoJugador) cada fotograma de las capas que saca
#  tools/sprites_sdf/personaje_capa_arma.py (base.png, arma.png indexada, meta.json):
#    FILO   el arma hecha del elemento (la capa del arma, con filo = true, por encima)
#    MANTO  el aura detras de la silueta (filo = false) Y el arma hecha del elemento, como en el juego
#  IMB_TRABAJOS = "carpeta|nombre|elemento|estado|cuerpo|prisma[|extra];..."  -> carpeta/fotos_<nombre>/<dir>_<i>.png
#    extra: heraldo (corona y capa del Vacio), luz (halo y alas del Escudo de luz), sombra (cuernos y alas de sombra).
#    Lo puesto sigue al ESQUELETO NUEVO: el cuerpo lleva en la meta 'anclas' las de cada fotograma (personaje_capa_arma.anclas).
#  Se pinta a tamaño real (128) y personaje_capa_arma.gif() lo amplia x4 sin suavizar.
#  Va FUERA DE PANTALLA (tools/fuera_de_pantalla.py). El fuego, el agua... se mueven con TIME: entre foto y foto
#  pasa lo que dura un fotograma del GIF.
# ============================================================
const SHADER := preload("res://shaders/aura_imbue.gdshader")
const ESC := 1
const _THeraldo = preload("res://scripts/fx/vacio/heraldo.gd")
const _TLuz = preload("res://scripts/fx/escudo_luz.gd")
const _TSombra = preload("res://scripts/fx/escudo_sombra.gd")

var _vista: SubViewport
var _aura: Sprite2D
var _base: Sprite2D
var _filo: Sprite2D
var _cuerpo: Node2D
var _planos: Dictionary = {}   # "capa" / "-1" / "1" -> el Node2D del plano de la espalda (o de esa ala)
var _espalda: Array = []       # [efecto, clave del plano] (para decirle cada fotograma si va delante o detras)


# LO PUESTO (26/12): el dibujo del juego, pero cada parte en su sitio del muñeco nuevo:
#   lo de la CABEZA (corona, halo, cuernos) con las anclas de cada fotograma, como siempre;
#   la CAPA y cada ALA, pintadas como vistas de espaldas (anclas 'canon') dentro de un plano que las lleva a la espalda de
#   ahora (personaje_capa_arma.anclas: 'plano' y 'alas'), delante o detras del cuerpo segun se vea. De perfil la capa se
#   pinta como siempre (su plano se ve de canto).
func _plano(clave: String, canon: Dictionary) -> Node2D:
	var pl := Node2D.new()
	pl.set_meta(&"anclas", canon)
	_cuerpo.add_child(pl)
	_planos[clave] = pl
	return pl


func _poner_extra(extra: String, d: int, canon: Dictionary) -> void:
	var caja: Rect2 = _cuerpo.get_meta(&"anclas")["caja"]
	var perfil: bool = d == 2 or d == 6
	match extra:
		"heraldo":
			var cab = _THeraldo.poner(_cuerpo, Rect2(-11, 14.0 - 42.0, 22, 43), 7)
			cab.despierto = true
			cab.partes = 1
			var capa = _THeraldo.poner(_cuerpo if perfil else _plano("capa", canon), Rect2(-11, 14.0 - 42.0, 22, 43), 7)
			capa.despierto = true
			capa.partes = 2
			if not perfil:
				_espalda.append([capa, "capa"])
		"luz", "sombra":
			var T = _TLuz if extra == "luz" else _TSombra
			if extra == "luz":
				var cab = T.poner(_cuerpo, caja, 7)
				cab.partes = 1
			else:
				for c in [-1, 1]:   # cada cuerno en su plano de la cabeza
					var cu = T.poner(_plano("c" + str(c), canon), canon["caja"], 7)
					cu.partes = 1
					cu.lado_solo = float(c)
					_espalda.append([cu, "c" + str(c)])
			for c in [-1, 1]:
				var ala = T.poner(_plano(str(c), canon), canon["caja"], 7)
				ala.partes = 2
				ala.lado_solo = float(c)
				_espalda.append([ala, str(c)])


func _mover_planos(a: Dictionary) -> void:
	for clave in _planos:
		var m: Array = a["plano"] if clave == "capa" else (a["cuernos"][clave.substr(1)]["plano"] if clave.begins_with("c") else a["alas"][clave]["plano"])
		(_planos[clave] as Node2D).transform = Transform2D(Vector2(float(m[0]), float(m[1])), Vector2(float(m[2]), float(m[3])), Vector2(float(m[4]), float(m[5])))
	for par in _espalda:
		var k: String = par[1]
		var delante: bool = bool(a["delante"]) if k == "capa" else (bool(a["cuernos"][k.substr(1)]["delante"]) if k.begins_with("c") else bool(a["alas"][k]["delante"]))
		par[0].por_delante = 1 if delante else -1


func _sprite(nodo: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.position = -nodo   # cuelga del cuerpo (el nodo del mapa): la celda empieza 'nodo' mas arriba y a la izquierda
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.z_index = 0   # a la altura de su cuerpo (Z_PERSONAJES), como el muñeco del juego
	_cuerpo.add_child(s)
	return s


func _material(cod: int, filo: bool, indexada: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var r: Array = ImbueVisual.rampa(cod)
	m.set_shader_parameter("c_oscuro", r[0])
	m.set_shader_parameter("c_base", r[1])
	m.set_shader_parameter("c_claro", r[2])
	m.set_shader_parameter("c_nucleo", r[3])
	m.set_shader_parameter("modo", ImbueVisual.modo(cod))
	m.set_shader_parameter("arcoiris", ImbueVisual.es_prisma(cod))
	m.set_shader_parameter("filo", filo)
	m.set_shader_parameter("indexada", indexada)
	m.set_shader_parameter("tonos", 16.0)
	return m


func _ready() -> void:
	for t in OS.get_environment("IMB_TRABAJOS").split(";", false):
		var c: PackedStringArray = t.split("|")
		await _trabajo(c[0], c[1], int(c[2]), int(c[3]), c[4] == "1", c[5] == "1", c[6] if c.size() > 6 else "")
	print("IMBUIDOS HECHOS")
	get_tree().quit()


static func _v(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _anclas(a: Dictionary) -> Dictionary:
	return {"cabeza": _v(a["cabeza"]), "coronilla": _v(a["coronilla"]), "radio": _v(a["radio"]), "cuello": _v(a["cuello"]),
		"hombros": [_v(a["hombros"][0]), _v(a["hombros"][1])], "giro": float(a["giro"]), "dir": int(a["dir"]), "mira": _v(a["mira"]),
		"d_cabeza": _v(a["d_cabeza"]), "d_cuello": _v(a["d_cuello"]),
		"caja": Rect2(float(a["caja"][0]), float(a["caja"][1]), float(a["caja"][2]), float(a["caja"][3]))}


func _trabajo(carpeta: String, nombre: String, elem: int, estado: int, cuerpo: bool, prisma: bool, extra: String) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(carpeta + "/meta.json"))
	var n: int = int(meta["n"]); var w: int = int(meta["w"]); var h: int = int(meta["h"])
	var base := Image.load_from_file(carpeta + "/base.png")
	var arma := Image.load_from_file(carpeta + "/arma.png")
	var cod: int = ImbueVisual.codigo(elem, estado, cuerpo, 10, prisma)
	if _vista != null:
		_vista.queue_free()
	_vista = SubViewport.new()
	var margen: int = 64 if extra != "" else 0   # las alas no caben en la celda: lienzo con margen
	_vista.size = Vector2i(w + margen * 2, h + margen * 2)
	_vista.transparent_bg = true
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vista)
	var sale: String = carpeta + "/fotos_" + nombre
	DirAccess.make_dir_recursive_absolute(sale)
	var anc: Array = meta["anclas"]["dirs"]
	var canon: Dictionary = _anclas(meta["anclas"]["canon"])
	for d in 8:
		# un cuerpo nuevo por direccion; el muñeco FUERA de la capa de pixel y a la altura de los personajes (como en el
		# juego): lo puesto se pinta detras (lienzo del suelo) o delante (lienzo del aire) de el de verdad
		if _cuerpo != null:
			_cuerpo.queue_free()
		_cuerpo = Node2D.new()
		_cuerpo.position = _v(anc[d][0]["nodo"]) + Vector2(margen, margen)
		_cuerpo.z_as_relative = false
		_cuerpo.z_index = Game.Z_PERSONAJES   # como un cuerpo del juego: CapaPixel pone detras lo de z -1 y delante lo de +1
		_vista.add_child(_cuerpo)
		var nodo: Vector2 = _v(anc[d][0]["nodo"])
		_aura = _sprite(nodo); _base = _sprite(nodo); _filo = _sprite(nodo)
		_aura.material = _material(cod, false, false)
		_aura.visible = cuerpo
		_filo.material = _material(cod, true, true)
		_cuerpo.set_meta(&"anclas", _anclas(anc[d][0]))
		_planos = {}
		_espalda = []
		if extra != "":
			_poner_extra(extra, d, canon)
		await get_tree().process_frame
		await get_tree().process_frame
		if extra != "":
			await get_tree().create_timer(0.8).timeout   # que nazca antes de la primera foto
		for i in n:
			_cuerpo.set_meta(&"anclas", _anclas(anc[d][i]))
			_mover_planos(anc[d][i])
			var r := Rect2i(i * w, d * h, w, h)
			var tb := ImageTexture.create_from_image(base.get_region(r))
			_base.texture = tb
			_aura.texture = tb
			_filo.texture = ImageTexture.create_from_image(arma.get_region(r))
			await get_tree().create_timer(float(meta["ms"]) / 1000.0).timeout
			await RenderingServer.frame_post_draw
			_vista.get_texture().get_image().save_png(sale + "/%d_%02d.png" % [d, i])

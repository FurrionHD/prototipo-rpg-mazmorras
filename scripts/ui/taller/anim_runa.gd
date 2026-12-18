# ============================================================
#  anim_runa.gd  (sin class_name: por preload)  --  PONER Y QUITAR EL SET DE RUNAS (18/12).
#  Solo al ACTIVAR un set y al DESENCANTAR (el jefe). Una MESA DE ENCANTAMIENTO vista desde arriba (anim_runa_mesa.gd):
#  Activar: el glifo de su set (el de la celda: celda_objeto.gd) se graba GRANDE en la piedra a tres rasgos, la pieza
#  se posa encima con su sombra y su golpe, y la runa se enciende del color de su runa. "Algunas piezas no les entra la
#  runa entera": por eso va en la mesa y no en la pieza.
#  LA LUZ NUNCA A TRAVES DE LA PIEZA: halo, aros, glifo, filo de luz y motas van todos DEBAJO de ella; lo que tapa, tapa.
#  Desencantar (el jefe: "primero colocas el objeto, entonces aparece el dibujo y luego se le elimina"): la mesa vacia, se
#  posa la pieza, aparece debajo su runa encendida; la luz se va, el glifo se apaga pixel a pixel y se borra de la piedra.
#  Solo ENSEÑA: la sala ya lo ha hecho cuando empieza. Clic (o Intro, espacio, Esc) = al final; otro = cerrar.
#  TODO EL DIBUJO en un SubViewport PEQUEÑO ampliado por un entero, como anim_crear.gd: sigue siendo pixel.
#      AnimRuna.lanzar(padre, item, set, desencantar)
# ============================================================
extends Control

const _SpritesObjeto := preload("res://scripts/ui/sprites_objeto.gd")
const _RetratoPieza := preload("res://scripts/ui/retrato_pieza.gd")
const _Mesa := preload("res://scripts/ui/taller/anim_runa_mesa.gd")
const _SonidosTaller := preload("res://scripts/ui/taller/sonidos_taller.gd")

const ESC := 4                 # pixeles de pantalla por pixel de arte
const GPX := 4                 # pixeles de arte por pixel del glifo (9 x 9 -> 36 x 36)
const HALO := 112              # lado del halo de luz

# ACTIVAR: tres rasgos graban el glifo (cada uno, un tercio de sus filas), baja la pieza y se enciende.
const RASGOS := [0.35, 0.61, 0.87]
const RASGO_DURA := 0.24
const BAJA := 1.25
const BAJA_DURA := 0.35
const ALTURA := 46.0            # desde donde baja la pieza (pixeles de arte)
const ENCIENDE := 1.95
const ENCIENDE_DURA := 0.35
# DESENCANTAR: baja la pieza, aparece su runa encendida, se va la luz, el glifo se apaga pixel a pixel y se borra.
const BAJA_QUITAR := 0.35
const APARECE := 0.85
const APARECE_DURA := 0.30
const APAGA := 1.90
const APAGA_DURA := 0.80
const BORRA := 2.70
const BORRA_DURA := 0.40
const ANTES_SONIDO := 0.05     # el sonido sale un pelin antes que lo que se ve
# Las cargas arcanas tienen su punto fuerte a ~0,5 s (encender) y ~0,75 s (apagar, que va del reves): salen antes.
const MAGIA_ANTES := 0.45
# EL FONDO (taller_runa_fondo, 4 s: sube en 0,7 s, se queda hasta los 2 y se apaga): su parte alta sobre el encendido;
# al desencantar, sobre la runa que aparece. Nunca en el mismo fotograma que otro: Sonido.menus toca UNO por fotograma.
const FONDO_ACTIVAR := 0.42
const FONDO_QUITAR := 0.10
const APAGAR_ANTES := 0.65
const CAE := {_SonidosTaller.Familia.CUERO: "taller_cae_cuero", _SonidosTaller.Familia.MADERA: "taller_cae_madera",
	_SonidosTaller.Familia.ARCO: "taller_cae_madera"}

var _item: Resource
var _set: RunaSetData
var _quitar: bool = false
var _col := Color(0.6, 0.6, 0.9)
var _px: Array = []            # [Vector2i del glifo, color encendido, cuando se graba / se apaga]
var _aros: Array = []          # los pixeles de los aros de la mesa, respecto a su centro
var _motas: Array = []         # [nace, desde, velocidad, color]
var _t: float = 0.0
var _sonados: Dictionary = {}
var _listo: bool = false       # hasta saber su tamaño no se ve nada ni corre el tiempo (si no, la pieza nace en la esquina)
var _azar := RandomNumberGenerator.new()   # SUYO: el azar del juego no se toca

var _visor: SubViewport
var _tex_mesa: Texture2D
var _mesa: Control             # la mesa, los aros, el glifo y las motas: TODO lo de debajo de la pieza
var _halo: Sprite2D
var _sombra: Sprite2D
var _filo: Sprite2D
var _pieza: Sprite2D
var _textos: VBoxContainer


static func lanzar(padre: Control, item: Resource, s: RunaSetData, desencantar: bool) -> Control:
	if padre == null or item == null or s == null:
		return null
	var a: Control = load("res://scripts/ui/taller/anim_runa.gd").new()
	a._montar(padre, item, s, desencantar)
	return a


func fin() -> float:
	return BORRA + BORRA_DURA + 0.1 if _quitar else ENCIENDE + ENCIENDE_DURA + 0.2


func _montar(padre: Control, item: Resource, s: RunaSetData, desencantar: bool) -> void:
	_item = item
	_set = s
	_quitar = desencantar
	_azar.randomize()
	if s.runa != null:
		_col = s.runa.color
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # se come los clics: no se toca el taller a traves
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2600
	padre.add_child(self)

	var fondo := ColorRect.new()
	fondo.color = Color(0.025, 0.022, 0.04, 0.94)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	_visor = SubViewport.new()
	_visor.transparent_bg = true
	_visor.disable_3d = true
	_visor.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_visor.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_visor)
	var m: Array = _Mesa.mesa()
	_tex_mesa = m[0]
	_aros = m[1]
	var suma := CanvasItemMaterial.new()
	suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mesa = Control.new()
	_mesa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mesa.draw.connect(_dibujar)
	_visor.add_child(_mesa)
	_halo = Sprite2D.new()
	_halo.texture = _Mesa.halo(HALO)
	_halo.material = suma
	_visor.add_child(_halo)
	var r: Dictionary = _RetratoPieza.de(item, int(Game.desgaste.meta_de(item).get("tier", 1)), Game.mejora.mejoras_actuales(item))
	if r.is_empty():
		r = _SpritesObjeto.textura_item(item)
	var tex: Texture2D = r.get("tex", null)
	_sombra = _sprite(tex, null)
	_sombra.modulate = Color(0, 0, 0, 0)
	_filo = _sprite(_Mesa.filo(tex), suma)
	_pieza = _sprite(tex, r.get("material", null))
	_glifo(tex)
	for n in [_mesa, _halo, _sombra, _filo, _pieza]:
		n.modulate.a = 0.0
	var vista := TextureRect.new()
	vista.name = "Vista"
	vista.texture = _visor.get_texture()
	vista.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vista.visible = false
	add_child(vista)
	_poner_textos()
	resized.connect(_medir)
	_medir()


func _sprite(tex: Texture2D, mat: Material) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.material = mat
	s.scale = Vector2(2, 2)   # al doble (entero: sigue siendo pixel)
	_visor.add_child(s)
	return s


# Los pixeles del glifo, con su color y su momento. Al grabar van por filas (un tercio por rasgo) y de izquierda a
# derecha, como una mano; al apagar, sin orden. Las motas salen de la runa por donde NO la tapa la pieza.
func _glifo(tex: Texture2D) -> void:
	var tonos: Dictionary = CeldaObjeto.tonos_glifo(_set.id, _col)
	var filas: Array = CeldaObjeto.GLIFO_SET.get(_set.id, CeldaObjeto.GLIFO_SET[&"slime"])
	var n: int = filas.size()
	for j in n:
		var f: String = filas[j]
		for i in f.length():
			var ch: String = f[i]
			var c: Variant = tonos.get(ch, Color(1, 1, 1, 0.95) if ch == "#" else null)
			if c == null:
				continue
			var cuando: float
			if _quitar:
				cuando = APAGA + _azar.randf() * APAGA_DURA * 0.8
			else:
				var tercio: int = mini(2, int(float(j) * 3.0 / float(n)))
				var dentro: float = (float(j) - float(tercio) * float(n) / 3.0 + float(i) / float(f.length())) / (float(n) / 3.0)
				cuando = RASGOS[tercio] + clampf(dentro, 0.0, 1.0) * RASGO_DURA
			_px.append([Vector2i(i - n / 2, j - n / 2), c, cuando])
	var img: Image = tex.get_image() if tex != null else null
	if img != null and img.is_compressed():
		img.decompress()
	var intentos: int = 0
	while _motas.size() < (40 if _quitar else 30) and intentos < 400:
		intentos += 1
		var desde: Vector2 = Vector2.from_angle(_azar.randf() * TAU) * _azar.randf_range(6.0, 33.0)
		if img != null and _Mesa.tapa(img, desde * 0.5):
			continue
		var nace: float = (APAGA + _azar.randf() * APAGA_DURA) if _quitar else (ENCIENDE + _azar.randf() * 0.6)
		_motas.append([nace, desde, desde.normalized() * _azar.randf_range(5.0, 14.0) + Vector2(0, -_azar.randf_range(3.0, 9.0)),
			_col.lightened(_azar.randf_range(0.2, 0.6))])


func _medir() -> void:
	if size.x < 2.0:
		return
	_visor.size = Vector2i(ceili(size.x / ESC), ceili(size.y / ESC))
	var v: TextureRect = get_node("Vista")
	v.size = Vector2(_visor.size * ESC)
	v.position = ((size - v.size) * 0.5).floor()
	_mesa.size = Vector2(_visor.size)
	_listo = true


func _centro() -> Vector2:
	return Vector2(floorf(_visor.size.x * 0.5), floorf(_visor.size.y * 0.40))


func _baja() -> float:
	return BAJA_QUITAR if _quitar else BAJA


# Cuanta luz da la runa ahora (0..1, con un golpe de mas al encenderse).
func _luz() -> float:
	if _quitar:
		return minf(clampf((_t - APARECE) / APARECE_DURA, 0.0, 1.0), 1.0 - clampf((_t - APAGA) / (APAGA_DURA * 0.6), 0.0, 1.0))
	var u: float = clampf((_t - ENCIENDE) / ENCIENDE_DURA, 0.0, 1.0)
	return u + sin(u * PI) * 0.35


func _process(delta: float) -> void:
	if not is_visible_in_tree():   # se cerro el taller por debajo
		queue_free()
		return
	if not _listo:
		return
	_t += minf(delta, 0.05)
	_sonar("taller_runa_fondo", FONDO_QUITAR if _quitar else FONDO_ACTIVAR)
	_sonar(String(CAE.get(_SonidosTaller.familia(_item), "taller_cae_metal")), _baja() + BAJA_DURA)
	if _quitar:
		_sonar("taller_runa_magia", APARECE - MAGIA_ANTES)
		_sonar("taller_runa_apagar", APAGA - APAGAR_ANTES)
	else:
		for k in RASGOS.size():
			_sonar("taller_runa_rasgo#%d" % k, RASGOS[k])
		_sonar("taller_runa_magia", ENCIENDE - MAGIA_ANTES)
	var c: Vector2 = _centro()
	var entra: float = clampf(_t / 0.25, 0.0, 1.0)
	_mesa.modulate.a = entra
	# La pieza: al activar BAJA desde arriba (cae, cada vez mas deprisa) y su sombra se aprieta al acercarse.
	var u: float = clampf((_t - _baja()) / BAJA_DURA, 0.0, 1.0)
	var alto: float = (1.0 - u * u) * ALTURA
	var pieza_a: float = clampf((_t - _baja()) / 0.12, 0.0, 1.0)
	_pieza.position = c + Vector2(0, -roundf(alto))
	_pieza.modulate.a = pieza_a
	_filo.position = _pieza.position
	_sombra.position = c + Vector2(2, 2) + Vector2(roundf(alto * 0.15), roundf(alto * 0.1))
	_sombra.modulate = Color(0, 0, 0, pieza_a * 0.45 * (1.0 - alto / ALTURA * 0.6))
	# La luz: el halo en la mesa y el filo alrededor de la pieza, los dos por DEBAJO de ella.
	var luz: float = _luz()
	var brilla: float = luz * (0.9 + 0.1 * sin(_t * 7.0))
	_halo.position = c
	_halo.modulate = Color(_col.r, _col.g, _col.b, clampf(brilla * 0.75, 0.0, 1.0) * entra)
	_filo.modulate = Color(_col.lightened(0.5).r, _col.lightened(0.5).g, _col.lightened(0.5).b, clampf(brilla, 0.0, 1.0) * pieza_a)
	_textos.visible = _t >= fin() - 0.15
	_mesa.queue_redraw()
	# El visor pinta con un fotograma de retraso: se enseña cuando ya ha pintado todo en su sitio, nunca en la esquina.
	get_node("Vista").visible = _t > 0.04


func _exit_tree() -> void:
	Sonido.menus.callar("taller_runa_fondo")   # cerrada antes de tiempo: el fondo no se queda sonando en el taller


func _sonar(clave: String, cuando: float) -> void:
	if _sonados.has(clave) or _t < cuando - ANTES_SONIDO:
		return
	_sonados[clave] = true
	if _t < cuando + 0.3:   # saltado con un clic: no suena todo de golpe
		Sonido.menus.pedir(clave.get_slice("#", 0))


func _dibujar() -> void:
	var c: Vector2 = _centro()
	_mesa.draw_texture(_tex_mesa, c - Vector2(_tex_mesa.get_size()) * 0.5)
	var luz: float = clampf(_luz(), 0.0, 1.0)
	# Los aros de la mesa se encienden con la runa.
	if luz > 0.0:
		var aro: Color = _col.lightened(0.35)
		aro.a = luz
		for p in _aros:
			_mesa.draw_rect(Rect2(c + Vector2(p), Vector2.ONE), aro)
	# El glifo: grabado (hondo, oscuro), luego encendido; al desencantar se apaga y despues se borra de la piedra.
	var borra: float = clampf((_t - BORRA) / BORRA_DURA, 0.0, 1.0) if _quitar else 0.0
	for p in _px:
		var cuando: float = p[2]
		var col: Color
		var hondo := Color(0.15, 0.13, 0.18, 1.0 - borra)
		if _quitar:
			if _t < APARECE:
				continue
			if _t < cuando:
				col = p[1]
				col.a = clampf((_t - APARECE) / APARECE_DURA, 0.0, 1.0)
			elif _t < cuando + 0.1:
				col = (p[1] as Color).lerp(Color.WHITE, (_t - cuando) / 0.1)
			else:
				col = hondo
		else:
			if _t < cuando:
				continue
			col = Color(0.15, 0.13, 0.18).lerp(p[1], luz)
			if _t < cuando + 0.06:
				col = Color(0.95, 0.9, 0.8)   # la chispa del cincel
		if col.a > 0.0:
			_mesa.draw_rect(Rect2(c + Vector2(p[0] * GPX) - Vector2(GPX, GPX) * 0.5, Vector2(GPX, GPX)), col)
	# Las motas: suben de la runa (por donde no esta la pieza) y se apagan.
	for m in _motas:
		var vida: float = _t - float(m[0])
		if vida < 0.0 or vida > 0.9:
			continue
		var mc: Color = m[3]
		mc.a = 1.0 - vida / 0.9
		_mesa.draw_rect(Rect2((c + m[1] + m[2] * vida).floor(), Vector2.ONE), mc)


func _poner_textos() -> void:
	_textos = VBoxContainer.new()
	_textos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_textos.anchor_top = 0.68
	_textos.offset_top = 0
	_textos.add_theme_constant_override("separation", 6)
	_textos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_textos.visible = false
	add_child(_textos)
	_linea(str(_item.get("nombre")), 26, Color(0.97, 0.97, 1.0))
	if _quitar:
		_linea("Pierde el set %s" % _set.nombre, 22, _col.lightened(0.35))
		_linea("La pieza queda limpia: las runas no vuelven", 15, Color(0.6, 0.63, 0.7))
	else:
		_linea("Set %s activado" % _set.nombre, 22, _col.lightened(0.35))


func _linea(txt: String, tam: int, col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	_textos.add_child(l)


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var toca: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventKey and ev.pressed:
		if not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			toca = true
		get_viewport().set_input_as_handled()
	if toca:
		get_viewport().set_input_as_handled()
		if _t < fin():
			_t = fin()
		elif _t >= fin() + 0.15:
			queue_free()

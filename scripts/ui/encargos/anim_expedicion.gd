# ============================================================
#  anim_expedicion.gd  (sin class_name: por preload)  --  MANDAR UNA EXPEDICION (17/12, la pidio el jefe).
#  Tres planos: llegan al tablon y el primero arranca un encargo; en el mostrador le ponen el sello; bajan por la escalera
#  de la mazmorra, a la HORA QUE SEA en el pueblo (CicloDia). Clic (o Intro, espacio, Esc) = saltarla.
#
#  NO SABE NADA DE ENCARGOS: recibe quienes van y lo que pone el papel. Asi sirve igual el dia que haya gremio.
#      AnimExpedicion.lanzar(padre, [PersonajeData...], "Piso 7", "4 horas", "En marcha. Vuelven en 4 h.")
#  Solo ENSEÑA: se lanza cuando el encargo YA esta aceptado.
#
#  TODO depende del reloj (_t), sin tweens: se puede plantar en cualquier momento (tools/ver_anim_expedicion.gd).
#  Se dibuja en un SubViewport de unos 320x180 ampliado por un entero, con el (0,0) en el CENTRO de la pantalla.
# ============================================================
extends Control

const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")   # por donde pisan al bajar
const _Sdf = preload("res://scripts/ui/encargos/expedicion_sdf.gd")   # (29/12) los gestos de los personajes nuevos
const ARTE := "res://assets/sprites/expedicion/%s.png"
const VISTA := Vector2(320, 180)          # lo que se ve como minimo, en pixeles de arte

# --- cuando empieza cada plano y cuando acaba todo
const T_SELLO := 2.75
const T_NOCHE := 5.15
const MUSICA := "expedicion"
const CORTE := 0.16                       # lo que tarda en ir a negro, y en volver

# --- plano 1, el tablon
const TABLON := Vector2(-86, -88)
const HUECO := Vector2(86, 66)            # donde cuelga el papel dentro del tablon (arte_expedicion.py)
const LLEGAN := 1.1
const ARRANCA := 1.45
const SE_VUELVE := 1.85
# Donde se para cada uno (sus pies): el primero, a la izquierda del papel que va a arrancar.
const PUESTOS := [Vector2(-8, 42), Vector2(-44, 50), Vector2(30, 52), Vector2(66, 46)]

# --- plano 2, el sello (desde T_SELLO)
const PAPEL := Vector2(-53, -65)
const MARCA := Vector2(4, 10)             # su esquina: la marca mide 39
const SELLO_CENTRO := Vector2(37, 172)    # el centro del disco dentro de sello.png
const PAPEL_LLEGA := 0.32
const GOLPE := 1.08
const SUBE := 1.38

# --- plano 3, la plaza (desde T_NOCHE), a la hora del pueblo
const AZUL := Color(12.0 / 255.0, 14.0 / 255.0, 38.0 / 255.0, 205.0 / 255.0)   # lo oscuro de la lamina 'noche' sin antorchas
const POSTES := [Vector2(-78, 34), Vector2(78, 34)]
const ESCALERA := Vector2(-48, -44)
const POZO := Vector2(0, 6)               # el centro de la escalera
const CADA := 0.5                         # entre uno y el siguiente
const VAN := 1.2                          # lo que tarda en llegar al primer peldaño
const BAJAN := 2.2
const ENTRAN := 92.0                      # px que andan rectos desde abajo hasta el primer peldaño
const Z_BORDE := 500                      # lo que tapa a los que ya estan dentro (_Caracol.borde)
const ADELANTE := 0.45                    # el plano empieza con el primero ya a medio camino

const SUR := 0
const NORTE := 4
const Z_ENCIMA := 3000

var _t: float = 0.0
var _hitos: Dictionary = {}
var _gente: Array = []                    # {caja, mu}
var _tex: Dictionary = {}
var _piso: String = ""
var _tiempo: String = ""

var _visor: SubViewport
var _mundo: Node2D                        # el centro de la pantalla
var _detras: Node2D
var _borde: Node2D
var _borde_hondo: Node2D                  # solo por delante de los que van por el ultimo tramo
var _delante: Node2D
var _cielo: Node2D                        # el color de la hora, multiplicando
var _llamas: Array = []
var _aviso: Label


static func lanzar(padre: Control, gente: Array, piso: String, tiempo: String, aviso: String = "") -> Control:
	if gente.is_empty() or padre == null:
		return null
	var a: Control = load("res://scripts/ui/encargos/anim_expedicion.gd").new()
	a._piso = piso
	a._tiempo = tiempo
	a._montar(padre, gente, aviso)
	return a


func _montar(padre: Control, gente: Array, aviso: String) -> void:
	for n in ["sala", "tablon", "papel_clavado", "papel_mano", "mostrador", "papel_grande", "marca", "sello", "tintero", "pluma",
			"vela", "plaza", "noche"]:
		_tex[n] = load(ARTE % n)
	_tex["escalera"] = PuebloSprites.textura("escalera_caracol")
	_tex["borde"] = _Caracol.borde()
	_tex["borde_hondo"] = _Caracol.borde(true)
	_tex["poste"] = PuebloSprites.textura("poste_antorcha")
	Musica.precargar([MUSICA])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2600                        # por encima de los muñecos del menu, como anim_crear.gd
	padre.add_child(self)
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)

	_visor = SubViewport.new()
	_visor.disable_3d = true
	_visor.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_visor.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_visor)
	_mundo = Node2D.new()
	_visor.add_child(_mundo)
	_detras = _capa(_dibujar_detras, 0)
	for i in mini(gente.size(), PUESTOS.size()):
		_gente.append(_actor(gente[i], i))
	_borde = _capa(func() -> void: _borde.draw_texture(_tex["borde"], ESCALERA), Z_BORDE)
	_borde_hondo = _capa(func() -> void: _borde_hondo.draw_texture(_tex["borde_hondo"], ESCALERA), _z_dentro(_Caracol.HONDO_DESDE))
	_cielo = _capa(_dibujar_cielo, Z_ENCIMA - 1)
	var mul := CanvasItemMaterial.new()
	mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_cielo.material = mul
	_delante = _capa(_dibujar_delante, Z_ENCIMA)
	for i in POSTES.size():
		_llamas.append(_llama(i))

	var vista := TextureRect.new()
	vista.name = "Vista"
	vista.texture = _visor.get_texture()
	vista.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(vista)

	_aviso = Label.new()
	_aviso.text = aviso
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -70
	_aviso.offset_bottom = -30
	_aviso.add_theme_font_size_override("font_size", 32)
	_aviso.add_theme_color_override("font_color", Color(0.97, 0.90, 0.72))
	_aviso.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08))
	_aviso.add_theme_constant_override("outline_size", 8)
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_aviso)
	resized.connect(_medir)
	_medir()
	_poner()


func _capa(pintor: Callable, z: int) -> Node2D:
	var c := Node2D.new()
	c.z_index = z
	c.draw.connect(pintor)
	_mundo.add_child(c)
	return c


# Cada uno en su caja, que RECORTA: por debajo de la tarima de la escalera no puede asomar.
func _actor(pj: PersonajeData, i: int) -> Dictionary:
	var caja := Control.new()
	caja.clip_contents = true
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mundo.add_child(caja)
	var mu := MunecoJugador.new()
	caja.add_child(mu)
	mu.montar(pj)
	mu.z_as_relative = true               # manda la capa de su caja: quien va delante de quien
	for h in mu.get_children():
		if h is SombraSuelo:              # su sombra va con el: suelta, se pintaba encima del pretil y del suelo de la entrada
			h.z_as_relative = true
			h.z_index = 0
	mu.tenir(pj.color, 0.0)
	mu.poner_cara(pj.textura())
	mu.scale = Vector2.ONE / PoseJugador.escala_sprite()   # 1 pixel del muñeco = 1 pixel de la escena
	return {"caja": caja, "mu": mu, "i": i}


func _llama(i: int) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = FuegoSprites.fotogramas(FuegoSprites.ANTORCHAS[i * 2])
	a.centered = false
	a.z_index = Z_ENCIMA + 1
	_mundo.add_child(a)
	a.play("arde")
	a.frame = i * 3
	var t: Texture2D = a.sprite_frames.get_frame_texture("arde", 0)
	a.position = POSTES[i] + Vector2(-t.get_width() / 2, -54 - t.get_height())
	return a


func _medir() -> void:
	if size.x < 2.0:
		return
	var esc: int = maxi(1, floori(minf(size.x / VISTA.x, size.y / VISTA.y)))
	_visor.size = Vector2i(ceili(size.x / esc), ceili(size.y / esc))
	_mundo.position = (Vector2(_visor.size) * 0.5).floor()
	var v: TextureRect = get_node("Vista")
	v.size = Vector2(_visor.size * esc)
	v.position = ((size - v.size) * 0.5).floor()


# ============================================================
#  EL RELOJ
# ============================================================
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		queue_free()
		return
	_t += minf(delta, 0.05)
	if _t >= fin():
		queue_free()
		return
	_sonar()
	_poner()


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var toca: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
	if ev is InputEventKey and ev.pressed:
		toca = toca or (not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE])
		get_viewport().set_input_as_handled()   # ninguna tecla llega al menu mientras tanto
	if toca:
		get_viewport().set_input_as_handled()
		for c in ["encargo_arrancar", "encargo_escalera", "equipo_unirse"]:
			Sonido.menus.callar(c)
		queue_free()


func _sonar() -> void:
	if _t >= 0.0 and not _hitos.has(MUSICA):
		_hitos[MUSICA] = true
		Musica.apilar(MUSICA, 0.2)   # su golpe cae con el sello (tools/audio/preparar_musica_expedicion.py)
	_al_llegar(0.12, "equipo_unirse")
	_al_llegar(0.62, "equipo_unirse")
	_al_llegar(ARRANCA, "encargo_arrancar")
	_al_llegar(T_SELLO + GOLPE - 0.07, "encargo_sello")   # su golpe esta a 0,07 s del principio
	_al_llegar(T_NOCHE + VAN * 0.6, "encargo_escalera")


func _al_llegar(cuando: float, clave: String) -> void:
	if _t >= cuando and not _hitos.has(cuando):
		_hitos[cuando] = true
		Sonido.menus.pedir(clave)


# Se acabe como se acabe (sola, con un clic o cerrando el menu), vuelve la musica del pueblo por donde iba.
func _exit_tree() -> void:
	if Musica.contexto() == MUSICA:
		Musica.desapilar()


# Cuando se ha ido el ultimo (con uno solo no se espera a nadie) y da tiempo a leer el aviso.
func fin() -> float:
	return T_NOCHE + maxf(2.6, CADA * (_gente.size() - 1) - ADELANTE + VAN + BAJAN + 0.25)


# Para las fotos de la herramienta.
func plantar(t: float) -> void:
	_t = t
	_poner()


func momentos() -> Array:
	return [0.5, 1.2, 1.5, 1.7, 2.3, T_SELLO + 0.25, T_SELLO + 1.0, T_SELLO + GOLPE + 0.03, T_SELLO + 1.6, T_SELLO + 2.1,
		T_NOCHE + 0.6, T_NOCHE + 0.9, T_NOCHE + 1.2, T_NOCHE + 1.5, T_NOCHE + 1.8, T_NOCHE + 2.1, T_NOCHE + 2.4, T_NOCHE + 2.9, T_NOCHE + 3.3, T_NOCHE + 3.7]


func _poner() -> void:
	for a in _gente:
		a["caja"].visible = _t < T_SELLO or _t >= T_NOCHE
		if _t < T_SELLO:
			_en_el_tablon(a)
		elif _t >= T_NOCHE:
			_en_la_escalera(a)
	_borde.visible = _t >= T_NOCHE
	_borde_hondo.visible = _borde.visible
	var arden: float = CicloDia.luces()
	for l in _llamas:
		l.visible = _t >= T_NOCHE and arden > 0.0
		l.modulate.a = arden * (1.0 - _negro())   # van por encima del negro
	_cielo.visible = _t >= T_NOCHE
	_cielo.queue_redraw()
	_aviso.visible = _t >= T_NOCHE + 0.5
	_detras.queue_redraw()
	_delante.queue_redraw()


# ============================================================
#  LOS PERSONAJES
# ============================================================
func _colocar(a: Dictionary, pies: Vector2, anim: String) -> void:
	var caja: Control = a["caja"]
	var mu: MunecoJugador = a["mu"]
	caja.position = pies.round() + Vector2(-70, -110)
	caja.size = Vector2(140, 130)
	mu.position = Vector2(70, 110) - Vector2(0, PoseJugador.PIES_BAJO_NODO * mu.scale.y)
	if anim != "":
		mu.animar(anim)


func _en_el_tablon(a: Dictionary) -> void:
	var i: int = a["i"]
	var mu: MunecoJugador = a["mu"]
	mu.modulate = Color.WHITE
	a["caja"].z_index = int(PUESTOS[i].y) * 8     # el que esta mas cerca, delante
	var sale: float = 0.12 * i
	var u: float = clampf((_t - sale) / LLEGAN, 0.0, 1.0)
	var pies: Vector2 = PUESTOS[i] + Vector2(0, 62.0 * (1.0 - u))
	if u < 1.0:
		_colocar(a, pies, "walk_%d" % NORTE)
	elif i > 0:
		# los demas le miran cuando se vuelve con el papel
		_colocar(a, pies, "idle_%d" % (NORTE if _t < SE_VUELVE + 0.08 * i else (2 if pies.x < PUESTOS[0].x else 6)))
	elif _Sdf.nuevo(mu):
		_colocar(a, pies, "")
		_Sdf.gesto_lider(mu, _t, LLEGAN, ARRANCA, SE_VUELVE)
	elif _t < ARRANCA - 0.2:
		_colocar(a, pies, "idle_%d" % NORTE)
	elif _t < SE_VUELVE:
		# el brazo arriba; al tirar, medio paso atras
		var tira: bool = _t >= ARRANCA
		_colocar(a, pies + Vector2(0, 0 if tira else -3), "idle_%d" % NORTE)
		mu.fijar("golpe_%d" % NORTE, 6 if _t >= ARRANCA + 0.12 else 5)
	else:
		_colocar(a, pies, "idle_%d" % SUR)


func _z_dentro(u: float) -> int:
	return Z_BORDE - 20 - int(u * 400.0)


func _en_la_escalera(a: Dictionary) -> void:
	var i: int = a["i"]
	var mu: MunecoJugador = a["mu"]
	var t: float = _t - T_NOCHE - CADA * i + ADELANTE
	# Rectos por el centro del rellano hasta el primer peldaño, y solo ahi empiezan a girar (17/12, el jefe).
	var boca: Vector2 = POZO + Vector2(0, _Caracol.ANILLO.z)
	a["caja"].visible = t > -0.2 and t < VAN + BAJAN
	a["caja"].z_index = Z_BORDE + 50 + i * 60         # el de detras esta mas cerca: delante
	if t < VAN:
		mu.modulate = Color.WHITE
		_colocar(a, boca + Vector2(0, ENTRAN * (1.0 - t / VAN)), "walk_%d" % NORTE)
		return
	# BAJAN DE VERDAD (17/12, el jefe: "se meten dentro de las escaleras"): el cuerpo entero, dando la vuelta por los
	# peldaños pintados y cada vez mas abajo, hasta pasar por DEBAJO de la entrada. Nunca se les corta por los pies.
	var u: float = clampf((t - VAN) / BAJAN, 0.0, 1.0)
	var ang: float = PI * 0.5 + u * _Caracol.GIRA
	var pies: Vector2 = POZO + _Caracol.pisada(u)
	var mira: Vector2 = Vector2(-sin(ang), cos(ang)) if u > 0.03 else Vector2.UP
	var luz: float = _Caracol.luz(u)
	luz *= ceilf(clampf((1.0 - u) / 0.2, 0.0, 1.0) * 4.0) / 4.0   # y acaban en negro, nunca transparentes: se veian por dentro
	mu.modulate = Color(luz, luz, luz)
	_colocar(a, pies, "walk_%d" % SpriteLienzo.dir8(mira))
	if u > _Caracol.DENTRO:
		a["caja"].z_index = _z_dentro(u)   # dentro: tras el pretil, y el mas hondo detras de todos
		a["caja"].size.y = minf(a["caja"].size.y, ESCALERA.y + 96.0 - a["caja"].position.y)   # por debajo de la tarima no asoma


# ============================================================
#  EL DIBUJO
# ============================================================
func _dibujar_detras() -> void:
	if _t < T_SELLO:
		_fondo(_detras, "sala")
		_detras.draw_texture(_tex["tablon"], TABLON)
		if _t < ARRANCA:
			_detras.draw_texture(_tex["papel_clavado"], TABLON + HUECO)
	elif _t < T_NOCHE:
		_dibujar_mostrador(_t - T_SELLO)
	else:
		_fondo(_detras, "plaza")
		_detras.draw_texture(_tex["escalera"], ESCALERA)
		for p in POSTES:
			_detras.draw_texture(_tex["poste"], p - Vector2(16, 69))


# El naranja del atardecer, el rosa del amanecer. Lo oscuro de la noche va aparte (_dibujar_delante).
func _dibujar_cielo() -> void:
	_cielo.draw_rect(Rect2(-600, -400, 1200, 800), CicloDia.tinte().lerp(Color.WHITE, CicloDia.noche()))


func _dibujar_delante() -> void:
	if _t < T_SELLO:
		_dibujar_papel_arrancado()
	elif _t >= T_NOCHE:
		var noche: float = CicloDia.noche()
		var arden: float = CicloDia.luces()
		var t: Texture2D = _tex["noche"]   # lo oscuro, con los corros de las dos antorchas
		_delante.draw_texture(t, -(t.get_size() * 0.5).floor(), Color(1, 1, 1, noche * arden))
		_delante.draw_rect(Rect2(-600, -400, 1200, 800), Color(AZUL, AZUL.a * noche * (1.0 - arden)))
	if _negro() > 0.0:
		_delante.draw_rect(Rect2(-600, -400, 1200, 800), Color(0, 0, 0, _negro()))


# Lo negro que esta todo ahora, a saltos: al empezar, al acabar y alrededor de cada cambio de plano.
func _negro() -> float:
	var n: float = maxf(1.0 - _t / 0.25, (_t - fin() + 0.4) / 0.4)
	for corte in [T_SELLO, T_NOCHE]:
		n = maxf(n, 1.0 - absf(_t - corte) / CORTE)
	return ceilf(clampf(n, 0.0, 1.0) * 4.0) / 4.0


func _fondo(c: Node2D, n: String) -> void:
	var t: Texture2D = _tex[n]
	c.draw_texture(t, -(t.get_size() * 0.5).floor())


func _dibujar_papel_arrancado() -> void:
	var d: float = _t - ARRANCA
	if d < 0.0:
		return
	var clavado: Vector2 = TABLON + HUECO
	if not _gente.is_empty() and _Sdf.nuevo(_gente[0]["mu"]):
		_Sdf.virutas(_delante, d, clavado)
		return
	var mano: Vector2 = PUESTOS[0] + Vector2(-8, -23)     # sujeto delante del pecho, enseñandolo
	var u: float = clampf(d / (SE_VUELVE - ARRANCA), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	var p: Vector2 = clavado.lerp(mano, u) + Vector2(sin(u * PI) * 12.0, -sin(u * PI) * 5.0)
	if _t >= SE_VUELVE:
		p.y += 1.0 if int(_t * 4.0) % 2 == 0 else 0.0      # respira con el
	_delante.draw_texture(_tex["papel_mano"], p.round() - Vector2.ONE)
	for k in 5:                                            # las virutas del tiron
		var v := Vector2(-14.0 + 9.0 * k, -26.0 - 7.0 * ((k * 3) % 4))
		var q: Vector2 = clavado + Vector2(7, 2) + v * d + Vector2(0, 70.0 * d * d)
		if d < 0.75:
			_delante.draw_rect(Rect2(q.round(), Vector2(1 + k % 2, 1)), Color(0.93, 0.84, 0.65))


func _dibujar_mostrador(t: float) -> void:
	# el golpe sacude la mesa dos pixeles
	var g: float = t - GOLPE
	var tiembla := Vector2.ZERO
	if g >= 0.0 and g < 0.16:
		tiembla = Vector2(0, [2, -1, 1, 0][int(g / 0.04)])
	_detras.draw_set_transform(tiembla)
	var m: Texture2D = _tex["mostrador"]
	var esq: Vector2 = -(m.get_size() * 0.5).floor()
	for k in [-1, 0, 1]:
		_detras.draw_texture(m, esq + Vector2(m.get_width() * k, 0))
	_con_sombra("vela", Vector2(-128, -52), 3)
	_dibujar_llama(Vector2(-109, -32))
	_con_sombra("tintero", Vector2(88, -44), 3)
	_con_sombra("pluma", Vector2(122, -40), 2)
	# el papel entra desde abajo y frena
	var u: float = clampf(t / PAPEL_LLEGA, 0.0, 1.0)
	var papel: Vector2 = (PAPEL + Vector2(0, 170.0 * (1.0 - u) * (1.0 - u))).round()
	_con_sombra("papel_grande", papel, 2)
	_escribir(papel)
	if g >= 0.0:
		_detras.draw_texture(_tex["marca"], papel + (MARCA - PAPEL))
	# la mano: baja de golpe, se queda un momento y se va
	var alto: float = 0.0
	if t < GOLPE:
		alto = 1.0 - clampf((t - GOLPE + 0.42) / 0.42, 0.0, 1.0)
		alto = 1.0 - (1.0 - alto) * (1.0 - alto)
	elif t > SUBE:
		alto = clampf((t - SUBE) / 0.4, 0.0, 1.0)
		alto = alto * alto
	if alto < 1.0:
		var p: Vector2 = (MARCA + Vector2(19, 19) - SELLO_CENTRO + Vector2(0, -205.0 * alto)).round()
		_con_sombra("sello", p, 2 + int(26.0 * alto))
	_detras.draw_set_transform(Vector2.ZERO)


func _con_sombra(n: String, p: Vector2, lejos: int) -> void:
	_detras.draw_texture(_tex[n], p + Vector2(lejos, lejos), Color(0, 0, 0, 0.38))
	_detras.draw_texture(_tex[n], p)


func _escribir(papel: Vector2) -> void:
	var f: Font = _aviso.get_theme_font(&"font")
	var y := 29.0
	for txt in ["EXPEDICIÓN", _piso, _tiempo]:
		_detras.draw_string(f, papel + Vector2(10, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 86, 16, Color(0.33, 0.20, 0.14))
		y += 13.0


# La vela vista desde arriba: un corro de luz a saltos y la llama que baila en el sitio.
func _dibujar_llama(c: Vector2) -> void:
	var k: int = int(_t * 9.0)
	var baila := Vector2([0, 1, 0, -1, 0][k % 5], [0, 0, -1, 0, 1][(k * 3) % 5])
	for r in [58 + k % 2 * 2, 40, 25]:
		_detras.draw_circle(c, r, Color(1.0, 0.72, 0.32, 0.06))
	_detras.draw_circle(c + baila, 5, Color(1.0, 0.62, 0.2))
	_detras.draw_circle(c + baila, 3, Color(1.0, 0.88, 0.45))
	_detras.draw_rect(Rect2(c + baila - Vector2.ONE, Vector2(2, 2)), Color(1, 1, 0.88))

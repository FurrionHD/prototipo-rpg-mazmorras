# ============================================================
#  anim_entrar.gd  (sin class_name: por preload)  --  METERSE POR UNA ESCALERA: tu grupo se va por ella mientras se monta lo
#  siguiente (17/12, el jefe: "asi se solucionan las pantallas de carga negras"). Vale para las de la cueva (a otro piso o
#  al pueblo) y para la caracol de la plaza (entrar en la mazmorra).
#  El sitio que dejas se desmonta en el acto, asi que el escenario es una FOTO de lo que se estaba viendo, sin los tuyos, y
#  encima andan ellos: desde donde este cada uno y, si ibais en fila, en fila por donde pisa el primero. Acaba en negro; el
#  otro lado lo abre actors/player/salir_escalera.gd.
#  Solo van LOS TUYOS: al compañero se le ve quieto en la foto.
#  La pone y la quita Cargando. Si no hay ninguna escalera cerca (piedra de retorno, panel) no sale.
# ============================================================
extends Control

const _Caracol := preload("res://scripts/ui/viaje/caracol_plaza.gd")
const CERCA := 170.0       # mas lejos que esto de la boca, no te has ido por ella
const HONDO := 46.0        # como salir_escalera.gd: hasta donde se meten
const RECTO := 10.0        # delante de la boca; desde aqui entran rectos
const PASO := 105.0        # px de mundo por segundo
const PASO_PLAZA := 130.0
const PRISA := 190.0      # como mucho, si desde donde estais hay que rodear
const ANDANDO := 1.1       # segundos que se quiere tardar, como mucho, hasta la boca
const CADA := 0.3          # entre uno y el siguiente al cruzar la boca
const HASTA := 0.85        # hasta donde bajan por la caracol antes de perderse en lo negro
const FUNDE := 0.28
const Z_BORDE := 900       # el pretil: por delante de los que ya bajan y por detras de los demas

signal ido

var _t: float = 0.0
var _plaza: bool = false
var _pozo: Vector2
var _boca: Vector2
var _normal: Vector2
var _subiendo: bool = false
var _paso: float = PASO
var _mundo: Node2D
var _negro: ColorRect
var _quienes: Array = []   # {mu, ruta, uno, largo, sale}: uno = px hasta cruzar la boca, largo = hasta perderse
var _acaba: float = 0.0    # cuando ha entrado el ultimo
var _sale: float = -1.0
var _listo: bool = false
var _sonado: bool = false


static func poner(padre: Control) -> Control:
	var arbol: SceneTree = padre.get_tree()
	var jugador := arbol.get_first_node_in_group("player") as Node2D
	if jugador == null:
		return null
	var a: Control = load("res://scripts/ui/viaje/anim_entrar.gd").new()
	if not a._en_la_cueva(arbol, jugador) and not a._en_la_plaza(arbol, jugador):
		a.free()
		return null
	a._montar(padre, jugador)
	return a


func _en_la_cueva(arbol: SceneTree, jugador: Node2D) -> bool:
	var piso: Node = arbol.get_first_node_in_group("dungeon_floor")
	if piso == null or piso.get("actores") == null:
		return false
	var act = piso.actores
	var lejos: float = CERCA
	for p in [act._pared_boca, act._pared_bajada, act._pared_salida]:
		if not p.is_empty() and jugador.global_position.distance_to(p["boca"]) < lejos:
			lejos = jugador.global_position.distance_to(p["boca"])
			_boca = p["boca"]
			_normal = Vector2(p["normal"]).normalized()
			_subiendo = not is_same(p, act._pared_bajada)
	return lejos < CERCA


func _en_la_plaza(arbol: SceneTree, jugador: Node2D) -> bool:
	_pozo = _Caracol.centro_px()
	_plaza = arbol.get_first_node_in_group("luz_pueblo") != null and jugador.global_position.distance_to(_pozo) < CERCA
	_paso = PASO_PLAZA
	return _plaza


func _montar(padre: Control, jugador: Node2D) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var cuerpos: Array = [jugador]
	var sequito: Node = jugador.get("_sequito") as Node
	if sequito != null:
		cuerpos.append_array(sequito.get("_cuerpos"))
	var dobles: Array = []
	for c in cuerpos:
		var mu = c.get("_muneco")
		if mu != null and mu.hay_dibujo() and mu.is_visible_in_tree():
			dobles.append([mu, Game.grupo.lider() if c == jugador else c.pj])
	var vp: Viewport = jugador.get_viewport()
	var fotos: Array = preload("res://scripts/ui/viaje/foto_escena.gd").hacer(vp, dobles.map(func(d: Array) -> Node: return d[0]))
	_lamina(fotos[0])
	_mundo = Node2D.new()
	_mundo.transform = vp.get_canvas_transform()
	add_child(_mundo)
	if _plaza:
		var borde := Sprite2D.new()
		borde.texture = _Caracol.borde()
		borde.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		borde.centered = false
		borde.position = _pozo - _Caracol.CENTRO
		borde.z_index = Z_BORDE
		_mundo.add_child(borde)
	for encima in fotos.slice(1):
		add_child(encima)
		encima.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		encima.z_index = 2900
	_negro = ColorRect.new()
	_negro.color = Color(0, 0, 0, 0)
	_negro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_negro.z_index = 3000   # por encima de los muñecos
	add_child(_negro)
	padre.add_child(self)
	_ponerlos_en_fila(dobles)
	_poner()


func _lamina(tex: Texture2D) -> void:
	var v := TextureRect.new()
	v.texture = tex
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)


# Andando se va en FILA, y en fila entran: cada uno pasa por donde estaban los de delante. Solo si el primero no es el mas
# cercano a la boca (acabais de llegar, en formacion) va cada uno por su cuenta, el mas cercano antes.
func _ponerlos_en_fila(dobles: Array) -> void:
	var lejos := func(d: Array) -> float: return _largo([d[0].global_position] + _hasta_la_boca(d[0].global_position))
	var fila: bool = dobles.size() > 1
	for i in range(1, dobles.size()):
		fila = fila and lejos.call(dobles[i]) > lejos.call(dobles[i - 1]) and dobles[i][0].global_position.distance_to(dobles[i - 1][0].global_position) < 60.0
	if not fila:
		dobles.sort_custom(func(x: Array, y: Array) -> bool: return lejos.call(x) < lejos.call(y))
	_paso = clampf(lejos.call(dobles[0]) / ANDANDO, _paso, PRISA)
	var cruza: float = -CADA
	for i in dobles.size():
		var mu: MunecoJugador = dobles[i][0]
		var ruta: Array = [mu.global_position]
		if fila:
			for j in range(i - 1, -1, -1):
				ruta.append(dobles[j][0].global_position)
		ruta.append_array(_hasta_la_boca(ruta[-1]))
		var q: Dictionary = {"mu": _doble(mu, dobles[i][1]), "uno": _largo(ruta)}
		ruta.append_array(_por_dentro())
		q["ruta"] = ruta
		q["largo"] = _largo(ruta)
		cruza = maxf(q["uno"] / _paso, cruza + CADA)
		q["sale"] = cruza - q["uno"] / _paso
		_quienes.append(q)
		_acaba = cruza + (q["largo"] - q["uno"]) / _paso * (0.7 if _plaza else 1.0)


# La ruta va por la posicion del CUERPO; en la caracol todo se mide por los pies.
func _hasta_la_boca(desde: Vector2) -> Array:
	if not _plaza:
		return [_boca + _normal * RECTO]
	var pies := Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	return _Caracol.rodeo(desde + pies, _pozo).map(func(p: Vector2) -> Vector2: return p - pies)


func _por_dentro() -> Array:
	if not _plaza:
		return [_boca - _normal * HONDO]
	var out: Array = []
	for k in 35:
		out.append(_pozo + _Caracol.pisada(HASTA * k / 34.0) - Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	return out


static func _largo(r: Array) -> float:
	var n := 0.0
	for i in range(1, r.size()):
		n += r[i - 1].distance_to(r[i])
	return n


func _doble(real: MunecoJugador, pj: PersonajeData) -> MunecoJugador:
	var mu := MunecoJugador.new()
	_mundo.add_child(mu)
	mu.montar(pj)
	mu.z_as_relative = true
	for h in mu.get_children():
		if h is SombraSuelo:
			h.z_as_relative = true
			h.z_index = 0
	mu.tenir(pj.color, 0.0)
	mu.poner_cara(pj.textura())
	mu.scale = real.global_scale
	return mu


func terminar() -> void:
	_listo = true
	if _sale < 0.0 or _t < _sale + FUNDE:
		await ido


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	if not _sonado and _t >= _quienes[0]["sale"] + _quienes[0]["uno"] / _paso - 0.1:
		_sonado = true
		Sonido.menus.pedir("encargo_escalera")
	if _listo and _sale < 0.0 and _t >= _acaba - 0.1:
		_sale = _t
	if _sale >= 0.0 and _t >= _sale + FUNDE:
		_sale = _t - FUNDE
		ido.emit()
	_poner()


func _poner() -> void:
	for k in _quienes.size():
		var q: Dictionary = _quienes[k]
		var mu: MunecoJugador = q["mu"]
		var anda: float = maxf(_t - q["sale"], 0.0) * _paso
		var dentro: float = anda - q["uno"]
		var r: Array = q["ruta"]
		var i: int = 1
		var queda: float = anda
		while i < r.size() - 1 and queda > r[i - 1].distance_to(r[i]):
			queda -= r[i - 1].distance_to(r[i])
			i += 1
		mu.position = r[i - 1].move_toward(r[i], queda)
		mu.visible = anda < q["largo"]
		var luz: float = _luz(dentro, q["largo"] - q["uno"])
		mu.modulate = Color(luz, luz, luz)
		mu.animar(("walk_%d" if _t >= q["sale"] else "idle_%d") % SpriteLienzo.dir8(r[i] - r[i - 1]))
		# fuera, el de mas abajo en la pantalla va delante; bajando por la caracol, tras el pretil y el mas hondo detras
		var bajando: bool = _plaza and dentro > 55.0
		mu.z_index = Z_BORDE - 50 * (_quienes.size() - k) - 50
		if not bajando:
			mu.z_index = Z_BORDE + 50 + 50 * _quienes.reduce(func(n: int, o: Dictionary) -> int:
				return n + (1 if o["mu"].position.y < mu.position.y else 0), 0)
		for h in mu.get_children():
			if h is SombraSuelo:
				h.visible = dentro <= 0.0
	_negro.color.a = 0.0 if _sale < 0.0 else ceilf(clampf((_t - _sale) / FUNDE, 0.0, 1.0) * 6.0) / 6.0


# Se pierden en la sombra a saltos, nunca transparentes (se les veria por dentro).
func _luz(dentro: float, total: float) -> float:
	var u: float = clampf(dentro / total, 0.0, 1.0)
	if _plaza:
		return _Caracol.luz(maxf(0.0, u - 0.2)) * ceilf(clampf((1.0 - u) / 0.2, 0.0, 1.0) * 4.0) / 4.0
	var desde: float = 0.55 if _subiendo else 0.18   # subiendo, mas tarde: arriba hay luz
	return ceilf((1.0 - clampf((u - desde) / (0.93 - desde), 0.0, 1.0)) * 6.0) / 6.0

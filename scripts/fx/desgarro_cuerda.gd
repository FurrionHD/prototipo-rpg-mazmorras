# ============================================================
#  desgarro_cuerda.gd -- (29/12) EL DESGARRO DE LOS PERSONAJES NUEVOS EN LA PELEA: el hacha sale volando de su mano hasta
#  el alcance (149; 190 con Tiron largo), se clava, y vuelve tirada por la cuerda, arrastrada casi por el suelo. Lo mismo
#  que los GIF (tools/sprites_sdf/personaje_hacha_lanza.py), con sus tiempos (personaje_hacha_hab.VUELO).
#  El hacha es la del horno ('vuelo_<d>' en la capa del arma: la misma forma y el mismo tinte que la de la mano). Va al
#  compas del gesto del muñeco (su fotograma), asi que en todas las pantallas sale a la vez que el. La cuerda, de la mano
#  al pomo: floja mientras espera clavada, tensa al tirar. Lo lanza efectos_sdf.gd (el gesto ya viaja a todos).
# ============================================================
extends Node2D

# (la suelta, llega, empieza a tirar, la recoge, lo que ha vuelto en cada momento del tiron)
const VUELO := {
	"desgarro": [8.0, 11.0, 12.5, 20.5, [[12.5, 0.0], [15.0, 0.45], [16.5, 0.5], [19.0, 0.93], [20.5, 1.0]]],
	"desgarro_largo": [8.0, 11.5, 13.0, 24.0, [[13.0, 0.0], [15.5, 0.3], [17.0, 0.33], [19.0, 0.62], [20.5, 0.66], [22.5, 0.94], [24.0, 1.0]]],
}
const ALCANCE := {"desgarro": 149.0, "desgarro_largo": 190.0}
const ALTO := 2.6 / 7.05        # a la altura de un cuerpo: la de la mano (MANO z 7.05) por esta parte
const DETRAS := [3, 4, 5]       # de espaldas: lo que va delante de el queda detras del dibujo
const CUERDA := Color8(115, 92, 56)
const CUERDA_LUZ := Color8(170, 142, 94)

var _m: MunecoJugador
var _cuerpo: Node2D
var _gesto := ""
var _d := 0
var _dir := Vector2.DOWN
var _hacha: Sprite2D
var _q := Vector2.ZERO           # el centro del hacha en su foto
var _f := 0.0                    # el fotograma del gesto, con decimales
var _marco := -1
var _dentro := 0.0               # lo que lleva en este fotograma
var _fps := 15.0
var _alto := 0.0
var _visto := false
var _mano := Vector2.ZERO
var _p := Vector2.ZERO
var _tensa := true


static func poner(sitio: Node2D, cuerpo: Node2D, gesto: String, d: int, dir: Vector2) -> Node2D:
	var m = cuerpo if cuerpo is MunecoJugador else (cuerpo.get("_muneco") if cuerpo != null else null)
	if not (m is MunecoJugador) or not VUELO.has(gesto):
		return null
	var n: Node2D = new()
	n._m = m
	n._cuerpo = cuerpo
	n._gesto = gesto
	n._d = d
	n._dir = dir
	sitio.add_child(n)
	return n


func duracion() -> float:
	return (float(VUELO[_gesto][3]) + 1.0) / _fps


func _ready() -> void:
	z_as_relative = false
	z_index = _cuerpo.z_index + (-1 if _d in DETRAS else 1)
	for c in _m._capas:
		if String(c["clave"]).contains("/arma_t") and c["nodo"] is AnimatedSprite2D:
			var capa: AnimatedSprite2D = c["nodo"]
			var nombre := "vuelo_%d" % _d
			if not SpriteLienzo.asegurar_anim(capa.sprite_frames, nombre):
				break
			var tex: Texture2D = capa.sprite_frames.get_frame_texture(nombre, 0)
			_hacha = Sprite2D.new()
			_hacha.texture = tex
			_hacha.material = capa.material
			_hacha.centered = capa.centered
			_hacha.offset = capa.offset
			_hacha.visible = false
			add_child(_hacha)
			var q: Vector2 = tex.get_size() * 0.5
			if tex is AtlasTexture:
				q = (tex as AtlasTexture).margin.position + (tex as AtlasTexture).region.size * 0.5
			_q = q - (tex.get_size() * 0.5 if capa.centered else Vector2.ZERO) + capa.offset
			_hacha.scale = capa.global_transform.get_scale() / global_transform.get_scale()
			break
	var sf: SpriteFrames = _m._capas[0]["nodo"].sprite_frames if not _m._capas.is_empty() else null
	var anim := "%s_%d" % [_gesto, _d]
	if sf != null and SpriteLienzo.asegurar_anim(sf, anim):
		_fps = sf.get_animation_speed(anim)


func _process(delta: float) -> void:
	if not is_instance_valid(_m) or not is_instance_valid(_cuerpo):
		queue_free()
		return
	var anim: String = _m.anim_actual()
	if not anim.begins_with(_gesto + "_") or anim.trim_prefix(_gesto + "_").contains("_"):
		if _visto:
			queue_free()
		return
	var marco: int = _m._marco_actual()
	if marco != _marco:
		_marco = marco
		_dentro = 0.0
	else:
		_dentro = minf(_dentro + delta * _fps * maxf(BarridoAire.ritmo, 0.05), 0.99)
	_f = float(marco) + _dentro
	_visto = true
	_colocar()
	queue_redraw()


func _colocar() -> void:
	var v: Array = VUELO[_gesto]
	var s0: float = v[0]
	var s1: float = v[1]
	var s2: float = v[2]
	var s3: float = v[3]
	var vuela: bool = _f > s0 and _f < s3
	if _hacha != null:
		_hacha.visible = vuela
	if not vuela:
		return
	var pm: Vector2 = JugadorSprites.CapasSdf.punto_mano(_m, false)
	if pm == Vector2.INF:
		return
	_mano = to_local(_cuerpo.to_global(pm))
	var pies: Vector2 = to_local(_cuerpo.global_position + Vector2(0, PoseJugador.PIES_BAJO_NODO))
	if _alto <= 0.0:
		_alto = maxf(4.0, (pies.y - _mano.y) * ALTO)
	var lejos: Vector2 = pies + _dir * float(ALCANCE[_gesto]) - Vector2(0, _alto)
	if _f <= s1:   # vuela: rapida al salir, frena al llegar, con un poco de parabola
		var u: float = 1.0 - pow(1.0 - (_f - s0) / (s1 - s0), 2.0)
		_p = _mano.lerp(lejos, u) - Vector2(0, _alto * 1.15 * sin(PI * u))
		_tensa = true
	elif _f <= s2:   # clavada en lo que ha pillado
		_p = lejos + Vector2(0.6 * sin(_f * 3.1), 0)
		_tensa = false
	else:   # el tiron: arrastrada, casi por el suelo
		var u2: float = SpriteLienzo.tramos(_f, v[4])
		var suelo: Vector2 = pies + _dir * float(ALCANCE[_gesto]) * (1.0 - u2)
		_p = suelo - Vector2(0, _alto * (1.0 - u2) + (pies.y - _mano.y) * u2 * u2 * u2)
		_tensa = true
	if _hacha != null:
		_hacha.position = (_p - _q * _hacha.scale).round()


func _draw() -> void:
	if _hacha == null or not _hacha.visible:
		return
	var a: Vector2 = (_mano - _p)
	var mitad: float = 0.5 * maxf(_hacha.texture.get_size().x, 1.0)
	if _hacha.texture is AtlasTexture:
		var r: Vector2 = (_hacha.texture as AtlasTexture).region.size
		mitad = 0.5 * maxf(r.x, r.y)
	var pomo: Vector2 = _p + a.normalized() * mitad * _hacha.scale.x * 0.8 if a.length() > 1.0 else _p
	var floja: float = 0.0 if _tensa else 1.0
	var pts := PackedVector2Array()
	var luz := PackedVector2Array()
	for k in 21:
		var t: float = float(k) / 20.0
		var w: Vector2 = _mano.lerp(pomo, t)
		w.y += (1.5 + 9.0 * floja) * sin(PI * t) * _hacha.scale.y
		w = w.round()
		pts.append(w)
		luz.append(w - Vector2(0, 1))
	draw_polyline(pts, CUERDA, 2.0 * _hacha.scale.y)
	draw_polyline(luz, CUERDA_LUZ, 1.0 * _hacha.scale.y)

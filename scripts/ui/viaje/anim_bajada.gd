# ============================================================
#  anim_bajada.gd  (sin class_name: por preload)  --  ENTRAR EN LA MAZMORRA: tu grupo baja por la escalera de la plaza
#  mientras se monta el piso (17/12, el jefe: "asi se solucionan las pantallas de carga negras").
#  Es el ultimo plano de anim_expedicion.gd, con tres diferencias:
#    - la HORA es la del pueblo (CicloDia), no siempre de noche: color del cielo y antorchas encendidas o no;
#    - van solo LOS TUYOS (Game.party), no los del compañero;
#    - dura lo que la carga: al estar el piso (terminar()) se va en cuanto el primero ha bajado; si tarda, espera.
#  La pone y la quita Cargando. No se salta: el piso no esta hasta que esta.
# ============================================================
extends "res://scripts/ui/encargos/anim_expedicion.gd"

const RITMO := 1.3          # algo mas vivos que en la expedicion: aqui estas esperando para jugar
const FUNDE := 0.28
const AZUL := Color(12.0 / 255.0, 14.0 / 255.0, 38.0 / 255.0, 205.0 / 255.0)   # la noche de arte_expedicion.noche(), sin antorchas

signal ido

var _cielo: Node2D
var _sale: float = -1.0     # cuando empieza a irse a negro (-1 = aun no)
var _listo: bool = false


static func poner(padre: Control, gente: Array) -> Control:
	if gente.is_empty() or padre == null:
		return null
	var a: Control = load("res://scripts/ui/viaje/anim_bajada.gd").new()
	a._t = T_NOCHE
	a._montar(padre, gente, "")
	return a


func _montar(padre: Control, gente: Array, aviso: String) -> void:
	super(padre, gente, aviso)
	_cielo = _capa(_dibujar_cielo, Z_ENCIMA - 1)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_cielo.material = m
	_poner()


# El piso ya esta: vuelve cuando la pantalla se ha ido a negro.
func terminar() -> void:
	_listo = true
	if _sale < 0.0 or _t < _sale + FUNDE:
		await ido


func _process(delta: float) -> void:
	_t += minf(delta, 0.05) * RITMO
	if _listo and _sale < 0.0 and _t >= T_NOCHE - ADELANTE + VAN + BAJAN * 0.85:
		_sale = _t
	if _sale >= 0.0 and _t >= _sale + FUNDE:
		_sale = _t - FUNDE   # se queda en negro hasta que Cargando la quite
		ido.emit()
	_sonar()
	_poner()


func _input(_ev: InputEvent) -> void:
	pass


func _sonar() -> void:
	_al_llegar(T_NOCHE + VAN * 0.6, "encargo_escalera")


func _poner() -> void:
	super()
	_aviso.visible = false
	var k: float = CicloDia.luces()
	for l in _llamas:
		l.visible = k > 0.0
		l.modulate.a = k * (1.0 - _negro())
	if _cielo != null:
		_cielo.queue_redraw()


func _negro() -> float:
	var n: float = 1.0 - (_t - T_NOCHE) / (CORTE * 1.6)
	if _sale >= 0.0:
		n = maxf(n, (_t - _sale) / FUNDE)
	return ceilf(clampf(n, 0.0, 1.0) * 6.0) / 6.0


# El color de la hora multiplicando (el naranja del atardecer, el rosa del amanecer); lo oscuro de la noche va aparte.
func _dibujar_cielo() -> void:
	_cielo.draw_rect(Rect2(-600, -400, 1200, 800), CicloDia.tinte().lerp(Color.WHITE, CicloDia.noche()))


func _dibujar_delante() -> void:
	var noche: float = CicloDia.noche()
	var luces: float = CicloDia.luces()
	if noche > 0.0:
		var t: Texture2D = _tex["noche"]
		_delante.draw_texture(t, -(t.get_size() * 0.5).floor(), Color(1, 1, 1, noche * luces))
		_delante.draw_rect(Rect2(-600, -400, 1200, 800), Color(AZUL, AZUL.a * noche * (1.0 - luces)))
	if _negro() > 0.0:
		_delante.draw_rect(Rect2(-600, -400, 1200, 800), Color(0, 0, 0, _negro()))


func momentos() -> Array:
	return [T_NOCHE + 0.5, T_NOCHE + 1.2, T_NOCHE + 2.2]

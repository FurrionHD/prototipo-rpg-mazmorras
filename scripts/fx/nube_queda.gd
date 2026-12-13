# ============================================================
# LA NUBE DE LA SUPERCELULA (13/12, arbol de la Tormenta): se queda en el cielo entre descarga y descarga, gira despacio con
# algun relampago y cuatro gotas, y se mueve sola. En cada pantalla la monta charcos_vista con la zona que llega por la red
# (estilo 28); mover_a() cuando la zona cambia de sitio, secar() cuando se quita.
#
# ES EL MISMO DIBUJO que la nube de la Tormenta (magia_mayor/tormenta.gd, Modo.NUBE_QUEDA): mientras la Tormenta esta
# descargando ahi, esta se esconde; cuando acaba, coge su sitio, con el mismo giro, y no se nota el cambio.
# ============================================================
extends Node

const _TMayor = preload("res://scripts/fx/magia_mayor.gd")
const T_MUEVE := 0.75
const T_FUNDE := 0.45
const ESPERA_TOPE := 9.0   # si no se ve ninguna tormenta en este rato (te has vuelto a conectar), sale sin mas

const T_REPOSO := 0.45     # lo que tarda en volver desde que nadie hace nada

var queda: float = 1.0
# (el jefe: "mientras actuas que no se vea, y que se active de nuevo solo cuando no estes haciendo ninguna accion") Lo dice
# charcos_vista: true = alguien esta haciendo algo. La nube y su lluvia se esconden; en el suelo queda la marca de su circulo.
var ocupado: Callable = Callable()
var _reposo: float = 0.0
var _vela: float = 1.0
var _mm = null
var _desde: Vector2
var _hasta: Vector2
var _mueve_t: float = 1.0
var _esperando: float = 0.0
var _salida: bool = false      # ya se ha visto
var _seca_t: float = -1.0
var _alfa: float = 0.0


static func crear(arena: Node, f, semilla: int) -> Node:
	if arena == null or f == null:
		return null
	var n = load("res://scripts/fx/nube_queda.gd").new()
	n.process_mode = Node.PROCESS_MODE_ALWAYS
	n._desde = f.centro
	n._hasta = f.centro
	arena.add_child(n)
	n._mm = _TMayor.area(arena, f, _TMayor.Modo.NUBE_QUEDA, semilla, 0.0)
	if n._mm != null:
		n._mm.visible = false
	return n


func mover_a(f) -> void:
	if (f.centro as Vector2).distance_to(_hasta) < 1.0:
		return
	_desde = _mm._c if is_instance_valid(_mm) else _hasta
	_hasta = f.centro
	_mueve_t = 0.0


func secar() -> void:
	if _seca_t < 0.0:
		_seca_t = 0.0


# La Tormenta que esta cayendo aqui, o null.
func _encima():
	var t = _TMayor._tormenta_nodo
	if t == null or not is_instance_valid(t) or t._t < 0.0:
		return null
	return t if (t._c as Vector2).distance_to(_hasta) < 6.0 else null


func _process(delta: float) -> void:
	if not is_instance_valid(_mm):
		queue_free()
		return
	var d: float = delta * maxf(BarridoAire.ritmo, 0.05)
	if _mueve_t < 1.0:
		_mueve_t = minf(1.0, _mueve_t + d / T_MUEVE)
		_mm._c = _desde.lerp(_hasta, smoothstep(0.0, 1.0, _mueve_t))
	var t = _encima()
	var tapada: bool = t != null and t.tormenta.esta_hecha()
	if t != null and not tapada and not _salida and t.tormenta.se_va() > 0.0:
		_salida = true   # la primera vez: acaba de caer y se queda en su sitio
		_alfa = 1.0
	if t != null and t.tormenta.se_va() > 0.0:
		_mm.tormenta.giro0 = t.tormenta.giro() - _mm._t * 1.3
		t.visible = false   # la de la descarga se va: sigue esta, en el mismo punto del giro
		tapada = false
	elif tapada and _salida:
		t.tormenta.giro0 = _mm.tormenta.giro() - t._t * 1.3 if not t.has_meta(&"giro_puesto") else t.tormenta.giro0
		t.set_meta(&"giro_puesto", true)
	if not _salida:
		_esperando += delta
		if _esperando > ESPERA_TOPE and t == null:
			_salida = true
	if _seca_t >= 0.0:
		_seca_t += d
		if tapada or not _salida or _seca_t >= T_FUNDE:
			_mm.queue_free()
			queue_free()
			return
	_alfa = move_toward(_alfa, 1.0 if _salida else 0.0, d / 0.5)
	_mm.visible = _salida and not tapada
	_reposo = 0.0 if ocupado.is_valid() and bool(ocupado.call()) else _reposo + delta
	_vela = move_toward(_vela, 1.0 if _reposo >= T_REPOSO else 0.0, delta / (0.35 if _reposo >= T_REPOSO else 0.14))
	_mm.tormenta.vela = _vela
	_mm.tormenta.fundido = _alfa * (1.0 - clampf(_seca_t / T_FUNDE, 0.0, 1.0) if _seca_t >= 0.0 else 1.0)

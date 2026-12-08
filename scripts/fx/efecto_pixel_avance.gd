# ============================================================
#  EL RASTRO QUE SIGUE AL CUERPO (08/12, el jefe con la Embestida rodante del escarabajo: "sale primero la marca completa
#  y luego ya sale el bicho rodando detras... no sale detras dejando rastro").
#  Un EfectoPixel de trazo (los marcos hasta su _corte dibujan la raya) no va con su reloj sino con lo que ha avanzado
#  'cuerpo' de 'desde' a 'hasta': el marco del trazo es esa fraccion. Asi el rastro nunca adelanta al bicho, vaya como
#  vaya (en el espejo su cuerpo llega por red, unas decimas tarde). Al llegar (o si el cuerpo se va) suelta y el efecto
#  sigue solo con lo suyo (secarse, a _fps2). Lo engancha turno_mapa.deslices._on_suelo_lanzado.
# ============================================================
extends RefCounted

const LLEGA := 0.97   # de aqui en adelante ya ha llegado: el trazo se acaba y se seca solo
const ARRANCA := 0.03  # hasta que no se mueve esto, el rastro no se ve (su primer marco ya asoma delante de la bola)
# LA PUNTA DEL RASTRO VA BAJO EL CENTRO de la bola, no en su morro (08/12, el jefe: "aun va un poco por delante de la
# bola"): el trazo arranca en el frente de su cuerpo, asi que va estos px por detras de lo recorrido.
const DETRAS_PX := 16.0
const QUIETO := -2.0   # lo que devuelve t_de mientras el cuerpo no ha arrancado

var cuerpo: Node2D
var desde: Vector2
var hasta: Vector2


func _init(c: Node2D, d: Vector2, h: Vector2) -> void:
	cuerpo = c
	desde = d
	hasta = h


# El tiempo que le toca al efecto 'e' segun lo que ha avanzado el cuerpo, QUIETO si aun no ha arrancado, o -1 si ya no lo
# sigue (ha llegado o no esta).
func t_de(e: EfectoPixel) -> float:
	var largo: float = desde.distance_to(hasta)
	if not is_instance_valid(cuerpo) or largo < 1.0 or e._fps <= 0.0 or e._corte <= 0:
		return -1.0
	var recorrido: float = (cuerpo.global_position - desde).dot((hasta - desde) / largo)
	if recorrido / largo >= LLEGA:
		return -1.0
	if recorrido / largo < ARRANCA:
		return QUIETO
	var frac: float = clampf((recorrido - DETRAS_PX) / largo, 0.0, 1.0)
	return e.retardo + frac * float(e._corte) / e._fps

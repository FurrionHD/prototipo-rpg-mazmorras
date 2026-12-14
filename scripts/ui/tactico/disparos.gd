# ============================================================
# EL DISPARO: la linea, la pared y a quien le da
# (tema de combat_tactico.gd: combat.turno_mapa.disparos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const CombatBasico = preload("res://scripts/ui/combat_basico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------
#  EL DISPARO (arco y ballesta, 02/10)
# ------------------------------------------------------------
# A QUEMARROPA (hueco hasta lo que llega una daga) el disparo pega menos: o te separas o lo pagas.
const QUEMARROPA_HUECO := 15.0
const QUEMARROPA_MULT := 0.6
# La BALLESTA atraviesa: el de detras del primero se lleva esto (decidido 02/10: 2 cuerpos, 100% y 60%).
const PERFORA_SEGUNDO := 0.6
# Cada cuanto se mira la linea (px). Por debajo del grosor de cualquier roca del mapa.
const PASO_LINEA := 3.0

# LA LINEA DEL DISPARO, DOS VECES, y las dos hacen falta:
#   - POR EL AIRE: del pecho de quien tira (el centro de su cuerpo) al cuerpo de quien recibe. Es la que toca los
#     dibujos (la hitbox es el cuerpo tal como se ve).
#   - POR EL SUELO: de pies a pies. Es la que choca con las paredes y la que pilla a un bicho bajito que se cruza:
#     con una rata pegada a ti, la del aire le pasaba por encima del dibujo.
func _linea_aire(a: Combatant, b: Combatant) -> Array:
	return [_tm.bulto_de(a).get_center(), _tm.bulto_de(b).get_center()]

func _linea_suelo(a: Combatant, b: Combatant) -> Array:
	return [_tm.pies_de(a), _tm.pies_de(b)]

# ¿La linea de 'a' a 'b' pasa sin tocar pared? Por el suelo, con el suelo pisable del piso (el mismo que para
# andar). Sin piso (pruebas sueltas), no hay paredes.
func linea_de_tiro_libre(a: Combatant, b: Combatant) -> bool:
	if _tm.cuerpo_de(a) == null or _tm.cuerpo_de(b) == null:
		return true
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso == null or not (piso.get("actores") != null):
		return true
	if not _tm.muros.ve(a, b):
		return false   # (14/12) los muros de la pelea
	var l: Array = _linea_suelo(a, b)
	var desde: Vector2 = l[0]
	var hasta: Vector2 = l[1]
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / PASO_LINEA))
	for k in range(1, pasos):
		if not piso.actores._pisable_px(desde.lerp(hasta, float(k) / float(pasos))):
			return false
	return true

# DONDE CAE UNA FLECHA QUE PASA DE LARGO: en el suelo, un poco por detras de 'b' en la linea de tiro.
const DETRAS_CAE := 18.0
func detras_de(a: Combatant, b: Combatant) -> Vector2:
	if _tm.cuerpo_de(a) == null or _tm.cuerpo_de(b) == null:
		return Vector2.INF
	var dir: Vector2 = (_tm.pies_de(b) - _tm.pies_de(a)).normalized()
	return _tm.pies_de(b) + dir * (_tm.radio_pisa(b) + DETRAS_CAE)

# ¿La linea por el aire toca este dibujo?
func _toca_aire(desde: Vector2, dir: Vector2, largo: float, r: Rect2) -> bool:
	var s: float = 0.0
	while s <= largo:
		if r.has_point(desde + dir * s):
			return true
		s += PASO_LINEA
	return false

# ¿La linea por el suelo pasa por encima de sus pies (a menos de lo que pisa)? Solo hacia delante.
func _toca_suelo(desde: Vector2, dir: Vector2, largo: float, e: Combatant) -> bool:
	var v: Vector2 = _tm.pies_de(e) - desde
	var s: float = v.dot(dir)
	if s < 0.0 or s > largo:
		return false
	return (v - dir * s).length() <= _tm.radio_pisa(e)

# Cuanto se puede ir por el suelo desde 'desde' hacia 'dir' antes de dar con pared (hasta 'largo').
func _largo_hasta_pared(desde: Vector2, dir: Vector2, largo: float) -> float:
	largo = _tm.muros.largo_hasta(desde, dir, largo)   # (14/12) la flecha se queda en el muro
	var piso: Node = PisoVivo.primero_de(_pantalla, &"dungeon_floor")
	if piso == null or not (piso.get("actores") != null):
		return largo
	var s: float = PASO_LINEA
	while s < largo:
		if not piso.actores._pisable_px(desde + dir * s):
			return maxf(s - PASO_LINEA, 0.0)
		s += PASO_LINEA
	return largo

# ¿'b' esta a su alcance pero una pared corta la linea? Para el aviso del boton.
func tapado_por_pared(a: Combatant, b: Combatant) -> bool:
	return a != null and b != null and a.a_distancia and _tm.hueco_entre(a, b) <= _tm.alcance_de(a) \
		and not linea_de_tiro_libre(a, b)

# A QUIEN LE DA el disparo de 'a' apuntando a 'obj': [{c, escala, nota}]. El primer enemigo que se cruza en la
# linea (puede no ser el elegido: si hay otro delante, se lo come el), y con la BALLESTA tambien el siguiente,
# al PERFORA_SEGUNDO. Los tuyos no tapan (sin fuego amigo). La linea sigue mas alla de 'obj' hasta el alcance,
# que es por donde sale el virote que atraviesa. Vacio = no hay cuerpos (quien llama pega a 'obj').
func blancos_del_disparo(a: Combatant, obj: Combatant) -> Array:
	var out: Array = []
	if _tm.cuerpo_de(a) == null or _tm.cuerpo_de(obj) == null:
		return out
	var aire: Array = _linea_aire(a, obj)
	var suelo: Array = _linea_suelo(a, obj)
	var dir_aire: Vector2 = (Vector2(aire[1]) - Vector2(aire[0])).normalized()
	var dir_suelo: Vector2 = (Vector2(suelo[1]) - Vector2(suelo[0])).normalized()
	if dir_aire == Vector2.ZERO or dir_suelo == Vector2.ZERO:
		return out
	# Mas alla del elegido, hasta el alcance: por ahi sale el virote que atraviesa.
	var largo: float = _tm.alcance_de(a) + _tm.radio_pisa(a) + _tm.bulto_de(obj).size.length()
	# Cada enemigo vivo que el disparo toca (por el aire su dibujo, o por el suelo sus pies), con su hueco.
	var tocados: Array = []
	for e in _pantalla._vivos():
		if not _pantalla._enemies.has(e) or _tm.cuerpo_de(e) == null:
			continue
		if _tm.hueco_entre(a, e) > largo:
			continue
		if _toca_aire(aire[0], dir_aire, largo, _tm.bulto_de(e)) or _toca_suelo(suelo[0], dir_suelo, largo, e):
			tocados.append([_tm.hueco_entre(a, e), e])
	# De cerca a lejos; a igual distancia, el orden de _enemies (el mismo en todas las maquinas).
	tocados.sort_custom(func(x, y): return x[0] < y[0] if x[0] != y[0] \
		else _pantalla._enemies.find(x[1]) < _pantalla._enemies.find(y[1]))
	# (23/11) ATRAVESAR (arbol del basico del arco): la flecha tambien sigue al de detras, con el % de la facultad.
	var atraviesa: float = a.fac("atravesar")
	var cuantos: int = 2 if a.perfora or atraviesa > 0.0 else 1
	for i in mini(cuantos, tocados.size()):
		var c: Combatant = tocados[i][1]
		var escala: float = 1.0 if i == 0 else (PERFORA_SEGUNDO if a.perfora else atraviesa)
		var nota: String = "" if i == 0 else "atravesado"
		if i > 0 and not a.perfora:
			CombatBasico._salta("atravesar")
		if _tm.hueco_entre(a, c) <= QUEMARROPA_HUECO:
			escala *= QUEMARROPA_MULT
			nota = "a quemarropa" if nota == "" else nota + ", a quemarropa"
		out.append({"c": c, "escala": escala, "nota": nota})
	return out


# De 'candidatos', los que 'a' alcanza desde donde esta.
func alcanzables(a: Combatant, candidatos: Array) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in candidatos:
		if _tm.llega(a, c):
			out.append(c)
	return out


# ¿Tiene a alguien a tiro? Es lo que decide si el boton de Atacar pega o te deja ESPERAR.
func llega_a_alguno(a: Combatant) -> bool:
	for e in _pantalla._vivos():
		if _tm.llega(a, e):
			return true
	return false

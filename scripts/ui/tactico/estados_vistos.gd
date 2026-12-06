# ============================================================
# LOS ESTADOS QUE SE VEN EN EL MAPA (06/12, el jefe: "comprueba que los estados entran siempre en el momento del
# impacto, en todos los ataques de personajes y enemigos"). El estado se pone al RESOLVER el golpe, pero el golpe se VE
# despues (la cola de CombatFX: su vida no baja hasta que aterriza). Los chips ya esperaban (CombatEfectos._refrescar_chips);
# lo que se pinta sobre el CUERPO en el mapa (la caida del Derribado, el volteo del aturdido, el aura de la Fortaleza,
# los agarres, la sangre...) leia c.has_status y salia ANTES del golpe.
# Regla, la misma de los chips: mientras a alguien le quede un golpe por ver, lo NUEVO no se ve (lo que ya se veia sigue
# y lo que se le quita se quita al momento); en cuanto aterriza, se ve todo lo que lleva.
# Las vistas del mapa preguntan aqui (tiene / aturdido) en vez de a c.has_status. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

var _pantalla
var _vistos: Dictionary = {}   # Combatant -> {id de estado: true} lo que se ve de el


func _init(pantalla) -> void:
	_pantalla = pantalla


# Cada fotograma (CombatTactico.tick), antes de que pinte nadie.
func tick() -> void:
	var todos: Array = []
	todos.append_array(_pantalla._aliados)
	todos.append_array(_pantalla._enemies)
	for c in todos:
		if c == null:
			continue
		var ahora: Dictionary = {}
		for e in (c as Combatant).statuses:
			ahora[int(e.id())] = true
		if not _por_ver(c):
			_vistos[c] = ahora
			continue
		var antes: Dictionary = _vistos.get(c, {})
		var quedan: Dictionary = {}
		for id in antes:
			if ahora.has(id):
				quedan[id] = true
		_vistos[c] = quedan
	for c in _vistos.keys():
		if not todos.has(c):
			_vistos.erase(c)


# ¿Le queda a 'c' un golpe POR VER? Un golpe de verdad que aun no ha aterrizado, si; un dibujo suelto (solo_dibujo: el
# gesto de un estado, un golpe al aire) solo mientras la cola esta en marcha: uno que entro fuera de una accion se quedaria
# esperando hasta la siguiente y escondiendo el estado todo ese rato. En el espejo, ademas, lo que aun no ha llegado.
func _por_ver(c: Combatant) -> bool:
	var b: Dictionary = _pantalla._bloque_de(c)
	var fx = _pantalla._fx
	if b.is_empty() or fx == null:
		return false
	for ev in fx._cola:
		if not is_same(ev["bv"], b):
			continue
		if bool(ev.get("solo_dibujo", false)):
			if fx.ocupada() and not bool(ev.get("fx_lanzado", false)):
				return true
		elif not bool(ev["lanzado"]):
			return true
	return _pantalla._espejo and _pantalla.espejo.impactos_red.impactos_en_espera()


# ¿SE VE que 'c' lleva el estado 'id'? (lo lleva y ya ha aterrizado el golpe que se lo puso)
func tiene(c: Combatant, id: int) -> bool:
	if c == null or not c.has_status(id):
		return false
	if not _por_ver(c):
		return true   # sin golpe en camino, lo que lleva se ve ya (tambien lo que se pone sin golpe)
	return (_vistos.get(c, {}) as Dictionary).has(id)


# ¿SE VE aturdido? (algun estado que quita el turno, ya visto)
func aturdido(c: Combatant) -> bool:
	if c == null:
		return false
	for e in c.statuses:
		if e.is_stun() and tiene(c, int(e.id())):
			return true
	return false


# ¿SE VE enraizado? (algun estado que enraiza, ya visto; en el espejo, si no hay estados, lo que diga su puerta)
func enraizado(c: Combatant) -> bool:
	if c == null or not c.enraizado():
		return false
	var alguno: bool = false
	for e in c.statuses:
		if bool(e.d.get("enraiza", false)):
			alguno = true
			if tiene(c, int(e.id())):
				return true
	return not alguno and not _por_ver(c)

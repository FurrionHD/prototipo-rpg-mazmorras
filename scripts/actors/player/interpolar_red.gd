# ============================================================
# A LOS DEMAS SE LES VE UN POCO EN EL PASADO (posicion como los competitivos, PASO 5, 07/12; memoria posicion-competitiva-plan).
# Se guardan las ultimas posiciones que llegan de otro jugador CON SU HORA y se le pinta RETRASO_MS en el pasado, entre las dos
# que rodean ese instante. Asi siempre hay a donde ir aunque un paquete llegue tarde o se pierda: se ve andar seguido, sin los
# tirones del lerp hacia el ultimo paquete. No adivina hacia delante: si no ha llegado nada nuevo, se queda en el ultimo.
# Lo usa remote_player.gd (solo en los juegos: en la sala el cuerpo va donde esta, que es lo que ven los bichos).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const RETRASO_MS := 100   # lo que se le pinta en el pasado (tiene que cubrir el hueco entre paquetes y su baile)
const MAX := 32           # puntos que se guardan (de sobra para 100 ms a 60 al segundo)

var _pts: Array = []      # [ms, Vector2], del mas viejo al mas nuevo


func meter(pos: Vector2, ms: int) -> void:
	if not _pts.is_empty() and ms <= int(_pts[_pts.size() - 1][0]):
		ms = int(_pts[_pts.size() - 1][0]) + 1   # (dos en el mismo milisegundo: el orden de llegada manda)
	_pts.append([ms, pos])
	while _pts.size() > MAX:
		_pts.pop_front()


func vaciar() -> void:
	_pts.clear()


func vacio() -> bool:
	return _pts.is_empty()


# Donde pintarlo AHORA ('ms' es el reloj de este juego). INF si aun no ha llegado nada.
func donde(ms: int) -> Vector2:
	if _pts.is_empty():
		return Vector2.INF
	var t: int = ms - RETRASO_MS
	if t <= int(_pts[0][0]):
		return _pts[0][1]
	var ultimo: Array = _pts[_pts.size() - 1]
	if t >= int(ultimo[0]):
		return ultimo[1]   # (no se adivina hacia delante)
	for i in range(_pts.size() - 1, 0, -1):
		var a: Array = _pts[i - 1]
		if int(a[0]) <= t:
			var b: Array = _pts[i]
			var f: float = float(t - int(a[0])) / float(maxi(1, int(b[0]) - int(a[0])))
			while i - 1 > 0:   # lo de antes de 'a' ya no hace falta
				_pts.pop_front()
				i -= 1
			return (a[1] as Vector2).lerp(b[1], f)
	return _pts[0][1]

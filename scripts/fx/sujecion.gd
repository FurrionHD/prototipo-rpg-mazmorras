# ============================================================
#  sujecion.gd -- LO PUESTO SE MUEVE CON EL CUERPO (13/12): lo usan el halo y las alas (escudo_luz.gd), los cuernos y las alas de sombra
#  (escudo_sombra.gd) y la corona y la capa del Vacio (vacio/heraldo.gd). Cada uno dibuja su pieza como si el cuerpo estuviese de pie
#  y quieto, y aqui se lleva a donde estan AHORA la cabeza o la espalda (anclas_muneco.gd), inclinada con ellas.
#   arrastre: lo que se queda atras la tela o las plumas cuando el cuerpo se mueve de golpe (y se pasa un poco al parar).
#  Sin muñeco (un bicho), todo se queda como estaba. Sin class_name: por preload.
# ============================================================
extends RefCounted

const _TA = preload("res://scripts/fx/anclas_muneco.gd")

var tope: float = 8.0            # px que puede quedarse atras la punta
var anc: Dictionary = {}
var arrastre: Vector2 = Vector2.ZERO
var flota: Vector2 = Vector2.ZERO    # lo que va flotando sobre la cabeza (halo, corona) tarda un pelin en seguirla
var _v: Vector2 = Vector2.ZERO
var _antes: Vector2 = Vector2.INF
var _cab: Vector2 = Vector2.INF
var _m: MunecoJugador = null


# Una vez por fotograma. Devuelve true si hay muñeco al que agarrarse.
func seguir(efecto: Node2D, delta: float) -> bool:
	var padre: Node2D = _TA.padre_de(efecto)
	if padre != null and padre.has_meta(&"anclas"):
		# (26/12) el muñeco NUEVO (el de los huesos SDF) trae sus anclas ya hechas en el cuerpo, con las mismas claves que _TA.de
		anc = padre.get_meta(&"anclas")
	else:
		if _m == null or not is_instance_valid(_m):
			_m = _TA.muneco_de(efecto)
		if _m == null or padre == null:
			anc = {}
			return false
		anc = _TA.de(_m, padre)
	if anc.is_empty():
		return false
	var t: Transform2D = padre.global_transform
	var ahora: Vector2 = t * (anc["cuello"] as Vector2)
	var cab: Vector2 = t * (anc["cabeza"] as Vector2)
	if _antes == Vector2.INF or ahora.distance_to(_antes) > 80.0:   # nace, o lo han llevado a otro sitio
		_antes = ahora
		_cab = cab
	# muelle: el tiron del cuerpo la deja atras y luego vuelve, pasandose un poco
	arrastre -= (ahora - _antes) * 0.9
	var paso: float = minf(delta, 0.04)
	_v += (-arrastre * 130.0 - _v * 13.0) * paso
	arrastre = (arrastre + _v * paso).limit_length(tope)
	_antes = ahora
	_cab = cab + (_cab - cab).limit_length(5.0) * exp(-16.0 * delta)
	flota = _cab - cab
	return true


func mira(si_no: Vector2) -> Vector2:
	return anc.get("mira", si_no)


func de_espaldas(si_no: Vector2 = Vector2.DOWN) -> bool:
	return mira(si_no).y < -0.3


func giro() -> float:
	return float(anc.get("giro", 0.0))


# un punto pensado con el cuerpo quieto -> donde cae con la cabeza como esta ahora
func cabeza(p: Vector2, flotando: bool = false) -> Vector2:
	if anc.is_empty():
		return p
	var c: Vector2 = anc["cabeza"]
	return c + (p - (c - (anc["d_cabeza"] as Vector2))).rotated(giro()) + (flota if flotando else Vector2.ZERO)


# lo mismo con la espalda; 'suelto' 0..1 = lo suelto que va ese punto (la punta del ala, el bajo de la capa)
func espalda(p: Vector2, suelto: float = 0.0) -> Vector2:
	if anc.is_empty():
		return p
	var c: Vector2 = anc["cuello"]
	return c + (p - (c - (anc["d_cuello"] as Vector2))).rotated(giro() * 0.6) + arrastre * suelto

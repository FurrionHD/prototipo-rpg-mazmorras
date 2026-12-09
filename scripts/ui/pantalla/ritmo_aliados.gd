# ============================================================
# LOS ATAQUES DE LOS TUYOS, MAS DESPACIO (07/12, el jefe: "algunos ataques duran 0,36 y no da tiempo a ver nada"; a las
# magias y a algunos enemigos ya se les alargo). La pelea corre sus animaciones a una escala de tiempo (CombatFX.escala_tiempo:
# el ritmo base por la velocidad elegida) que alarga a la vez el gesto del muñeco, el efecto y el numero de daño: por eso no se
# descuadran. Aqui, en el turno de uno de los tuyos esa escala se multiplica por FACTOR; en el de un enemigo, por 1.
# LENTO_ALIADOS=n lo cambia (los videos de comparar). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

static var FACTOR: float = float(OS.get_environment("LENTO_ALIADOS")) if OS.get_environment("LENTO_ALIADOS") != "" else 1.2   # (07/12: el jefe, "quizas un 1,2, por probar")

var _pantalla = null
var factor: float = 1.0   # el de ahora (lo usa combat._aplicar_velocidad)


func montar(pantalla) -> void:
	_pantalla = pantalla
	if pantalla.has_signal("turno_empieza"):
		pantalla.turno_empieza.connect(_al_turno)


func _al_turno(c) -> void:
	var nuevo: float = (1.0 / maxf(FACTOR, 0.1)) if _pantalla._aliados.has(c) else 1.0
	if is_equal_approx(nuevo, factor):
		return
	factor = nuevo
	if _pantalla._fx != null:
		_pantalla._fx.escala_tiempo = CombatFX.RITMO_BASE * _pantalla._vel_pelea * factor

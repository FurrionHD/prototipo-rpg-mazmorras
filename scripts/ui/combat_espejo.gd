# ============================================================
#  combat_espejo.gd  (tema de la pantalla de combate: combat.espejo)
#  LA PELEA COMPARTIDA (multi): la pantalla que la EJECUTA manda roster, instantaneas, impactos y la
#  barra de accion; la que la ESPEJA los pinta sin simular nada. Aqui van las dos puntas, el turno de un
#  personaje ajeno (pedirlo, repetirlo y aplicar su accion), la foto de una pelea guardada y como se retoma, y la
#  unica puerta de salida de las respuestas del espejo. Lo demas, a _pantalla.
# ============================================================
extends RefCounted
# (22/11) las habilidades y magias montadas con los nodos de su arbol (ver scripts/core/mejoras.gd)
const Mejoras = preload("res://scripts/core/mejoras.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/espejo/. LO NUEVO VA EN SU TEMA, no aqui.
const _TMontajeEspejo = preload("res://scripts/ui/espejo/montaje_espejo.gd")
var montaje_espejo: _TMontajeEspejo   # montar el espejo
const _TInstantaneaRed = preload("res://scripts/ui/espejo/instantanea_red.gd")
var instantanea_red: _TInstantaneaRed   # la instantanea
const _TGuardadoEspejo = preload("res://scripts/ui/espejo/guardado_espejo.gd")
var guardado_espejo: _TGuardadoEspejo   # guardar y retomar
const _TPeticionesRed = preload("res://scripts/ui/espejo/peticiones_red.gd")
var peticiones_red: _TPeticionesRed   # peticiones
const _TAtbRed = preload("res://scripts/ui/espejo/atb_red.gd")
var atb_red: _TAtbRed   # el atb por red
const _TImpactosRed = preload("res://scripts/ui/espejo/impactos_red.gd")
var impactos_red: _TImpactosRed   # impactos por red
const _TVolcadoRed = preload("res://scripts/ui/espejo/volcado_red.gd")
var volcado_red: _TVolcadoRed   # volcar al espejo
# <<< FIN DE LOS TEMAS >>>


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	volcado_red = _TVolcadoRed.new(pantalla)
	impactos_red = _TImpactosRed.new(pantalla)
	atb_red = _TAtbRed.new(pantalla)
	peticiones_red = _TPeticionesRed.new(pantalla)
	guardado_espejo = _TGuardadoEspejo.new(pantalla)
	instantanea_red = _TInstantaneaRed.new(pantalla)
	montaje_espejo = _TMontajeEspejo.new(pantalla)


# El anfitrion ha cerrado la pelea: mi espejo se va con ella.
func cerrar_espejo() -> void:
	if not _pantalla._espejo:
		return
	_pantalla._state = _pantalla.State.FINISHED
	_pantalla.combat_finished.emit(false, [], [], [], [], [], [], [])

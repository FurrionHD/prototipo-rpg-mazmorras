# (08/12, el jefe: "la del pueblo, la luz sigue siendo segun la hora de fuera, no?") LA LUZ QUE ENTRA DE FUERA por la
# subida al pueblo: una capa blanca (tools/arte_escaleras_ideas.py, <tramo>_pueblo_<lado>_luz.png) teñida con la hora del
# reloj del pueblo (CicloDia): calida de dia, naranja al atardecer, rosada al amanecer y de noche una luna azul y floja.
# Se pone como Sprite2D encima de la escalera y se repinta cada medio segundo (la hora va despacio).
extends Sprite2D

const DIA := Color(1.0, 0.89, 0.63, 1.0)
const AMANECER := Color(1.0, 0.76, 0.74, 0.9)
const ATARDECER := Color(1.0, 0.6, 0.36, 0.9)
const NOCHE := Color(0.55, 0.66, 1.0, 0.42)

var _cada: float = 0.0


static func color(s: float = -1.0) -> Color:
	if s < 0.0:
		s = CicloDia.segundo()
	if s < CicloDia.T_DIA:
		return _pasar(NOCHE, AMANECER, DIA, s / CicloDia.AMANECER)
	if s < CicloDia.T_ATARDECER:
		return DIA
	if s < CicloDia.T_NOCHE:
		return _pasar(DIA, ATARDECER, NOCHE, (s - CicloDia.T_ATARDECER) / CicloDia.ATARDECER)
	return NOCHE


static func _pasar(a: Color, b: Color, c: Color, u: float) -> Color:
	return a.lerp(b, clampf(u * 2.0, 0.0, 1.0)) if u < 0.5 else b.lerp(c, clampf(u * 2.0 - 1.0, 0.0, 1.0))


func _ready() -> void:
	modulate = color()


func _process(delta: float) -> void:
	_cada -= delta
	if _cada <= 0.0:
		_cada = 0.5
		modulate = color()

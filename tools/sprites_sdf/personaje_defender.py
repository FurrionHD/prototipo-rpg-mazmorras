# ============================================================
#  personaje_defender.py -- DEFENDER CON EL ARMA CRUZADA (18/12 noche, el jefe: "haz la animacion de defender con el arma
#  cruzada"). Como el mandoble (personaje_mandoble.py): MANDA EL ARMA, se pone donde para el golpe y las manos van a ella
#  con sus huesos (personaje_brazo_ik.py).
#    una   la espada CRUZADA delante del cuerpo subiendo a la izquierda; la derecha en el puño y la izquierda apoyada en
#          el plano de la hoja (para aguantar el golpe)
#    dos   el mandoble cruzado delante del cuerpo, subiendo hacia el hombro derecho, a dos manos
#    dual  las dos hojas en X delante del pecho
#  Las piernas abiertas y algo agachado, plantado: solo respira el pecho, despacio (8 fotogramas).
#  Ejes en el tronco: +X la izquierda del muñeco, +Y delante, +Z arriba.
# ============================================================
import math
import numpy as np
from personaje_mandoble import transformada, ADELANTA, agarre, referencia

V = np.array
# (21/12, el jefe: "se esta cayendo hacia delante, uno de los pies tiene que ir delante para hacer contrapeso") EN TIJERA:
# el pie izquierdo delante y el derecho detras, rodillas poco dobladas, el pecho derecho y el peso entre los dos pies.
# Con piernas > 0 el pie de delante se tapaba de perfil; con la rodilla de atras muy doblada parecia arrodillado.
PIERNAS = dict(muslo_i=-0.6, rodilla_i=0.4, muslo_d=0.25, rodilla_d=0.3, piernas=0.0)
SUBE = 0.21                            # la altura a la que los dos pies tocan el suelo
# (desde arriba, lo que apunta delante y arriba a la vez se ve TUMBADO: las hojas van en el plano de delante, en DIAGONAL)
UNA = ((-1.6, 4.4, 9.6), (0.86, 0.0, 0.5))      # (su dibujo) cruzada TENDIDA por delante, de la cadera derecha hacia la izquierda
APOYO_UNA = 4.2                                   # la mano izquierda, tanto hoja arriba desde el puño
DOS = ((0.4, 4.3, 10.8), (-0.75, 0.0, 0.66))      # el puño a la izquierda y la hoja sube hacia el hombro derecho
DUAL_D = ((-2.0, 4.6, 11.0), (0.5, 0.0, 0.87))   # puños SEPARADOS y hojas DE PIE: se cruzan arriba, a la barbilla (lejos del mango)
DUAL_I = ((2.0, 4.2, 11.0), (-0.5, 0.0, 0.87))


def pose(arma, t, mano, cual=''):
    """Lo que hay que añadir a POSE: el arma colocada y el aguante. mano(s) = la mano en reposo de cada lado."""
    # (21/12, el jefe: "parece que tiene hiperactividad... como si respirase 10 veces por segundo") AGUANTA QUIETO: los
    # pies y la cadera no se mueven, solo respira el pecho (1 pixel) y el arma le sigue un fotograma por detras
    baja = lambda u: 0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * u))
    empuja = V((0.0, 0.0, baja(t) - baja(t - 0.125)))
    d = dict(PIERNAS, sube=SUBE, respira=-baja(t), inclina=0.0, defensa=arma, **ADELANTA)
    if arma == 'dos':
        import personaje_pesadas as pesadas   # (21/12) la que tenga cabeza grande, su defensa (el martillo: tendido)
        q = getattr(pesadas.de(cual), 'DEFENSA', DOS)
        d['espada_T'] = transformada(V(q[0]) + empuja, q[1], mano(-1))
    elif arma == 'dual':
        d['espada_T'] = transformada(V(DUAL_D[0]) + empuja, DUAL_D[1], mano(-1))
        d['espada_i_T'] = transformada(V(DUAL_I[0]) + empuja, DUAL_I[1], mano(1))
    else:
        d['espada_T'] = transformada(V(UNA[0]) + empuja, UNA[1], mano(-1))
    return d


def agarrar(p, huesos, mano, puntos_brazo, no_pisar, resolver, aplica):
    """Las manos al arma: la derecha siempre a su puño; la izquierda al puño del mandoble, al de su espada (dual) o
    apoyada en la hoja (una)."""
    m = mano(-1)
    if p['defensa'] == 'dual':
        objetivo = lambda X: aplica(X['espada_i'], mano(1))
    elif p['defensa'] == 'dos':
        objetivo = lambda X: aplica(X['espada'], m + V((0.0, -agarre(p['arma']), 0.0)))
    else:
        objetivo = lambda X: aplica(X['espada'], m + V((0.0, APOYO_UNA, -0.7)))   # en el plano, por detras de la hoja
    # parte de la postura del primer fotograma (asi no hay espasmos en el codo de un fotograma a otro)
    base = {k: v for k, v in p.items() if k not in ('espada_T', 'espada_i_T')}
    base.update(pose(p['defensa'], 0.0, mano, p['arma']))
    ref = referencia('defender_' + p['arma'], base, huesos, mano, puntos_brazo, no_pisar, resolver, aplica, objetivo)
    resolver(p, huesos, lambda X: aplica(X['espada'], m), lambda X: aplica(X['antebrazo_d'], mano(-1)),
             lambda X: puntos_brazo(X, -1), no_pisar, lado='d', preferido=ref['d'])
    resolver(p, huesos, objetivo, lambda X: aplica(X['antebrazo_i'], mano(1)), lambda X: puntos_brazo(X, 1), no_pisar,
             lado='i', preferido=ref['i'])

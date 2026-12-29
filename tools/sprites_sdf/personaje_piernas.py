# ============================================================
#  personaje_piernas.py -- LAS PIERNAS EN PELEA del personaje 3D (21/12, el jefe: "adelanta uno de los pies un poco y el
#  otro dejalo atras igual que en defender"). El pie izquierdo delante y el derecho detras, el peso entre los dos: con los
#  dos pies a la par quedaban por detras del pecho y de perfil parecia que se caia.
#    GUARDIA   la de espera (menos abierta que la de defender)
#    paso()    el paso del golpe: sale de la guardia, se abre y vuelve a ella
#    apoyar()  la altura del muñeco sale SOLA de los pies: el mas bajo toca siempre el suelo (ni flota ni se hunde)
# ============================================================
import numpy as np
from sdf_comun import tramos, aplica

GUARDIA = dict(muslo_i=-0.45, rodilla_i=0.32, muslo_d=0.18, rodilla_d=0.32, piernas=0.06)
CARGA = dict(muslo_i=-0.38, rodilla_i=0.28, muslo_d=0.24, rodilla_d=0.36, piernas=0.06)   # el peso, un poco atras
GOLPE = dict(muslo_i=-0.75, rodilla_i=0.55, muslo_d=0.45, rodilla_d=0.35, piernas=0.04)   # el paso, bien abierto


def paso(t, k):
    """k = los cinco momentos: guardia, carga, golpe, aguanta, guardia."""
    claves = (GUARDIA, CARGA, GOLPE, GOLPE, GUARDIA)
    return {n: tramos(t, [(k[i], c[n]) for i, c in enumerate(claves)]) for n in GUARDIA}


def apoyar(p, huesos):
    """Pone 'sube' para que el pie mas bajo (talon o punta) quede en el suelo."""
    X = huesos(dict(p, sube=0.0))
    z = [aplica(X['pierna_' + n], np.array((1.3 * s, y, 0.0)))[2] for s, n in ((1, 'i'), (-1, 'd')) for y in (-1.0, 1.9)]
    p['sube'] = -float(min(z))
    return p

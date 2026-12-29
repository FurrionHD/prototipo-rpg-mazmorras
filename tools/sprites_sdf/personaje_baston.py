# ============================================================
#  personaje_baston.py -- EL BASTON del personaje 3D (25/12, hablado con el jefe): vara larga de madera, mas alta que el muñeco,
#  con la cabeza RETORCIDA (tres garras de madera) que abraza un CRISTAL, anillas de laton y la contera de hierro abajo.
#  Va como las pesadas (personaje_pesadas.py): a dos manos, a la espalda en su soporte, con lo mismo que el hacha y el
#  martillo (AGARRE, GUARDIA, DEFENSA, ESPALDA, SOPORTE, COGE, SACA, poner, puntos, guardia). En reposo la mano derecha en 'm',
#  la cabeza hacia +Y y la cara (hacia donde mira el cristal) hacia +X.
# ============================================================
import math
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
from personaje_hacha import transformada_filo

V = np.array
AGARRE = 2.4
CABEZA = 7.2    # del puño al cristal
PIE = -9.4      # del puño a la contera (abajo)
MAT = {'cristal_b': [(0.18, 0.32, 0.62), (0.36, 0.62, 0.95), (0.78, 0.92, 1.0)]}
# guardia: casi vertical delante, un poco a su derecha, la contera en el suelo y el cristal por encima de la cabeza
GUARDIA = ((-1.4, 4.4, 9.4), (-0.3, 0.2, 0.93), (0.0, 1.0, 0.0))   # (el cristal lejos de la cabeza, que es grande)
DEFENSA = ((0.4, 4.2, 10.4), (-0.95, 0.0, 0.3))   # defender: tendido delante, como el martillo
ESPALDA = ((-1.4, -3.75, 10.2), (-0.62, -0.02, 0.78), (-0.78, 0.0, -0.62))   # (como el martillo)
SOPORTE = (1.6, (-0.4, 3.8))
COGE = 5.0
SACA = [(0.0, *ESPALDA), (0.3, *ESPALDA), (0.38, (-2.6, -3.8, 12.6), (-0.62, -0.02, 0.78), (-0.78, 0.0, -0.62)),   # primero lo sube por la espalda
        (0.46, (-3.9, -1.6, 13.2), (-0.08, -0.05, 0.99), (-0.99, 0.0, -0.08)),   # por encima del hombro, la contera fuera, a su derecha
        (0.62, (-4.1, 1.4, 12.0), (-0.08, 0.0, 1.0), (-0.6, 0.8, 0.0)), (0.78, (-1.6, 3.4, 10.4), (-0.25, 0.1, 0.96), (0.0, 1.0, 0.0))]
SUELTA_GIRA = True   # (personaje_envainar: el brazo izquierdo cuelga sin el giro de la guardia)


def poner(e, m, h):
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    co((0, PIE + 0.8, 0), (0, CABEZA - 0.9, 0), 0.36, 0.42, 'mango', 'mango')
    co((0, -AGARRE - 0.8, 0), (0, 0.8, 0), 0.45, 0.45, 'cuero', 'puno')   # donde van las dos manos
    co((0, PIE, 0), (0, PIE + 0.9, 0), 0.22, 0.4, 'hierro_g', 'contera')
    for y in (1.0, -AGARRE - 1.0, CABEZA - 1.2):
        el((0, y, 0), (0.55, 0.2, 0.55), 'laton', 'anilla')
    # la cabeza: tres garras retorcidas que suben abriendose y se cierran sobre el cristal
    for i in range(3):
        a = 2 * math.pi * i / 3
        b = a + 0.9
        p0 = (0.0, CABEZA - 1.0, 0.0)
        p1 = (0.95 * math.cos(a), CABEZA + 0.3, 0.95 * math.sin(a))
        p2 = (0.75 * math.cos(b), CABEZA + 1.7, 0.75 * math.sin(b))
        p3 = (0.2 * math.cos(b + 0.6), CABEZA + 2.4, 0.2 * math.sin(b + 0.6))
        co(p0, p1, 0.34, 0.28, 'mango', 'cabezal')
        co(p1, p2, 0.28, 0.22, 'mango', 'cabezal')
        co(p2, p3, 0.22, 0.1, 'mango', 'cabezal')
    el((0, CABEZA + 1.0, 0), (0.62, 0.9, 0.62), 'cristal_b', 'cristal')


def puntos(m):
    """El cristal, la cabeza, la contera y la vara, para medir choques, bordes y suelo."""
    return [V(m) + V(q) for q in [(0, CABEZA + 2.4, 0), (0.95, CABEZA + 0.3, 0), (-0.95, CABEZA + 0.3, 0), (0, PIE, 0)]
            + [(0, y, 0) for y in (-7.0, -4.5, -2.0, 2.0, 4.5)]]


def guardia(m):
    from personaje_mandoble import ADELANTA
    return dict(espada_T=transformada_filo(*GUARDIA, m), **ADELANTA)

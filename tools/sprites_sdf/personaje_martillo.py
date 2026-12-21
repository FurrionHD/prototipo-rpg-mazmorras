# ============================================================
#  personaje_martillo.py -- EL MARTILLO GRANDE del personaje 3D (21/12), hablado con el jefe: mango largo de madera con puño de
#  cuero, la cabeza un BLOQUE de hierro con bandas y, al otro lado, un PICO (el jefe: "con pico"; el Rompecorazas clava el pico
#  en la chapa). Pesa mas que el hacha: el mas lento de todos.
#  Como el hacha (personaje_hacha.py): en reposo la mano derecha en 'm', la cabeza hacia +Y; la CARA que golpea hacia +X y el
#  pico hacia -X (transformada_filo dice hacia donde mira la cara). Guardado a la espalda, como el hacha.
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono, sd_caja
from personaje_hacha import transformada_filo

V = np.array
AGARRE = 2.1
CABEZA = 8.0    # del puño al centro de la cabeza
CARA = 2.6      # hasta donde llega la cara que golpea (en X)
PICO = 4.6      # hasta la punta del pico (en -X)
GUARDIA = ((-0.3, 4.3, 10.0), (-0.68, 0.32, 0.66), (-0.75, 0.35, -0.55))   # puño, mango, cara: mas baja y abierta que el hacha
# (pesa, y la cabeza es grande: mas cerca, al echarse atras al recibir un golpe se la metia en la cara)
DEFENSA = ((0.6, 4.4, 10.2), (-0.9, 0.0, 0.45))   # defender: el mango casi TENDIDO delante, la cabeza fuera, a la derecha
ESPALDA = ((-1.4, -3.75, 10.2), (-0.62, -0.02, 0.78), (-0.78, 0.0, -0.62))   # (mas abierta que el hacha: tumbado, la cabeza grande le tocaba la suya)
SOPORTE = (1.6, (-0.4, 3.8))   # la placa y las horquillas del soporte de la espalda (personaje_fundas)
COGE = 5.0      # guardado, la mano lo coge tan arriba del mango
SACA = [(0.0, *ESPALDA), (0.3, *ESPALDA), (0.46, (-2.6, -2.7, 12.2), (-0.6, -0.2, 0.78), (-0.8, -0.1, -0.6)),
        (0.62, (-3.9, 0.6, 12.2), (-0.6, -0.25, 0.76), (-0.8, 0.1, -0.6)), (0.78, (-2.2, 3.4, 11.3), (-0.6, 0.1, 0.78), (-0.78, 0.3, -0.58))]
_EJES = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))


def poner(e, m, h):
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    caja = lambda c, medio, red, mat, g: e.add(lambda P, c=m + V(c, dtype=float), md=V(medio, dtype=float): sd_caja(P, c, _EJES, md, red), mat, 0.0, g, h)
    co((0, -4.5, 0), (0, CABEZA, 0), 0.46, 0.46, 'mango', 'mango')
    co((0, -3.1, 0), (0, 0.8, 0), 0.52, 0.52, 'cuero', 'puno')   # donde van las dos manos
    el((0, -4.7, 0), (0.66, 0.58, 0.66), 'laton', 'pomo')
    el((0, 1.0, 0), (0.62, 0.2, 0.62), 'laton', 'anilla')
    # LA CABEZA: el bloque, dos bandas, el pico de atras (un poco caido) y el remate de arriba
    # (el acero claro en un bloque tan grande salia blanco: el cuerpo de hierro oscuro, la cara y el pico de acero)
    caja((0.45, CABEZA, 0), (CARA - 0.75, 1.35, 1.35), 0.35, 'hierro_g', 'cabezal')
    caja((CARA - 0.2, CABEZA, 0), (0.2, 1.2, 1.2), 0.2, 'acero', 'cara')
    for x in (CARA - 0.55, -0.7):
        caja((x, CABEZA, 0), (0.2, 1.47, 1.47), 0.12, 'laton', 'banda')
    co((-1.3, CABEZA, 0), (-3.0, CABEZA - 0.15, 0), 0.72, 0.42, 'acero', 'cabezal')
    co((-3.0, CABEZA - 0.15, 0), (-PICO, CABEZA - 0.8, 0), 0.42, 0.08, 'acero', 'cabezal')
    co((0, CABEZA + 1.3, 0), (0, CABEZA + 2.0, 0), 0.5, 0.14, 'acero', 'cabezal')


def puntos(m):
    """Las esquinas de la cara, el pico, el remate y el mango, para medir choques, bordes y suelo."""
    c = [(x, CABEZA + y, z) for x in (CARA, -1.4) for y in (-1.35, 1.35) for z in (-1.35, 1.35)]
    return [V(m) + V(q) for q in c + [(-PICO, CABEZA - 0.8, 0), (0, CABEZA + 2.0, 0)] + [(0, y, 0) for y in (1.5, 3.0, 4.5, 6.0)]]


def guardia(m):
    from personaje_mandoble import ADELANTA
    return dict(espada_T=transformada_filo(*GUARDIA, m), **ADELANTA)

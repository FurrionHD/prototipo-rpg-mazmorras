# ============================================================
#  personaje_hacha.py -- EL HACHA GRANDE del personaje 3D (21/12), con la silueta de la del juego: mango largo de madera, UNA
#  hoja grande en media luna con barba, y un pincho al otro lado. Como solo corta por un lado, cada pose dice hacia donde mira
#  el FILO (transformada_filo): en los golpes va siempre por delante, si no se veria pegar de plano.
#  En reposo la mano derecha en 'm', la cabeza hacia +Y y el filo hacia +X. La izquierda, AGARRE mas abajo.
#  GUARDADA: a la espalda, la cabeza asomando por el hombro derecho. Para sacarla la mano la coge por debajo de la cabeza y
#  resbala por el mango (personaje_envainar.py).
# ============================================================
import math
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
AGARRE = 1.9
CABEZA = 7.4    # del puño al centro de la cabeza
HASTA_FILO = 4.7
GUARDIA = ((-0.2, 4.2, 10.8), (-0.6, 0.12, 0.79), (-0.75, 0.35, -0.55))   # puño, mango, filo
ESPALDA = ((-1.2, -3.75, 10.4), (-0.5, -0.02, 0.86), (-0.86, 0.0, -0.5))
SOPORTE = (1.6, (-0.4, 3.6))   # la placa y las horquillas del soporte de la espalda (personaje_fundas)
COGE = 4.4      # guardada, la mano la coge tan arriba del mango
SACA = [(0.0, *ESPALDA), (0.3, *ESPALDA), (0.46, (-2.6, -2.7, 12.4), (-0.6, -0.2, 0.78), (-0.8, -0.1, -0.6)),
        (0.62, (-3.9, 0.6, 12.4), (-0.6, -0.25, 0.76), (-0.8, 0.1, -0.6)), (0.78, (-2.2, 3.4, 11.6), (-0.6, 0.1, 0.78), (-0.78, 0.3, -0.58))]


def transformada_filo(puno, hoja, filo, m):
    y = V(hoja, dtype=float); y /= np.linalg.norm(y)
    x = V(filo, dtype=float); x = x - (x @ y) * y
    n = np.linalg.norm(x)
    x = V((-1.0, 0.0, 0.0)) if n < 1e-3 else x / n
    R = np.stack([x, y, np.cross(x, y)], axis=1)
    return (R, V(puno, dtype=float) - R @ m)


def hoja_2d(q):
    """Distancia (en el plano) a la media luna: el cuello pegado al mango, la barba por abajo y el filo en arco."""
    u, v = q[:, 0], q[:, 1] - CABEZA
    k = np.clip(u / HASTA_FILO, 0.0, 1.0)
    arriba, abajo = 1.0 + 2.2 * k ** 1.7, -1.0 - 3.1 * k ** 1.5
    return np.maximum.reduce([v - arriba, abajo - v, -u, u - (HASTA_FILO - 0.1 * (v + 0.35) ** 2)])


def sd_hoja(P, m):
    from sdf_comun import SONDA
    if P is SONDA:   # (21/12) la grafica la sabe (sdf_gpu_personaje.hoja)
        return ('hoja_pj', m)
    return np.maximum(hoja_2d(P - m), np.abs(P[:, 2] - m[2]) - (0.72 - 0.09 * np.clip(P[:, 0] - m[0], 0.0, 4.2))) * 0.7


def hacha(e, m, h):
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    co((0, -4.3, 0), (0, CABEZA + 1.3, 0), 0.44, 0.42, 'mango', 'mango')
    co((0, -2.9, 0), (0, 0.8, 0), 0.5, 0.5, 'cuero', 'puno')   # el cuero donde van las dos manos
    el((0, -4.5, 0), (0.62, 0.55, 0.62), 'laton', 'pomo')
    el((0, 0.95, 0), (0.6, 0.2, 0.6), 'laton', 'anilla')
    # LA CABEZA: el dado que abraza el mango, la hoja, el pincho de atras y la punta
    co((0, CABEZA - 1.0, 0), (0, CABEZA + 1.0, 0), 0.85, 0.85, 'acero', 'cabezal')
    e.add(lambda P, m=m: sd_hoja(P, m), 'acero', 0.0, 'cabezal', h)
    co((-0.6, CABEZA, 0), (-2.5, CABEZA - 0.3, 0), 0.62, 0.12, 'acero', 'cabezal')
    co((0, CABEZA + 1.2, 0), (0, CABEZA + 2.3, 0), 0.42, 0.1, 'acero', 'cabezal')
    # LA CUERDA (21/12, el jefe: "que lance el hacha con una cuerda atada y tire de ella"): atada bajo el pomo, en dos vueltas
    for x, r in ((-0.2, 1.0), (0.22, 0.82)):
        c = (x, -5.75, 0.0)
        q = [(c[0] + r * math.cos(a) * 0.9, c[1] + r * math.sin(a), c[2]) for a in np.linspace(0.0, 2 * math.pi, 9)]
        for a, b in zip(q, q[1:]):
            co(a, b, 0.2, 0.2, 'cuerda', 'cuerda')


def puntos(m):
    """El filo y la punta, para medir choques y bordes."""
    p = [(HASTA_FILO - 0.1 * (v + 0.35) ** 2, CABEZA + v, 0.0) for v in np.linspace(-3.4, 2.7, 9)]
    return [V(m) + V(q) for q in p + [(0, CABEZA + 2.3, 0), (-2.5, CABEZA - 0.3, 0)] + [(0, y, 0) for y in (1.5, 3.0, 4.5, 6.0)]]


def guardia(m):
    from personaje_mandoble import ADELANTA
    return dict(espada_T=transformada_filo(*GUARDIA, m), **ADELANTA)


poner = hacha   # (21/12) el nombre comun de las pesadas (personaje_pesadas.py)

# ============================================================
#  personaje_maza.py -- LA MAZA del personaje 3D (21/12): mango de madera con su empuñadura, cabeza de hierro con seis
#  aletas y remate, y la LAZADA de cuerda al final del mango, por la que se cuelga del gancho (personaje_fundas.py).
#  En reposo como las espadas: la mano en 'm' y la cabeza hacia +Y.
# ============================================================
import math
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array


def maza(e, m, h):
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(
        lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    co((0, -1.2, 0), (0, 0.9, 0), 0.42, 0.4, 'cuero', 'puno')
    co((0, 0.9, 0), (0, 5.0, 0), 0.38, 0.42, 'mango', 'mango')
    for y in (-1.25, 0.95, 4.2):
        el((0, y, 0), (0.55, 0.22, 0.55), 'laton', 'anilla')
    # la cabeza: el nucleo y las aletas
    el((0, 5.8, 0), (0.95, 1.35, 0.95), 'acero', 'cabezal')

    def aletas(P):
        q = P - m - V((0.0, 5.8, 0.0))
        r = np.hypot(q[:, 0], q[:, 2]); f = np.arctan2(q[:, 2], q[:, 0])
        paso = math.pi / 3
        f = np.abs((f + paso / 2) % paso - paso / 2) * r
        w = 1.75 - 0.5 * np.abs(q[:, 1])
        return np.maximum.reduce([f - 0.26, r - w, np.abs(q[:, 1]) - 1.45]) * 0.75
    e.add(aletas, 'acero', 0.0, 'cabezal', h)
    el((0, 7.35, 0), (0.42, 0.55, 0.42), 'laton', 'cabezal')
    # la lazada
    for a, b in (((0, -1.4, 0), (0.55, -2.3, 0)), ((0.55, -2.3, 0), (0, -3.0, 0)), ((0, -3.0, 0), (-0.55, -2.3, 0)), ((-0.55, -2.3, 0), (0, -1.4, 0))):
        co(a, b, 0.24, 0.24, 'cuerda', 'lazada')

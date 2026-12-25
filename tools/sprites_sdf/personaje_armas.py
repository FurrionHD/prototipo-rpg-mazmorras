# ============================================================
#  personaje_armas.py -- LAS ARMAS del personaje 3D de prueba, rehechas (18/12 noche, el jefe: "hay que rehacer las armas
#  para que parezcan realmente armas, ahora son un poco feillas"). Antes la hoja era un cono redondo (un palo).
#  Ahora una espada de verdad:
#    HOJA  plana, con la ARISTA del centro (seccion de rombo: una cara recibe la luz y la otra no) y estrechandose hasta
#          la PUNTA
#    GUARDA una barra de lado a lado con los extremos en bola, un poco adelantados
#    PUÑO  de cuero con sus anillas de laton; el del mandoble, largo para las dos manos
#    POMO  la bola del final con su remate
#  Todo en reposo con la mano en 'm' y la hoja hacia +Y; el ancho de la hoja va en X (la cara plana mira arriba).
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array


def _hoja(m, largo, ancho, grueso, y0):
    m = V(m, dtype=float)
    punta = ancho * 1.7

    def f(P):
        q = P - m
        u = q[:, 1] - y0
        w = ancho * (1.0 - 0.22 * np.clip(u / largo, 0, 1)) * np.clip((largo - u) / punta, 0.0, 1.0)
        w = np.maximum(w, 1e-3)
        ax = np.abs(q[:, 0])
        t = grueso * np.clip(1.0 - 0.35 * ax / w, 0.6, 1.0)   # el rombo, suave: de canto tambien tiene que tener cuerpo
        return np.maximum.reduce([ax - w, np.abs(q[:, 2]) - t, -u, u - largo]) * 0.8
    return f


LARGO = {'dos': 12.0, 'larga': 10.5, 'hacha': 8.4, 'martillo': 10.0, 'baston': 9.6, 'daga': 4.4, 'dagas': 4.4, 'estoque': 9.8}   # las demas, 8.5


def largo(arma):
    return LARGO.get(arma.split('_')[0], 8.5)


def daga(e, m, h):
    espada(e, m, h, largo=LARGO['daga'], ancho=0.66, puno=0.8)


def estoque(e, m, h):
    # la hoja mas estrecha y larga, y la CAZOLETA que tapa la mano
    espada(e, m, h, largo=LARGO['estoque'], ancho=0.56, puno=1.0)
    e.add(lambda P, c=V(m, dtype=float) + V((0, 0.95, 0)): np.maximum(sd_elipsoide(P, c, V((1.3, 0.95, 1.3))), c[1] - 0.1 - P[:, 1]), 'laton', 0.0, 'guarda', h)


def espada(e, m, h, largo=8.5, ancho=0.62, puno=1.0, dos=False):
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g, k=0.0: e.add(
        lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, k, g, h)
    # EL POMO y su remate
    el((0, -puno - 0.45, 0), (0.6, 0.55, 0.6), 'laton', 'pomo')
    co((0, -puno - 0.9, 0), (0, -puno - 1.25, 0), 0.32, 0.12, 'laton', 'pomo')
    # EL PUÑO de cuero, con anillas de laton en los extremos (y en medio el del mandoble, entre las dos manos)
    co((0, -puno, 0), (0, 0.75, 0), 0.34, 0.36, 'cuero', 'puno')
    for y in ((-puno + 0.05, 0.7, -1.05) if dos else (-puno + 0.05, 0.7)):
        el((0, y, 0), (0.42, 0.14, 0.42), 'laton', 'anilla')
    # LA GUARDA: barra de lado a lado, los extremos en bola y un poco hacia la hoja
    gw = 1.75 if dos else 1.4
    co((-gw, 1.15, 0), (gw, 1.15, 0), 0.3, 0.3, 'laton', 'guarda')
    el((0, 1.05, 0), (0.62, 0.42, 0.45), 'laton', 'guarda')
    for s in (-1, 1):
        el((s * (gw + 0.1), 1.45, 0), (0.38, 0.38, 0.38), 'laton', 'guarda')
    # LA HOJA plana con su arista y su punta
    # (el jefe: "las armas no pueden ser finas, de lado se quedan en una raya") GRUESA: de canto casi tan ancha como de cara
    e.add(_hoja(m, largo, ancho * (1.15 if dos else 1.0), 0.58 if dos else 0.52, 1.35), 'acero', 0.0, 'hoja_' + h, h)   # cada hoja su grupo: cruzadas, se separan con linea

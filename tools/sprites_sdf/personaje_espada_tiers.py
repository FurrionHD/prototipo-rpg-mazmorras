# ============================================================
#  personaje_espada_tiers.py -- LA FORMA DE LA ESPADA CORTA POR TIER (25/12). Solo la FORMA: los colores son los de siempre
#  (acero, laton, cuero) porque el color lo pone el nivel de mejora; sin nombres. Solo los tiers decididos (1 a 3):
#    T1  la mas cutre: hoja algo mas corta y tosca, con MUESCAS en el filo, guarda corta y recta sin remates, pomo pequeño
#    T2  decente: hoja recta y limpia, guarda recta con los extremos un poco engordados, pomo redondo
#    T3  la de ahora (personaje_armas.espada): guarda con bolas adelantadas, pomo con remate
#  Se elige con ESPADA_TIER=1..3; sin ella, la espada de siempre.
# ============================================================
import os
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
import personaje_armas as armas

V = np.array
TIER = int(os.environ.get('ESPADA_TIER', '0') or 0)
MAT = {}


def activo():
    return 1 <= TIER <= 3


def _hoja(m, largo, ancho, grueso, y0, punta=1.7, muescas=()):
    m = V(m, dtype=float)

    def f(P):
        q = P - m
        u = q[:, 1] - y0
        w = ancho * (1.0 - 0.22 * np.clip(u / largo, 0, 1)) * np.clip((largo - u) / (ancho * punta), 0.0, 1.0)
        w = np.maximum(w, 1e-3)
        ax = np.abs(q[:, 0])
        t = grueso * np.clip(1.0 - 0.35 * ax / w, 0.6, 1.0)
        d = np.maximum.reduce([ax - w, np.abs(q[:, 2]) - t, -u, u - largo]) * 0.8
        for (fu, lado, r) in muescas:   # mordiscos en el filo
            c = V((lado * ancho * (1.0 - 0.22 * fu) * 1.05, y0 + fu * largo, 0.0))
            d = np.maximum(d, -(np.sqrt(((q - c) ** 2).sum(1)) - r))
        return d
    return f


def espada(e, m, h):
    if TIER == 3:
        return armas.espada(e, m, h)
    m = V(m, dtype=float)
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    co((0, -1.0, 0), (0, 0.75, 0), 0.34, 0.36, 'cuero', 'puno')
    if TIER == 1:
        el((0, -1.3, 0), (0.42, 0.36, 0.42), 'laton', 'pomo')                       # un tope, sin remate
        co((-1.05, 1.15, 0), (1.05, 1.15, 0), 0.24, 0.24, 'laton', 'guarda')        # guarda corta y recta
        e.add(_hoja(m, 7.8, 0.64, 0.5, 1.35, punta=0.9, muescas=((0.28, 1, 0.5), (0.5, -1, 0.46), (0.7, 1, 0.42), (0.84, -1, 0.34))),
              'acero', 0.0, 'hoja_' + h, h)
    else:   # T2
        el((0, -1.45, 0), (0.52, 0.48, 0.52), 'laton', 'pomo')
        for y in (-0.95, 0.7):
            el((0, y, 0), (0.42, 0.14, 0.42), 'laton', 'anilla')
        co((-1.35, 1.15, 0), (1.35, 1.15, 0), 0.27, 0.27, 'laton', 'guarda')
        for s in (-1, 1):
            el((s * 1.4, 1.15, 0), (0.34, 0.34, 0.34), 'laton', 'guarda')
        e.add(_hoja(m, 8.3, 0.62, 0.52, 1.35), 'acero', 0.0, 'hoja_' + h, h)

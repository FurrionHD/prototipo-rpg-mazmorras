# ============================================================
#  personaje_tiers_armas.py -- LA FORMA DE CADA ARMA POR TIER (25/12, el jefe). Solo la FORMA y con los materiales de
#  siempre (el color lo pone el nivel de mejora); los tiers decididos, 1 a 3. El T3 es el arma de ahora.
#    espadas (corta, daga, larga, mandoble, estoque): T1 tosca, corta, con muescas y guarda corta; T2 recta y limpia
#    hacha:    T1 cuña pequeña sin barba ni pinchos, con una muesca; T2 hoja media con barba corta y pincho atras
#    martillo: T1 un bloque liso; T2 bloque con bandas y un pico corto
#    maza:     T1 porra con tres clavos; T2 cuatro aletas pequeñas
#    baston:   la cabeza y la gema van a mas: T1 un nudo con la gema pequeña atada; T2 dos garras y gema media
#    varita:   T1 una ramita con la gema pequeña; T2 con anilla y gema media
#  dibujar(arma, tier, e, m, h). Para mirar en lamina (lamina_tiers_armas.py); aun no entra en el juego.
# ============================================================
import math
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono, sd_caja
import personaje_armas as armas
import personaje_espada_tiers as espada_tiers
import personaje_hacha as hacha
import personaje_martillo as martillo
import personaje_maza as maza
import personaje_baston as baston
import personaje_varita as varita

V = np.array
_EJES = ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))
ESPADAS = {'una': dict(largo=8.5, ancho=0.62), 'daga': dict(largo=4.4, ancho=0.66, puno=0.8), 'larga': dict(largo=10.5, ancho=0.62),
           'dos': dict(largo=12.0, ancho=0.72, puno=3.2, dos=True), 'estoque': dict(largo=9.8, ancho=0.56)}


def _ayudas(e, m, h):
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)
    caja = lambda c, md, red, mat, g: e.add(lambda P, c=m + V(c, dtype=float), md=V(md, dtype=float): sd_caja(P, c, _EJES, md, red), mat, 0.0, g, h)
    return el, co, caja


def _espada(arma, tier, e, m, h):
    k = ESPADAS[arma]
    largo, ancho, puno, dos = k['largo'], k['ancho'], k.get('puno', 1.0), k.get('dos', False)
    if tier == 3:
        return {'una': armas.espada, 'daga': armas.daga, 'estoque': armas.estoque}.get(arma, lambda e, m, h: armas.espada(e, m, h, largo=largo, ancho=ancho, puno=puno, dos=dos))(e, m, h)
    el, co, _ = _ayudas(e, m, h)
    co((0, -puno, 0), (0, 0.75, 0), 0.34, 0.36, 'cuero', 'puno')
    gw = (1.75 if dos else 1.4) * (0.8 if tier == 1 else 1.0)
    if tier == 1:
        el((0, -puno - 0.3, 0), (0.42, 0.36, 0.42), 'laton', 'pomo')
        co((-gw, 1.15, 0), (gw, 1.15, 0), 0.24, 0.24, 'laton', 'guarda')
        n = max(2, int(largo / 2.2))
        mu = tuple(((0.22 + 0.62 * i / max(n - 1, 1)), (1 if i % 2 == 0 else -1), ancho * 0.78) for i in range(n))
        e.add(espada_tiers._hoja(m, largo * 0.92, ancho * 1.03, 0.5, 1.35, punta=0.9, muescas=mu), 'acero', 0.0, 'hoja_' + h, h)
    else:
        el((0, -puno - 0.45, 0), (0.52, 0.48, 0.52), 'laton', 'pomo')
        for y in ((-puno + 0.05, 0.7, -1.05) if dos else (-puno + 0.05, 0.7)):
            el((0, y, 0), (0.42, 0.14, 0.42), 'laton', 'anilla')
        co((-gw, 1.15, 0), (gw, 1.15, 0), 0.27, 0.27, 'laton', 'guarda')
        for s in (-1, 1):
            el((s * gw, 1.15, 0), (0.34, 0.34, 0.34), 'laton', 'guarda')
        if arma == 'estoque':   # media cazoleta
            e.add(lambda P, c=m + V((0, 0.95, 0)): np.maximum(sd_elipsoide(P, c, V((1.0, 0.7, 1.0))), c[1] - 0.1 - P[:, 1]), 'laton', 0.0, 'guarda', h)
        e.add(espada_tiers._hoja(m, largo * 0.97, ancho * (1.15 if dos else 1.0), 0.58 if dos else 0.52, 1.35), 'acero', 0.0, 'hoja_' + h, h)


def _hacha(tier, e, m, h):
    if tier == 3:
        return hacha.hacha(e, m, h)
    el, co, _ = _ayudas(e, m, h)
    C = hacha.CABEZA
    co((0, -4.3, 0), (0, C + 1.0, 0), 0.44, 0.42, 'mango', 'mango')
    co((0, -2.9, 0), (0, 0.8, 0), 0.5, 0.5, 'cuero', 'puno')
    el((0, -4.5, 0), (0.55, 0.5, 0.55), 'laton', 'pomo')
    co((0, C - 0.8, 0), (0, C + 0.8, 0), 0.75, 0.75, 'acero', 'cabezal')
    s = 0.62 if tier == 1 else 0.82   # la hoja mas pequeña (y la de T1 sin barba: recortada por abajo)

    def hoja(P, s=s, t1=(tier == 1)):
        q = (P - m - V((0.0, C, 0.0))) / s + V((0.0, C, 0.0))
        d = hacha.hoja_2d(q) * s
        if t1:
            d = np.maximum(d, -(q[:, 1] - (C - 1.2)) * s)                        # sin barba
            c = V((hacha.HASTA_FILO * s * 0.92, 0.3, 0.0))                           # una muesca en el filo
            d = np.maximum(d, -(np.sqrt(((P - m - V((0.0, C, 0.0)) - c) ** 2).sum(1)) - 0.45))
        return np.maximum(d, np.abs(P[:, 2] - m[2]) - 0.62) * 0.7
    e.add(hoja, 'acero', 0.0, 'cabezal', h)
    if tier == 2:
        co((-0.6, C, 0), (-1.8, C - 0.2, 0), 0.5, 0.12, 'acero', 'cabezal')


def _martillo(tier, e, m, h):
    if tier == 3:
        return martillo.poner(e, m, h)
    el, co, caja = _ayudas(e, m, h)
    C, CARA = martillo.CABEZA, martillo.CARA
    co((0, -4.5, 0), (0, C, 0), 0.46, 0.46, 'mango', 'mango')
    co((0, -3.1, 0), (0, 0.8, 0), 0.52, 0.52, 'cuero', 'puno')
    el((0, -4.7, 0), (0.58, 0.5, 0.58), 'laton', 'pomo')
    if tier == 1:   # un bloque liso, con las dos caras iguales
        caja((0.0, C, 0), (1.7, 1.15, 1.15), 0.35, 'hierro_g', 'cabezal')
    else:
        caja((0.3, C, 0), (CARA - 0.8, 1.3, 1.3), 0.35, 'hierro_g', 'cabezal')
        caja((CARA - 0.35, C, 0), (0.2, 1.15, 1.15), 0.2, 'acero', 'cara')
        caja((-0.7, C, 0), (0.18, 1.42, 1.42), 0.12, 'laton', 'banda')
        co((-1.3, C, 0), (-2.9, C - 0.4, 0), 0.6, 0.1, 'acero', 'cabezal')


def _maza(tier, e, m, h):
    if tier == 3:
        return maza.maza(e, m, h)
    el, co, _ = _ayudas(e, m, h)
    co((0, -1.2, 0), (0, 0.9, 0), 0.42, 0.4, 'cuero', 'puno')
    co((0, 0.9, 0), (0, 5.0, 0), 0.38, 0.46 if tier == 1 else 0.42, 'mango', 'mango')
    el((0, -1.25, 0), (0.5, 0.2, 0.5), 'laton', 'anilla')
    if tier == 1:   # porra: la cabeza de madera con tres clavos
        el((0, 5.7, 0), (0.95, 1.4, 0.95), 'mango', 'cabezal')
        for a, y in ((0.0, 5.2), (math.pi, 5.8), (0.0, 6.5)):   # (arriba y abajo de canto: que se vean)
            d = V((math.cos(a), 0.0, math.sin(a)))
            co(tuple(V((0, y, 0)) + d * 0.7), tuple(V((0, y, 0)) + d * 1.6), 0.26, 0.05, 'acero', 'cabezal')
    else:   # cuatro aletas pequeñas
        el((0, 4.2, 0), (0.5, 0.2, 0.5), 'laton', 'anilla')
        el((0, 5.8, 0), (0.85, 1.25, 0.85), 'acero', 'cabezal')

        def aletas(P):
            q = P - m - V((0.0, 5.8, 0.0))
            r = np.hypot(q[:, 0], q[:, 2]); f = np.arctan2(q[:, 2], q[:, 0])
            paso = math.pi / 2
            f = np.abs((f + paso / 2) % paso - paso / 2) * r
            w = 1.45 - 0.45 * np.abs(q[:, 1])
            return np.maximum.reduce([f - 0.24, r - w, np.abs(q[:, 1]) - 1.3]) * 0.75
        e.add(aletas, 'acero', 0.0, 'cabezal', h)


def _baston(tier, e, m, h):
    if tier == 3:
        return baston.poner(e, m, h)
    el, co, _ = _ayudas(e, m, h)
    C, PIE = baston.CABEZA, baston.PIE
    co((0, PIE + 0.6, 0), (0, C - 0.6, 0), 0.34, 0.4, 'mango', 'mango')
    co((0, -baston.AGARRE - 0.8, 0), (0, 0.8, 0), 0.43, 0.43, 'cuero', 'puno')
    if tier == 1:   # un palo con un nudo arriba y la gema pequeña atada
        el((0, C - 0.2, 0), (0.62, 0.7, 0.62), 'mango', 'cabezal')
        el((0, C + 0.65, 0.0), (0.4, 0.5, 0.4), 'cristal_b', 'cristal')
        for y in (C - 0.55, C + 0.15):
            el((0, y, 0), (0.66, 0.12, 0.66), 'cuerda', 'cabezal')
    else:   # contera, dos garras abiertas y la gema media
        co((0, PIE, 0), (0, PIE + 0.8, 0), 0.22, 0.38, 'hierro_g', 'contera')
        for y in (1.0, C - 1.1):
            el((0, y, 0), (0.52, 0.18, 0.52), 'laton', 'anilla')
        for s in (-1, 1):
            p0, p1, p2 = (0.0, C - 0.9, 0.0), (s * 0.85, C + 0.3, 0.0), (s * 0.45, C + 1.6, 0.0)
            co(p0, p1, 0.3, 0.24, 'mango', 'cabezal')
            co(p1, p2, 0.24, 0.1, 'mango', 'cabezal')
        el((0, C + 0.7, 0), (0.5, 0.7, 0.5), 'cristal_b', 'cristal')


def _varita(tier, e, m, h):
    el, co, _ = _ayudas(e, m, h)
    L = varita.LARGO
    if tier == 3:
        co((0, -1.0, 0), (0, 0.9, 0), 0.42, 0.42, 'cuero', 'puno')
        co((0, 0.9, 0), (0, L - 0.4, 0), 0.38, 0.26, 'madera_clara', 'varita')
        el((0, 1.0, 0), (0.5, 0.2, 0.5), 'laton', 'anilla')
        el((0, -1.1, 0), (0.45, 0.32, 0.45), 'laton', 'pomo')
        el((0, L, 0), (0.5, 0.75, 0.5), 'cristal_b', 'cristal')
    elif tier == 1:   # una ramita, la gema pequeña
        co((0, -1.0, 0), (0, L - 0.3, 0), 0.34, 0.2, 'madera_clara', 'varita')
        el((0.25, 1.8, 0), (0.16, 0.22, 0.16), 'madera_clara', 'varita')   # un nudo
        el((0, L, 0), (0.28, 0.36, 0.28), 'cristal_b', 'cristal')
    else:
        co((0, -1.0, 0), (0, 0.9, 0), 0.4, 0.4, 'cuero', 'puno')
        co((0, 0.9, 0), (0, L - 0.4, 0), 0.36, 0.24, 'madera_clara', 'varita')
        el((0, 1.0, 0), (0.46, 0.18, 0.46), 'laton', 'anilla')
        el((0, L, 0), (0.4, 0.56, 0.4), 'cristal_b', 'cristal')


def dibujar(arma, tier, e, m, h):
    m = V(m, dtype=float)
    if arma in ESPADAS:
        return _espada(arma, tier, e, m, h)
    return {'hacha': _hacha, 'martillo': _martillo, 'maza': _maza, 'baston': _baston, 'varita': _varita}[arma](tier, e, m, h)


ARMAS = list(ESPADAS) + ['hacha', 'martillo', 'maza', 'baston', 'varita']
LARGOS = {'una': (-2.6, 10.0), 'daga': (-2.2, 6.0), 'larga': (-2.6, 12.0), 'dos': (-5.0, 13.6), 'estoque': (-2.6, 11.4),
          'hacha': (-6.9, 10.0), 'martillo': (-5.4, 10.2), 'maza': (-3.2, 7.9), 'baston': (-9.6, 9.8), 'varita': (-1.5, 5.8)}

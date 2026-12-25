# ============================================================
#  personaje_tiers_arcos.py -- LA FORMA DEL ARCO Y LA BALLESTA POR TIER (25/12, el jefe). Como personaje_tiers_armas.py:
#  solo la forma, con los materiales de siempre; T3 es el de ahora.
#    arco:     T1 un palo doblado, fino y recto, con el puño atado (sin remates); T2 palas mas gruesas y remates pequeños
#    ballesta: T1 el arco de MADERA (una vara, no placa) y sin estribo; T2 la placa mas corta y un estribo simple
#  Destensados (como en la guardia). Para mirar en lamina; aun no entran en el juego.
# ============================================================
import numpy as np
from sdf_comun import sd_cono, sd_caja
import personaje_arco as arco
import personaje_ballesta as ballesta

V = np.array
_EJ = (V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1)))


def _arco(tier, e, p=None):
    p = p if p is not None else {'tensa': 0.0, 'flecha': False}
    if tier == 3:
        return arco.poner(e, p)
    k = p.get('tensa', 0.0)   # (25/12) en las animaciones se tensa como el de siempre
    ad = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, 'arco')
    c, m = (arco.CURVA * 0.7, arco.MEDIO * 0.95) if tier == 1 else (arco.CURVA, arco.MEDIO)
    c, m = c + (arco.CURVA_TENSO - arco.CURVA) * k, m - 0.5 * k
    if tier == 1:
        for z in (-0.6, 0.0, 0.6):   # el puño atado con cuerda
            ad((0, 0, z - 0.2), (0, 0, z + 0.2), 0.62, 0.62, 'cuerda', 'arco')
    else:
        ad((0, 0, -0.9), (0, 0, 0.9), 0.6, 0.6, 'cuero', 'arco')
    for s in (1, -1):
        q = [(0, -c * u * u, s * m * u) for u in (0.12, 0.4, 0.7, 1.0)]
        for i in range(3):
            r0 = (0.6 - 0.1 * i) if tier == 1 else (0.78 - 0.11 * i)
            ad(q[i], q[i + 1], r0, r0 - 0.1, 'arco', 'arco')
        if tier == 2:
            ad(q[3], (0, -c + 0.3, s * (m + 0.45)), 0.42, 0.32, 'laton', 'arco')
        ad(q[3], arco.culatin(p) if k > 0.01 else (0.0, -c, 0.0), 0.17, 0.17, 'hilo', 'cuerda')
    if p.get('flecha', True) and not p.get('guardada'):
        arco._flecha(e, 'flecha')


def _ballesta(tier, e, p=None):
    p = p if p is not None else {'tensa': 0.0, 'cargada': False}
    if tier == 3:
        return ballesta.poner(e, p)
    k = p.get('tensa', 1.0)
    ad = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, 'ballesta')
    e.add(lambda P: sd_caja(P, V((0.0, 1.4, 0.3)), _EJ, V((0.5, 4.4 if tier == 1 else 4.6, 0.42)), 0.2), 'tablero', 0.0, 'ballesta', 'ballesta')
    e.add(lambda P: sd_caja(P, V((0.0, -3.3, -0.3)), (V((1, 0, 0)), V((0, 0.94, -0.34)), V((0, 0.34, 0.94))),
                            V((0.5, 1.0, 0.85 if tier == 1 else 0.95)), 0.3), 'tablero', 0.0, 'ballesta', 'ballesta')
    ad((0.0, -0.1, -0.3), (0.0, -0.55, -1.6), 0.44, 0.4, 'tablero', 'ballesta')
    cs = ballesta.CURVA_SUELTA + (ballesta.CURVA_TENSA - ballesta.CURVA_SUELTA) * k
    medio = ballesta.ARCO_MEDIO * (0.8 if tier == 1 else 0.9)
    for s in (1, -1):
        us = (0.0, 0.33, 0.66, 1.0)
        q = [V((s * medio * u, ballesta.ARCO_Y - cs * u * u, 0.55)) for u in us]
        for i in range(3):
            if tier == 1:   # una vara de madera
                ad(tuple(q[i]), tuple(q[i + 1]), 0.42 - 0.08 * i, 0.34 - 0.08 * i, 'tablero', 'arco')
            else:           # placa corta
                a0, a1 = q[i], q[i + 1]
                d = (a1 - a0) / np.linalg.norm(a1 - a0)
                nrm = np.cross(V((0.0, 0.0, 1.0)), d)
                md = V((float(np.linalg.norm(a1 - a0)) / 2 + 0.12, 0.3 - 0.04 * i, 0.62 - 0.1 * i))
                e.add(lambda P, c0=(a0 + a1) / 2, ej=(d, nrm, V((0.0, 0.0, 1.0))), mm=md: sd_caja(P, c0, ej, mm, 0.12), 'placa', 0.0, 'arco', 'ballesta')
        suelta = V((0.0, ballesta.ARCO_Y - cs, 0.55))
        ad(tuple(q[3]), tuple(suelta + (ballesta.NUEZ - suelta) * k), 0.15, 0.15, 'hilo', 'cuerda')
    if tier == 2:   # estribo simple
        ad((0.0, 6.0, 0.4), (0.0, 6.9, 0.3), 0.18, 0.18, 'acero', 'ballesta')
        ad((-0.6, 6.9, 0.3), (0.6, 6.9, 0.3), 0.18, 0.18, 'acero', 'ballesta')
    n = int(p.get('virotes', 1))
    if p.get('cargada', True) and not p.get('guardada'):
        for j in range(n):
            x = (j - (n - 1) / 2.0) * (0.55 if n <= 3 else 0.36) if n <= 4 else ((j % 4) - 1.5) * 0.36
            z = 0.12 if n <= 4 else 0.12 + 0.5 * (j // 4)
            ballesta._virote(e, 'ballesta', ballesta.NUEZ + V((x, 0.0, z)), p.get('cabeza', 'punta'), p.get('grueso', 1.0))
    if p.get('virote_mano'):
        ballesta._virote(e, 'virote', cabeza=p.get('cabeza', 'punta'), grueso=p.get('grueso', 1.0))


def dibujar(arma, tier, e, p=None):
    return {'arco': _arco, 'ballesta': _ballesta}[arma](tier, e, p)

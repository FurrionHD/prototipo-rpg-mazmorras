# ============================================================
#  personaje_fundas.py -- DONDE SE GUARDA CADA ARMA del personaje 3D (21/12, idea del jefe):
#    ESPADAS DE UNA MANO  su VAINA colgada del cinturon (con dos, una a cada lado). Es del cuerpo: al sacar la espada se
#                         queda puesta y vacia.
#    DE DOS MANOS         de una vaina a la espalda no se podria sacar: van POSADAS en un soporte, una correa cruzada con
#                         una placa y dos horquillas en las que descansa la hoja.
#    MAZAS                de un GANCHO del cinturon, por la lazada de cuerda que lleva el mango.
#  La correa y el cinturon se ciñen a lo que haya debajo (piel, ropa o armadura): miden la superficie de esas piezas.
# ============================================================
import numpy as np
from sdf_comun import sd_cono, sd_elipsoide, sd_caja, SONDA
import personaje_envainar as envainar
import personaje_escudo as escudos
import personaje_arco as arco
import personaje_armas as armas

V = np.array
MAT = {'brocal': [(0.62, 0.46, 0.16), (0.85, 0.68, 0.28), (1.0, 0.88, 0.50)],   # el laton de las vainas (con su linea)
       'funda': [(0.20, 0.11, 0.07), (0.34, 0.19, 0.11), (0.47, 0.28, 0.16)],
       'correa': [(0.17, 0.10, 0.07), (0.27, 0.16, 0.10), (0.38, 0.24, 0.15)],
       'cuerda': [(0.45, 0.36, 0.22), (0.66, 0.55, 0.36), (0.82, 0.72, 0.50)],
       'hierro_g': [(0.25, 0.26, 0.30), (0.42, 0.44, 0.50), (0.64, 0.67, 0.74)]}


def _u(v):
    v = V(v, dtype=float)
    return v / np.linalg.norm(v)


def _cinta(e, hueso, punto, normal, ancho, grueso, mat, grupo, cuales):
    """Una correa ceñida: lo que esta a 'grueso' de la superficie de esas piezas y dentro de una rodaja del plano."""
    idx = tuple(i for i, x in enumerate(e.L) if cuales(x))
    base = [e.L[i][0] for i in idx]
    if not base:
        return
    q, n = V(punto, dtype=float), _u(normal)

    def f(P):
        if P is SONDA:   # (21/12) la grafica: sale de las distancias de sus piezas (sdf_gpu_personaje.cintas)
            return ('cinta', q, n, grueso, ancho, idx)
        d = np.minimum.reduce([g(P) for g in base])
        return np.maximum(d - grueso, np.abs((P - q) @ n) - ancho) * 0.9
    e.add(f, mat, 0.0, grupo, hueso)


def _vaina(e, s, arma):
    puno, hoja = envainar.cadera(arma)
    a = V((puno[0] * -s, puno[1], puno[2])); d = _u((hoja[0] * -s, hoja[1], hoja[2]))
    lado = _u(np.cross(d, (1.0, 0.0, 0.0))); otro = np.cross(lado, d)
    g, h = 'vaina%d' % s, 'vaina_' + ('i' if s == 1 else 'd')
    fin = armas.largo(arma) + 1.7

    def cuero(P):   # se va estrechando hacia la punta
        q = P - a; u = q @ d
        k = 1.12 - 0.3 * np.clip((u - 1.7) / (fin - 1.7), 0.0, 1.0)
        return np.maximum.reduce([np.hypot(q @ otro, (q @ lado) * 1.12) - k, 1.7 - u, u - fin]) * 0.9
    e.add(cuero, 'funda', 0.0, g, h)
    caja = lambda desde, hasta, w, t: e.add(
        lambda P, c=a + d * (desde + hasta) / 2, m=(w, t, (hasta - desde) / 2): sd_caja(P, c, (otro, lado, d), m, 0.3), 'brocal', 0.0, g, h)
    caja(1.5, 2.6, 1.2, 1.1)
    caja(fin - 0.8, fin + 0.4, 0.95, 0.9)    # la contera
    c = a + d * 2.9
    e.add(lambda P, b=V((1.9 * s, -0.2, 8.9)): sd_cono(P, c, b, 0.4, 0.4), 'correa', 0.0, g, h)   # el tahali


def _gancho(e, s=1.0):
    x, y, z = envainar.CADERA_MAZA[0]
    for p, q in (((-2.2, y, z + 2.6), (x - 0.1, y, z + 2.7)), ((x - 0.1, y, z + 2.7), (x - 0.3, y, z + 1.9)),
                 ((x - 0.3, y, z + 1.9), (x - 0.7, y, z + 2.4))):
        p, q = (p[0] * s, p[1], p[2]), (q[0] * s, q[1], q[2])   # (23/12) s = -1: el de la otra maza, al otro lado
        e.add(lambda P, a=V(p), b=V(q): sd_cono(P, a, b, 0.3, 0.26), 'hierro_g', 0.0, 'gancho', 'raiz')


def _soporte(e, arma):
    puno, hoja = envainar.espalda(arma)[:2]
    import personaje_pesadas as pesadas
    placa, horquillas = pesadas.de(arma).SOPORTE if pesadas.de(arma) else (4.6, (2.6, 6.6))
    a, d = V(puno), _u(hoja)
    w = _u(np.cross(d, (0.0, 1.0, 0.0)))    # hacia los lados de la hoja
    caja = lambda c, m, mat: e.add(lambda P: sd_caja(P, c, (w, np.cross(d, w), d), m, 0.25), mat, 0.0, 'soporte', 'torso')
    caja(a + d * placa + V((0, 1.15, 0)), (1.0, 0.45, 2.9), 'correa')   # la placa de cuero, entre la hoja y la espalda
    for k in horquillas:   # las dos horquillas: la hoja pasa entre sus puntas
        for s in (1, -1):
            c = a + d * k
            p, q = c + w * 0.7 * s + V((0, 1.1, 0)), c + w * 1.3 * s + V((0, -0.2, 0))
            r = c + w * 1.05 * s + V((0, -1.0, 0))
            for i, j in ((p, q), (q, r)):
                e.add(lambda P, i=i, j=j: sd_cono(P, i, j, 0.34, 0.3), 'hierro_g', 0.0, 'soporte', 'torso')


def poner(e, arma):
    """Lo que el arma necesita para colgar. Se pone con el arma guardada Y con ella en la mano."""
    a = escudos.base(arma)
    if not a:
        return
    if a in ('dos', 'arco', 'ballesta') or escudos.tam(arma):   # el soporte de la espalda (el escudo cuelga de la misma correa)
        _cinta(e, 'torso', (0.0, 0.0, 11.1), (0.73, 0.0, 0.68), 0.42, 0.3, 'correa', 'bandolera',
               lambda x: x[5] == 'torso' and x[2] not in ('pelo', 'cabeza') and not x[1].startswith('pelo'))
    if a == 'dos':
        _soporte(e, arma)
        return
    if a == 'arco':
        arco.carcaj(e)
        return
    if a == 'ballesta':   # (25/12) el carcaj de virotes en la cadera
        import personaje_ballesta
        personaje_ballesta.carcaj(e)
        return
    if a == 'punos':   # (24/12) sin arma: ni cinto ni vaina (el escudo, si lo lleva, ya cuelga de la correa)
        return
    _cinta(e, 'raiz', (0.0, 0.0, 8.7), (0.0, 0.0, 1.0), 0.42, 0.3, 'correa', 'cinto', lambda x: x[5] == 'raiz')
    if escudos.es_maza(arma):
        _gancho(e)
        if a == 'dual':
            _gancho(e, -1.0)
        return
    _vaina(e, -1, arma)
    if a == 'dual':
        _vaina(e, 1, arma)

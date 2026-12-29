# ============================================================
#  personaje_espada_hab.py -- LAS HABILIDADES DE LA ESPADA CORTA (una, y dos espadas: 'dual') del personaje nuevo (22/12,
#  hablado con el jefe):
#    quebrantador  Tajo quebrantador: de arriba a la derecha abajo en diagonal, con el cuerpo, y EMPUJA la hoja al frente (le
#                  aparta la guardia). Con dos, cada mano el suyo y empujan las dos.
#    doble         Doble tajo: dos diagonales en X. Con dos: la derecha la suya y, a su mitad, la izquierda la otra.
#    cambio        Cambio de ritmo: amaga un tajo, FRENA en seco, deja caer la punta y la rueda media vuelta hacia arriba y corta rapido
#                  de arriba. Con dos, al final corta tambien la izquierda.
#    senalar       Señalar el hueco: una X pequeña de muñeca y lo señala con la punta, quieto. Con dos, la X entre las dos.
#    tendones      Corte de tendones: rodilla en tierra, tajo BAJO a las piernas, y se levanta. Con dos, otro con la izquierda.
#  Claves como personaje_daga_hab.py: (t, derecha, izquierda, cuerpo); mano = (puño, angulo, alto), cuerpo = (giro, inclina,
#  paso, rodilla en tierra 0-1). None = la guardia de verdad. La izquierda, a su espada (dual) o libre (una).
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica
import personaje_golpes as golpes
import personaje_con_escudo as con_escudo   # (22/12) la izquierda con escudo
import personaje_piernas as piernas
import personaje_vida as vida
from personaje_mandoble_hab import PIERNAS

V = np.array
ARMAS = ('una', 'dual', 'una_pequeno', 'una_normal', 'una_grande')   # (22/12) con escudo tambien: personaje_con_escudo.py


def _es(m):
    """La mano en espejo (de la derecha a la izquierda)."""
    return ((-m[0][0], m[0][1], m[0][2]), -m[1], m[2])


def _rueda(th, puno):
    """La espada girando en la mano, de frente (0 = a su derecha, 90 arriba, 180 a su izquierda, 270 abajo)."""
    r = math.radians(th)
    d = (-math.cos(r), 0.18, math.sin(r))
    return (puno, math.atan2(d[0], d[1]), float(d[2] / max(math.hypot(d[0], d[1]), 0.15)))


# el tajo horizontal de personaje_golpes.py (la izquierda del cambio con dos, en espejo)
H = {'carga': ((-4.7, 1.6, 11.8), -2.2, 0.25), 'm1': ((-4.0, 4.3, 11.4), -1.2, 0.1), 'm2': ((-1.6, 5.7, 11.0), -0.1, 0.0), 'fin': ((1.3, 4.7, 10.7), 1.45, -0.05)}
R = {'carga': ((1.0, 4.5, 11.6), 2.0, 0.3), 'm1': ((0.0, 5.0, 11.3), 1.1, 0.1), 'm2': ((-1.8, 5.6, 11.0), 0.1, 0.0), 'fin': ((-4.6, 3.6, 10.8), -1.4, -0.05)}   # el reves
LIBRE = ((3.4, 2.6, 10.4), 0.0, 3.0)                # la izquierda sin espada, abierta para el equilibrio
ARRIBA = ((-3.6, 1.6, 14.6), -0.9, 1.3)              # el quebrantador: armada arriba a su derecha
DIAG_M = ((-2.2, 5.0, 12.8), -0.2, 0.0)
DIAG_F = ((0.8, 5.0, 9.4), 1.1, -0.6)                # y abajo a su izquierda
EMPUJA = ((-0.6, 6.8, 10.6), 0.2, 0.05)              # la hoja al frente, apartando la guardia
# señalar (22/12, el jefe): una X PEQUEÑA, de muñeca: el puño casi quieto delante y la hoja gira mucho
XS1_C = ((-1.8, 5.4, 13.0), -1.2, 1.2)               # de arriba a su derecha...
XS1_F = ((-0.6, 6.0, 11.4), 1.0, -0.8)               # ...a abajo a su izquierda
XS2_C = ((-0.4, 5.4, 13.0), 1.2, 1.2)                # de arriba a su izquierda...
XS2_F = ((-1.8, 6.0, 11.4), -1.0, -0.8)              # ...a abajo a su derecha
ENCOGE = ((-1.4, 2.4, 12.2), 0.0, 0.25)              # antes de señalar se RECOGE: el puño al pecho, la hoja ya al frente...
SENALA = ((-1.2, 7.6, 12.2), 0.0, 0.1)               # ...y la punta al enemigo de golpe, el brazo ESTIRADO (pose epica)
ARRIBA_I = ((2.0, 2.0, 14.4), 0.9, 1.3)              # doble: la segunda diagonal de la X, de arriba a su izquierda...
DIAG_MI = ((0.6, 5.0, 12.8), 0.2, 0.0)
DIAG_FI = ((-3.2, 4.8, 9.4), -1.1, -0.6)            # ...a abajo a su derecha
BAJO_C = ((-3.8, 2.0, 11.6), -1.6, 0.1)              # tendones: armada atras
BAJO_M = ((-2.6, 5.0, 7.6), -0.6, -0.1)              # baja con la rodilla
BAJO_F = ((0.6, 5.4, 7.2), 1.2, -0.1)                # a la altura de las piernas
# (22/12, el jefe: 450 grados quedaba raro) al frenar deja caer la punta y la rueda MEDIA vuelta hacia arriba, por su derecha
TWIRL = [(0.42 + 0.18 * k / 4, _rueda(-90 + 45 * k, (-2.8 + 1.2 * k / 4, 4.8, 11.6))) for k in range(5)]

CLAVES = {
    'quebrantador': {
        'una': [(0.0, None, None, None),
                (0.28, ARRIBA, LIBRE, (0.5, -0.08, -1.0, 0.0)),
                (0.44, DIAG_M, LIBRE, (0.0, 0.12, 0.6, 0.0)),
                (0.54, DIAG_F, LIBRE, (-0.45, 0.2, 1.0, 0.0)),
                (0.66, EMPUJA, LIBRE, (-0.2, 0.18, 1.2, 0.0)),
                (0.76, EMPUJA, LIBRE, (-0.2, 0.18, 1.2, 0.0)),
                (1.0, None, None, None)],
        'dual': [(0.0, None, None, None),
                 (0.22, ARRIBA, ((2.4, 3.8, 10.0), 0.4, 0.2), (0.5, -0.08, -1.0, 0.0)),
                 (0.36, DIAG_M, _es(ARRIBA), (0.0, 0.1, 0.4, 0.0)),
                 (0.44, DIAG_F, _es(DIAG_M), (-0.4, 0.18, 0.9, 0.0)),
                 (0.54, ((-2.0, 4.4, 11.0), 0.3, 0.4), _es(DIAG_F), (0.4, 0.2, 1.0, 0.0)),
                 (0.66, ((-1.2, 6.8, 10.8), 0.2, 0.05), ((1.2, 6.8, 10.2), -0.2, 0.05), (0.0, 0.18, 1.2, 0.0)),
                 (0.76, ((-1.2, 6.8, 10.8), 0.2, 0.05), ((1.2, 6.8, 10.2), -0.2, 0.05), (0.0, 0.18, 1.2, 0.0)),
                 (1.0, None, None, None)]},
    'doble': {
        # (22/12, el jefe) dos tajos en diagonal que hacen una X: de arriba a su derecha abajo, y de arriba a su izquierda abajo
        'una': [(0.0, None, None, None),
                (0.14, ARRIBA, LIBRE, (0.5, -0.08, -1.0, 0.0)), (0.24, DIAG_M, LIBRE, (0.0, 0.12, 0.6, 0.0)),
                (0.3, DIAG_F, LIBRE, (-0.45, 0.2, 1.0, 0.0)), (0.36, DIAG_F, LIBRE, (-0.45, 0.2, 1.0, 0.0)),
                (0.48, ARRIBA_I, LIBRE, (-0.5, -0.05, 0.6, 0.0)), (0.58, DIAG_MI, LIBRE, (0.0, 0.12, 0.9, 0.0)),
                (0.64, DIAG_FI, LIBRE, (0.45, 0.2, 1.1, 0.0)), (0.78, DIAG_FI, LIBRE, (0.45, 0.2, 1.1, 0.0)),
                (1.0, None, None, None)],
        # con dos: la derecha su diagonal y, a su mitad, la izquierda la suya en espejo: la X entre las dos
        'dual': [(0.0, None, None, None),
                 (0.14, ARRIBA, ((2.4, 3.8, 10.0), 0.4, 0.2), (0.5, -0.08, -1.0, 0.0)),
                 (0.26, DIAG_M, _es(ARRIBA), (0.1, 0.1, 0.4, 0.0)),
                 (0.34, DIAG_F, _es(DIAG_M), (-0.3, 0.18, 1.0, 0.0)),
                 (0.42, DIAG_F, _es(DIAG_F), (0.3, 0.2, 1.0, 0.0)),
                 (0.66, DIAG_F, _es(DIAG_F), (0.3, 0.2, 1.0, 0.0)), (1.0, None, None, None)]},
    'cambio': {
        'una': [(0.0, None, None, None),
                (0.16, ((-4.2, 2.4, 12.0), -1.8, 0.2), LIBRE, (0.45, -0.05, -0.6, 0.0)),
                (0.26, ((-3.4, 4.6, 11.4), -0.9, 0.1), LIBRE, (0.2, 0.06, 0.2, 0.0)),        # el amago... y FRENA
                (0.33, ((-3.0, 4.6, 11.5), -0.8, 0.1), LIBRE, (0.2, 0.04, 0.2, 0.0))]
               + [(t, m, LIBRE, (0.15, 0.04, 0.2, 0.0)) for t, m in TWIRL]                     # la rueda: acaba arriba
               + [(0.64, ARRIBA, LIBRE, (0.3, -0.05, 0.3, 0.0)),
                  (0.7, DIAG_M, LIBRE, (0.0, 0.14, 0.8, 0.0)), (0.76, DIAG_F, LIBRE, (-0.45, 0.2, 1.1, 0.0)),
                  (0.86, DIAG_F, LIBRE, (-0.45, 0.2, 1.1, 0.0)), (1.0, None, None, None)]},
    'senalar': {
        # (22/12, el jefe) una X pequeña y de muñeca (no dos tajos del mismo lado), y MAS DE 1 s señalando con el brazo estirado
        'una': [(0.0, None, None, None),
                (0.1, XS1_C, LIBRE, (0.3, 0.0, -0.3, 0.0)), (0.17, XS1_F, LIBRE, (-0.2, 0.1, 0.5, 0.0)),
                (0.21, XS1_F, LIBRE, (-0.2, 0.1, 0.5, 0.0)),
                (0.3, XS2_C, LIBRE, (-0.1, 0.02, 0.4, 0.0)), (0.37, XS2_F, LIBRE, (0.25, 0.1, 0.6, 0.0)),
                (0.41, XS2_F, LIBRE, (0.25, 0.1, 0.6, 0.0)),
                (0.47, ENCOGE, ((2.6, 3.0, 11.2), 0.6, 0.4), (0.5, -0.06, -0.5, 0.25)),            # se encoge...
                (0.52, ENCOGE, ((2.6, 3.0, 11.2), 0.6, 0.4), (0.55, -0.06, -0.5, 0.25)),
                (0.56, SENALA, ((3.8, 0.4, 10.2), 0.0, 3.0), (-0.5, 0.16, 1.3, 0.0)),            # ...y se estira hacia el
                (0.96, SENALA, ((3.8, 0.4, 10.2), 0.0, 3.0), (-0.5, 0.16, 1.3, 0.0)),
                (1.0, None, None, None)],
        # con dos: la derecha su diagonal y la izquierda la otra en espejo (la X pequeña entre las dos), y señala la derecha
        'dual': [(0.0, None, None, None),
                 (0.1, XS1_C, ((2.4, 3.8, 10.0), 0.4, 0.2), (0.3, 0.0, -0.3, 0.0)),
                 (0.17, XS1_F, _es(XS1_C), (0.0, 0.1, 0.5, 0.0)),
                 (0.24, XS1_F, _es(XS1_F), (0.1, 0.1, 0.6, 0.0)),
                 (0.3, XS1_F, _es(XS1_F), (0.1, 0.1, 0.6, 0.0)),
                 (0.36, ENCOGE, _es(ENCOGE), (0.5, -0.06, -0.5, 0.25)),
                 (0.42, ENCOGE, _es(ENCOGE), (0.55, -0.06, -0.5, 0.25)),
                 (0.48, SENALA, ((3.6, 1.0, 10.4), 0.6, 0.6), (-0.5, 0.16, 1.3, 0.0)),
                 (0.94, SENALA, ((3.6, 1.0, 10.4), 0.6, 0.6), (-0.5, 0.16, 1.3, 0.0)), (1.0, None, None, None)]},
    'tendones': {
        'una': [(0.0, None, None, None),
                (0.25, BAJO_C, LIBRE, (0.5, 0.05, -0.6, 0.3)),
                (0.42, BAJO_M, ((3.6, 2.4, 8.6), 0.0, 3.0), (0.2, 0.3, 0.0, 1.0)),
                (0.5, BAJO_F, ((3.6, 2.4, 8.6), 0.0, 3.0), (-0.4, 0.32, 0.0, 1.0)),
                (0.62, BAJO_F, ((3.6, 2.4, 8.6), 0.0, 3.0), (-0.4, 0.32, 0.0, 1.0)),
                (0.78, ((-2.0, 4.6, 10.6), 0.6, 0.2), LIBRE, (-0.1, 0.12, 0.0, 0.3)),
                (1.0, None, None, None)],
        'dual': [(0.0, None, None, None),
                 (0.22, BAJO_C, ((2.4, 3.8, 10.0), 0.4, 0.2), (0.5, 0.05, -0.6, 0.3)),
                 (0.38, BAJO_M, ((3.4, 2.6, 9.6), 1.4, 0.1), (0.2, 0.3, 0.0, 1.0)),
                 (0.46, BAJO_F, _es(BAJO_C), (-0.3, 0.32, 0.0, 1.0)),
                 (0.54, ((-2.4, 4.4, 8.6), 0.6, 0.0), _es(BAJO_M), (0.2, 0.32, 0.0, 1.0)),
                 (0.62, ((-2.4, 4.4, 8.6), 0.6, 0.0), _es(BAJO_F), (0.4, 0.32, 0.0, 1.0)),
                 (0.72, ((-2.4, 4.4, 8.6), 0.6, 0.0), _es(BAJO_F), (0.4, 0.32, 0.0, 1.0)),
                 (0.86, ((-2.0, 4.6, 10.6), 0.6, 0.2), ((2.4, 3.8, 10.4), 0.3, 0.2), (0.0, 0.12, 0.0, 0.3)),
                 (1.0, None, None, None)]},
}
CLAVES['cambio']['dual'] = [(t, d, ((2.4, 3.8, 10.0), 0.4, 0.2) if t and t < 0.72 else i, c) for t, d, i, c in CLAVES['cambio']['una'][:-3]] + [
    (0.76, DIAG_F, _es(H['carga']), (-0.45, 0.2, 1.1, 0.0)), (0.82, DIAG_F, _es(H['m2']), (0.0, 0.2, 1.1, 0.0)),
    (0.88, ((-1.6, 4.4, 10.8), 0.6, 0.2), _es(H['fin']), (0.45, 0.18, 1.0, 0.0)), (1.0, None, None, None)]
# (22/12) LOS NODOS DEL DOBLE TAJO: "un tajo mas si hay uno solo" y "golpes por enemigo" (hasta 2 mas): doble_3 y doble_4.
# Tras la X, el tercero de lado a lado (de su derecha a su izquierda) y el cuarto, el reves de vuelta. Con dos espadas, el
# tercero con la derecha y el cuarto con la izquierda, que arranca a mitad del de la derecha. Claves en FOTOGRAMAS (t = f / n).
_HB = [('carga', (0.6, -0.05, -0.4, 0.0)), ('m1', (0.24, 0.08, 0.6, 0.0)), ('m2', (0.2, 0.14, 1.0, 0.0)), ('fin', (-0.5, 0.16, 1.0, 0.0))]
_RB = [('carga', (-0.55, 0.1, 1.0, 0.0)), ('m1', (-0.2, 0.12, 1.0, 0.0)), ('m2', (0.15, 0.14, 1.0, 0.0)), ('fin', (0.45, 0.16, 1.0, 0.0))]
_PASO = (0.0, 1.5, 2.5, 4.0)   # cuando llega a cada clave del tajo, desde que empieza


def _mas(base, n0, n, cortes, fin_quieto):
    """Las claves de 'base' (en t de un gesto de n0) hasta su ultimo golpe, en fotogramas, mas los cortes nuevos."""
    k = [(t * n0, d, i, c) for t, d, i, c in base if t <= 0.66]
    for f, mano, tajo, cuerpo in cortes:
        for (clave, cb), df in zip(cuerpo, _PASO):
            k.append((f + df, tajo[clave] if mano == 'd' else None, _es(tajo[clave]) if mano == 'i' else None, cb))
    k.sort(key=lambda x: x[0])
    ult_d = next(x[1] for x in reversed(k) if x[1]); ult_i = next((x[2] for x in reversed(k) if x[2]), None)
    out, d, i = [], None, None
    for f, dd, ii, c in k:   # cada mano sigue donde estaba mientras la otra corta
        d = dd or d; i = ii or i
        if out and abs(out[-1][0] - f) < 1e-6:
            out.pop()   # las dos manos en el mismo fotograma: una sola clave con las dos
        out.append((f, d, i if i else LIBRE, c))
    out.append((fin_quieto, ult_d, ult_i or LIBRE, out[-1][3]))
    return out


def _a_t(k, n):
    return [(0.0, None, None, None)] + [(f / n, d, i, c) for f, d, i, c in k[1:]] + [(1.0, None, None, None)]


_D1 = CLAVES['doble']['una']; _D2 = CLAVES['doble']['dual']
CLAVES['doble_3'] = {'una': _a_t(_mas(_D1, 22, 30, [(16.5, 'd', H, _HB)], 23), 30),
                     'dual': _a_t(_mas(_D2, 22, 24, [(11, 'd', H, _HB)], 17), 24)}
CLAVES['doble_4'] = {'una': _a_t(_mas(_D1, 22, 36, [(16.5, 'd', H, _HB), (21.5, 'd', R, _RB)], 28), 36),
                     'dual': _a_t(_mas(_D2, 22, 29, [(11, 'd', H, _HB), (13.5, 'i', H, [(c, (-g, i, p, r)) for c, (g, i, p, r) in _HB])], 20), 29)}
FOTOGRAMAS = {'quebrantador': 14, 'doble': 22, 'doble_3': 30, 'doble_4': 36, 'cambio': 26, 'senalar': 44, 'tendones': 16}
FOTOGRAMAS_DUAL = {'quebrantador': 16, 'doble': 22, 'doble_3': 24, 'doble_4': 29, 'cambio': 28, 'senalar': 44, 'tendones': 18}
MS = {'quebrantador': 60, 'doble': 60, 'doble_3': 60, 'doble_4': 60, 'dual:doble_3': 60, 'dual:doble_4': 60, 'cambio': 55, 'senalar': 60, 'tendones': 60,
      'dual:quebrantador': 55, 'dual:doble': 60, 'dual:cambio': 55, 'dual:senalar': 60, 'dual:tendones': 55}


def _guardias(arma, X, mano):
    R_, o = X['raiz']
    def de(h, m):
        q = R_.T @ (aplica(X[h], m) - o)
        y = R_.T @ X[h][0] @ V((0.0, 1.0, 0.0))
        return q, math.atan2(y[0], y[1]), float(y[2] / max(math.hypot(y[0], y[1]), 0.15))
    i = de('espada_i', mano(1)) if arma == 'dual' else (R_.T @ (aplica(X['antebrazo_i'], mano(1)) - o), 0.0, 3.0)
    return de('espada', mano(-1)), i, (0.0, 0.0, 0.0, 0.0)


def _en(claves, t, g):
    plano = lambda k: [*V(k[1][0] if k[1] else g[0][0]), *(k[1] or g[0])[1:], *V(k[2][0] if k[2] else g[1][0]), *(k[2] or g[1])[1:], *(k[3] or g[2])]
    filas = [(k[0], plano(k)) for k in claves]
    v = [tramos(t, [(f[0], f[1][j]) for f in filas]) for j in range(14)]
    return (V(v[0:3]), v[3], v[4]), (V(v[5:8]), v[8], v[9]), v[10:14]


def pose(nombre, arma, t, POSE, ik, X_guardia, claves=None, fam='espada', cuerpo0=(0.0, 0.0, 0.0, 0.0), preferido=(-0.75, 0.1, -0.7, 0.0)):
    """(22/12) claves/fam/cuerpo0: otra arma con el mismo motor (el estoque, personaje_estoque_hab.py); cuerpo0, su guardia."""
    mano = ik[1]
    g = _guardias(arma, X_guardia, mano)
    k_ = claves if claves is not None else CLAVES[nombre]['dual' if arma == 'dual' and 'dual' in CLAVES[nombre] else 'una']
    d, i, (giro, inclina, k, r) = _en(k_, t, (g[0], g[1], cuerpo0))
    base = {c: piernas.GUARDIA[c] + (((golpes.FONDO if k > 0 else golpes.CARGA)[c]) - piernas.GUARDIA[c]) * min(abs(k), 1.0) for c in piernas.GUARDIA}
    base = {c: base[c] * (1 - r) + PIERNAS['rodilla'][c] * r for c in base}
    p = POSE(giro=giro, mira=giro, inclina=inclina, **base)
    p['espada_T'] = golpes._coloca(p, d[0], d[1], d[2], mano(-1))
    p['adelanta_d'] = 1.0
    p['_ik'] = True
    p['_codo_abajo_d'] = fam == 'estoque' or (fam == 'maza' and con_escudo.lleva(arma))   # (24/12) la maza con escudo: el codo se doblaba hacia dentro al empujar
    golpes._agarra(p, 'd', -1, 'espada', ik, preferido)   # (22/12) el estoque, con el codo abajo: el suyo
    if arma == 'dual':
        p['adelanta_i'] = 1.0
        p['espada_i_T'] = golpes._coloca(p, i[0], i[1], i[2], mano(1))
        golpes._agarra(p, 'i', 1, 'espada_i', ik)
    elif con_escudo.lleva(arma):   # la izquierda lleva el escudo
        con_escudo.poner(p, fam, nombre, arma, t)
    else:
        p['mano_i_T'] = golpes._coloca(p, i[0], i[1], i[2], mano(1))
        golpes._agarra(p, 'i', 1, 'mano_i', ik)
    p['_rodilla'] = r > 0.05
    return p


def apoyar(p, huesos_base):
    """Con la rodilla en tierra, posar (el muñeco baja hasta lo que toca el suelo); si no, de pie como los golpes."""
    return vida.posar(p, huesos_base) if p.get('_rodilla') else piernas.apoyar(p, huesos_base)


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = ((FOTOGRAMAS_DUAL.get(n, f) if arma == 'dual' else f), hacer(n))

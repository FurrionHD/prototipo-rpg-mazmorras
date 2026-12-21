# ============================================================
#  personaje_envainar.py -- EL ARMA GUARDADA Y EL DESENVAINAR del personaje 3D (21/12). Los sitios, los del juego: la de una
#  mano a la cadera DERECHA (con dos, una en cada una), la de dos manos cruzada a la espalda y el escudo a la espalda.
#  Al desenvainar manda el arma, como en el mandoble: primero la mano va a la empuñadura, despues tira de ella y la hoja
#  sale en arco hasta la guardia. Las manos la siguen por la IK; mientras no han llegado, se mezclan con el brazo caido.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica, comp, sobre, rx, ry, rz
from personaje_mandoble import transformada, AGARRE_I, GUARDIA as GUARDIA_DOS
import personaje_escudo as escudos
import personaje_vida as vida

V = np.array
# (la mano en la empuñadura, hacia donde cae la hoja)
CADERA = ((-3.4, -0.9, 9.2), (-0.26, -0.42, -0.87))   # la punta atras y hacia fuera
CADERA_GRANDE = ((-3.4, 0.2, 9.0), (-0.2, 0.05, -0.97))   # con el escudo puerta a la espalda, la vaina cae recta: si no lo cruza
CADERA_MAZA = ((-3.5, 0.1, 6.6), (0.0, -0.08, -1.0))   # cuelga a plomo del gancho, por la lazada
ESPALDA = ((-3.3, -3.2, 14.2), (0.62, -0.1, -0.78))
ESCUDO_ESPALDA = {'pequeno': (0.0, -2.75, 10.8), 'normal': (0.0, -2.75, 10.9), 'grande': (0.0, -3.7, 10.0)}


def cadera(arma):
    if escudos.es_maza(arma):
        return CADERA_MAZA
    return CADERA_GRANDE if escudos.tam(arma) == 'grande' else CADERA


def _espejo(par):
    return tuple((-v[0], v[1], v[2]) for v in par)


def colgar(X, p):
    """Los huesos de las vainas (el jefe: "la vaina va tiesa"): cuelgan del cinto por la boca. La pierna de ese lado se las
    lleva a medias, al girar el tronco la punta se queda atras, y en el aire o corriendo se levanta."""
    for s, n in ((-1, 'd'), (1, 'i')):
        m = p['muslo_' + n]
        a = 0.3 * m + (0.12 * max(p['sube'], 0.0)) - 0.3 * max(p['inclina'], 0.0)
        if escudos.tam(p['arma']) == 'grande':
            a = min(a, 0.0)   # el escudo de la espalda no la deja ir atras
        c = V((-CADERA[0][0] * s, CADERA[0][1], CADERA[0][2]))
        X['vaina_' + n] = comp(X['raiz'], sobre(c, rz(-0.55 * p['giro']) @ rx(max(min(a, 0.2), -0.45)) @ ry(-0.1 * m * s)))


def guardar(X, p, mano):
    """Pone los huesos del arma y del escudo guardados."""
    a = escudos.base(p['arma'])
    if a == 'dos':
        X['espada'] = comp(X['torso'], transformada(*ESPALDA, mano(-1)))
    else:
        X['espada'] = comp(X['raiz' if escudos.es_maza(p['arma']) else 'vaina_d'], transformada(*cadera(p['arma']), mano(-1)))
        X['espada_i'] = comp(X['vaina_i'], transformada(*_espejo(CADERA), mano(1)))
    t = escudos.tam(p['arma'])
    if t:
        baja = 1.7 * min(p.get('caida', 0.0), 0.0) if t == 'grande' else 0.0   # caido de espaldas, la puerta se corre hacia los pies: no cabe con la cabeza
        X['escudo'] = comp(X['torso'], escudos.colocar(V(ESCUDO_ESPALDA[t]) + V((0.0, 0.0, baja)), math.pi))


ATRAS_CODO = (0.45, 0.5, -0.9, 0.0)   # a la cadera se va con el codo HACIA ATRAS (sin esto lo levantaba de lado)
# (t, puño, hoja) en el tronco; el ultimo, la guardia, se añade aparte
SACA_UNA = [(0.0, *CADERA), (0.3, *CADERA), (0.45, (-3.7, 1.2, 11.3), (-0.12, -0.35, -0.93)),
            (0.6, (-3.6, 3.6, 11.2), (-0.2, 0.75, -0.62)), (0.76, (-3.2, 4.2, 10.8), (-0.12, 0.9, 0.42))]
SACA_DOS = [(0.0, *ESPALDA), (0.3, *ESPALDA), (0.45, (-3.9, -0.9, 16.6), (0.2, -0.75, -0.62)),
            (0.58, (-4.5, 1.7, 15.4), (-0.35, -0.75, 0.55)), (0.76, (-1.6, 3.8, 13.2), (-0.55, -0.05, 0.83))]


def _camino(claves, fin, t, m):
    k = list(claves) + [(1.0, *fin)]
    q = [V([tramos(t, [(c[0], c[n][j]) for c in k]) for j in range(3)]) for n in (1, 2)]
    return transformada(q[0], q[1], m)


def _suave(t, a, b):
    u = min(max((t - a) / (b - a), 0.0), 1.0)
    return u * u * (3 - 2 * u)


def _mezclar(p, n, antes, w):
    for c in ('brazo', 'abre', 'codo', 'gira'):
        k = c + '_' + n
        p[k] = antes.get(k, 0.0) * (1 - w) + p.get(k, 0.0) * w


def _angulos(p, n):
    return tuple(p.get(c + '_' + n, 0.0) for c in ('brazo', 'abre', 'codo', 'gira'))


def desenvainar(arma, t, guardia, huesos, mano, puntos, no_pisar, resolver):
    """La pose entera del instante t. 'guardia' = la pose de guardia de esa arma, ya resuelta (con sus angulos)."""
    a, e = escudos.base(arma), escudos.tam(arma)
    w = _suave(t, 0.3, 0.9)
    p = dict(guardia)
    for c in ('espada_T', 'espada_i_T', 'escudo_T'):
        p.pop(c, None)
    for c in vida.QUIETO:   # el cuerpo, de estar quieto a la guardia
        p[c] = vida.QUIETO[c] * (1 - w) + guardia.get(c, 0.0) * w
    for n in 'di':
        p['adelanta_' + n] = guardia.get('adelanta_' + n, 0.0) * _suave(t, 0.1, 0.6)
    p.update(respira=0.0, giro=0.22 * math.sin(math.pi * _suave(t, 0.0, 0.8)), _ik=True, _ik_escudo=True)
    X = huesos(guardia)
    inv = lambda h: (X['torso'][0].T @ X[h][0], X['torso'][0].T @ (X[h][1] - X['torso'][1]))
    fin = lambda h, m: ((lambda T: (aplica(T, m), T[0] @ V((0.0, 1.0, 0.0))))(inv(h)))
    caido = dict(p)
    agarra = lambda n, s, hueso, punto, desde, hasta: (
        resolver(p, huesos, lambda Y: aplica(Y[hueso], punto), lambda Y: aplica(Y['antebrazo_' + n], mano(s)),
                 lambda Y: puntos(Y, s), no_pisar, lado=n, preferido=_angulos(guardia, n) if t > 0.7 or a == 'dos' else ATRAS_CODO),
        _mezclar(p, n, caido, _suave(t, desde, hasta)))
    m = mano(-1)
    saca = SACA_DOS if a == 'dos' else [(c[0], *cadera(arma)) for c in SACA_UNA[:2]] + SACA_UNA[2:]
    if escudos.es_maza(arma):   # sube un poco para soltar la lazada del gancho
        saca = [(0.0, *CADERA_MAZA), (0.3, *CADERA_MAZA), (0.44, (-3.8, 0.9, 9.2), (-0.1, 0.1, -1.0))] + SACA_UNA[3:]
    p['espada_T'] = _camino(saca, fin('espada', m), t, m)
    if a == 'dual':
        p['espada_i_T'] = _camino([(c[0], *_espejo(c[1:])) for c in SACA_UNA], fin('espada_i', mano(1)), t, mano(1))
    if e:
        c0, (c1, g1, i1) = V(ESCUDO_ESPALDA[e]), escudos.GUARDIA[e]
        k = lambda *v: tramos(t, list(zip((0.0, 0.3, 0.55, 0.78, 1.0), v)))
        lado = V((6.1, 0.6, c1[2]))
        p['escudo_T'] = escudos.colocar([k(c0[j], c0[j], lado[j], c1[j] + (0.8 if j == 0 else 0.3 if j == 1 else 0), c1[j]) for j in range(3)],
                                        k(math.pi, math.pi, 1.65, 0.7, g1), i1 * w)
    agarra('d', -1, 'espada', m, 0.0, 0.28)
    if a == 'dos':
        agarra('i', 1, 'espada', m + V((0.0, -AGARRE_I, 0.0)), 0.55, 0.85)
    elif a == 'dual':
        agarra('i', 1, 'espada_i', mano(1), 0.0, 0.28)
    elif e:
        agarra('i', 1, 'escudo', escudos.ASA, 0.42, 0.57)
    return p

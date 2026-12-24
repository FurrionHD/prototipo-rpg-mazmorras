# ============================================================
#  personaje_brazo_ik.py -- LOS BRAZOS AL PUÑO del mandoble (los dos desde el 18/12 noche: manda el arma) (18/12/2026). Busca los angulos del brazo (adelante,
#  abrir, codo y giro del antebrazo) para que la mano caiga en el puño, con el CODO FUERA del pecho (el jefe: "parece
#  metido dentro del cuerpo"). Busqueda en rejilla y despues a pasos cada vez mas cortos: son 4 numeros y la cinematica
#  es una cuenta de matrices, va sobrada.
# ============================================================
import numpy as np

LIMITES = {'brazo': (-3.2, 0.6), 'abre': (-1.0, 1.2), 'codo': (-2.4, 0.0), 'gira': (-1.6, 1.6)}


def _codo_arriba(X, pts, m, lado):
    """(22/12, el jefe: "el codo se dobla para el lado que no es") lo que el codo se sale hacia ARRIBA o hacia DENTRO
    (cruzando el pecho) de la linea hombro-mano, medido en el tronco."""
    s = 1.0 if lado == 'i' else -1.0
    T = X['brazo_' + lado]
    h = T[0] @ np.array((3.05 * s, 0.0, 12.5)) + T[1]   # el hombro (HOMBRO de personaje_prueba_sdf)
    R = X['torso'][0]
    hl, cl, ml = R.T @ h, R.T @ pts[0], R.T @ m
    u = (ml - hl) / max(np.linalg.norm(ml - hl), 1e-6)
    dv = (cl - hl) - u * float((cl - hl) @ u)
    return 3.0 * (max(float(dv[2]) + 0.2, 0.0) ** 2 + max(-s * float(dv[0]) + 0.2, 0.0) ** 2)


def _meterse(X, puntos, cuerpos):
    # cuanto se meten los puntos del brazo en el tronco y la cabeza (cada uno: hueso, centro, radios agrandados)
    total = 0.0
    for hueso, c, r in cuerpos:
        T = X[hueso]
        for pt in puntos:
            loc = np.linalg.solve(T[0], pt - T[1])
            q = np.sqrt((((loc - c) / r) ** 2).sum())
            total += max(0.0, 1.0 - q)
    return total


def resolver(p, huesos, objetivo, mano, brazo_pts, cuerpos, lado='i', preferido=None, extra=None):
    """brazo_pts(X): puntos del brazo (codo, antebrazo, mano) en el mundo; cuerpos: [(hueso, centro, radios)] que el
    brazo no puede pisar (con los radios ya agrandados por el grueso del brazo). lado: 'i' o 'd'. preferido: angulos
    (brazo, abre, codo, gira) hacia los que tira un poco, para que de un fotograma al siguiente el codo no salte a otra
    solucion (el jefe: "es literal un teletransporte")."""
    p['_ik'] = True
    CLAVES = tuple(c + '_' + lado for c in ('brazo', 'abre', 'codo', 'gira'))
    LIM = [LIMITES[c] for c in ('brazo', 'abre', 'codo', 'gira')]
    pref = np.array(preferido if preferido is not None else (0.0, 0.0, 0.0, 0.0))
    tira = 0.0 if preferido is None else 0.02
    abajo = p.get('_codo_abajo_' + lado, False)   # (22/12, el estoque) que el codo no se salga hacia arriba

    def coste(v):
        q = dict(p); q.update(zip(CLAVES, v))
        X = huesos(q)
        d = np.linalg.norm(mano(X) - objetivo(X))
        return (d * d + 60.0 * _meterse(X, brazo_pts(X), cuerpos) + 0.02 * v[3] ** 2
                + tira * float(((np.array(v) - pref) ** 2).sum()) + (_codo_arriba(X, brazo_pts(X), mano(X), lado) if abajo else 0.0)
                + (extra(X) if extra else 0.0))   # (24/12) extra: lo que pida quien llama (el escudo: el antebrazo por detras de la chapa)

    def bajar(mejor, mc, paso=0.2):
        while paso > 0.005:
            mejoro = False
            for i in range(4):
                for sg in (1, -1):
                    v = list(mejor); v[i] = float(np.clip(v[i] + sg * paso, *LIM[i]))
                    k = coste(v)
                    if k < mc:
                        mejor, mc, mejoro = v, k, True
            if not mejoro:
                paso *= 0.5
        return mejor, mc

    def falta(v):
        q = dict(p); q.update(zip(CLAVES, v))
        X = huesos(q)
        return np.linalg.norm(mano(X) - objetivo(X))

    # (18/12 noche, el jefe: "esta inquieto" y "le dan espasmos en el codo") CONTINUIDAD: con una postura de partida se
    # AJUSTA desde ella, a pasos cortos (asi el codo sigue en la misma solucion de un fotograma al siguiente). La rejilla
    # entera solo si desde ahi no llega.
    if preferido is not None:
        mejor, mc = bajar([float(x) for x in pref], coste(list(pref)), 0.1)
        if falta(mejor) < 0.45:
            p.update(zip(CLAVES, mejor))
            return
    mejor, mc = None, 1e9
    for a in np.linspace(-3.0, 0.4, 9):
        for b in np.linspace(-0.9, 1.0, 6):
            for c in np.linspace(-2.2, -0.1, 6):
                for g in (-1.2, -0.6, 0.0, 0.6, 1.2):   # el giro del brazo tambien: sin el caia en minimos falsos
                    v = [a, b, c, g]
                    k = coste(v)
                    if k < mc:
                        mejor, mc = v, k
    mejor, mc = bajar(mejor, mc)
    p.update(zip(CLAVES, mejor))

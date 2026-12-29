# ============================================================
#  personaje_arco.py -- EL ARCO del personaje 3D (21/12): el arma, la flecha, el CARCAJ y sus poses. Idea del jefe: la
#  flecha se COGE del carcaj, y al acabar el disparo coge la SIGUIENTE; asi en guardia siempre la tiene puesta en la cuerda
#  y el disparo sale enseguida.
#  El arco va en la izquierda, suelto en el tronco ('arco_T'), y las manos lo siguen por la IK. Su hueso: el agarre en el
#  origen, +Y hacia donde apunta y +Z hacia la pala de arriba. La flecha tiene el suyo: el culatin en el origen y +Y a la punta.
#  Los puntos de las claves estan en el cuerpo SIN girar (+Y = el blanco): asi la mano cae donde se escribio aunque el tronco gire.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica, comp, sobre, rx, rz, sd_cono, sd_elipsoide
import personaje_piernas as piernas
import personaje_vida as vida
import personaje_municion as municion   # (25/12) las flechas de la municion cargada

V = np.array
MAT = {'pluma': [(0.50, 0.10, 0.10), (0.78, 0.18, 0.15), (0.95, 0.36, 0.28)],
       'hilo': [(0.62, 0.60, 0.52), (0.82, 0.80, 0.72), (0.95, 0.94, 0.88)],
       'arco': [(0.42, 0.23, 0.11), (0.66, 0.40, 0.19), (0.85, 0.59, 0.32)],
       'asta': [(0.55, 0.42, 0.25), (0.78, 0.63, 0.40), (0.92, 0.80, 0.56)]}
MEDIO, CURVA, CURVA_TENSO, LARGO = 6.3, 1.7, 2.7, 8.0
CARCAJ = (V((-3.0, -2.9, 14.0)), V((0.62, -0.06, -0.78)))   # la boca, tras el hombro derecho, y hacia donde cae
ESPALDA = ((0.6, -4.7, 10.8), (-0.66, 0.0, 0.75), (0.75, 0.0, 0.66))   # centro, f (la panza, de lado: plano a la espalda), e
CAMARA = (0.0, -1.0, 0.0)


def _u(v):
    v = V(v, dtype=float)
    return v / np.linalg.norm(v)


def _marco(centro, f, e):
    f = _u(f); e = V(e, dtype=float); e = _u(e - f * float(e @ f))
    return (np.column_stack((np.cross(f, e), f, e)), V(centro, dtype=float))


def _al_tronco(p, T):
    """De 'el cuerpo sin girar' al tronco de esa pose."""
    R, o = sobre(V((0.0, 0.0, 8.0)), rz(p['giro']) @ rx(p['inclina']))
    return (R.T @ T[0], R.T @ (T[1] - o))


def culatin(p):
    """Donde esta el medio de la cuerda, en el hueso del arco."""
    k = p.get('tensa', 0.0)
    return V((0.0, -(CURVA + (p.get('tiron', CURVA) - CURVA) * k), 0.0))


# ---------- LOS HUESOS ----------
def huesos(X, p, mano):
    if p.get('guardada'):
        X['arco'] = comp(X['torso'], _marco(*ESPALDA))
        return
    if p.get('arco_T') is not None:
        X['arco'] = comp(X['torso'], p['arco_T'])
    else:   # andando: cuelga de la izquierda, la flecha hacia el suelo
        X['arco'] = comp(X['antebrazo_i'], (rx(0.9 - 0.75 * p['brazo_i'] - p['codo_i']) @ rz(-0.15), mano(1)))
    if p.get('flecha_T') is not None:
        X['flecha'] = comp(X['torso'], p['flecha_T'])
    else:
        X['flecha'] = comp(X['arco'], (np.eye(3), culatin(p)))


# ---------- LAS FORMAS ----------
def _flecha(e, h):
    if municion.activa():   # (25/12) la de la municion cargada (personaje_municion.py)
        return municion.flecha(e, h, LARGO)
    e.add(lambda P: sd_cono(P, V((0, 0.0, 0)), V((0, LARGO - 0.8, 0)), 0.46, 0.46), 'asta', 0.0, 'flecha', h)
    e.add(lambda P: sd_cono(P, V((0, LARGO - 1.0, 0)), V((0, LARGO + 0.3, 0)), 0.75, 0.15), 'acero', 0.0, 'flecha', h)
    e.add(lambda P: sd_elipsoide(P, V((0, 1.0, 0)), V((0.8, 1.1, 0.8))), 'pluma', 0.0, 'flecha', h)


def poner(e, p):
    k = p.get('tensa', 0.0)
    c = CURVA + (CURVA_TENSO - CURVA) * k
    m = MEDIO - 0.5 * k
    ad = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, 'arco')
    ad((0, 0, -0.95), (0, 0, 0.95), 0.6, 0.6, 'cuero', 'arco')
    for s in (1, -1):
        q = [(0, -c * u * u, s * m * u) for u in (0.12, 0.4, 0.7, 1.0)]
        for i in range(3):
            ad(q[i], q[i + 1], 0.82 - 0.11 * i, 0.71 - 0.11 * i, 'arco', 'arco')
        ad(q[3], (0, -c + 0.55, s * (m + 0.75)), 0.5, 0.4, 'laton', 'arco')
        n = culatin(p) if k > 0.01 else V((0.0, -c, 0.0))
        ad(q[3], n, 0.19, 0.19, 'hilo', 'cuerda')
    if p.get('flecha', True) and not p.get('guardada'):
        _flecha(e, 'flecha')


def carcaj(e):
    a, d = CARCAJ
    ad = lambda i, j, ra, rb, mat, g: e.add(lambda P, i=i, j=j: sd_cono(P, i, j, ra, rb), mat, 0.0, g, 'torso')
    ad(a + d * 0.6, a + d * 6.4, 1.0, 0.85, 'funda', 'carcaj')
    ad(a + d * 0.3, a + d * 0.5, 1.15, 1.15, 'laton', 'carcaj')
    ad(a + d * 6.3, a + d * 6.6, 0.95, 0.9, 'laton', 'carcaj')
    for x, y in ((-0.5, 0.1), (0.45, 0.3), (0.0, -0.55)):   # las plumas que asoman
        o = a + V((x, y, 0.35 * x))
        ad(o, o - d * 1.0, 0.2, 0.2, 'mango', 'flechas')
        e.add(lambda P, c=o - d * 1.5: sd_elipsoide(P, c, V((0.5, 0.45, 0.8))), 'pluma', 0.0, 'flechas', 'torso')


# ---------- LAS POSES ----------
# (centro del arco, hacia donde apunta, eje de las palas)
G = ((-0.2, 4.5, 9.7), (0.05, 1.0, -0.42), (-0.86, 0.0, 0.5))       # guardia: tumbado, la flecha puesta y hacia el suelo
TIRO = ((-1.8, 7.0, 12.6), (0.0, 1.0, 0.0), (-0.16, 0.0, 1.0))
BAJA = ((1.2, 4.9, 9.9), (0.1, 1.0, -0.25), (-0.5, 0.0, 0.86))     # mientras la derecha va al carcaj
CARA = (-1.8, 1.3, 12.6)                                            # la cuerda, a la mejilla
#        guardia  tenso  suelta  sigue   carcaj  la saca  la pone  guardia
T_T = (0.0,      0.26,  0.36,   0.46,   0.64,   0.70,    0.88,    1.0)
_ref = {}


def _k(t, claves, v):
    return tramos(t, list(zip(claves, v)))


def _kv(t, claves, v):
    return V([_k(t, claves, [q[j] for q in v]) for j in range(3)])


def _arco_en(p, m):
    p['arco_T'] = _al_tronco(p, _marco(*m))


def _manos(p, huesos_, mano, puntos, no_pisar, resolver, derecha=None, corre=0.0):
    """La izquierda al agarre ('corre' = tanto pala arriba) y la derecha a la cuerda, o a 'derecha' (en el tronco)."""
    der = (lambda Y: aplica(Y['arco'], culatin(p))) if derecha is None else (lambda Y: aplica(Y['torso'], derecha))
    for n, s, obj in (('i', 1, lambda Y: aplica(Y['arco'], V((0.0, 0.0, corre)))), ('d', -1, der)):
        resolver(p, huesos_, obj, lambda Y, n=n, s=s: aplica(Y['antebrazo_' + n], mano(s)), lambda Y, s=s: puntos(Y, s),
                 no_pisar, lado=n, preferido=_ref.get(n))
    p['_ik'] = True


def _base(POSE, giro, **mas):
    p = POSE(giro=giro, mira=giro, adelanta_i=1.0, adelanta_d=0.6, **dict(piernas.GUARDIA, **mas))
    return p


def guardia(t, POSE, *ik):
    p = _base(POSE, 0.12)
    _arco_en(p, G)
    if not _ref:
        q = dict(p); _manos(q, *ik)
        _ref.update({n: tuple(q[c + '_' + n] for c in ('brazo', 'abre', 'codo', 'gira')) for n in 'id'})
    _manos(p, *ik)
    p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    return p


def _lleva_flecha(p, t, huesos_, mano):
    """La flecha en la mano derecha, del carcaj a la cuerda."""
    a, d = CARCAJ
    R = _al_tronco(p, (np.eye(3), V((0.0, 0.0, 0.0))))[0]
    f = _u(_kv(t, (0.64, 0.70, 0.79, 0.88), (d, _u((-0.1, -0.25, -0.95)), _u((-0.3, 0.75, -0.6)), R @ _u(G[1]))))
    X = huesos_(p)
    o = X['torso'][0].T @ (aplica(X['antebrazo_d'], mano(-1)) - X['torso'][1])
    p['flecha_T'] = _marco(o, f, (0.0, 0.3, 1.0) if abs(f[2]) < 0.9 else (0.0, 1.0, 0.0))


def disparo(t, POSE, *ik, arco=None, corre=0.0, piernas_=None):
    guardia(0.0, POSE, *ik)   # deja hecha la referencia
    kk = lambda *v: _k(t, T_T, v)
    paso = dict(muslo_i=kk(-0.45, -0.62, -0.62, -0.6, -0.5, -0.48, -0.45, -0.45), muslo_d=kk(0.18, 0.38, 0.38, 0.36, 0.22, 0.2, 0.18, 0.18))
    p = _base(POSE, kk(0.12, 1.05, 1.05, 1.0, 0.4, 0.35, 0.15, 0.12), **(piernas_ or paso))
    p['inclina'] = kk(0.0, -0.05, -0.05, 0.0, 0.02, 0.02, 0.0, 0.0)
    m = [_kv(t, T_T, v) for v in zip(G, TIRO, TIRO, TIRO, BAJA, BAJA, G, G)] if arco is None else arco
    _arco_en(p, m)
    if t <= T_T[2] + 0.001 and arco is None:   # tensar: la cuerda va con la mano, de su sitio a la mejilla
        p['tensa'] = _k(t, (0.0, 0.08, T_T[1]), (0.0, 0.0, 1.0))
        p['tiron'] = float(TIRO[0][1] - CARA[1])
        _manos(p, *ik)
        return p
    # LA DERECHA: el retroceso de la suelta, por encima del hombro al carcaj, y de vuelta con la flecha a la cuerda
    a, d = CARCAJ
    al = lambda q: _al_tronco(p, (np.eye(3), V(q, dtype=float)))[1]
    cuerda = p['arco_T'][0] @ V((0.0, -CURVA, 0.0)) + p['arco_T'][1]
    boca = a - d * 1.3
    der = _kv(t, T_T[2:], (al((-2.6, 0.2, 12.7)), al((-3.6, -1.2, 12.6)), boca, boca + V((-0.7, 0.5, 1.2)), cuerda, cuerda)
              ) if t < 0.70 else _kv(t, (0.70, 0.79, 0.88, 1.0), (boca + V((-0.7, 0.5, 1.2)), V((-3.9, 2.6, 13.0)), cuerda, cuerda))
    p['flecha'] = t >= 0.63
    if t >= 0.88:
        der = None
    _manos(p, *ik, derecha=der, corre=corre)
    if der is not None and p['flecha']:
        _lleva_flecha(p, t, ik[0], ik[1])
    return p


def desenvainar(t, POSE, *ik):
    """El arco de la espalda por encima del hombro izquierdo; despues, la primera flecha (el final del disparo)."""
    w = lambda a, b: (lambda u: u * u * (3 - 2 * u))(min(max((t - a) / (b - a), 0.0), 1.0))
    k = w(0.25, 0.65)
    pi = {c: vida.QUIETO[c] * (1 - k) + piernas.GUARDIA[c] * k for c in piernas.GUARDIA}
    C = (0.0, 0.2, 0.34, 0.48)
    P1, P2 = ((4.2, -3.2, 13.6), (-0.2, 0.5, 0.85), (0.5, -0.75, 0.4)), ((3.6, 3.4, 12.6), (0.1, 1.0, 0.1), (-0.1, 0.1, 1.0))
    if t < 0.62:
        q = [_kv(t, C + (0.62,), v) for v in zip(ESPALDA, ESPALDA, P1, P2, BAJA)]
        r = min(0.63, 0.46 + 0.17 * w(0.3, 0.62))
    else:
        r = 0.63 + (t - 0.62) / 0.38 * 0.37
        q = [_kv(r, T_T[4:], v) for v in zip(BAJA, BAJA, G, G)]
    p = disparo(r, POSE, *ik, arco=q, corre=_k(t, C, (4.4, 4.4, 2.0, 0.0)), piernas_=pi)
    if t < 0.4:   # los brazos, de estar quieto a cada sitio
        for n, a, b in (('i', 0.0, 0.18), ('d', 0.15, 0.4)):
            for c in ('brazo', 'abre', 'codo', 'gira'):
                p[c + '_' + n] = vida.QUIETO.get(c + '_' + n, 0.0) * (1 - w(a, b)) + p.get(c + '_' + n, 0.0) * w(a, b)
    if t < 0.62:
        p['flecha'] = False
    return p


def defender(t, POSE, *ik):
    """El arco atravesado delante, cogido con las dos manos por las palas."""
    guardia(0.0, POSE, *ik)
    p = _base(POSE, 0.0, muslo_i=-0.6, rodilla_i=0.4, muslo_d=0.25, rodilla_d=0.3, piernas=0.0)
    _arco_en(p, ((0.2, 4.6, 11.2), (0.0, 1.0, 0.1), (-0.72, 0.0, 0.7)))
    p['flecha'] = False
    _manos(p, *ik, derecha=aplica(p['arco_T'], V((0.0, -0.3, 2.9))), corre=-1.8)
    p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    return p

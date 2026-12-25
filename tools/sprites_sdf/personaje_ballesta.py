# ============================================================
#  personaje_ballesta.py -- LA BALLESTA del personaje 3D (25/12): el arma, el virote, el carcaj de la cadera y sus gestos.
#  A dos manos: la derecha en la empuñadura (el gatillo) y la izquierda bajo el tablero. Tras cada disparo se RECARGA:
#  la punta al suelo, la derecha tira de la cuerda hasta la nuez, va al carcaj y pone el virote en el canal.
#  EL RETROCESO ES DE VERDAD (el jefe): al disparar, el cuerpo entero se va atras un poco ('avance') y vuelve al final
#  (el GIF da la vuelta); cuanto mas pesado el tiro, mas atras.
#  Hueso 'ballesta': el origen en la empuñadura, +Y hacia donde apunta y +Z hacia arriba (el canal). Va suelto en el
#  tronco ('ballesta_T', como el arco) y las manos lo siguen por la IK. Las poses de las habilidades: personaje_ballesta_hab.py.
# ============================================================
import math
import numpy as np
from sdf_comun import aplica, comp, sd_cono, sd_elipsoide, sd_caja
import personaje_arco as arco
import personaje_piernas as piernas
import personaje_municion as municion   # (25/12) los virotes de la municion cargada
import personaje_vida as vida

V = np.array
# (25/12, el jefe: "le faltan las lineas negras") sus materiales propios, con el contorno SIEMPRE y que RODEA (personaje_prueba_sdf)
MAT = {'tablero': [(0.33, 0.20, 0.11), (0.50, 0.33, 0.19), (0.66, 0.46, 0.28)],
       'placa': [(0.40, 0.43, 0.50), (0.62, 0.66, 0.74), (0.85, 0.88, 0.94)]}
CONTORNO = ('tablero', 'placa')
NUEZ = V((0.0, 1.4, 0.75))           # donde se engancha la cuerda tensa (y empieza el virote)
CANAL_Z = 0.85
ARCO_Y, ARCO_MEDIO = 5.6, 4.4        # el arco de acero: a que altura del tablero y lo que mide de cada lado
CURVA_SUELTA, CURVA_TENSA = 0.35, 1.25
GRIP_D = V((0.0, -0.35, -1.15))      # la derecha: la empuñadura
GRIP_I = V((0.0, 3.3, -0.65))        # la izquierda: bajo el tablero
LARGO_V = 5.2                        # el virote
CARCAJ_V = (V((-3.7, 0.9, 9.4)), V((0.12, 0.05, -1.0)))   # el carcaj de virotes en la cadera derecha: la boca y hacia donde cae
ESPALDA_B = ((0.5, -4.6, 10.6), (-0.55, 0.0, 0.83), (0.83, 0.0, 0.55))   # guardada a la espalda (centro, f, e)

# (centro = la empuñadura, hacia donde apunta, arriba)
G = ((-1.2, 3.6, 9.4), (0.05, 1.0, -0.38), (0.0, 0.36, 1.0))    # guardia: a la cadera, la punta algo baja
A = ((-1.7, 3.3, 12.1), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))        # apuntando: la culata al hombro
BAJO = ((-1.6, 3.4, 11.8), (0.0, 1.0, -0.32), (0.0, 0.32, 1.0))  # apuntando bajo (a la pierna)
RECARGA = ((-0.6, 4.6, 8.0), (0.08, 0.35, -1.0), (0.0, 1.0, 0.35))   # la punta al suelo, el canal hacia el

_ref = {}


def _k(t, T, v):
    return arco._k(t, T, v)


def _kv(t, T, v):
    return arco._kv(t, T, v)


def _en(p, m):
    p['ballesta_T'] = arco._al_tronco(p, arco._marco(*m))


# ---------- LOS HUESOS ----------
def huesos(X, p, mano):
    if p.get('guardada'):
        X['ballesta'] = comp(X['torso'], arco._marco(*ESPALDA_B))
        return
    if p.get('ballesta_T') is not None:
        X['ballesta'] = comp(X['torso'], p['ballesta_T'])
    else:   # andando: cogida con la derecha, colgando
        from sdf_comun import rx
        X['ballesta'] = comp(X['antebrazo_d'], (rx(1.2 - 0.75 * p['brazo_d'] - p['codo_d']), mano(-1) - GRIP_D))
    if p.get('virote_T') is not None:
        X['virote'] = comp(X['torso'], p['virote_T'])
    else:
        X['virote'] = comp(X['ballesta'], (np.eye(3), NUEZ + V((0.0, 0.0, 0.1))))


# ---------- LAS FORMAS ----------
def _virote(e, h, o=V((0.0, 0.0, 0.0)), cabeza='punta', grueso=1.0):
    if municion.activa():   # (25/12) el de la municion cargada (personaje_municion.py)
        return municion.virote(e, h, o, cabeza, grueso, LARGO_V)
    r = 0.3 * grueso
    a = o + V((0.0, 0.0, 0.0)); b = o + V((0.0, LARGO_V - 0.7, 0.0))
    e.add(lambda P, a=a, b=b: sd_cono(P, a, b, r, r), 'asta', 0.0, 'virote', h)
    if cabeza == 'roma':   # el perno de impacto: cabeza gorda y redonda
        e.add(lambda P, c=o + V((0.0, LARGO_V - 0.2, 0.0)): sd_elipsoide(P, c, V((0.75, 0.75, 0.75))), 'acero', 0.0, 'virote', h)
    else:
        e.add(lambda P, a=o + V((0.0, LARGO_V - 0.9, 0.0)), b=o + V((0.0, LARGO_V + 0.4, 0.0)): sd_cono(P, a, b, 0.6 * grueso, 0.12), 'acero', 0.0, 'virote', h)
        if cabeza == 'garfio':   # el de clavo: dos garfios hacia atras
            for s in (1, -1):
                e.add(lambda P, a=o + V((0.0, LARGO_V - 0.6, 0.0)), b=o + V((0.55 * s, LARGO_V - 1.3, 0.0)): sd_cono(P, a, b, 0.17, 0.12), 'acero', 0.0, 'virote', h)
    e.add(lambda P, c=o + V((0.0, 0.7, 0.0)): sd_elipsoide(P, c, V((0.65, 0.9, 0.18))), 'pluma', 0.0, 'virote', h)


def poner(e, p):
    k = p.get('tensa', 1.0)
    c = CURVA_SUELTA + (CURVA_TENSA - CURVA_SUELTA) * k
    ad = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, 'ballesta')
    # el tablero y la culata
    e.add(lambda P: sd_caja(P, V((0.0, 1.4, 0.3)), (V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))), V((0.55, 4.6, 0.45)), 0.2), 'tablero', 0.0, 'ballesta', 'ballesta')
    e.add(lambda P: sd_caja(P, V((0.0, -3.4, -0.35)), (V((1, 0, 0)), V((0, 0.94, -0.34)), V((0, 0.34, 0.94))), V((0.55, 1.1, 0.95)), 0.3), 'tablero', 0.0, 'ballesta', 'ballesta')
    ad((0.0, -0.1, -0.3), (0.0, -0.55, -1.7), 0.45, 0.4, 'tablero', 'ballesta')      # la empuñadura
    ad((0.0, 0.25, -0.35), (0.0, 0.25, -0.95), 0.16, 0.12, 'acero', 'ballesta')    # el gatillo
    # el arco de acero, de lado a lado, y el estribo delante
    for s in (1, -1):
        # (el jefe: "es una placa de hierro torcida, no una barilla fina") cajas planas: altas, con grosor, mas finas a la punta
        us = (0.0, 0.25, 0.5, 0.75, 1.0)
        q = [V((s * ARCO_MEDIO * u, ARCO_Y - c * u * u, 0.55)) for u in us]
        for i in range(4):
            a0, a1 = q[i], q[i + 1]
            d = (a1 - a0) / np.linalg.norm(a1 - a0)
            nrm = np.cross(V((0.0, 0.0, 1.0)), d)
            medio = V((float(np.linalg.norm(a1 - a0)) / 2 + 0.12, 0.34 - 0.04 * i, 0.78 - 0.1 * i))
            e.add(lambda P, c0=(a0 + a1) / 2, ej=(d, nrm, V((0.0, 0.0, 1.0))), m=medio: sd_caja(P, c0, ej, m, 0.12), 'placa', 0.0, 'arco', 'ballesta')
        q = [tuple(v) for v in q]
        suelta = V((0.0, ARCO_Y - c, 0.55))
        ad(q[4], suelta + (NUEZ - suelta) * k, 0.16, 0.16, 'hilo', 'cuerda')   # (al recargar, la cuerda va con la mano)
    for a, b in (((0.0, 6.1, 0.4), (0.9, 7.2, 0.2)), ((0.0, 6.1, 0.4), (-0.9, 7.2, 0.2)), ((0.9, 7.2, 0.2), (-0.9, 7.2, 0.2))):
        ad(a, b, 0.2, 0.2, 'acero', 'ballesta')
    n = int(p.get('virotes', 1))
    if p.get('cargada', True) and not p.get('guardada'):
        for j in range(n):   # (la andanada: un manojo, en dos pisos, como cartuchos de perdigones)
            x = (j - (n - 1) / 2.0) * (0.55 if n <= 3 else 0.36) if n <= 4 else ((j % 4) - 1.5) * 0.36
            z = 0.12 if n <= 4 else 0.12 + 0.5 * (j // 4)
            _virote(e, 'ballesta', NUEZ + V((x, 0.0, z)), p.get('cabeza', 'punta'), p.get('grueso', 1.0))
    if p.get('virote_mano'):
        _virote(e, 'virote', cabeza=p.get('cabeza', 'punta'), grueso=p.get('grueso', 1.0))


def carcaj(e):
    a, d = CARCAJ_V
    ad = lambda i, j, ra, rb, mat, g: e.add(lambda P, i=i, j=j: sd_cono(P, i, j, ra, rb), mat, 0.0, g, 'torso')
    ad(a + d * 0.3, a + d * 4.2, 0.95, 0.8, 'funda', 'carcaj')
    ad(a + d * 0.1, a + d * 0.35, 1.08, 1.08, 'laton', 'carcaj')
    for x, y in ((-0.35, 0.15), (0.3, 0.25), (0.0, -0.35)):   # las plumas que asoman
        o = a + V((x, y, 0.0))
        ad(o, o - d * 0.8, 0.18, 0.18, 'mango', 'virotes')
        e.add(lambda P, c=o - d * 1.1: sd_elipsoide(P, c, V((0.45, 0.4, 0.55))), 'pluma', 0.0, 'virotes', 'torso')


# ---------- LAS MANOS ----------
def manos(p, huesos_, mano, puntos, no_pisar, resolver, derecha=None, izquierda=True):
    """La izquierda bajo el tablero y la derecha en la empuñadura, o en 'derecha' (un punto en el tronco)."""
    der = (lambda Y: aplica(Y['ballesta'], GRIP_D)) if derecha is None else (lambda Y: aplica(Y['torso'], derecha))
    pares = (('d', -1, der),) if not izquierda else (('i', 1, lambda Y: aplica(Y['ballesta'], GRIP_I)), ('d', -1, der))
    for n, s, obj in pares:
        resolver(p, huesos_, obj, lambda Y, n=n, s=s: aplica(Y['antebrazo_' + n], mano(s)), lambda Y, s=s: puntos(Y, s),
                 no_pisar, lado=n, preferido=_ref.get(n))
    p['_ik'] = True


def base(POSE, giro, **mas):
    return POSE(giro=giro, mira=giro, adelanta_i=1.0, adelanta_d=0.6, **dict(piernas.GUARDIA, **mas))


def referencia(POSE, *ik):
    if not _ref:
        q = base(POSE, 0.2)
        _en(q, G)
        manos(q, *ik)
        _ref.update({n: tuple(q[c + '_' + n] for c in ('brazo', 'abre', 'codo', 'gira')) for n in 'id'})


def en_tronco(p, punto_ballesta):
    """Un punto del hueso de la ballesta, en el tronco (para llevar la mano alli)."""
    R, o = p['ballesta_T']
    return R @ V(punto_ballesta, dtype=float) + o


def lleva_virote(p, u, huesos_, mano, apunta):
    """El virote en la derecha, del carcaj (u = 0) al canal (u = 1)."""
    a, d = CARCAJ_V
    f = arco._u(_kv(u, (0.0, 0.4, 1.0), (-d, arco._u((-0.2, 0.6, 0.5)), apunta)))
    X = huesos_(p)
    o = X['torso'][0].T @ (aplica(X['antebrazo_d'], mano(-1)) - X['torso'][1])
    p['virote_T'] = arco._marco(o - f * 1.2, f, (0.0, 0.3, 1.0) if abs(f[2]) < 0.9 else (0.0, 1.0, 0.0))
    p['virote_mano'] = True


# ---------- LO BASICO ----------
def guardia(t, POSE, *ik):
    referencia(POSE, *ik)
    p = base(POSE, 0.2)
    _en(p, G)
    p['tensa'] = 1.0
    manos(p, *ik)
    p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    return p


def defender(t, POSE, *ik):
    """La ballesta atravesada delante, por el tablero y la culata."""
    referencia(POSE, *ik)
    p = base(POSE, 0.0, muslo_i=-0.6, rodilla_i=0.4, muslo_d=0.25, rodilla_d=0.3, piernas=0.0)
    _en(p, ((1.6, 4.4, 11.6), (-1.0, 0.0, 0.15), (0.0, 0.25, 1.0)))
    manos(p, *ik)
    p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    return p


def desenvainar(t, POSE, *ik):
    """De la espalda por encima del hombro derecho, a la guardia; la izquierda se une al final."""
    referencia(POSE, *ik)
    w = lambda a, b: (lambda u: u * u * (3 - 2 * u))(min(max((t - a) / (b - a), 0.0), 1.0))
    k = w(0.3, 0.7)
    pi = {c: vida.QUIETO[c] * (1 - k) + piernas.GUARDIA[c] * k for c in piernas.GUARDIA}
    p = base(POSE, 0.2 * w(0.5, 1.0), **pi)
    P1 = ((-3.8, 0.4, 15.0), (0.2, 0.6, 0.78), (-0.2, -0.78, 0.6))
    P0 = ((-3.4, -3.4, 14.4), (-0.2, 0.1, 0.97), (0.3, -0.95, 0.1))   # sale por encima del hombro, por fuera
    C = (0.0, 0.22, 0.36, 0.5, 0.8, 1.0)
    m = [_kv(t, C, v) for v in zip(ESPALDA_B, ESPALDA_B, P0, P1, G, G)]
    _en(p, m)
    p['tensa'] = 1.0
    if t <= 0.78:   # la izquierda, como estando quieto, hasta que coge el tablero
        for c in ('brazo', 'abre', 'codo', 'gira'):
            p[c + '_i'] = vida.QUIETO.get(c + '_i', 0.0)
    if t < 0.22:   # la mano sube al hombro; la ballesta aun en la espalda
        p['ballesta_T'] = None; p['guardada'] = True
        manos(p, *ik, derecha=_kv(t / 0.22, (0.0, 1.0), ((-4.4, 1.6, 9.0), (-3.6, -1.6, 15.6))), izquierda=False)
        return p
    manos(p, *ik, izquierda=t > 0.78)
    return p

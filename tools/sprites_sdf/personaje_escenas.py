# ============================================================
#  personaje_escenas.py -- LOS GESTOS DE LAS ESCENAS del personaje 3D (21/12, pedidos por el jefe). Todos con el arma guardada.
#    ENCARGOS       arrancar (el papel del tablon, con tiron), leer (cogido con las dos manos), girarse (media vuelta con el en
#                   la mano), papel_andar, entregar (lo tiende sobre el mostrador)
#    PARA TODO      recoger (algo del suelo)
#    SUBIR DE NIVEL capullo (se eleva, abre los brazos y los recoge), estallido (encogido, se abre de golpe y cae), celebrar (el puño en alto)
#  Las manos van a un punto del tronco con la IK. En el juego, el papel se arranca hoy con el gesto de dar un golpe.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica, comp, sd_caja
import personaje_vida as vida
import personaje_andar as andar

V = np.array
MAT = {'papel': [(0.72, 0.62, 0.43), (0.91, 0.84, 0.66), (1.0, 0.96, 0.82)], 'papel_l': [(0.42, 0.29, 0.19)] * 3}
LEER_D, LEER_I = (-1.35, 3.5, 10.7), (1.35, 3.5, 10.7)
PECHO = ((0.0, 4.4, 11.0), (0.0, -0.25, 0.97))   # el papel cogido con las dos manos: el centro y hacia donde da su cara


def _s(t, a, b):
    u = min(max((t - a) / (b - a), 0.0), 1.0)
    return u * u * (3 - 2 * u)


def _kv(t, claves):
    return V([tramos(t, [(c[0], c[1][j]) for c in claves]) for j in range(3)])


# ---------- EL PAPEL ----------
def hueso(X, p):
    c, n = p['papel_T']
    n = V(n, dtype=float); n = n / np.linalg.norm(n)
    x = np.cross((0.0, 0.0, 1.0), n) if abs(n[2]) < 0.97 else V((1.0, 0.0, 0.0))
    x = x / np.linalg.norm(x)
    X['papel'] = comp(X['torso'], (np.column_stack((x, np.cross(n, x), n)), V(c, dtype=float)))


def poner(e):
    I = np.eye(3)
    e.add(lambda P: sd_caja(P, V((0.0, 0.0, 0.0)), I, (1.35, 1.75, 0.3), 0.12), 'papel', 0.0, 'papel', 'papel')
    for y, w in ((0.85, 0.85), (0.0, 0.85), (-0.85, 0.5)):
        e.add(lambda P, y=y, w=w: sd_caja(P, V((w - 0.85, y, 0.25)), I, (w, 0.17, 0.16), 0.05), 'papel_l', 0.0, 'papel', 'papel')


# ---------- LAS MANOS A SU SITIO ----------
def _manos(p, donde, ik, pesos=None):
    """donde = {'d': punto del tronco, 'i': ...}; pesos: cuanto ha llegado cada una (desde como estaba el brazo)."""
    huesos, mano, puntos, no_pisar, resolver = ik
    p['_ik'] = True
    for n, q in donde.items():
        s = 1 if n == 'i' else -1
        antes = {c: p.get(c + '_' + n, 0.0) for c in ('brazo', 'abre', 'codo', 'gira')}
        resolver(p, huesos, lambda Y: aplica(Y['torso'], V(q, dtype=float)), lambda Y: aplica(Y['antebrazo_' + n], mano(s)),
                 lambda Y: puntos(Y, s), no_pisar, lado=n, preferido=(-0.6, 0.15, -1.0, 0.0))
        w = (pesos or {}).get(n, 1.0)
        for c, v in antes.items():
            p[c + '_' + n] = v * (1 - w) + p[c + '_' + n] * w
    return p


def _respira(t):
    return -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))


# ---------- ENCARGOS ----------
def arrancar(t, POSE, *ik):
    tiron = _s(t, 0.5, 0.58)
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(inclina=tramos(t, [(0, 0), (0.3, 0.1), (0.5, 0.12), (0.6, -0.16), (0.75, 0.0), (1, 0)]),
             giro=tramos(t, [(0, 0), (0.3, 0.3), (0.5, 0.32), (0.6, -0.22), (0.8, 0), (1, 0)]),
             cabeceo=tramos(t, [(0, 0), (0.3, -0.12), (0.55, -0.12), (0.8, 0.2), (1, 0.2)]))
    p['mira'] = p['giro']
    d = _kv(t, [(0, (-1.9, 4.5, 14.3)), (0.5, (-1.9, 4.5, 14.3)), (0.6, (-2.9, 2.9, 12.4)), (0.78, LEER_D), (1, LEER_D)])
    _manos(p, {'d': d, 'i': LEER_I}, ik, {'d': _s(t, 0.0, 0.3), 'i': _s(t, 0.6, 0.85)})
    if tiron > 0.4:   # antes, el papel es del tablon
        w = _s(t, 0.62, 0.8)
        p['papel_T'] = (V(d + V((0.5, 0.5, 0.9))) * (1 - w) + V(PECHO[0]) * w, V((0.0, -1.0, 0.15)) * (1 - w) + V(PECHO[1]) * w)
    return p


def leer(t, POSE, *ik):
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(respira=_respira(t), cabeceo=0.2, papel_T=PECHO)
    return _manos(p, {'d': LEER_D, 'i': LEER_I}, ik)


def girarse(t, POSE, *ik):
    """Media vuelta con el papel cogido: el cuerpo gira por las direcciones del juego, con dos pasitos."""
    f = 2 * math.pi * t
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(vuelta=4.0 * _s(t, 0.05, 0.95), papel_T=PECHO, cabeceo=0.2 - 0.2 * _s(t, 0.0, 0.4), giro=0.2 * math.sin(math.pi * t),
             muslo_i=-0.04 - 0.35 * max(0.0, math.sin(f)), rodilla_i=0.06 + 0.6 * max(0.0, math.sin(f)),
             muslo_d=0.02 - 0.35 * max(0.0, -math.sin(f)), rodilla_d=0.06 + 0.6 * max(0.0, -math.sin(f)))
    return _manos(p, {'d': LEER_D, 'i': LEER_I}, ik)


def papel_andar(t, POSE, *ik):
    p = POSE(**dict(andar.pose('una', t), guardada=True, abre_i=0.2))
    d = V((-1.9, 3.7, 10.4))
    p['papel_T'] = (d + V((0.6, 0.5, 0.9)), PECHO[1])
    return _manos(p, {'d': d}, ik)


def entregar(t, POSE, *ik):
    k = tramos(t, [(0, 0), (0.35, 1), (0.65, 1), (1, 0)])
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(inclina=0.2 * k, giro=0.25 * k, mira=0.25 * k, cabeceo=0.2 - 0.15 * k)
    d = V(LEER_D) * (1 - k) + V((-1.5, 4.9, 11.0)) * k
    dado = t > 0.55   # ya lo tiene el otro
    _manos(p, {'d': d, 'i': LEER_I}, ik, {'d': 1.0 - _s(t, 0.7, 1.0), 'i': 1.0 - _s(t, 0.0, 0.3)})
    if not dado:
        p['papel_T'] = (V(PECHO[0]) * (1 - k) + (d + V((0.4, 1.3, 0.35))) * k, V(PECHO[1]) * (1 - k) + V((0.0, -0.25, 1.0)) * k)
    return p


# ---------- RECOGER DEL SUELO ----------
def recoger(t, POSE, *ik):
    k = tramos(t, [(0, 0), (0.35, 1), (0.55, 1), (0.85, 0.05), (1, 0)])
    m = lambda n, v: vida.QUIETO[n] * (1 - k) + v * k
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(inclina=0.62 * k, giro=0.25 * k, cabeceo=0.2 * k, muslo_i=m('muslo_i', -1.35), rodilla_i=m('rodilla_i', 1.55),
             muslo_d=m('muslo_d', -0.35), rodilla_d=m('rodilla_d', 1.75), brazo_d=m('brazo_d', -0.95), codo_d=m('codo_d', -0.1),
             brazo_i=m('brazo_i', -0.7), codo_i=m('codo_i', -0.9))
    if t > 0.55:   # se lo lleva hacia la cintura
        w = math.sin(math.pi * _s(t, 0.55, 1.0))
        p['codo_d'] -= 1.0 * w; p['brazo_d'] += 0.1 * w
    return p


# ---------- SUBIR DE NIVEL ----------
# EL CAPULLO (el jefe: "los brazos abiertos directo; luego los brazos quedan fuera de la crisalida"): se eleva abriendo los
# brazos poco a poco y los RECOGE sobre el pecho antes de que la crisalida, que sube desde los pies, le llegue a ellos.
CAP_T = (0.0, 0.26, 0.34, 0.54, 0.8, 1.0)
CAPULLO = {
    'inclina': (0.0, -0.14, -0.14, 0.05, 0.12, 0.15), 'cabeceo': (0.0, -0.22, -0.24, 0.0, 0.2, 0.25),
    'muslo_i': (-0.04, 0.1, 0.12, -0.05, -0.2, -0.25), 'rodilla_i': (0.06, 0.28, 0.3, 0.3, 0.45, 0.5),
    'muslo_d': (0.02, -0.14, -0.16, -0.1, -0.2, -0.25), 'rodilla_d': (0.06, 0.5, 0.55, 0.4, 0.45, 0.5),
    'brazo_i': (-0.05, -0.12, -0.12, -0.75, -0.8, -0.8), 'brazo_d': (-0.05, -0.12, -0.12, -0.75, -0.8, -0.8),
    'abre_i': (0.2, 0.72, 0.74, -0.05, -0.12, -0.12), 'abre_d': (0.2, 0.72, 0.74, -0.05, -0.12, -0.12),
    'codo_i': (-0.22, -0.35, -0.35, -1.55, -1.65, -1.65), 'codo_d': (-0.22, -0.35, -0.35, -1.55, -1.65, -1.65),
    'ladea': (0.0, 0.0, 0.2, 1.5, 1.6, 1.6),   # la vaina, pegada a la pierna: tambien se quedaba fuera
    '_vuelo': (0.0, 2.2, 2.5, 2.5, 2.5, 2.5)}


def capullo(t, POSE):
    return POSE(guardada=True, piernas=0.03, **{c: tramos(t, list(zip(CAP_T, v))) for c, v in CAPULLO.items()})


EST_T = (0.0, 0.16, 0.28, 0.5, 0.66, 0.78, 1.0)
ESTALLIDO = {   # encogido, aprieta, SE ABRE, aguanta, cae, flexiona, de pie
    'inclina': (0.4, 0.5, -0.32, -0.25, 0.05, 0.3, 0.0), 'cabeceo': (0.3, 0.4, -0.35, -0.3, 0.0, 0.1, 0.0),
    'muslo_i': (-1.2, -1.4, 0.2, 0.12, -0.3, -0.85, -0.04), 'rodilla_i': (1.6, 1.8, 0.3, 0.35, 0.5, 1.15, 0.06),
    'muslo_d': (-1.2, -1.4, 0.0, -0.05, -0.1, -0.55, 0.02), 'rodilla_d': (1.6, 1.8, 0.45, 0.5, 0.4, 1.2, 0.06),
    'brazo_i': (-0.9, -1.0, -0.3, -0.25, -0.3, 0.2, -0.05), 'brazo_d': (-0.9, -1.0, -0.3, -0.25, -0.3, 0.2, -0.05),
    'abre_i': (-0.1, -0.2, 1.45, 1.35, 0.9, 0.5, 0.2), 'abre_d': (-0.1, -0.2, 1.45, 1.35, 0.9, 0.5, 0.2),
    'codo_i': (-1.6, -1.75, -0.12, -0.2, -0.4, -0.6, -0.22), 'codo_d': (-1.6, -1.75, -0.12, -0.2, -0.4, -0.6, -0.22),
    'ladea': (1.6, 1.6, 0.4, 0.2, 0.0, 0.0, 0.0), '_vuelo': (2.6, 2.5, 3.4, 3.1, 1.2, 0.0, 0.0)}


def estallido(t, POSE):
    return POSE(guardada=True, piernas=0.08, **{c: tramos(t, list(zip(EST_T, v))) for c, v in ESTALLIDO.items()})


def celebrar(t, POSE, *ik):
    """El puño derecho en alto, con un saltito."""
    k = tramos(t, [(0, 0), (0.15, -0.35), (0.35, 1), (0.8, 1), (1, 0)])
    a = max(k, 0.0); b = max(-k, 0.0)
    p = POSE(guardada=True, **vida.QUIETO)
    p.update(inclina=0.35 * b - 0.1 * a, cabeceo=-0.15 * a, muslo_i=-0.04 - 1.6 * b, rodilla_i=0.06 + 2.6 * b, muslo_d=0.02 - 1.4 * b,
             rodilla_d=0.06 + 2.6 * b, codo_i=-0.22 - 1.1 * a, brazo_i=-0.05 + 0.25 * a, abre_i=0.2 + 0.25 * a)
    p['_vuelo'] = tramos(t, [(0.2, 0), (0.35, 1.8), (0.5, 0), (1, 0)])
    return _manos(p, {'d': (-4.0, 1.0, 17.6)}, ik, {'d': a}) if a > 0 else p


ANIMS = {'arrancar': (12, arrancar), 'leer': (8, leer), 'girarse': (8, girarse), 'papel_andar': (8, papel_andar),
         'entregar': (10, entregar), 'recoger': (10, recoger), 'capullo': (16, capullo), 'estallido': (12, estallido),
         'celebrar': (10, celebrar)}
SE_QUEDAN = ('arrancar', 'girarse', 'entregar', 'recoger', 'capullo', 'estallido', 'celebrar')


def pose(nombre, t, POSE, ik):
    fn = ANIMS[nombre][1]
    p = fn(t, POSE, *ik) if fn not in (capullo, estallido) else fn(t, POSE)
    return vida.posar(p, ik[0], p.get('_vuelo', 0.0)) if nombre != 'papel_andar' else p

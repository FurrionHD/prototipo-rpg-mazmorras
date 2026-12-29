# ============================================================
#  personaje_efectos_baston.py -- LOS EFECTOS DEL BASTON en los GIF (25/12). Lo llama personaje_efectos.py y los pinta
#  scripts/fx/baston_sdf.gd. Siguen al CRISTAL de verdad ('ruta': donde esta en cada fotograma). Medidas de la ficha.
#  El GIF dura hasta que se acaba el efecto ('extra').
# ============================================================
import math
import numpy as np
import personaje_baston as baston
import personaje_baston_hab as hab
from sdf_comun import aplica

V = np.array
ARCANO = (0.55, 0.75, 1.0)
SELLO = (0.78, 0.55, 1.0)
SOMBRA = (0.25, 0.15, 0.35)
AIRE = (0.8, 1.0, 0.9)
LUZ = (1.0, 0.88, 0.5)
TAJOS = {'baston': {n: ([], 0) for n in hab.CLAVES}}


def _X(anim, f):
    import personaje_prueba_sdf as pj
    if pj.ARMA != 'baston':
        pj.elegir('baston')
    n, fn = pj.ANIMS[anim]
    return pj.huesos(fn(min(f, n - 1) / float(n - 1))), pj.MANO(pj.DERECHA)


def _px(q, esc, alto):
    return [round(float(q[0] * esc), 2), round(float(q[1] * esc), 2), round(float(q[2] * esc * alto), 2)]


def _cristal(anim, f, esc, alto):
    X, m = _X(anim, f)
    return _px(aplica(X['espada'], V(m) + V((0.0, baston.CABEZA + 1.0, 0.0))), esc, alto)


def _contera(anim, f, esc, alto):
    X, m = _X(anim, f)
    return _px(aplica(X['espada'], V(m) + V((0.0, baston.PIE, 0.0))), esc, alto)


def _centro(anim, esc, alto):
    X, _ = _X(anim, 0)
    return _px(aplica(X['raiz'], V((0.0, 0.0, 0.0))), esc, alto)


def _ruta(anim, f0, f1, esc, alto):
    return [_cristal(anim, f, esc, alto) for f in range(int(f0), int(f1) + 1)]


def anadir(arma, anim, g, ms, esc, alto):
    if arma != 'baston' or anim not in hab.CLAVES:
        return
    s = ms / 1000.0
    n = hab.FOTOGRAMAS[anim]
    T = lambda f: round(f * s, 4)
    tr = lambda f0, f1, col, **k: dict(modo='traza', t=T(f0), ruta=_ruta(anim, f0, f1, esc, alto), paso=s, dura=round((f1 - f0) * s, 4), color=col, **k)
    br = lambda f0, f1, col, **k: dict(modo='brillo', t=T(f0), ruta=_ruta(anim, f0, f1, esc, alto), paso=s, dura=round((f1 - f0) * s, 4), color=col, **k)
    de = lambda f, col, **k: dict(modo='destello', t=T(f), c=_cristal(anim, f, esc, alto), color=col, **k)
    e = {'atacar': lambda: [tr(3, 6, ARCANO, vida=0.2), de(5, ARCANO)],
         'bastonazo': lambda: [tr(5, 8, ARCANO, vida=0.22), de(6.5, ARCANO),
                               dict(modo='onda', t=T(6.5), c=_cristal(anim, 6.5, esc, alto), r1=54.0, apertura=100.0, color=ARCANO)],
         'foco': lambda: [dict(modo='suelo', t=T(5), c=_contera(anim, 5, esc, alto), color=ARCANO), br(5, 15, ARCANO)],
         'sello': lambda: [tr(4, 12, SELLO, queda=True, escala=3.0), de(13.5, SELLO, grande=1.5)],
         'velo': lambda: [dict(modo='velo', t=T(4), c=_centro(anim, esc, alto), dura=round(9 * s, 4), color=SOMBRA)],
         'viento': lambda: [dict(modo='viento', t=T(3), ruta=_ruta(anim, 3, 11, esc, alto), paso=s, dura=round(8 * s, 4), r1=149.0, apertura=70.0, color=AIRE)],
         'h_apuntar': lambda: [br(3, 7, ARCANO), de(7, ARCANO, grande=1.4)],
         'h_alzar': lambda: [tr(4, 10, ARCANO, queda=True, escala=2.5), de(12.5, ARCANO, grande=1.4)],
         'h_clavar': lambda: [dict(modo='suelo', t=T(5), c=_contera(anim, 5, esc, alto), color=ARCANO), de(5, ARCANO)],
         # (25/12, el jefe: "el hechizo ya tiene su efecto, mira que no sean incompatibles") las curas y los mantos/filos ya ponen
         # lo suyo sobre el aliado o el cuerpo: aqui SOLO un brillo corto en el cristal al soltarlo (el aro que bajaba y las motas, fuera)
         'h_propio': lambda: [br(3, 6, LUZ)],
         'h_curar': lambda: [br(4, 8, LUZ)]}[anim]()
    g['baston_fx'] = e
    fin = max(x['t'] + {'destello': 0.35, 'suelo': 0.8, 'onda': 0.45, 'viento': x.get('dura', 0) + 0.6}.get(x['modo'], x.get('dura', 0) + 0.3) for x in e)
    g['extra'] = max(int(g.get('extra', 0)), int(math.ceil(fin * 1000.0 / ms)) - n + 1)

# ============================================================
#  personaje_efectos_varita.py -- LOS EFECTOS DE LA VARITA en los GIF (25/12). Lo llama personaje_efectos.py y los pinta
#  scripts/fx/baston_sdf.gd (los mismos modos que el baston). Siguen al CRISTAL de la punta de verdad (hueso 'varita').
#  Las curas y lo que va sobre uno mismo: SOLO un brillo corto (el hechizo ya pone lo suyo, el jefe 25/12).
# ============================================================
import math
import numpy as np
import personaje_varita as varita
import personaje_varita_hab as hab
from sdf_comun import aplica

V = np.array
ARMA = 'una_varita'
ARCANO = (0.55, 0.75, 1.0)
EGIDA = (0.6, 0.9, 1.0)
LUZ = (1.0, 0.88, 0.5)
PURO = (0.85, 1.0, 0.85)
TAJOS = {ARMA: {n: ([], 0) for n in hab.CLAVES}}


def _cristal(anim, f, esc, alto):
    import personaje_prueba_sdf as pj
    if pj.ARMA != ARMA:
        pj.elegir(ARMA)
    n, fn = pj.ANIMS[anim]
    X = pj.huesos(fn(min(f, n - 1) / float(n - 1)))
    q = aplica(X['varita'], V(pj.MANO(1)) + V((0.0, varita.LARGO + 0.3, 0.0)))   # como se dibuja (personaje_varita.punta)
    return [round(float(q[0] * esc), 2), round(float(q[1] * esc), 2), round(float(q[2] * esc * alto), 2)]


def anadir(arma, anim, g, ms, esc, alto):
    if arma != ARMA or anim not in hab.CLAVES:
        return
    s = ms / 1000.0
    n = hab.FOTOGRAMAS[anim]
    T = lambda f: round(f * s, 4)
    ruta = lambda f0, f1: [_cristal(anim, f, esc, alto) for f in range(int(f0), int(f1) + 1)]
    tr = lambda f0, f1, col, **k: dict(modo='traza', t=T(f0), ruta=ruta(f0, f1), paso=s, dura=round((f1 - f0) * s, 4), color=col, **k)
    br = lambda f0, f1, col, **k: dict(modo='brillo', t=T(f0), ruta=ruta(f0, f1), paso=s, dura=round((f1 - f0) * s, 4), color=col, **k)
    de = lambda f, col, **k: dict(modo='destello', t=T(f), c=_cristal(anim, f, esc, alto), color=col, **k)
    def toque():
        c = _cristal(anim, 5, esc, alto)
        return [de(5, ARCANO), dict(modo='suelo', t=T(5), c=[c[0], c[1], 0.0], color=ARCANO)]
    e = {'v_foco': lambda: [br(6, 15, ARCANO)],
         'chispa': lambda: [de(5, ARCANO), br(5, 15, ARCANO)],
         'egida': lambda: [tr(4, 10, EGIDA, queda=True, escala=2.0), de(12, EGIDA, grande=1.2)],
         'purificar': lambda: [br(5, 21, PURO)],
         'v_apuntar': lambda: [br(3, 5, ARCANO), de(5, ARCANO, grande=1.2)],
         'v_alzar': lambda: [tr(5, 10, ARCANO, queda=True, escala=2.5), de(13, ARCANO, grande=1.2)],
         'v_toque': toque,
         'v_propio': lambda: [br(4, 6, LUZ)],
         'v_curar': lambda: [br(4, 8, LUZ)]}[anim]()
    g['baston_fx'] = e
    fin = max(x['t'] + {'destello': 0.35, 'suelo': 0.8}.get(x['modo'], x.get('dura', 0) + 0.3) for x in e)
    g['extra'] = max(int(g.get('extra', 0)), int(math.ceil(fin * 1000.0 / ms)) - n + 1)

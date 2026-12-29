# ============================================================
#  personaje_efectos_escudo.py -- LOS EFECTOS DE LAS HABILIDADES DE ESCUDO en los GIF (25/12). Lo llama personaje_efectos.py.
#  Reusa lo que ya pinta Godot: el escudazo nuevo (escudazo_sdf.gd, la cara del escudo de verdad), el pisoton
#  (preparar_sdf.gd), el impacto, el muro y el grito de la maza (maza_sdf.gd) y el destello del baston (baston_sdf.gd).
#    e_golpe, e_embestida  escudazo           e_carne  pisoton al plantarse     e_muro  el escudo clavado: impacto en el suelo
#    e_cobertura  la onda azul del muro hasta su alcance (79)      e_provoca  destellos al golpear el escudo y el grito (150)
#    e_rodela, e_escolta: sin efecto (son posturas; el juego pone su estado)
# ============================================================
import math
import numpy as np
import personaje_escudo_hab as hab
from sdf_comun import aplica

V = np.array
TAJOS = {a: {n: ([], 0) for n in hab.COMUNES + hab.PROPIAS[a[4:]]} for a in hab.ARMAS}
ESCUDAZO = {'e_golpe': (0.25, 0.47), 'e_embestida': (0.5, 0.62)}
POLVO = (0.62, 0.55, 0.45)
METAL = (1.0, 0.95, 0.85)
BOCA = (0.0, 2.0, 16.5)
PECHO = 12.0


def _X(arma, anim, t):
    import personaje_prueba_sdf as pj
    if pj.ARMA != arma:
        pj.elegir(arma)
    n, fn = pj.ANIMS[anim]
    return pj.huesos(fn(min(t, 1.0))), pj


def anadir(arma, anim, g, ms, esc, alto):
    if arma not in hab.ARMAS or anim not in hab.FOTOGRAMAS:
        return
    n = hab.FOTOGRAMAS[anim]
    px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
    seg = lambda t: round(t * (n - 1) * ms / 1000.0, 4)
    fin = 0.0
    if anim in ESCUDAZO:
        g['escudazos'] = [_escudazo(arma, anim, ms, esc, alto)]
        fin = g['escudazos'][0]['golpe'] + 0.5
    elif anim == 'e_carne':
        X, _ = _X(arma, anim, 0.4)
        pie = aplica(X['pierna_d'], V((-1.3, 0.6, 0.0)))
        g['preparar'] = [dict(modo='pisoton', t=seg(0.4), c=px(V((pie[0], pie[1], 0.0))), color=POLVO)]
        fin = seg(0.4) + 0.7
    elif anim == 'e_muro':
        X, pj = _X(arma, anim, 0.36)
        c = aplica(X['escudo'], np.zeros(3))
        g['maza_fx'] = [dict(modo='impacto', t=seg(0.36), c=px(V((c[0], c[1], 0.0))), r1=24.0)]
        fin = seg(0.36) + 0.8
    elif anim == 'e_cobertura':
        X, _ = _X(arma, anim, 0.3)
        c = aplica(X['escudo'], np.zeros(3))
        g['maza_fx'] = [dict(modo='muro', t=[seg(0.3)], c=[px(c)], abre=seg(0.36), pecho=round(PECHO * esc * alto, 2), r1=79.0)]
        fin = seg(0.36) + 0.9
    elif anim == 'e_provoca':
        golpes = []
        for t in (0.22, 0.38):
            X, _ = _X(arma, anim, t)
            golpes.append(px(aplica(X['escudo'], np.zeros(3))))
        g['baston_fx'] = [dict(modo='destello', t=seg(t), c=c, color=METAL, grande=1.3) for t, c in zip((0.22, 0.38), golpes)]
        g['maza_fx'] = [dict(modo='grito', t=[seg(t) for t in (0.52, 0.64, 0.76)], boca=px(BOCA), maza=[golpes[1]], r1=150.0)]
        fin = seg(0.76) + 0.9
    if fin:
        g['extra'] = max(int(g.get('extra', 0)), int(math.ceil(fin * 1000.0 / ms)) - n + 1)


def _escudazo(arma, anim, ms, esc, alto):
    """La cara del escudo de defender a empujar (como el aplastamiento de la maza)."""
    X0, pj = _X(arma, anim, 0.0)
    sil = pj.escudos._silueta(pj.escudos.tam(arma))
    ancho = max(abs(q[0]) for q in sil); altura = max(abs(q[1]) for q in sil)
    n, fn = pj.ANIMS[anim]
    f0, f1 = (t * (n - 1) for t in ESCUDAZO[anim])
    T, C, L, U = [], [], [], []
    px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
    for j in range(13):
        f = f0 + (f1 - f0) * j / 12
        X = pj.huesos(fn(f / float(n - 1)))
        c = aplica(X['escudo'], np.zeros(3))
        T.append(round(f * ms / 1000, 4)); C.append(px(c))
        L.append(px(aplica(X['escudo'], V((ancho, 0.0, 0.0))) - c)); U.append(px(aplica(X['escudo'], V((0.0, 0.0, altura))) - c))
    return dict(t=T, c=C, lat=L, up=U, golpe=round(f1 * ms / 1000, 4))

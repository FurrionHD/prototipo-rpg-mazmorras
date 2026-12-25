# ============================================================
#  personaje_efectos_ballesta.py -- LOS EFECTOS DE LA BALLESTA (y los de Cargar y Untar del arco) en los GIF (25/12).
#  Lo llama personaje_efectos.py. Los pintan scripts/fx/flecha_sdf.gd (el VIROTE, el mismo que el de la mano: sale de la
#  punta al soltar y vuela hasta el alcance de la ficha) y scripts/fx/preparar_sdf.gd (el pisoton, Cargar y Untar).
#  El GIF dura hasta que se acaba el efecto ('extra': el muñeco se queda en su ultimo fotograma, la guardia).
# ============================================================
import personaje_municion as municion
import math
import numpy as np
import personaje_ballesta as bal
import personaje_ballesta_hab as hab
import personaje_cargar_untar as cu
import personaje_arco as arco
from sdf_comun import aplica

V = np.array
# (modo de flecha_sdf, alcance de la ficha, virotes, cabeza, lo que se abren, el golpe al llegar)
TIRO = {'atacar': ('normal', 220, 1, 'punta', 0.0, 1.0),
        'pesado': ('cargado', 260, 1, 'punta', 0.0, 1.8),       # atraviesa la linea: coge carrera, golpe gordo
        'perno': ('normal', 220, 1, 'roma', 0.0, 2.0),          # el perno: golpea fuerte y rebota (no se clava)
        'clavo': ('clavadora', None, 1, 'garfio', 0.0, 1.0),    # a la pierna: se clava en el suelo
        'andanada': ('normal', 220, 12, 'punta', math.radians(35.0), 0.7)}   # (25/12) ESCOPETA: muchos, abiertos por el cono de 35 grados, a distintas distancias
LADO = 560
POLVO = (0.62, 0.54, 0.42)          # el del suelo en el GIF (en el juego: el color del suelo del piso)
MATERIAL = (1.0, 0.85, 0.45)        # el brillo de la municion nueva (en el juego: el de su material)
VENENO = (0.45, 0.85, 0.2)          # el del frasco (en el juego: el de la untura)
TAJOS = {'ballesta': {n: ([], 0) for n in list(TIRO) + ['recarga', 'cargar', 'untar']},
         'arco': {n: ([], 0) for n in ('cargar', 'untar')}}


def _X(arma, anim, f):
    import personaje_prueba_sdf as pj
    if pj.ARMA != arma:
        pj.elegir(arma)
    n, fn = pj.ANIMS[anim]
    return pj.huesos(fn(f / float(n))), n


def _px(q, esc, alto):
    return [round(float(q[0] * esc), 2), round(float(q[1] * esc), 2), round(float(q[2] * esc * alto), 2)]


def _extra(g, fin, n, ms):
    g['extra'] = max(int(g.get('extra', 0)), int(math.ceil(fin * 1000.0 / ms)) - n + 1)


def anadir(arma, anim, g, ms, esc, alto):
    if arma == 'ballesta' and anim in TIRO:
        _tiro(anim, g, ms, esc, alto)
    elif arma == 'ballesta' and anim == 'recarga':
        n = hab.FOTOGRAMAS['recarga']
        X, _ = _X('ballesta', 'recarga', hab.PISA_GOLPE * n)
        pie = aplica(X['pierna_d'], V((-1.3, 0.6, 0.0)))
        t = round(hab.PISA_GOLPE * n * ms / 1000.0, 4)
        g['preparar'] = [dict(modo='pisoton', t=t, c=_px(V((pie[0], pie[1], 0.0)), esc, alto), color=POLVO)]
        _extra(g, t + 0.7, n, ms)
    elif arma in cu.ARMAS and anim in ('cargar', 'untar'):
        _preparar(arma, anim, g, ms, esc, alto)


def _tiro(anim, g, ms, esc, alto):
    modo, r1, nv, cabeza, abre, golpe = TIRO[anim]
    n = hab.FOTOGRAMAS[anim]
    ts = hab.HAB[anim]['suelta']
    X, _ = _X('ballesta', anim, ts * n - 0.3)   # justo antes de soltar
    R = X['ballesta'][0]
    d = R @ V((0.0, 1.0, 0.0))
    p = aplica(X['ballesta'], bal.NUEZ + V((0.0, bal.LARGO_V, 0.12)))
    o = V((p[0] * esc, p[1] * esc, p[2] * esc * alto))
    ds = V((d[0], d[1], d[2] * alto)); ds = ds / np.linalg.norm(ds)
    if modo == 'clavadora':   # hasta el suelo, por donde apunta
        r1 = float(-o[2] / min(ds[2], -0.05))
    tiro = dict(modo=modo, t=round(ts * n * ms / 1000.0, 4), o=[round(float(v), 2) for v in o],
                dir=[round(float(v), 4) for v in ds], r1=r1, n=nv, virote=True, cabeza=cabeza, abre=abre, golpe=golpe,
                escopeta=anim == 'andanada')
    municion.al_tiro(tiro)   # (25/12) la flecha de la municion cargada
    g['flechas'] = [tiro]
    g['lado'] = LADO
    VEL = 900.0
    vuelo = r1 / (VEL * 0.75) + 0.08 if modo == 'cargado' else r1 / (VEL * 0.34) if anim == "andanada" else r1 / VEL
    _extra(g, tiro['t'] + vuelo + 0.7, n, ms)


def _preparar(arma, anim, g, ms, esc, alto):
    n = cu.FOTOGRAMAS[anim]
    if anim == 'cargar':
        tc = 0.64 if arma == 'arco' else 0.66   # cuando entra la municion nueva
        X, _ = _X(arma, anim, tc * n)
        if arma == 'arco':
            a, dq = arco.CARCAJ
            c = aplica(X['torso'], a - dq * 0.6)
        else:
            c = aplica(X['ballesta'], bal.NUEZ + V((0.0, 1.5, 0.6)))
        t = round(tc * n * ms / 1000.0, 4)
        g['preparar'] = [dict(modo='carga', t=t, c=_px(c, esc, alto), color=MATERIAL)]
        _extra(g, t + 0.45, n, ms)
        return
    t0, t1 = (0.62, 0.78) if arma == 'arco' else (0.58, 0.74)   # lo que vierte (el frasco ya boca abajo)
    X, _ = _X(arma, anim, (t0 + t1) / 2 * n)
    boca = aplica(X['frasco_d'], V((0.0, 2.0, 0.0)))
    if arma == 'arco':
        a, dq = arco.CARCAJ
        c = aplica(X['torso'], a - dq * 0.6)
    else:
        c = aplica(X['ballesta'], bal.NUEZ + V((0.0, bal.LARGO_V, 0.12)))
    t = round(t0 * n * ms / 1000.0, 4)
    vierte = round((t1 - t0) * n * ms / 1000.0, 4)
    g['preparar'] = [dict(modo='untar', t=t, c=_px(c, esc, alto), desde=_px(boca, esc, alto), color=VENENO, dura=vierte)]
    _extra(g, t + vierte + 0.5, n, ms)

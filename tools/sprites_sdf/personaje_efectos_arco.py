# ============================================================
#  personaje_efectos_arco.py -- LOS EFECTOS DEL ARCO en los GIF (24/12). Lo llama personaje_efectos.py. Los pinta
#  scripts/fx/flecha_sdf.gd: la flecha sale de donde esta la punta al soltar, hacia donde apunta de verdad (de la pose), y
#  vuela hasta su alcance (de la ficha). El jefe: "el GIF debe durar hasta que se termine tambien el efecto": 'extra' son los
#  fotogramas de mas (el muñeco se queda en su ultimo fotograma, que ya es la guardia).
# ============================================================
import personaje_municion as municion
import math
import numpy as np
import personaje_arco as arco
import personaje_arco_hab as hab

V = np.array
# (modo, alcance de la ficha, flechas a la vez); la lluvia: el centro a 160 y radio 40
TIRO = {'atacar': ('normal', 200, 1), 'cargado': ('cargado', 240, 1), 'perforante': ('perforante', 220, 1),
        'clavadora': ('clavadora', None, 1), 'salto': ('normal', 160, 1), 'salto_dos': ('normal', 160, 2),
        'lluvia': ('lluvia', None, 9), 'lluvia_sigue': ('lluvia', None, 9)}   # lluvia_sigue: con Sigue lloviendo (el remolino)   # (la lluvia: las MISMAS del puñado, 9)
LLUVIA = dict(centro=(0.0, 160.0, 0.0), radio=40.0)
SUELTA_BASICO = arco.T_T[2]
LADO = 560   # 560 * 1,15 = 644 de lado: cabe la flecha de 240 en cualquier direccion
TAJOS = {'arco': {n: ([], 0) for n in TIRO}}


def _suelta(anim):
    return SUELTA_BASICO if anim == 'atacar' else hab.HAB[anim.replace('_sigue', '')]['suelta']


def _flecha(anim, f):
    """Punta y direccion de la flecha en la cuerda (fotograma f), en el mundo con el cuerpo mirando al sur."""
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    if pj.ARMA != 'arco':
        pj.elegir('arco')
    n, fn = pj.ANIMS[anim]
    X = pj.huesos(fn(f / float(n)))
    R, o = X['flecha']
    d = R @ V((0.0, 1.0, 0.0))
    return aplica(X['flecha'], V((0.0, arco.LARGO, 0.0))), d


def anadir(arma, anim, g, ms, esc, alto):
    if arma != 'arco' or anim not in TIRO:
        return
    import personaje_prueba_sdf as pj
    modo, r1, n_fl = TIRO[anim]
    n = pj.ANIMS[anim][0]
    ts = _suelta(anim)
    f = ts * n - 0.3   # justo antes de soltar
    p, d = _flecha(anim, f)
    o = V((p[0] * esc, p[1] * esc, p[2] * esc * alto))
    ds = V((d[0], d[1], d[2] * alto)); ds = ds / np.linalg.norm(ds)
    if modo == 'clavadora':   # hasta el suelo, por donde apunta
        r1 = float(-o[2] / min(ds[2], -0.05))
    tiro = dict(modo=modo, t=round(ts * n * ms / 1000.0, 4), o=[round(float(v), 2) for v in o],
                dir=[round(float(v), 4) for v in ds], r1=r1 or 0.0, n=n_fl)
    if modo == 'lluvia':
        tiro.update(LLUVIA)
        if anim == 'lluvia_sigue':
            tiro['sigue'] = True
    municion.al_tiro(tiro)   # (25/12) la flecha de la municion cargada
    g['flechas'] = [tiro]
    g['lado'] = LADO   # el cuadro de cada direccion, mas grande (foto_tajos.gd con LADO=560)
    # lo que dura el efecto, y los fotogramas de mas que pide
    fin = tiro['t'] + _dura(tiro)
    g['extra'] = max(0, int(math.ceil(fin * 1000.0 / ms)) - n + 1)


def _dura(e):
    """Lo mismo que flecha_sdf.gd (_dura y _vuelo)."""
    VEL, T_CLAVADA = 900.0, 0.7
    modo, r = e['modo'], e['r1']
    vuelo = r / (VEL * 0.75) + 0.08 if modo == 'cargado' else r / (VEL * 1.5) if modo == 'perforante' else r / VEL
    if modo == 'lluvia':   # (con el remolino de flecha_remolino.gd: 0,82 + 2,4)
        return max(0.06 + 0.95 * 1.1 + T_CLAVADA, (0.06 + 0.95 * 0.8 + 2.4) if e.get('sigue') else 0.0)
    if modo == 'clavadora':
        return vuelo + T_CLAVADA
    return vuelo + (0.35 if modo == 'perforante' else T_CLAVADA)

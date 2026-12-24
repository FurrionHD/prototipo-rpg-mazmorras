# ============================================================
#  personaje_efectos_maza.py -- LOS EFECTOS DE LA MAZA PEQUEÑA en los GIF (23/12). Lo llama personaje_efectos.py, como el
#  estoque: la estela sigue la CABEZA de la maza de verdad (de la pose, efectos_daga.hoja), achatada como el suelo del muñeco
#  ('aplana'); en el culatazo, el MANGO (va por delante, la cabeza atras). En el suelo, los del juego (SueloRoto -> MazaAire):
#  el demoledor, el rompepiernas, el grito de aliento y el muro de aliados, con la medida de su ficha.
#  Cada golpe: (fotograma de salida, de llegada, el del golpe), de las claves de personaje_maza_hab.py (t * fotogramas).
# ============================================================
import personaje_maza_hab as hab

CABEZA = 5.8      # del puño al centro de la cabeza (personaje_maza.py)
MANGO = -2.6      # del puño al final del mango (la lazada)
R = 26


def _c(anim, t0, t1):
    n = hab.FOTOGRAMAS[anim]
    return (round(t0 * n, 2), round(t1 * n, 2), round(t1 * n, 2))


_D = 0.72   # el demoledor: el mazazo de _demoledor(0, 0.72); cae de 0.55 * D a 0.75 * D
TAJOS = {'maza': {'demoledor': ([_c('demoledor', 0.55 * _D, 0.75 * _D)], R),
                  'rompepiernas': ([_c('rompepiernas', 0.25, 0.52)], R),
                  'culatazo': ([_c('culatazo', 0.22, 0.36)], R),
                  'culatazo_2': ([_c('culatazo_2', 0.14, 0.24), _c('culatazo_2', 0.5, 0.6)], R),
                  'grito': ([], R), 'muro': ([], R)}}   # (solo el del suelo)
# CON DOS MAZAS (23/12): la izquierda, 'i'; en el suelo los _DOS del juego
def _ci(anim, t0, t1, mano=None):
    n = hab.FOTOGRAMAS_DUAL.get(anim, hab.FOTOGRAMAS[anim])
    c = (round(t0 * n, 2), round(t1 * n, 2), round(t1 * n, 2))
    return c + (mano,) if mano else c


TAJOS['mazas'] = {'demoledor': ([_ci('demoledor', 0.4, 0.54), _ci('demoledor', 0.4, 0.54, 'i')], R),
                  'rompepiernas': ([_ci('rompepiernas', 0.18, 0.38), _ci('rompepiernas', 0.38, 0.58, 'i')], R),
                  'culatazo': ([_ci('culatazo', 0.16, 0.28), _ci('culatazo', 0.42, 0.54, 'i')], R),
                  'culatazo_2': ([_ci('culatazo_2', 0.12, 0.22), _ci('culatazo_2', 0.34, 0.44, 'i'), _ci('culatazo_2', 0.56, 0.66)], R),
                  'grito': ([], R), 'muro': ([], R)}
_DEM = 0.75 * _D * hab.FOTOGRAMAS['demoledor']
SUELO = {('maza', 'demoledor'): ('MAZA_DEMOLEDOR', round(_DEM, 2), 'circulo', [35, None, 0], None),
         ('maza', 'rompepiernas'): ('MAZA_ROMPE', round(0.42 * hab.FOTOGRAMAS['rompepiernas'], 2), 'cono', [64, 100, 0], None),
         ('maza', 'grito'): ('MAZA_ALIENTO', round(0.3 * hab.FOTOGRAMAS['grito'], 2), 'circulo', [150, 0, 0], None),
         ('maza', 'muro'): ('MAZA_MURO', round(0.58 * hab.FOTOGRAMAS['muro'], 2), 'circulo', [120, 0, 0], None),
         ('mazas', 'demoledor'): ('MAZA_DEMOLEDOR_DOS', round(0.54 * 18, 2), 'circulo', [35, None, 0], None),
         ('mazas', 'rompepiernas'): ('MAZA_ROMPE_DOS', round(0.18 * 20, 2), 'cono', [64, 100, 0], None),
         ('mazas', 'grito'): ('MAZA_ALIENTO_DOS', round(0.3 * 20, 2), 'circulo', [150, 0, 0], None),
         ('mazas', 'muro'): ('MAZA_MURO', round(0.58 * 22, 2), 'circulo', [120, 0, 0], None)}
# CON ESCUDO (24/12): lo mismo, y el aplastamiento (solo escudo normal y grande): el mazazo y el escudazo nuevo de la cara del
# escudo (escudazo_sdf.gd); con Tres tiempos, otro mazazo corto al final
_A = 0.4; _A3 = 0.3   # el mazazo de _demoledor(0, _A) en personaje_maza_hab.py
for _t in ('maza_pequeno', 'maza_normal', 'maza_grande'):
    TAJOS[_t] = dict(TAJOS['maza'])
    for _n in ('demoledor', 'grito', 'muro'):
        SUELO[(_t, _n)] = SUELO[('maza', _n)]
for _t in ('maza_normal', 'maza_grande'):
    TAJOS[_t]['aplastamiento'] = ([_c('aplastamiento', 0.55 * _A, 0.75 * _A)], R)
    TAJOS[_t]['aplastamiento_3'] = ([_c('aplastamiento_3', 0.55 * _A3, 0.75 * _A3), _c('aplastamiento_3', 0.58, 0.68)], R)
ESCUDAZO = {'aplastamiento': (0.5, 0.6), 'aplastamiento_3': (0.38, 0.46)}   # (t) de defender a empujar: el golpe al final
# (la estela del mango: solo el primer golpe del culatazo; el segundo del _2 es el mazazo corto, con la cabeza)
_MANGO = {('culatazo', 0), ('culatazo_2', 0)}


def punta(p, h, esc, anim='', i=0):
    return p + h * (MANGO if (anim, i) in _MANGO else CABEZA) * esc


def anadir(arma, anim, g, ms, esc, alto):
    if arma not in TAJOS:
        return
    for c in g['cortes']:
        c['aplana'] = 0.7071
    if anim in ESCUDAZO and arma in ('maza_normal', 'maza_grande'):
        g['escudazos'] = [_escudazo(arma, anim, ms, esc, alto)]
    fx = _nuevos(arma, anim, ms, esc, alto)
    if fx:
        g['maza_fx'] = fx


# (24/12, el jefe: "rehaz los tres al estilo nuevo") el demoledor, el grito y el muro ya no usan los del juego (MazaAire):
# los pinta scripts/fx/maza_sdf.gd, con la cabeza de la maza de verdad y la medida de la ficha
for _k in [k for k in SUELO if k[1] in ('demoledor', 'grito', 'muro')]:
    del SUELO[_k]
BOCA = (0.0, 2.0, 16.5)   # unidades del modelo: la boca y el pecho, con el cuerpo quieto (en el grito y el muro casi no se mueve)
PECHO = 12.0


def _nuevos(arma, anim, ms, esc, alto):
    import numpy as np
    import personaje_efectos_daga as efectos_daga
    if anim not in ('demoledor', 'grito', 'muro'):
        return None
    dual = arma == 'mazas'
    n = hab.FOTOGRAMAS_DUAL.get(anim, hab.FOTOGRAMAS[anim]) if dual else hab.FOTOGRAMAS[anim]
    px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
    seg = lambda t: round(t * n * ms / 1000, 4)

    def cabeza(t, mano='d'):
        p, h = efectos_daga.hoja(arma, anim, t * n, mano)
        return p + h / np.linalg.norm(h) * CABEZA
    manos = ('d', 'i') if dual else ('d',)
    if anim == 'demoledor':
        t = 0.54 if dual else 0.75 * _D
        return [dict(modo='impacto', t=seg(t), c=px(cabeza(t, m)), r1=35.0) for m in manos]
    if anim == 'grito':
        return [dict(modo='grito', t=[seg(t) for t in (0.3, 0.45, 0.6)], boca=px(BOCA), maza=[px(cabeza(0.45, m)) for m in manos], r1=150.0)]
    golpes = (0.18, 0.34)
    c = [px((cabeza(t, 'd') + cabeza(t, 'i')) * 0.5) if dual else px(cabeza(t)) for t in golpes]
    return [dict(modo='muro', t=[seg(t) for t in golpes], c=c, abre=seg(0.58), pecho=round(PECHO * esc * alto, 2), r1=120.0)]


def _escudazo(arma, anim, ms, esc, alto):
    """La cara del escudo de defender a empujar (como el avance con rodela del estoque)."""
    import numpy as np
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    sil = pj.escudos._silueta(pj.escudos.tam(arma))
    ancho = max(abs(q[0]) for q in sil); altura = max(abs(q[1]) for q in sil)
    n, fn = pj.ANIMS[anim]
    f0, f1 = (t * hab.FOTOGRAMAS[anim] for t in ESCUDAZO[anim])
    T, C, L, U = [], [], [], []
    px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
    for j in range(13):
        f = f0 + (f1 - f0) * j / 12
        X = pj.huesos(fn(f / float(n)))
        c = aplica(X['escudo'], np.zeros(3))
        T.append(round(f * ms / 1000, 4)); C.append(px(c))
        L.append(px(aplica(X['escudo'], np.array((ancho, 0.0, 0.0))) - c)); U.append(px(aplica(X['escudo'], np.array((0.0, 0.0, altura))) - c))
    return dict(t=T, c=C, lat=L, up=U, golpe=round(f1 * ms / 1000, 4))

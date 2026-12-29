# ============================================================
#  personaje_efectos_estoque.py -- LOS EFECTOS DEL ESTOQUE en los GIF (22/12). Lo llama personaje_efectos.py, como la espada
#  corta (personaje_efectos_espada.py): la estela de la PUNTA de verdad en cada estocada (de la pose, efectos_daga.hoja), con
#  lo de delante achatado como el suelo del muñeco ('aplana', tajo_hoja.gd). Los amagos no dejan estela (son engaño); el
#  avance con rodela lleva ademas el escudazo de la cara del escudo (scripts/fx/escudazo_sdf.gd).
#  Cada estocada: (fotograma de salida, de llegada, el del golpe), de las claves de personaje_estoque_hab.py (t * fotogramas).
# ============================================================
import numpy as np
import personaje_estoque_hab as hab
import personaje_armas as armas

PUNTA = 1.35 + armas.largo('estoque') - 0.4   # del puño a la punta, unidades del modelo
R = 26


def _c(anim, t0, t1):
    n = hab.FOTOGRAMAS[anim]
    return (round(t0 * n, 2), round(t1 * n, 2), round(t1 * n, 2))


def _danza(anim, k):
    return [_c(anim, 0.08 + 0.8 * j / k, 0.08 + 0.8 * (j + 0.55) / k) for j in range(k)]


_TODOS = {'fintas': ([_c('fintas', 0.52, 0.64)], R),
          'estocada': ([_c('estocada', 0.36, 0.48)], R),
          'estocada_doble': ([_c('estocada_doble', 0.36, 0.48), _c('estocada_doble', 0.58, 0.68)], R),
          'punzada': ([_c('punzada', 0.28, 0.42)], R),
          'danza': (_danza('danza', 3), R),
          'danza_4': (_danza('danza_4', 4), R)}
_RODELA = {'avance': ([_c('avance', 0.5, 0.62)], R),
           'avance_doble': ([_c('avance_doble', 0.5, 0.62), _c('avance_doble', 0.7, 0.8)], R)}
TAJOS = {'estoque': _TODOS, 'estoque_normal': _TODOS, 'estoque_grande': _TODOS, 'estoque_pequeno': dict(_TODOS, **_RODELA)}
ESCUDAZO = {'avance': (0.4, 0.5), 'avance_doble': (0.4, 0.5)}   # (t) la rodela de delante al golpe
# (22/12, el jefe: "un efecto de la velocidad de la estocada y algo que represente el movimiento de las fintas, del baiteo")
# las estocadas no llevan estela de tajo: las pinta scripts/fx/estocada_sdf.gd (velocidad, rayo de aire, anillos)
FUERZA = {'punzada': 0.65, 'danza': 0.8, 'danza_4': 0.8}
AMAGOS = {'fintas': ((0.03, 0.18), (0.18, 0.35), (0.35, 0.52))}   # (t) cada amago, de la guardia a amagar y volver


def punta(p, h, esc):
    return p + h * PUNTA * esc


def anadir(arma, anim, g, ms, esc, alto):
    """Estelas achatadas, y en el avance el escudazo de la rodela (como personaje_efectos_larga_escudo.anadir)."""
    if arma not in TAJOS:
        return
    # (22/12, el jefe) romper la barrera del sonido (las ondas) SOLO en la estocada unica o en la que remata: la ultima del gesto
    ult = len(g['cortes']) - 1
    g['estocadas'] = [dict(t=c['t'], f=c['f'], d=c['d'], golpe=c['golpes'][0], fuerza=FUERZA.get(anim, 1.0), ondas=i == ult)
                      for i, c in enumerate(g['cortes'])]
    g['cortes'] = []
    if anim in AMAGOS:
        import personaje_efectos_daga as efectos_daga
        n = hab.FOTOGRAMAS[anim]; g['amagos'] = []
        for t0, t1 in AMAGOS[anim]:
            T, F, D = [], [], []
            for j in range(17):
                f = (t0 + (t1 - t0) * j / 16) * n
                p, h = efectos_daga.hoja(arma, anim, f)
                p = p * esc; q = punta(p, h / np.linalg.norm(h), esc)
                T.append(round(f * ms / 1000, 4))
                F.append([round(float(q[0]), 2), round(float(q[1]), 2), round(float(q[2]) * alto, 2)])
                D.append([round(float(p[0]), 2), round(float(p[1]), 2), round(float(p[2]) * alto, 2)])
            g['amagos'].append(dict(t=T, f=F, d=D))
    if anim not in ESCUDAZO or arma != 'estoque_pequeno':
        return
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    sil = pj.escudos._silueta(pj.escudos.tam(arma))
    ancho = max(abs(q[0]) for q in sil); altura = max(abs(q[1]) for q in sil)
    n, fn = pj.ANIMS[anim]
    f0, f1 = (t * hab.FOTOGRAMAS[anim] for t in ESCUDAZO[anim])
    T, C, L, U = [], [], [], []
    for j in range(13):
        f = f0 + (f1 - f0) * j / 12
        X = pj.huesos(fn(f / float(n)))
        c = aplica(X['escudo'], np.zeros(3)); lat = aplica(X['escudo'], np.array((ancho, 0.0, 0.0))) - c
        up = aplica(X['escudo'], np.array((0.0, 0.0, altura))) - c
        px = lambda v: [round(float(v[0] * esc), 2), round(float(v[1] * esc), 2), round(float(v[2] * esc * alto), 2)]
        T.append(round(f * ms / 1000, 4)); C.append(px(c)); L.append(px(lat)); U.append(px(up))
    g['escudazos'] = [dict(t=T, c=C, lat=L, up=U, golpe=round(f1 * ms / 1000, 4))]

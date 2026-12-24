# ============================================================
#  personaje_efectos_punos.py -- LOS EFECTOS DE LOS PUÑOS en los GIF (24/12). Lo llama personaje_efectos.py.
#  Hablado con el jefe: una estela corta del puño y, al dar, un destello pequeño con un anillo de aire. Es la estocada del
#  estoque en pequeño (scripts/fx/estocada_sdf.gd): las copias van del antebrazo al puño (no hay hoja) y sin las ondas de
#  romper la barrera del sonido. Cada golpe: (fotograma de salida, de llegada, el del golpe, la mano), de personaje_punos.py.
# ============================================================
import personaje_punos as punos

N = 12   # fotogramas del ataque (personaje_prueba_sdf: 'atacar')
PUNO = 0.7      # del sitio de la mano al frente del puño, unidades del modelo
ANTEBRAZO = 2.2  # y hacia atras: lo que dejan las copias
FUERZA = 0.8


def _g(t0, t1, mano):
    return (round(t0 * N, 2), round(t1 * N, 2), round(t1 * N, 2), mano)


_UNO_DOS = {'atacar': ([_g(0.12, 0.22, 'i'), _g(0.4, 0.52, 'd')], 0)}
_SOLO_D = {'atacar': ([_g(0.22, 0.4, 'd')], 0)}
TAJOS = {a: (_SOLO_D if '_' in a else _UNO_DOS) for a in punos.ARMAS}


def punta(p, h, esc):
    return p + h * PUNO * esc


def anadir(arma, anim, g, ms, esc, alto):
    """Los golpes pasan a 'estocadas' (las pinta estocada_sdf.gd), con el rastro desde el antebrazo."""
    if arma not in TAJOS or anim not in TAJOS[arma]:
        return
    out = []
    for c in g['cortes']:
        d = []
        for q, p in zip(c['f'], c['d']):   # el puño de atras: el antebrazo, en la misma linea
            k = ANTEBRAZO / PUNO
            d.append([round(p[j] - (q[j] - p[j]) * k, 2) for j in range(3)])
        out.append(dict(t=c['t'], f=c['f'], d=d, golpe=c['golpes'][0], fuerza=FUERZA, ondas=False, anillo=True))
    g['estocadas'] = out
    g['cortes'] = []

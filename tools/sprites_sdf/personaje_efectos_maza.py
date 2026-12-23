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
# (la estela del mango: solo el primer golpe del culatazo; el segundo del _2 es el mazazo corto, con la cabeza)
_MANGO = {('culatazo', 0), ('culatazo_2', 0)}


def punta(p, h, esc, anim='', i=0):
    return p + h * (MANGO if (anim, i) in _MANGO else CABEZA) * esc


def anadir(arma, anim, g, ms, esc, alto):
    if arma not in TAJOS:
        return
    for c in g['cortes']:
        c['aplana'] = 0.7071

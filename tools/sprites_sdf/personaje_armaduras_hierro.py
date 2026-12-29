# ============================================================
#  personaje_armaduras_hierro.py -- HIERRO y HIERRO COMPLETO del personaje 3D, tres versiones de cada una (18/12/2026).
#  La A sale del icono (tools/equipo_armaduras.py). Todo el metal por su material ('arm'), la malla apagada con sus
#  anillas, el cuero del tier y el acento en hebillas; el TABARDO es tela y va con el color de la ropa del jugador (el jefe:
#  "me gustaba la capa de tela").
#    HIERRO   A  cota de malla con cinto, bacinete con nasal y la cofia (el icono)
#             B  cota + TABARDO + capacete de ala ancha
#             C  cota + CORACINA (peto pequeño) y hombreras redondas + yelmo abierto con CARRILLERAS
#    COMPLETO (el jefe: "no me gusta la cabeza cuadrada")
#             A  yelmo REDONDO con visera de RENDIJAS, peto liso, hombreras redondas, escarcelas
#             B  BACINETE EN PUNTA con visera de HOCICO, peto en V con arista, codales con aleta
#             C  CELADA con cola atras y BABERA, peto + TABARDO
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
from personaje_armaduras_base import (V, LADOS, e_, c_, f_, mangas, perneras, botas, peto_v, debajo, tabardo, cota,
                                      cofia)

CASCO = {('hierro', 'A'): 'abierto', ('hierro', 'B'): 'abierto', ('hierro', 'C'): 'abierto',
         ('hierro_completo', 'A'): 'cerrado', ('hierro_completo', 'B'): 'cerrado', ('hierro_completo', 'C'): 'cerrado'}


def _botas_hierro(e):
    # botas de cuero con la espinillera y la puntera de metal
    botas(e, 'arm_cuero', 3.6, 0.12)
    for s, n in LADOS:
        c_(e, (1.3 * s, 0.9, 3.5), (1.3 * s, 1.1, 1.9), 0.75, 0.6, 'arm', 'espin' + n, 'pierna_' + n)
        e_(e, (1.3 * s, 1.75, 0.9), (1.2, 0.9, 0.8), 'arm', 'puntera' + n, 'pierna_' + n)


def _manoplas(e, H):
    for s, n in LADOS:
        e_(e, H['MANO'](s), (1.18, 1.15, 1.22), 'arm_malla', 'guante' + n, 'antebrazo_' + n)
        c_(e, H['MUNECA'](s) + V((0, 0, 0.5)), H['MUNECA'](s), 1.2, 1.2, 'arm_cuero', 'puno' + n, 'antebrazo_' + n)


def hierro(e, H, estilo):
    mangas(e, H, 'arm_cuero', 0.06)          # el jubon de debajo asoma en los brazos
    perneras(e, 'arm_malla', 0.08)
    cota(e, H, bajo=6.4 if estilo != 'B' else 7.0)
    _manoplas(e, H)
    _botas_hierro(e)
    if estilo == 'B':
        tabardo(e)
        cofia(e)
        # EL CAPACETE de ala ancha (el sombrero de hierro)
        f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, -0.2, 19.8)), V((4.0, 3.8, 3.1))), 19.5 - P[:, 2]), 'arm', 'casco',
           'cabeza')
        e_(e, (0, -0.4, 19.6), (5.3, 5.0, 0.36), 'arm', 'ala', 'cabeza')
        c_(e, (0, 3.0, 22.4), (0, -3.8, 22.4), 0.35, 0.35, 'arm', 'cresta', 'cabeza')
        return
    e_(e, (0, 0.05, 8.4), (3.15, 2.35, 0.5), 'arm_cuero', 'cinto', 'torso')
    e_(e, (0, 2.35, 8.4), (0.5, 0.25, 0.42), 'arm_acento', 'hebilla', 'torso')
    if estilo == 'C':
        # LA CORACINA: un peto corto sobre la cota, y hombreras redondas pequeñas
        peto_v(e, 'arm', 13.0, 9.4, 3.3, 2.75, 2.55)
        for s, n in LADOS:
            e_(e, H['HOMBRO'](s) + V((0.45 * s, 0.0, 0.45)), (1.7, 1.7, 1.2), 'arm', 'hombrera' + n, 'brazo_' + n)
            e_(e, H['HOMBRO'](s) + V((0.45 * s, 1.55, 0.45)), (0.28, 0.22, 0.28), 'arm_acento', 'remache' + n, 'brazo_' + n)
        cofia(e)
        # YELMO ABIERTO con CARRILLERAS (las placas de las mejillas) y su cresta baja
        f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, -0.15, 18.9)), V((4.05, 3.85, 3.4))), 18.5 - P[:, 2]), 'arm',
           'casco', 'cabeza')
        for s in (1, -1):
            f_(e, lambda P, s=s: np.maximum(sd_elipsoide(P, V((3.0 * s, 1.5, 17.3)), V((1.2, 1.9, 2.1))), -s * P[:, 0] + 2.2),
               'arm', 'carrillera', 'cabeza')
        c_(e, (0, 2.4, 22.0), (0, -3.6, 21.7), 0.42, 0.42, 'arm', 'cresta', 'cabeza')
        return
    # A: el icono
    cofia(e)
    bac = lambda P: np.maximum(sd_cono(P, V((0, -0.2, 18.9)), V((0, -0.5, 23.0)), 4.15, 0.5), 18.9 - P[:, 2])
    f_(e, bac, 'arm', 'casco', 'cabeza')
    c_(e, (0, 3.85, 19.1), (0, 4.0, 17.2), 0.38, 0.3, 'arm', 'nasal', 'cabeza')


def brazos_metal(e, H, guante=1.18):
    for s, n in LADOS:
        e_(e, H['CODO'](s) + V((0.15 * s, -0.3, 0)), (1.05, 0.85, 0.95), 'arm', 'codo' + n, 'brazo_' + n)
        c_(e, H['CODO'](s) * 0.8 + H['MUNECA'](s) * 0.2, H['MUNECA'](s), 1.2, 1.12, 'arm', 'brazal' + n, 'antebrazo_' + n)
        e_(e, H['MANO'](s), (guante, guante, guante + 0.08), 'arm', 'guante' + n, 'antebrazo_' + n)


def piernas_metal(e, lamas=False, aleta=False, puntera=1.15):
    # QUIJOTE (muslo), RODILLERA, ESPINILLERA y ESCARPE: piezas sueltas con lo oscuro entre ellas
    for s, n in LADOS:
        c_(e, (1.25 * s, 0.1, 7.2), (1.28 * s, 0.15, 5.5), 1.5, 1.4, 'arm', 'quijote' + n, 'muslo_' + n)
        if lamas:
            for k, z in enumerate((7.3, 6.5)):
                e_(e, (1.25 * s, 0.1, z), (1.62, 1.52, 0.32), 'arm', 'qlama%d%s' % (k, n), 'muslo_' + n)
        e_(e, (1.28 * s, 0.65, 4.7), (1.1, 0.9, 1.0), 'arm', 'rodilla' + n, 'pierna_' + n)
        if aleta:
            e_(e, (1.95 * s, 0.75, 4.7), (0.9, 0.35, 1.25), 'arm', 'aleta' + n, 'pierna_' + n)
        c_(e, (1.28 * s, 0.25, 4.0), (1.3 * s, 0.3, 2.3), 1.35, 1.28, 'arm', 'greba' + n, 'pierna_' + n)
    botas(e, 'arm', 2.2, 0.15, puntera=puntera)


def _yelmo_redondo(e):
    # EL YELMO REDONDO con visera de RENDIJAS (no de cubo)
    e_(e, (0, 0.1, 18.3), (4.1, 3.9, 4.0), 'arm', 'casco', 'cabeza')
    e_(e, (0, 2.3, 17.9), (3.35, 1.9, 2.0), 'arm', 'visera', 'cabeza')
    for k, z in enumerate((18.6, 17.8, 17.0)):
        e_(e, (0, 4.05, z), (2.2 - 0.3 * k, 0.4, 0.17), 'rendija', 'rendija', 'cabeza')
    c_(e, (0, 0.5, 22.3), (0, 4.0, 19.0), 0.36, 0.36, 'arm', 'arista_c', 'cabeza')
    e_(e, (0, 0.1, 15.0), (3.6, 3.3, 0.6), 'arm', 'gola', 'cabeza')


def completo(e, H, estilo):
    debajo(e, H)
    brazos_metal(e, H)
    if estilo == 'B':
        # PETO EN V con ARISTA, hombreras en dos lamas, codales con ALETA
        peto_v(e, 'arm', 13.0, 8.8, 3.25, 2.55, 2.45)
        c_(e, (0, 2.5, 12.9), (0, 2.55, 9.0), 0.38, 0.38, 'arm', 'arista', 'torso')
        for k, z in enumerate((8.35, 7.6)):
            e_(e, (0, 0.1, z), (2.9 + 0.08 * k, 2.25, 0.45), 'arm', 'fald%d' % k, 'raiz')
        for s, n in LADOS:
            c = H['HOMBRO'](s) + V((0.5 * s, 0.0, 0.5))
            for k in range(2):
                e_(e, c + V((0.22 * s * k, 0, -0.8 * k)), (1.65 - 0.08 * k, 1.7 - 0.08 * k, 0.75), 'arm', 'hl%d%s' % (k, n),
                   'brazo_' + n)
            e_(e, H['CODO'](s) + V((0.55 * s, -0.45, 0)), (0.35, 0.9, 1.1), 'arm', 'aleta_c' + n, 'brazo_' + n)
        piernas_metal(e, aleta=True)
        # EL BACINETE EN PUNTA con la VISERA DE HOCICO (la cara de perro) y sus respiraderos
        e_(e, (0, 0.05, 18.0), (4.1, 3.85, 3.9), 'arm', 'casco', 'cabeza')
        c_(e, (0, -0.6, 20.4), (0, -1.6, 23.8), 2.6, 0.3, 'arm', 'casco', 'cabeza')
        c_(e, (0, 2.2, 18.0), (0, 5.6, 17.5), 2.4, 0.8, 'arm', 'hocico', 'cabeza')
        for z in (18.5, 17.6):
            e_(e, (0, 4.4, z), (1.5, 0.5, 0.2), 'rendija', 'rendija', 'cabeza')
        e_(e, (0, 0.1, 15.0), (3.6, 3.3, 0.6), 'arm', 'gola', 'cabeza')
        return
    if estilo == 'C':
        peto_v(e, 'arm', 13.0, 9.0, 3.25, 2.3, 2.3)
        tabardo(e, largo=4.0, cintura=True)
        for s, n in LADOS:
            e_(e, H['HOMBRO'](s) + V((0.5 * s, 0.0, 0.45)), (1.75, 1.75, 1.35), 'arm', 'hombrera' + n, 'brazo_' + n)
        piernas_metal(e)
        _yelmo_redondo(e)   # (18/12, el jefe: la C con la cabeza de la A)
        return
    # A: YELMO REDONDO con visera de RENDIJAS (no de cubo)
    peto_v(e, 'arm', 13.0, 9.3, 3.2, 2.7, 2.4)
    e_(e, (0, 0.15, 9.0), (2.95, 2.45, 0.45), 'arm', 'banda', 'torso')
    for s, n in LADOS:
        e_(e, H['HOMBRO'](s) + V((0.5 * s, 0.0, 0.45)), (1.8, 1.8, 1.45), 'arm', 'hombrera' + n, 'brazo_' + n)
        e_(e, H['HOMBRO'](s) + V((0.75 * s, 0.0, -0.85)), (1.6, 1.65, 0.5), 'arm', 'hlama' + n, 'brazo_' + n)
        c_(e, (1.3 * s, 0.6, 8.4), (1.45 * s, 0.9, 6.9), 1.35, 1.5, 'arm', 'escarcela' + n, 'raiz')
    piernas_metal(e)
    _yelmo_redondo(e)

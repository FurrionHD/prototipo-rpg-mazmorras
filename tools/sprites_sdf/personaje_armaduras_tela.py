# ============================================================
#  personaje_armaduras_tela.py -- TELA y CUERO del personaje 3D, tres versiones de cada una para elegir (18/12/2026, el
#  jefe: "prepara diferentes ejemplos, tambien de las de cuero y tela"). La A es la del icono (tools/equipo_armaduras.py);
#  B y C cambian la forma, no el color: todo va por el material ('arm' = la tela o el cuero de su tier).
#    TELA  A  tunica larga con fajin, mangas de campana y CAPUCHA CON PICO (el icono)
#          B  tunica con ESCLAVINA sobre los hombros y la capucha BAJADA a la espalda; pantalon y botas bajas
#          C  TUNICA ABIERTA por delante, con lo de dentro oscuro, el canto en acento y CAPUCHA HONDA
#    CUERO A  jubon con cintas, rodilleras cosidas y casco abierto de cuero (el icono)
#          B  CAPUCHA con capa corta, correa cruzada con hebillas, brazales y botas altas (el explorador)
#          C  jubon TACHONADO, hombreras en capas, faldar de TIRAS y gorro con orejeras
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
import personaje_tela_cabezas as tela_cabezas
from personaje_armaduras_base import V, LADOS, e_, c_, f_, mangas, perneras, botas, faldas, pecho

CASCO = {('tela', 'A'): 'abierto', ('tela', 'B'): '', ('tela', 'C'): 'abierto',
         ('cuero', 'A'): 'abierto', ('cuero', 'B'): 'abierto', ('cuero', 'C'): 'abierto'}


def _capucha(e, pico=True, honda=False):
    r = V((4.45, 4.25, 4.15)) if honda else V((4.35, 4.1, 4.0))
    hueco = V((2.7, 2.4, 2.75)) if honda else V((2.9, 2.2, 2.9))
    cap = lambda P: np.maximum(sd_elipsoide(P, V((0, -0.5, 18.4 + (0.3 if honda else 0))), r),
                               -sd_elipsoide(P, V((0, 3.5 if honda else 3.4, 17.5)), hueco))
    f_(e, cap, 'arm', 'casco', 'cabeza')
    if honda:
        # el borde de la capucha, mas oscuro por dentro (la cara en sombra)
        f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 3.0, 17.6)), V((2.95, 1.0, 3.0))),
                                   -sd_elipsoide(P, V((0, 3.6, 17.5)), V((2.55, 1.2, 2.6)))), 'arm_oscuro', 'casco_in', 'cabeza')
    if pico:
        c_(e, (0, -2.6, 21.4), (0, -4.7, 23.3), 1.4, 0.3, 'arm', 'casco', 'cabeza')


def _tela_c(e, H, piezas):
    con_pecho = 'pecho' in piezas
    if con_pecho:
        # LA TUNICA ABIERTA: la tela por fuera, lo de dentro oscuro en la abertura, y el canto en acento
        pecho(e, 'arm_oscuro', 0.06, 'dentro')
        abertura = lambda P: np.maximum(np.abs(P[:, 0]) - 0.75, 0.5 - P[:, 1])
        f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 0, 10.65)), V((2.95, 2.15, 3.15))), -abertura(P)), 'arm', 'pecho',
           'torso')
        for s, n in LADOS:
            c_(e, (0.85 * s, 2.15, 13.2), (0.75 * s, 2.2, 8.4), 0.32, 0.32, 'arm_acento', 'canto' + n, 'torso')
        faldas(e, 'arm', 8.6, 3.4, 1.85, 2.15, abre=0.35)
        e_(e, (0, 0.05, 8.5), (3.05, 2.25, 0.45), 'arm_cuero', 'faja', 'torso')
        mangas(e, H, 'arm', 0.2, puno='arm', campana=0.75)
    if 'pantalones' in piezas:
        perneras(e, 'arm_oscuro', 0.05)
    if 'botas' in piezas:
        botas(e, 'arm_cuero', 1.9, 0.0)
    if 'casco' in piezas:
        tela_cabezas.poner(e)   # (el jefe: "nos quedamos con el gorro, que esta god") el de mago, con o sin el pecho


def tela(e, H, estilo, piezas=('casco', 'pecho', 'manos', 'pantalones', 'botas')):
    if estilo == 'B':
        pecho(e, 'arm', 0.14)
        faldas(e, 'arm', 8.6, 6.2, 1.8, 1.95)
        e_(e, (0, 0.05, 8.5), (3.1, 2.3, 0.5), 'arm_oscuro', 'faja', 'torso')
        mangas(e, H, 'arm', 0.12, puno='arm')
        perneras(e, 'arm', 0.1)
        botas(e, 'arm_cuero', 2.6, 0.08)
        # LA ESCLAVINA: capa corta sobre los hombros, hasta medio brazo, cerrada al cuello con un broche
        f_(e, lambda P: np.maximum(sd_cono(P, V((0, 0, 14.2)), V((0, 0, 10.6)), 2.6, 4.6), -sd_cono(P, V((0, 0, 14.6)), V((0, 0, 10.0)), 1.7, 3.9)),
           'arm', 'esclavina', 'torso')
        e_(e, (0, 2.0, 13.6), (0.45, 0.3, 0.45), 'arm_acento', 'broche', 'torso')
        # la capucha BAJADA, caida sobre la espalda
        e_(e, (0, -2.6, 13.6), (2.4, 1.3, 1.6), 'arm', 'capucha_b', 'torso')
        return
    if estilo == 'C':
        _tela_c(e, H, piezas)
        return
    # A: el icono
    pecho(e, 'arm', 0.12)
    faldas(e, 'arm', 8.6, 3.6, 1.8, 2.1)
    e_(e, (0, 0.05, 8.5), (3.1, 2.3, 0.55), 'arm_oscuro', 'faja', 'torso')
    mangas(e, H, 'arm', 0.2, puno='arm', campana=0.6)
    perneras(e, 'arm', 0.05)
    botas(e, 'arm', 1.9, 0.0)
    _capucha(e)


def cuero(e, H, estilo):
    pecho(e, 'arm', 0.14)
    e_(e, (0, 0.05, 8.35), (3.08, 2.28, 0.5), 'arm_oscuro', 'cinto', 'torso')
    e_(e, (0, 2.3, 8.35), (0.5, 0.25, 0.42), 'arm_acento', 'hebilla', 'torso')
    perneras(e, 'arm', 0.12)
    if estilo == 'B':
        mangas(e, H, 'arm', 0.1, puno='arm')
        for s, n in LADOS:
            c_(e, H['CODO'](s) * 0.35 + H['MUNECA'](s) * 0.65 + V((0, 0, 0.9)), H['MUNECA'](s), 1.3, 1.3, 'arm_oscuro',
               'brazal' + n, 'antebrazo_' + n)
        # LA CORREA CRUZADA del hombro a la cadera, con dos hebillas
        c_(e, (2.3, 1.75, 13.0), (-2.4, 1.95, 8.7), 0.42, 0.42, 'arm_oscuro', 'correa', 'torso')
        for t in (0.3, 0.65):
            e_(e, V((2.3, 2.05, 13.0)) * (1 - t) + V((-2.4, 2.25, 8.7)) * t, (0.38, 0.2, 0.32), 'arm_acento', 'hebilla2', 'torso')
        botas(e, 'arm_oscuro', 4.4, 0.14)
        for s, n in LADOS:
            e_(e, (1.3 * s, 0.1, 4.4), (1.62, 1.55, 0.5), 'arm_oscuro', 'vuelta' + n, 'pierna_' + n)   # la caña doblada
        # LA CAPUCHA con su capa corta por los hombros (el explorador)
        f_(e, lambda P: np.maximum(sd_cono(P, V((0, -0.3, 14.3)), V((0, -0.6, 10.2)), 2.7, 4.3),
                                   -sd_cono(P, V((0, -0.1, 14.7)), V((0, -0.2, 9.8)), 1.8, 3.6)), 'arm', 'capa', 'torso')
        _capucha(e, pico=True)
        return
    if estilo == 'C':
        mangas(e, H, 'arm', 0.1, puno='arm', hasta_codo=False)
        # TACHONES en filas
        for z in (12.2, 11.0, 9.8):
            for x in (-1.7, -0.6, 0.6, 1.7):
                e_(e, (x, 2.05 - abs(x) * 0.12, z), (0.26, 0.2, 0.26), 'arm_acento', 'tachon', 'torso')
        # HOMBRERAS de cuero en dos capas
        for s, n in LADOS:
            c = H['HOMBRO'](s) + V((0.45 * s, 0.0, 0.5))
            for k in range(2):
                e_(e, c + V((0.2 * s * k, 0, -0.75 * k)), (1.65 - 0.1 * k, 1.65 - 0.1 * k, 0.55), 'arm', 'hc%d%s' % (k, n),
                   'brazo_' + n)
        # EL FALDAR DE TIRAS: lenguetas de cuero colgando del cinto, cada una su grupo
        for k, a in enumerate(np.linspace(-2.6, 2.6, 8)):
            ang = a / 2.9
            cx, cy = 2.9 * np.sin(ang), 2.15 * np.cos(ang)
            hueso = 'muslo_i' if cx > 0 else 'muslo_d'
            for y in (cy, -cy):
                c_(e, (cx, y, 8.2), (cx * 1.08, y * 1.08, 6.2), 0.5, 0.5, 'arm', 'tira%d%s' % (k, 'a' if y > 0 else 'b'), hueso)
        botas(e, 'arm', 3.4, 0.12)
        # GORRO con OREJERAS
        gorro = lambda P: np.maximum(sd_elipsoide(P, V((0, -0.25, 19.0)), V((4.1, 3.85, 3.2))), 18.6 - P[:, 2])
        f_(e, gorro, 'arm', 'casco', 'cabeza')
        for s in (1, -1):
            e_(e, (3.7 * s, -0.2, 17.6), (0.7, 1.5, 1.8), 'arm', 'orejera', 'cabeza')
        e_(e, (0, -0.25, 18.75), (4.2, 3.95, 0.4), 'arm_oscuro', 'aro', 'cabeza')
        return
    # A: el icono
    for z in (12.0, 10.9, 9.8):
        e_(e, (0, 2.2, z), (0.9, 0.22, 0.2), 'arm_oscuro', 'cinta', 'torso')
    mangas(e, H, 'arm', 0.1, puno='arm')
    for s, n in LADOS:
        e_(e, (1.28 * s, 0.75, 4.6), (1.05, 0.8, 1.0), 'arm', 'rodilla' + n, 'pierna_' + n)
    botas(e, 'arm', 3.9, 0.12)
    gorro = lambda P: np.maximum(sd_elipsoide(P, V((0, -0.25, 19.2)), V((4.05, 3.8, 3.1))), 18.9 - P[:, 2])
    f_(e, gorro, 'arm', 'casco', 'cabeza')
    e_(e, (0, -0.25, 19.0), (4.15, 3.9, 0.42), 'arm', 'aro', 'cabeza')

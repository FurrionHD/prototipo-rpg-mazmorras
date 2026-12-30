# ============================================================
#  personaje_ropa.py -- LA ROPA DE DEBAJO del personaje 3D de prueba (18/12/2026, el jefe: "el cuerpo como ahora va
#  desnudo y luego le eliges la ropa, el pelo, etc.; no como lo has hecho, que has hecho un tipo con ropa de base").
#  Los MISMOS modelos que la pantalla de creacion del juego (JugadorSprites.CATALOGO / ropa_sprites.gd):
#    torso:   camisa (manga corta), tunica (manga larga y falda), chaleco (sin mangas)
#    piernas: pantalon (largo), bombacho (hasta la rodilla, ahuecado), faldon (falda hasta la rodilla)
#  El COLOR lo elige el jugador (en el juego tiñe la ropa): aqui entra como 'color_ropa' y sale el material 'ropa'.
#  Con ARMADURA no se dibuja: el juego de cinco piezas la tapa entera.
# ============================================================
import colorsys
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
import personaje_ropa_nuevas as nuevas   # (30/12) las 8 nuevas, en su archivo
TORSOS = ('camisa', 'tunica', 'chaleco') + nuevas.TORSOS
PIERNAS = ('pantalon', 'bombacho', 'faldon') + nuevas.PIERNAS
MANGA_CORTA = 0.62   # de ropa_sprites.gd: la manga corta llega a esa parte del brazo
LADOS = ((1, 'i'), (-1, 'd'))


def tonos(color, oscuro=1.0):
    """Los tres tonos (sombra, base, luz) de un color elegido ('oscuro' < 1 lo apaga: el pantalon)."""
    h, s, v = colorsys.rgb_to_hsv(*color)
    v *= oscuro
    color = colorsys.hsv_to_rgb(h, s, v)
    f = lambda k, sat: colorsys.hsv_to_rgb(h, min(1.0, s * sat), min(1.0, v * k))
    return [f(0.66, 1.1), tuple(color), f(1.25, 0.75)]


def _e(e, c, r, mat, grupo, hueso):
    e.add(lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, grupo, hueso)


def _c(e, a, b, ra, rb, mat, grupo, hueso):
    e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, grupo, hueso)


def vestir(e, H, torso, piernas):
    """H: HOMBRO, CODO, MANO, MUNECA (funciones del lado) y R_BRAZO, R_ANTEBRAZO (gruesos del brazo desnudo)."""
    if torso in nuevas.TORSOS:
        nuevas.vestir_torso(e, H, torso)
        torso = ''
    if piernas in nuevas.PIERNAS:
        nuevas.vestir_piernas(e, torso, piernas)
        piernas = ''
    m = 'ropa'
    if torso:
        _e(e, (0, 0, 10.65), (2.92, 2.12, 3.1), m, 'camisa', 'torso')
        if torso == 'chaleco':
            # abierto por delante: asoma la piel en V
            _c(e, (0, 2.05, 13.3), (0, 2.05, 9.3), 0.9, 0.15, 'piel', 'escote', 'torso')
        for s, n in LADOS:
            if torso == 'chaleco':
                continue
            hombro, codo = H['HOMBRO'](s), H['CODO'](s)
            hasta = codo if torso == 'tunica' else hombro + (codo - hombro) * MANGA_CORTA
            # (18/12, el jefe: "se le cuelan los hombros") la manga tapa tambien el HOMBRO REDONDO del cuerpo desnudo
            _e(e, hombro + V((0.05 * s, 0, 0.1)), (1.56, 1.51, 1.51), m, 'manga' + n, 'brazo_' + n)
            _c(e, hombro, hasta, H['R_BRAZO'] + 0.16, H['R_BRAZO'] + 0.12, m, 'manga' + n, 'brazo_' + n)
            if torso == 'tunica':
                _c(e, codo, H['MUNECA'](s), H['R_ANTEBRAZO'] + 0.14, H['R_ANTEBRAZO'] + 0.2, m, 'manga' + n,
                   'antebrazo_' + n)
        if torso == 'tunica':
            # LA FALDA de la tunica, una mitad por muslo (con su abertura): no hace tubo y deja andar
            for s, n in LADOS:
                _c(e, (1.2 * s, 0.0, 8.4), (1.45 * s, 0.1, 5.7), 1.75, 1.95, m, 'falda' + n, 'muslo_' + n)
    if piernas:
        m = 'ropa_b'   # el pantalon, el mismo color mas oscuro: del mismo tono que la camisa parecia un pijama
        _e(e, (0, 0, 7.95), (2.68, 1.88, 1.6), m, 'calzon', 'raiz')
        for s, n in LADOS:
            if piernas == 'faldon':
                _c(e, (1.2 * s, 0.0, 8.3), (1.5 * s, 0.15, 4.4), 1.75, 2.0, m, 'faldon' + n, 'muslo_' + n)
            elif piernas == 'bombacho':
                _e(e, (1.3 * s, 0.05, 6.1), (1.75, 1.7, 2.1), m, 'pernera' + n, 'muslo_' + n)
                _e(e, (1.3 * s, 0.1, 4.4), (1.45, 1.4, 0.45), m, 'pernera' + n, 'pierna_' + n)
            else:
                _c(e, (1.25 * s, 0, 7.6), (1.28 * s, 0.05, 4.6), 1.5, 1.4, m, 'pernera' + n, 'muslo_' + n)
                _c(e, (1.28 * s, 0.05, 4.6), (1.3 * s, 0.1, 2.4), 1.4, 1.32, m, 'pernera' + n, 'pierna_' + n)

# ============================================================
#  personaje_ropa_nuevas.py -- LAS ROPAS NUEVAS (30/12, el jefe; valen para los dos cuerpos)
#  Torsos: corpiño, blusa, jubon, sin mangas. Piernas: falda corta, falda larga, mallas, rodilleras.
#  OJO con el horno (personaje_horno_todo): la capa del torso coge SOLO el material 'ropa' y la de las piernas SOLO
#  'ropa_b' (las dos en gris, las tiñe el juego). Asi que cada prenda va entera en su material, y los detalles (el
#  corsé, la lazada, el pespunte, las rodilleras) salen por su FORMA y por su raya de dentro (grupo propio).
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
TORSOS = ('corpino', 'blusa', 'jubon', 'sin_mangas')
PIERNAS = ('falda_corta', 'falda_larga', 'mallas', 'rodilleras')
# (30/12, el jefe: "dales la capa de cuero a los detalles") los detalles van en 'ropa_cuero', de color fijo, y el horno
# los saca en su capa (detalle_torso_<ropa> / detalle_piernas_<ropa>), aparte de la prenda que se tiñe.
CUERO = 'ropa_cuero'
DETALLES = {'torso': ('corpino',), 'piernas': ('mallas', 'rodilleras')}
LADOS = ((1, 'i'), (-1, 'd'))
MANGA_CORTA = 0.62


def _e(e, c, r, mat, grupo, hueso):
    e.add(lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, grupo, hueso)


def _c(e, a, b, ra, rb, mat, grupo, hueso):
    e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, grupo, hueso)


def _manga(e, H, s, n, hasta, ancha=0.0, m='ropa'):
    hombro, codo = H['HOMBRO'](s), H['CODO'](s)
    _e(e, hombro + V((0.05 * s, 0, 0.1)), (1.56, 1.51, 1.51), m, 'manga' + n, 'brazo_' + n)
    if hasta == 'corta':
        _c(e, hombro, hombro + (codo - hombro) * MANGA_CORTA, H['R_BRAZO'] + 0.16, H['R_BRAZO'] + 0.12, m, 'manga' + n,
           'brazo_' + n)
        return
    _c(e, hombro, codo, H['R_BRAZO'] + 0.16, H['R_BRAZO'] + 0.14 + ancha * 0.4, m, 'manga' + n, 'brazo_' + n)
    mu = H['MUNECA'](s)
    _c(e, codo, mu, H['R_ANTEBRAZO'] + 0.14 + ancha * 0.5, H['R_ANTEBRAZO'] + 0.2 + ancha, m, 'manga' + n,
       'antebrazo_' + n)
    if ancha:
        # EL PUÑO: una tira ceñida en la muñeca, con su raya (grupo propio)
        _c(e, mu + (codo - mu) * 0.06, mu - (codo - mu) * 0.04, H['R_ANTEBRAZO'] + 0.24, H['R_ANTEBRAZO'] + 0.22, m,
           'puno' + n, 'antebrazo_' + n)


def _pespunte(P):
    # el JUBON acolchado: rombos en la superficie (la raya oscura la pone el contorno de dentro entre rombo y rombo)
    capa = np.abs(sd_elipsoide(P, V((0.0, 0.0, 10.65)), V((3.02, 2.22, 3.17)))) - 0.07
    k = 1.15
    a = np.abs(((P[:, 0] + P[:, 2]) / k) % 1.0 - 0.5) * k
    b = np.abs(((P[:, 0] - P[:, 2]) / k) % 1.0 - 0.5) * k
    return np.maximum(capa, np.minimum(a, b) - 0.09)


def vestir_torso(e, H, torso):
    m = 'ropa'
    grueso = {'jubon': (3.0, 2.2, 3.15)}.get(torso, (2.92, 2.12, 3.1))
    _e(e, (0, 0, 10.65), grueso, m, 'camisa', 'torso')
    if torso == 'corpino':
        # el CORSÉ ceñido a la cintura, con su LAZADA por delante (dos X)
        _e(e, (0, 0, 9.45), (3.12, 2.36, 1.9), m, 'corse', 'torso')
        for z0 in (10.15, 8.95):
            for s in (1, -1):
                _c(e, (-0.5 * s, 2.42, z0 + 0.5), (0.5 * s, 2.42, z0 - 0.5), 0.17, 0.17, CUERO, 'det_lazada%d' % s, 'torso')
        for s, n in LADOS:
            _manga(e, H, s, n, 'corta')
    elif torso == 'blusa':
        _c(e, (0, 1.95, 13.4), (0, 2.05, 11.9), 0.62, 0.12, 'piel', 'escote', 'torso')
        for s, n in LADOS:
            _manga(e, H, s, n, 'larga', ancha=0.45)
    elif torso == 'jubon':
        e.add(_pespunte, m, 0.0, 'pespunte', 'torso')
        _c(e, (0, 0.0, 12.9), (0, 0.15, 13.9), 1.55, 1.4, m, 'cuello_alto', 'torso')
        for s, n in LADOS:
            _manga(e, H, s, n, 'larga')
    elif torso == 'sin_mangas':
        # sin mangas y con un CINTURON ancho de tela (asoman los hombros desnudos)
        _e(e, (0, 0.05, 8.7), (3.08, 2.3, 0.62), m, 'faja', 'torso')


def vestir_piernas(e, torso, piernas):
    m = 'ropa_b'
    _e(e, (0, 0, 7.95), (2.68, 1.88, 1.6), m, 'calzon', 'raiz')
    ajustado = piernas in ('falda_corta', 'mallas')
    for s, n in LADOS:
        r = (1.38, 1.3, 1.26) if ajustado else (1.5, 1.4, 1.32)
        if piernas != 'falda_larga':
            _c(e, (1.25 * s, 0, 7.6), (1.28 * s, 0.05, 4.6), r[0], r[1], m, 'pernera' + n, 'muslo_' + n)
            _c(e, (1.28 * s, 0.05, 4.6), (1.3 * s, 0.1, 2.4), r[1], r[2], m, 'pernera' + n, 'pierna_' + n)
        if piernas == 'mallas':
            # BOTAS ALTAS hasta la rodilla, con su vuelta arriba
            _c(e, (1.28 * s, 0.1, 4.3), (1.3 * s, 0.12, 2.2), 1.42, 1.36, CUERO, 'det_bota' + n, 'pierna_' + n)
            _e(e, (1.28 * s, 0.08, 4.3), (1.68, 1.62, 0.42), CUERO, 'det_vuelta' + n, 'pierna_' + n)
        elif piernas == 'rodilleras':
            _e(e, (1.28 * s, 1.0, 4.6), (1.05, 0.78, 1.05), CUERO, 'det_rodillera' + n, 'pierna_' + n)
        elif piernas == 'falda_larga':
            # LA FALDA LARGA, una mitad por pierna (con su abertura: deja andar y luchar), hasta el tobillo
            _c(e, (1.15 * s, 0.0, 8.3), (1.45 * s, 0.1, 4.6), 1.8, 2.05, m, 'falda' + n, 'muslo_' + n)
            _c(e, (1.45 * s, 0.1, 4.75), (1.55 * s, 0.2, 2.15), 2.05, 2.25, m, 'falda' + n, 'pierna_' + n)
    if piernas == 'falda_corta':
        _c(e, (0, 0, 8.7), (0, 0.15, 5.7), 2.8, 3.9, m, 'falda', 'raiz')
    elif piernas == 'falda_larga':
        _c(e, (0, 0, 8.7), (0, 0.05, 7.0), 2.85, 3.15, m, 'falda_cadera', 'raiz')

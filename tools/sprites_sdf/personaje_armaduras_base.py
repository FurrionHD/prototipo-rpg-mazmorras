# ============================================================
#  personaje_armaduras_base.py -- LAS PIEZAS COMUNES de las armaduras del personaje 3D (18/12/2026): mangas, perneras,
#  botas, faldas por muslo, el peto en V, lo oscuro de debajo y el tabardo. Las usan personaje_armaduras_tela.py,
#  personaje_armaduras_hierro.py y personaje_armaduras_placas.py.
#  H = las medidas del cuerpo (HOMBRO, CODO, MANO, MUNECA como funciones del lado; R_BRAZO, R_ANTEBRAZO).
#  Materiales por ROL (personaje_paleta.py): 'arm', 'arm_malla', 'arm_cuero', 'arm_oscuro', 'arm_acento'; y 'ropa', el
#  color que eligio el jugador (el tabardo es tela: va con el color de su ropa, no con el del metal).
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
LADOS = ((1, 'i'), (-1, 'd'))
CABEZA_C = V((0.0, 0.2, 17.6))      # la cabeza: centro y radios (personaje_prueba_sdf.py)
CABEZA_R = V((3.75, 3.45, 3.55))


def e_(e, c, r, mat, grupo, hueso):
    e.add(lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, grupo, hueso)


def c_(e, a, b, ra, rb, mat, grupo, hueso):
    e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, grupo, hueso)


def f_(e, fn, mat, grupo, hueso):
    e.add(fn, mat, 0.0, grupo, hueso)


def mangas(e, H, mat, mas, puno=None, campana=0.0, hasta_codo=False):
    for s, n in LADOS:
        e_(e, H['HOMBRO'](s) + V((0.05 * s, 0, 0.1)), (1.4 + mas, 1.35 + mas, 1.35 + mas), mat, 'manga' + n, 'brazo_' + n)
        c_(e, H['HOMBRO'](s), H['CODO'](s), H['R_BRAZO'] + mas, H['R_BRAZO'] - 0.1 + mas, mat, 'manga' + n, 'brazo_' + n)
        if not hasta_codo:
            c_(e, H['CODO'](s), H['MUNECA'](s), H['R_BRAZO'] - 0.1 + mas, H['R_ANTEBRAZO'] + mas + campana, mat,
               'manga' + n, 'antebrazo_' + n)
        if puno:
            e_(e, H['MANO'](s), (1.15, 1.12, 1.2), puno, 'guante' + n, 'antebrazo_' + n)


def perneras(e, mat, mas, hasta=2.4):
    e_(e, (0, 0, 7.95), (2.62 + mas, 1.82 + mas, 1.58 + mas), mat, 'calzon', 'raiz')
    for s, n in LADOS:
        c_(e, (1.25 * s, 0, 7.6), (1.28 * s, 0.05, 4.6), 1.3 + mas, 1.18 + mas, mat, 'pernera' + n, 'muslo_' + n)
        c_(e, (1.28 * s, 0.05, 4.6), (1.3 * s, 0.1, hasta), 1.18 + mas, 1.05 + mas, mat, 'pernera' + n, 'pierna_' + n)


def botas(e, mat, alto, mas, puntera=1.0, grupo='bota'):
    for s, n in LADOS:
        e_(e, (1.3 * s, 0.5, 1.25), (1.45 + mas, 1.85 * puntera + mas, 1.35 + mas * 0.5), mat, grupo + n, 'pierna_' + n)
        c_(e, (1.3 * s, 0.1, 1.6), (1.3 * s, 0.08, alto), 1.36 + mas, 1.3 + mas, mat, grupo + n, 'pierna_' + n)


def faldas(e, mat, z0, z1, r0, r1, grupo='falda', abre=0.25):
    # UNA MITAD POR MUSLO, colgada de su hueso: la falda se abre al andar y no hace tubo con las piernas
    for s, n in LADOS:
        c_(e, (1.2 * s, 0.0, z0), ((1.3 + abre) * s, 0.1, z1), r0, r1, mat, grupo + n, 'muslo_' + n)


def pecho(e, mat, mas=0.12, grupo='pecho'):
    e_(e, (0, 0, 10.65), (2.75 + mas, 1.95 + mas, 3.05 + mas * 0.5), mat, grupo, 'torso')


def peto_v(e, mat, z0=13.0, z1=8.8, r0=3.25, r1=2.6, fondo=2.45, grupo='peto'):
    # EL PETO EN V: ancho de hombros, estrecho de cintura, plano por delante y por detras (si no, cilindro)
    # (18/12) ABOMBADO por delante y no cortado en plano: el plano vertical cogia el tono mas hondo del metal y el pecho
    # salia negro. El cono da la V; el elipsoide, la panza redonda que recibe la luz.
    zc, rz = (z0 + z1) * 0.5, (z0 - z1) * 0.5 + 1.0
    e.add(lambda P: np.maximum(sd_cono(P, V((0, 0.15, z0)), V((0, 0.15, z1)), r0, r1),
                               sd_elipsoide(P, V((0, 0.15, zc)), V((r0 + 0.4, fondo + 0.1, rz)))), mat, 0.0, grupo, 'torso')


def debajo(e, H, mat='arm_oscuro'):
    # lo de debajo de los de metal: OSCURO, asoma solo en las juntas (el 'anillo_oscuro' de los iconos)
    pecho(e, mat, 0.08, 'debajo')
    mangas(e, H, mat, 0.08)
    perneras(e, mat, 0.08)


def tabardo(e, mat='ropa', largo=4.6, cinto='arm_cuero', cintura=False):
    # EL TABARDO (el jefe: "me gustaba la capa de tela"): cae por delante y por detras, abierto por los lados
    # va POR ENCIMA de la cota y del peto (antes quedaba tapado y solo asomaba el bajo): mas ancho que ellos
    if cintura:
        # (18/12, el jefe: "no se nota el cinturon que marque la cintura") ESTRECHO de cintura y el cinto apretado encima,
        # con su hebilla; la falda sale ancha por debajo
        peto_v(e, mat, 13.2, 8.4, 3.45, 2.45, 2.6, 'tabardo')
    else:
        peto_v(e, mat, 13.2, 8.6, 3.45, 3.0, 2.72, 'tabardo')
    for y, g in ((1.0, 'tab_d'), (-1.0, 'tab_t')):
        top = 8.25 if cintura else 8.8   # con cinto, los panos salen POR DEBAJO de el (si no, lo tapaban)
        f_(e, lambda P, y=y, top=top: np.maximum.reduce([sd_cono(P, V((0, 1.2 * y, top)), V((0, 1.9 * y, largo)), 2.0 if cintura else 2.15, 2.3),
                                       np.abs(P[:, 1] - 1.95 * y) - 0.8, P[:, 2] - (8.4 if cintura else 30.0)]), mat, g, 'raiz')
    if cinto and cintura:
        e_(e, (0, 0.1, 8.85), (3.1, 2.9, 0.95), cinto, 'cinto', 'torso')   # que sobresalga del tabardo
        e_(e, (0, 2.98, 8.85), (0.85, 0.32, 0.75), 'arm_acento', 'hebilla', 'torso')
        e_(e, (0, 3.2, 8.85), (0.4, 0.2, 0.35), cinto, 'hebilla_in', 'torso')
    elif cinto:
        e_(e, (0, 0.05, 8.6), (3.2, 2.85, 0.48), cinto, 'cinto', 'torso')


def anillas(e, base, mas, grupo, hueso, paso=0.7):
    # LAS ANILLAS de la malla: una red de bolitas del metal claro que asoman apenas por encima de la pieza (el damero del
    # icono). Sin ellas la cota era una tunica gris.
    def f(P, base=base):
        q = np.mod(P + paso * 0.5, paso) - paso * 0.5
        return np.maximum(base(P) - mas, np.sqrt((q * q).sum(axis=1)) - 0.27)
    e.add(f, 'arm', 0.0, grupo, hueso)


def cota(e, H, bajo=6.4, mangas_cortas=True):
    # LA COTA DE MALLA: hasta 'bajo', abierta por delante y por detras (una mitad por muslo), con sus anillas
    t = lambda P: sd_elipsoide(P, V((0, 0, 10.45)), V((3.05, 2.25, 3.35)))
    f_(e, t, 'arm_malla', 'cota', 'torso')
    anillas(e, t, 0.12, 'cota', 'torso')
    for s, n in LADOS:
        fa = lambda P, s=s: sd_cono(P, V((1.25 * s, 0.0, 8.4)), V((1.45 * s, 0.05, bajo)), 1.75, 1.8)
        f_(e, fa, 'arm_malla', 'faldac' + n, 'muslo_' + n)
        anillas(e, fa, 0.12, 'faldac' + n, 'muslo_' + n)
        hasta = H['HOMBRO'](s) * 0.45 + H['CODO'](s) * 0.55 if mangas_cortas else H['CODO'](s)
        m = lambda P, s=s, hasta=hasta: np.minimum(
            sd_cono(P, H['HOMBRO'](s), hasta, H['R_BRAZO'] + 0.22, H['R_BRAZO'] + 0.15),
            sd_elipsoide(P, H['HOMBRO'](s) + V((0.05 * s, 0, 0.1)), V((1.62, 1.58, 1.58))))
        f_(e, m, 'arm_malla', 'mangac' + n, 'brazo_' + n)
        anillas(e, m, 0.12, 'mangac' + n, 'brazo_' + n)


def cofia(e, abajo=15.6):
    # LA COFIA de malla: por los lados y la nuca, la cara al aire
    c = lambda P: np.maximum(np.maximum(sd_elipsoide(P, V((0, -0.3, 17.6)), V((4.3, 4.05, 3.9))),
                                        -sd_elipsoide(P, V((0, 3.4, 17.4)), V((2.9, 2.3, 2.9)))), abajo - P[:, 2])
    f_(e, c, 'arm_malla', 'cofia', 'cabeza')
    anillas(e, c, 0.12, 'cofia', 'cabeza')
    # el cuello de la cofia cae sobre los hombros
    c2 = lambda P: np.maximum(sd_cono(P, V((0, 0.0, 15.9)), V((0, 0.0, 13.2)), 3.2, 3.7), -sd_cono(P, V((0, 0.4, 16.5)), V((0, 0.4, 13.0)), 1.9, 1.9))
    f_(e, c2, 'arm_malla', 'cofia2', 'torso')
    anillas(e, c2, 0.12, 'cofia2', 'torso')


def ribete(e, centro, radios, mat, grupo, hueso):
    # un canto delgado (el acento) por debajo del borde de una pieza: asoma solo en el filo
    e_(e, centro, radios, mat, grupo, hueso)

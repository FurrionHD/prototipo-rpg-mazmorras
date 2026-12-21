# ============================================================
#  personaje_armaduras_placas.py -- LAS PLACAS del personaje 3D, tres versiones con PERSONALIDAD (18/12/2026, el jefe:
#  "la de placas es un poco cutre, no se notan las placas, hay que darles personalidad"). Lo que tienen las tres (el
#  icono): piezas sueltas con lo oscuro en las juntas, el peto con LAMAS abajo, guanteletes articulados y el ACENTO del
#  tier (laton / bronce / oro) en los cantos y remaches -- en el juego el acento es "el oro de una cresta".
#    A  GOTICA      peto con ACANALADURAS, hombreras altas con GUARDACUELLO levantado, rodilleras con aleta, escarpes en
#                   punta y el ARMET con visera de PICO
#    B  DE TORNEO   hombreras ENORMES en tres capas con el canto en acento, peto abombado con arista, gorjal alto y el
#                   yelmo con CRESTA
#    C  PESADA      peto con FALDAR largo de lamas, hombreras con ESPOLON, guanteletes grandes y el yelmo de REJILLA
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono
from personaje_armaduras_base import V, LADOS, e_, c_, f_, peto_v, debajo
from personaje_armaduras_hierro import brazos_metal, piernas_metal

CASCO = {('placas', 'A'): 'cerrado', ('placas', 'B'): 'cerrado', ('placas', 'C'): 'cerrado'}


def _lamas(e, z0, n, alto=0.75, r=(2.85, 2.4), crece=0.1, hueso_bajo='raiz'):
    # cada lama un poco mas ancha que la de encima (asoma su canto) y lo oscuro de debajo entre ellas
    for k in range(n):
        z = z0 - alto * k
        e_(e, (0, 0.15, z), (r[0] + crece * k, r[1] + crece * 0.8 * k, alto * 0.78), 'arm', 'lama%d' % k,
           'torso' if z > 8.9 else hueso_bajo)


def _guanteletes(e, H, grande=False):
    for s, n in LADOS:
        c_(e, H['MUNECA'](s) + V((0, 0, 0.55)), H['MUNECA'](s) + V((0, 0, -0.3)), 1.2, 1.5 if grande else 1.35, 'arm',
           'puno' + n, 'antebrazo_' + n)
        e_(e, H['MUNECA'](s) + V((0, 1.25, 0.1)), (0.28, 0.22, 0.28), 'arm_acento', 'remache_m' + n, 'antebrazo_' + n)


def _gotica(e, H):
    peto_v(e, 'arm', 13.1, 10.3, 3.3, 3.0, 2.5)
    # las ACANALADURAS: aristas finas que abren en abanico desde la cintura
    for x in (-1.5, -0.75, 0.0, 0.75, 1.5):
        c_(e, (x * 1.25, 2.5 - abs(x) * 0.2, 12.9), (x * 0.45, 2.6, 10.4), 0.24, 0.2, 'arm', 'acanal', 'torso')
    _lamas(e, 10.0, 4, 0.72)
    for s, n in LADOS:
        c = H['HOMBRO'](s) + V((0.5 * s, 0.0, 0.5))
        e_(e, c, (1.85, 1.85, 1.2), 'arm', 'hombrera' + n, 'brazo_' + n)
        e_(e, c + V((0.25 * s, 0, -1.0)), (1.7, 1.75, 0.5), 'arm', 'hl' + n, 'brazo_' + n)
        e_(e, c + V((0.2 * s, 0, -0.72)), (1.88, 1.9, 0.2), 'arm_acento', 'hl_canto' + n, 'brazo_' + n)
        # EL GUARDACUELLO: la placa que sube del hombro junto a la cabeza
        f_(e, lambda P, c=c, s=s: np.maximum(sd_elipsoide(P, c + V((-0.75 * s, 0.0, 1.5)), V((0.3, 1.7, 1.3))), c[2] + 0.8 - P[:, 2]),
           'arm', 'guarda' + n, 'brazo_' + n)
    brazos_metal(e, H, 1.1)
    _guanteletes(e, H)
    piernas_metal(e, lamas=True, aleta=True, puntera=1.45)
    # EL ARMET con VISERA DE PICO (de gorrion) y su ranura
    e_(e, (0, 0.0, 18.6), (4.1, 3.95, 3.75), 'arm', 'casco', 'cabeza')
    c_(e, (0, 2.2, 18.3), (0, 5.8, 17.6), 2.5, 0.45, 'arm', 'pico', 'cabeza')
    e_(e, (0, 3.95, 18.75), (2.4, 0.6, 0.3), 'rendija', 'rendija', 'cabeza')
    c_(e, (0, 0.0, 22.4), (0, 3.5, 19.6), 0.34, 0.34, 'arm', 'arista_c', 'cabeza')
    for k, z in enumerate((16.0, 15.3)):
        e_(e, (0, 0.3, z), (3.75 - 0.25 * k, 3.55 - 0.25 * k, 0.4), 'arm', 'anillo%d' % k, 'cabeza')
    for s in (1, -1):
        e_(e, (3.6 * s, 1.6, 17.6), (0.3, 0.3, 0.3), 'arm_acento', 'bisagra', 'cabeza')


def _yelmo_rejilla(e):
    # EL YELMO DE REJILLA: cupula, y delante los barrotes de la visera con lo oscuro detras
    e_(e, (0, 0.0, 18.5), (4.15, 4.0, 3.9), 'arm', 'casco', 'cabeza')
    e_(e, (0, 3.0, 17.6), (2.6, 1.05, 1.7), 'rendija', 'rendija', 'cabeza')
    for x in (-1.6, -0.8, 0.0, 0.8, 1.6):
        c_(e, (x, 3.55, 19.2), (x * 0.9, 3.75, 16.2), 0.24, 0.24, 'arm', 'barrote', 'cabeza')
    e_(e, (0, 3.2, 19.35), (2.9, 1.0, 0.36), 'arm_acento', 'rejilla', 'cabeza')
    e_(e, (0, 0.1, 15.2), (3.7, 3.4, 0.65), 'arm', 'gola', 'cabeza')



def _torneo(e, H):
    # peto ABOMBADO con arista y el canto del cuello en acento
    e_(e, (0, 0.35, 11.4), (3.15, 2.55, 2.25), 'arm', 'peto', 'torso')
    c_(e, (0, 2.85, 13.0), (0, 2.75, 9.6), 0.4, 0.4, 'arm', 'arista', 'torso')
    _lamas(e, 9.15, 3, 0.75, crece=0.12)
    for k, z in enumerate((13.5, 14.0, 14.45)):
        e_(e, (0, 0.1, z), (2.55 - 0.2 * k, 2.15 - 0.2 * k, 0.3), 'arm', 'gorjal%d' % k, 'torso')
    e_(e, (0, 0.1, 13.3), (2.62, 2.22, 0.18), 'arm_acento', 'gorjal_canto', 'torso')
    for s, n in LADOS:
        # HOMBRERAS ENORMES en tres capas, cada canto en acento
        c = H['HOMBRO'](s) + V((0.6 * s, 0.0, 0.65))
        e_(e, c, (2.15, 2.1, 1.45), 'arm', 'hcup' + n, 'brazo_' + n)
        for k in range(2):
            cc = c + V((0.35 * s * (k + 1), 0, -1.05 - 0.8 * k))
            e_(e, cc, (1.95 - 0.12 * k, 2.0 - 0.12 * k, 0.5), 'arm', 'hl%d%s' % (k, n), 'brazo_' + n)
            e_(e, cc + V((0, 0, -0.32)), (1.98 - 0.12 * k, 2.03 - 0.12 * k, 0.16), 'arm_acento', 'hc%d%s' % (k, n), 'brazo_' + n)
    brazos_metal(e, H, 1.12)
    _guanteletes(e, H)
    piernas_metal(e, lamas=True)
    # (18/12, el jefe) EL YELMO DE REJILLA de la pesada con la CRESTA de la de torneo (una aleta de delante a atras, canto
    # en acento)
    _yelmo_rejilla(e)
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, -0.6, 21.7)), V((0.4, 4.0, 2.2))), 20.5 - P[:, 2]), 'arm', 'cresta', 'cabeza')
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, -0.6, 21.7)), V((0.45, 4.1, 2.3))), -(P[:, 2] - 23.5)), 'arm_acento',
       'cresta_c', 'cabeza')

def _pesada(e, H):
    peto_v(e, 'arm', 13.1, 9.6, 3.35, 3.0, 2.55)
    c_(e, (0, 2.65, 13.0), (0, 2.7, 9.8), 0.36, 0.36, 'arm', 'arista', 'torso')
    # el FALDAR LARGO de lamas, hasta medio muslo (abierto: cuelga de cada muslo)
    _lamas(e, 9.3, 2, 0.75)
    for s, n in LADOS:
        for k, z in enumerate((8.0, 7.2, 6.4)):
            e_(e, (1.3 * s, 0.1, z), (1.85 + 0.08 * k, 1.85 + 0.06 * k, 0.45), 'arm', 'fl%d%s' % (k, n), 'muslo_' + n)
        # HOMBRERAS con ESPOLON
        c = H['HOMBRO'](s) + V((0.55 * s, 0.0, 0.55))
        e_(e, c, (2.0, 1.95, 1.35), 'arm', 'hombrera' + n, 'brazo_' + n)
        e_(e, c + V((0.3 * s, 0, -1.1)), (1.85, 1.85, 0.5), 'arm', 'hl' + n, 'brazo_' + n)
        c_(e, c + V((0.6 * s, 0, 0.9)), c + V((1.3 * s, 0, 2.6)), 0.55, 0.1, 'arm', 'espolon' + n, 'brazo_' + n)
        e_(e, c + V((0.5 * s, 1.7, 0.3)), (0.3, 0.25, 0.3), 'arm_acento', 'remache' + n, 'brazo_' + n)
    brazos_metal(e, H, 1.3)
    _guanteletes(e, H, grande=True)
    piernas_metal(e, puntera=1.2)
    _yelmo_rejilla(e)

def placas(e, H, estilo):
    debajo(e, H)
    {'A': _gotica, 'B': _torneo, 'C': _pesada}.get(estilo, _gotica)(e, H)

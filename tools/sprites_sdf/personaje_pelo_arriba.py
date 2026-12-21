# ============================================================
#  personaje_pelo_arriba.py -- LOS PEINADOS QUE SUBEN (18/12 noche, el jefe: "necesito algunos mas que sean mas para
#  arriba, no tan planos todos"; y "el rapado es feo de pelotas"). Con PUAS y volumen por encima del craneo:
#    punta       mechones de punta hacia arriba y atras, y dos hacia delante sobre la frente
#    tupe        los lados cortos y un TUPE alto que sube por delante y cae hacia atras
#    cresta      los lados rapados y una fila de puas de la frente a la nuca
#    alborotado  puas cortas hacia todos lados por encima
#    rapado      (rehecho) cortito pero con cuerpo: el casquete con algo de grosor arriba y una textura de puntitas
#  Cada pua es un cono que sale del craneo en la direccion (theta desde arriba, phi alrededor: 90 = delante).
# ============================================================
import math
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
CENTRO = V((0.0, 0.2, 17.6))
RADIOS = V((3.75, 3.45, 3.55))
PEINADOS = ('punta', 'tupe', 'cresta', 'alborotado')


def _dir(theta, phi):
    return V((math.sin(theta) * math.cos(math.radians(phi)), math.sin(theta) * math.sin(math.radians(phi)), math.cos(theta)))


def _pua(e, n, theta, phi, largo, ancho=1.0, sube=0.45, adelanta=0.0):
    d = _dir(theta, phi)
    base = CENTRO + RADIOS * d * 0.92
    hacia = d * (1 - sube) + V((0, adelanta, sube))
    hacia /= np.linalg.norm(hacia)
    e.add(lambda P, a=base, b=base + hacia * largo: sd_cono(P, a, b, ancho, 0.12), 'pelo', 0.0, 'pua%d' % n, 'cabeza')


def _cara(P, frente):
    return np.maximum(np.maximum(1.0 - P[:, 1], P[:, 2] - frente), np.abs(P[:, 0]) - 3.0)


def casquete(e, grueso, frente=19.7, baja=15.8, arriba=0.0):
    # el pelo pegado al craneo; 'arriba' le da mas grosor en lo alto (el rapado con cuerpo)
    c = lambda P: np.maximum(np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.15, 0.1 + arriba * 0.5)),
                                                     RADIOS + grueso + V((0, 0, arriba * 0.5))), -_cara(P, frente)),
                             baja - P[:, 2])
    e.add(c, 'pelo', 0.0, 'pelo', 'cabeza')


def rapado(e):
    casquete(e, 0.16, 20.3, 15.9, arriba=0.35)
    # la textura: puntitas cortas por arriba (de lejos, pelo corto y no un casco liso)
    k = 0
    for th in (0.25, 0.6):
        for phi in range(0, 360, 60 if th > 0.3 else 120):
            _pua(e, k, th, phi + (30 if th > 0.3 else 0), 0.55, 0.45, 0.6)
            k += 1


def poner(e, peinado):
    if peinado == 'punta':
        casquete(e, 0.3)
        k = 0
        for th, phi, l in ((0.15, -90, 2.4), (0.5, -60, 2.3), (0.5, -120, 2.3), (0.75, -20, 2.0), (0.75, -160, 2.0),
                           (0.55, 0, 1.9), (0.55, 180, 1.9), (0.85, -90, 2.1)):
            _pua(e, k, th, phi, l * 1.25, 1.2, 0.55)
            k += 1
        for x, phi in ((0, 70), (1, 110)):   # dos mechones sobre la frente, de punta hacia delante y arriba
            _pua(e, 10 + x, 0.6, phi, 1.9, 1.0, 0.35, adelanta=0.6)
    elif peinado == 'tupe':
        casquete(e, 0.18, 19.9)
        # EL TUPE: sube desde la frente y se va hacia atras
        e.add(lambda P: sd_cono(P, V((0, 1.6, 20.4)), V((0, 1.9, 22.6)), 1.9, 1.5), 'pelo', 0.0, 'tupe', 'cabeza')
        e.add(lambda P: sd_cono(P, V((0, 1.9, 22.6)), V((0, -1.4, 22.3)), 1.5, 1.0), 'pelo', 0.0, 'tupe', 'cabeza')
        e.add(lambda P: sd_elipsoide(P, V((0, 0.0, 21.2)), V((2.7, 3.0, 1.1))), 'pelo', 0.0, 'tupe', 'cabeza')
    elif peinado == 'cresta':
        casquete(e, 0.08, 20.3)   # los lados rapados
        for k, th in enumerate((-0.75, -0.4, -0.05, 0.3, 0.65, 1.0, 1.35)):
            # theta con signo: negativo = hacia delante (phi 90), positivo = hacia atras
            _pua(e, k, abs(th), 90 if th < 0 else -90, 3.0 - 0.2 * abs(th), 1.1, 0.55)
    elif peinado == 'alborotado':
        casquete(e, 0.32)
        k = 0
        for th in (0.2, 0.55, 0.9):
            for phi in range(0, 360, 45 if th > 0.3 else 120):
                if th > 0.8 and 20 < phi < 160:
                    continue   # por delante bajo, nada (la cara)
                _pua(e, k, th, phi + 20 * k % 40, 1.3 + 0.25 * ((k * 7) % 3), 0.95, 0.35)
                k += 1

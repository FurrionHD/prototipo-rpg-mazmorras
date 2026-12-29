# ============================================================
#  personaje_tela_cabezas.py -- OTRAS CABEZAS PARA LA TELA C (18/12 noche, el jefe: "el de tela no me convence, queda
#  mucho bulto atras, quizas miremos otro tipo de cabeza"). Para elegir (CABEZA_TELA en el entorno):
#    ceñida  capucha pegada a la cabeza, dobladillo en la cara y una punta corta caida (sin cuello ni caida a la espalda)
#    bajada  la capucha BAJADA sobre la nuca: se ve el pelo
#    mago    sombrero de punta con ala ancha y su banda (el gorro de mago del creador)
#    cinta   una cinta de tela en la frente con las dos colas atras
#  CASCO dice como queda el pelo: '' entero, 'abierto' flequillo y lo que cuelga.
# ============================================================
import os
import numpy as np
from sdf_comun import sd_elipsoide
from personaje_armaduras_base import V, e_, c_, f_

CABEZAS = ('ceñida', 'bajada', 'mago', 'cinta')
CASCO = {'ceñida': 'abierto', 'bajada': '', 'mago': 'abierto', 'cinta': ''}


def elegida():
    return os.environ.get('CABEZA_TELA', 'mago')   # (18/12 noche, el jefe: elegido el de mago)


def _ceñida(e):
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, -0.25, 18.1)), V((4.15, 3.95, 3.95))),
                               -sd_elipsoide(P, V((0, 3.4, 17.3)), V((2.7, 2.3, 2.7)))), 'arm', 'casco', 'cabeza')
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 3.0, 17.3)), V((3.1, 1.0, 3.1))),
                               -sd_elipsoide(P, V((0, 3.45, 17.3)), V((2.5, 1.6, 2.5)))), 'arm', 'dobladillo', 'cabeza')
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 2.9, 17.3)), V((2.8, 0.9, 2.8))),
                               -sd_elipsoide(P, V((0, 3.4, 17.3)), V((2.45, 1.2, 2.45)))), 'arm_oscuro', 'casco_in', 'cabeza')
    c_(e, (0, -2.4, 20.6), (0, -4.3, 19.6), 1.5, 0.3, 'arm', 'punta', 'cabeza')


def _bajada(e):
    # la capucha caida: un pliegue sobre la nuca y los hombros, con lo oscuro de dentro hacia arriba
    e_(e, (0, -2.25, 13.9), (2.75, 1.3, 1.2), 'arm', 'capucha_b', 'torso')
    e_(e, (0, -1.85, 14.5), (1.8, 0.65, 0.55), 'arm_oscuro', 'capucha_in', 'torso')


def _mago(e):
    e_(e, (0, 0.1, 20.0), (5.0, 4.8, 0.38), 'arm', 'ala', 'cabeza')
    c_(e, (0, -0.1, 20.2), (0, -1.0, 23.4), 3.1, 1.5, 'arm', 'copa', 'cabeza')
    c_(e, (0, -1.0, 23.4), (0, -3.3, 24.3), 1.5, 0.3, 'arm', 'copa', 'cabeza')
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 0.0, 20.7)), V((3.25, 3.1, 0.45))), 20.3 - P[:, 2]), 'arm_acento', 'banda',
       'cabeza')


def _cinta(e):
    f_(e, lambda P: np.maximum(sd_elipsoide(P, V((0, 0.2, 19.5)), V((3.95, 3.65, 0.55))),
                               -sd_elipsoide(P, V((0, 0.2, 19.5)), V((3.5, 3.2, 1.0)))), 'arm', 'cinta', 'cabeza')
    e_(e, (0, -3.55, 19.4), (0.6, 0.45, 0.5), 'arm', 'nudo', 'cabeza')
    for s in (-1, 1):
        c_(e, (0.2 * s, -3.7, 19.2), (1.1 * s, -4.5, 16.8), 0.45, 0.28, 'arm', 'cola%d' % s, 'cabeza')


def poner(e, cual=None):
    {'ceñida': _ceñida, 'bajada': _bajada, 'mago': _mago, 'cinta': _cinta}[cual or elegida()](e)

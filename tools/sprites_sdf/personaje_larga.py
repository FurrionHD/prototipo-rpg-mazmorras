# ============================================================
#  personaje_larga.py -- LA ESPADA LARGA del personaje 3D (22/12, hablado con el jefe): de mano y media. Sin escudo se lleva
#  SIEMPRE A DOS MANOS (por eso las mejoras "con las dos manos" pegan mas); con escudo, a una (despues). Mas corta y ligera que
#  el mandoble (12): hoja de 10,5 y un puño largo donde caben las dos manos. A dos manos se agarra, se guarda y se mueve como
#  el mandoble (escudos.base = 'dos'); aqui solo el arma.
# ============================================================
import personaje_armas as armas

ARMA = 'larga'
LARGO = 10.5


def es(arma):
    return arma.split('_')[0] == ARMA


def poner(e, m, h):
    armas.espada(e, m, h, largo=LARGO, ancho=0.66, puno=2.6, dos=True)

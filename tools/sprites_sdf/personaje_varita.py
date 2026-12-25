# ============================================================
#  personaje_varita.py -- LA VARITA del personaje 3D (25/12, hablado con el jefe). En el juego va en la mano SECUNDARIA del mago
#  hibrido (arma ligera + varita), como un escudo: se lleva con la espada corta, la daga o la maza. Aqui: el arma 'X_varita'
#  (p. ej. 'una_varita' = espada corta + varita) hace todo lo de su arma con la derecha y la varita va en la IZQUIERDA.
#  Vara corta de madera clara (como un antebrazo), empuñadura de cuero, anilla de laton y un cristal pequeño en la punta.
#  En reposo la mano izquierda en 'm' y la punta hacia +Y, como las armas.
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono, comp, sobre, rx

V = np.array
LARGO = 5.0
INCLINA = -0.9   # sin IK (guardia, andar): la punta hacia delante y arriba, no al suelo
MAT = {'madera_clara': [(0.46, 0.33, 0.2), (0.66, 0.5, 0.32), (0.84, 0.7, 0.48)]}


def es(arma):
    return arma.endswith('_varita')


def huesos(X, p, MANO):
    """El hueso 'varita': la mano izquierda (por IK, 'mano_i') o, sin IK, el antebrazo izquierdo."""
    if not es(p['arma']):
        return
    X['varita'] = X['mano_i'] if 'mano_i' in X else comp(X['antebrazo_i'], sobre(MANO(1), rx(p.get('muneca_i', 0.0) + INCLINA)))


def poner(e, p, MANO):
    if not es(p['arma']):
        return
    m = V(MANO(1), dtype=float)
    co = lambda a, b, ra, rb, mat, g: e.add(lambda P, a=m + V(a, dtype=float), b=m + V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, 'varita')
    el = lambda c, r, mat, g: e.add(lambda P, c=m + V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, 'varita')
    co((0, -1.0, 0), (0, 0.9, 0), 0.42, 0.42, 'cuero', 'puno')
    co((0, 0.9, 0), (0, LARGO - 0.4, 0), 0.38, 0.26, 'madera_clara', 'varita')
    el((0, 1.0, 0), (0.5, 0.2, 0.5), 'laton', 'anilla')
    el((0, -1.1, 0), (0.45, 0.32, 0.45), 'laton', 'pomo')
    el((0, LARGO, 0), (0.5, 0.75, 0.5), 'cristal_b', 'cristal')


def punta(X, MANO):
    from sdf_comun import aplica
    return aplica(X['varita'], V(MANO(1)) + V((0.0, LARGO, 0.0)))

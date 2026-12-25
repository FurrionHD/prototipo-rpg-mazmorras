# ============================================================
#  personaje_con_escudo.py -- LAS HABILIDADES DE UNA MANO CUANDO LLEVAS ESCUDO (22/12, el jefe: "a las de una mano se les puede
#  equipar un escudo aunque no tengan habilidades combinadas"). La espada de una mano y la daga hacen sus gestos con la derecha
#  igual; la izquierda, en vez de ir libre, lleva el escudo: en su guardia y, donde la hoja pasaria por el, apartado.
#  Cada gesto: [(t, sitio)], sitio = 'G' guardia, 'A' apartado a su lado, 'B' abajo y fuera (que pase un tajo bajo),
#  'D' cerrado delante (como al defender). Sin pista: en guardia todo el gesto.
# ============================================================
import numpy as np
from sdf_comun import tramos
import personaje_escudo as escudos

V = np.array
_BAJO = {'pequeno': ((4.0, 3.8, 9.2), 0.9, 0.0), 'normal': ((3.9, 4.0, 8.8), 0.9, 0.0), 'grande': ((4.2, 4.0, 7.8), 0.9, 0.0)}
# (medido con personaje_choques.py: en guardia, el brazo de la hoja lo pisaba al girar el cuerpo) la espada lo baja y lo saca
# a su lado ('B') mientras corta; la daga, apartado ('A'); entra y sale de la guardia al principio y al final.
ESPADA = [(0.0, 'G'), (0.06, 'B'), (0.86, 'B'), (1.0, 'G')]
DAGA = [(0.0, 'G'), (0.12, 'F'), (0.86, 'F'), (1.0, 'G')]
_FUERA = {t: ((c[0] + 0.8, c[1] - 1.2, c[2]), 0.9, g) for t, (c, _, g) in escudos.GOLPE.items()}   # 'F': mas fuera y atras
PISTAS = {('daga', 'filo'): [(0.0, 'F'), (1.0, 'F')],
          ('espada', 'doble_3'): [(0.0, 'G'), (0.06, 'B'), (0.5, 'B'), (0.56, 'F'), (0.86, 'F'), (1.0, 'G')],   # el 3º y 4º barren por su lado
          ('espada', 'senalar'): [(0.0, 'G'), (0.05, 'B'), (0.4, 'B'), (0.45, 'F'), (0.9, 'F'), (1.0, 'G')]}     # encogido y estocada
PISTAS[('espada', 'doble_4')] = PISTAS[('espada', 'doble_3')]


# (22/12, el jefe) EL FILO CON ESCUDO: lo deja a la espalda para verter el veneno y luego lo vuelve a coger. Como al desenvainar
# (personaje_envainar.py): de la guardia a su lado ('L', la mano aun en el asa) y de ahi solo a la espalda ('E'); y al reves.
_ESPALDA = {'pequeno': (0.0, -2.75, 10.8), 'normal': (0.0, -2.75, 10.9), 'grande': (0.0, -3.7, 10.0)}   # = envainar.ESCUDO_ESPALDA
_LADO = {t: ((6.1, 0.6, g[0][2]), 1.65, g[2]) for t, g in escudos.GUARDIA.items()}
_EMPUJA = {t: ((c[0] + 1.6, c[1] + 2.6, c[2]), -0.15, i) for t, (c, _, i) in escudos.DEFENDER.items()}   # 'P': el golpe de escudo, adelante
_DETRAS = {t: (c, 3.14159, 0.0) for t, c in _ESPALDA.items()}
FILO = [(0.0, 'G'), (0.03, 'G'), (0.09, 'L'), (0.15, 'E'), (0.78, 'E'), (0.84, 'L'), (0.9, 'G'), (1.0, 'G')]
SUELTA = (0.03, 0.9)                       # entre estas, la mano libre (el frasco) y el escudo va solo; fuera, en el asa
ASA_LADO = {t: (tuple(escudos.colocar(*g)[0] @ escudos.ASA + V(g[0])), 0.0, 3.0) for t, g in escudos.GUARDIA.items()}   # la mano al soltarlo/cogerlo: su asa en guardia


EXTRA = {}   # (25/12) sitios de mas que ponen otros modulos (las habilidades de escudo, personaje_escudo_hab.py)


def _sitio(s, tam):
    if s in EXTRA:
        return EXTRA[s][tam]
    return {'G': escudos.GUARDIA, 'A': escudos.GOLPE, 'D': escudos.DEFENDER, 'B': _BAJO, 'F': _FUERA, 'L': _LADO, 'E': _DETRAS, 'P': _EMPUJA}[s][tam]


def mano_libre(nombre, t):
    """Con escudo, ¿la izquierda va suelta (el frasco del Filo)?"""
    return nombre == 'filo' and SUELTA[0] <= t < SUELTA[1]


def claves_filo(claves, arma):
    """Las claves del Filo con escudo: la izquierda, antes y despues del frasco, en el asa (donde suelta y coge el escudo)."""
    a = ASA_LADO[escudos.tam(arma)]
    sig = lambda t0: next(k for k in claves if k[0] > t0)   # el cuerpo y la derecha, los de la clave siguiente
    k = [(c[0], c[1], a if 1.0 > c[0] >= SUELTA[1] else c[2], c[3]) for c in claves]
    k += [(SUELTA[0], sig(SUELTA[0])[1], a, sig(SUELTA[0])[3]), (SUELTA[1], sig(SUELTA[1])[1], a, sig(SUELTA[1])[3])]
    return sorted(k, key=lambda c: c[0])


def poner(p, fam, nombre, arma, t):
    """El escudo de 'arma' en la pose p del gesto 'nombre' de la familia fam ('espada', 'daga') en el instante t."""
    tam = escudos.tam(arma)
    pista = FILO if (fam, nombre) == ('daga', 'filo') else PISTAS.get((fam, nombre)) or (ESPADA if fam == 'espada' else DAGA)
    filas = [(k[0], [*V(_sitio(k[1], tam)[0]), *_sitio(k[1], tam)[1:]]) for k in pista]
    v = [tramos(t, [(f[0], f[1][j]) for f in filas]) for j in range(5)]
    p['escudo_T'] = escudos.colocar(V(v[0:3]), v[3], v[4])
    p['adelanta_i'] = 1.0
    if mano_libre(nombre, t):
        p['_ik_escudo'] = True   # suelto: la mano no va al asa


def lleva(arma):
    return bool(escudos.tam(arma))

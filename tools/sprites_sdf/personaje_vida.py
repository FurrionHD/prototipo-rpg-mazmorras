# ============================================================
#  personaje_vida.py -- LAS ANIMACIONES DE TODOS LOS DIAS del personaje 3D (21/12): quieto, pasear, correr, sigilo, recibir
#  un golpe y morir. Devuelven lo que hay que añadir a POSE. Las cuentas del ritmo, las del juego (poses_basicas.gd).
#  posar(): el cuerpo se apoya SOLO en el suelo por su punto mas bajo (pies, rodillas, manos, cabeza...): asi ni flota
#  ni se hunde al agacharse, al arrodillarse o al quedar tumbado.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica

V = np.array
QUIETO = dict(muslo_i=-0.04, rodilla_i=0.06, muslo_d=0.02, rodilla_d=0.06, piernas=0.08, brazo_i=-0.05, brazo_d=-0.05,
              codo_i=-0.22, codo_d=-0.22, abre_i=0.2, abre_d=0.2)

# (hueso, punto en reposo, radio): por donde puede tocar el suelo. {n} y s = el lado
_APOYOS = [('pierna', (1.3, -1.0, 0.0), 0.0), ('pierna', (1.3, 1.9, 0.0), 0.0), ('pierna', (1.28, 0.05, 4.6), 1.15),
           ('antebrazo', (3.55, 0.45, 7.05), 1.0), ('brazo', (3.3, 0.15, 10.1), 1.1)]


def posar(p, huesos, vuelo=0.0):
    X = huesos(dict(p, sube=0.0))
    z = [aplica(X[h + '_' + n], V((q[0] * s, q[1], q[2])))[2] - r for h, q, r in _APOYOS for s, n in ((1, 'i'), (-1, 'd'))]
    z += [aplica(X['torso'], V((0, y, 10.6)))[2] - 1.0 for y in (-0.95, 0.95)] + [aplica(X['raiz'], V((0, 0, 7.9)))[2] - 1.7]
    z.append(aplica(X['cabeza'], V((0, 0.2, 17.6)))[2] - 3.7)
    p['sube'] = vuelo - float(min(z))
    return p


def quieto(t):
    # respira, nada mas: es lo que mas tiempo esta en pantalla
    r = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    return dict(QUIETO, respira=-0.36 * r, abre_i=0.2 + 0.03 * r, abre_d=0.2 + 0.03 * r)


def correr(t):
    # no es andar deprisa: el tronco echado adelante, la zancada abierta, el talon casi al culo y los codos doblados
    f = 2 * math.pi * t
    L, C = math.sin(f), math.cos(f)
    return dict(inclina=0.3, giro=0.1 * L, muslo_i=-0.25 - 0.8 * L, muslo_d=-0.25 + 0.8 * L,
                rodilla_i=0.3 + 1.15 * max(0.0, C), rodilla_d=0.3 + 1.15 * max(0.0, -C), piernas=0.03,
                brazo_i=0.1 + 0.75 * L, brazo_d=0.1 - 0.75 * L, codo_i=-1.25, codo_d=-1.25, abre_i=0.22, abre_d=0.22)


def vuelo_correr(t):
    # los dos pies en el aire dos veces por ciclo, con las piernas abiertas
    return 0.75 * abs(math.sin(2 * math.pi * t)) ** 2


def sigilo(t):
    # agachado de verdad y el paso corto, pegado al suelo; las manos por delante, el pecho poco inclinado
    f = 2 * math.pi * t
    L, C = math.sin(f), math.cos(f)
    return dict(inclina=0.36, giro=0.06 * L, muslo_i=-0.95 - 0.3 * L, muslo_d=-0.95 + 0.3 * L,
                rodilla_i=1.3 + 0.25 * max(0.0, C), rodilla_d=1.3 + 0.25 * max(0.0, -C), piernas=0.14,
                brazo_i=-0.2 + 0.18 * L, brazo_d=-0.2 - 0.18 * L, codo_i=-0.7, codo_d=-0.7, abre_i=0.26, abre_d=0.26)


# EL GOLPE RECIBIDO: se suma a la guardia (o a estar quieto): el tronco sale atras y se tuerce, y vuelve
GOLPE_T = [0.0, 0.2, 0.4, 0.7, 1.0]


def encaje(t):
    k = lambda *v: tramos(t, list(zip(GOLPE_T, v)))
    return dict(inclina=k(0, -0.42, -0.36, -0.12, 0), giro=k(0, 0.32, 0.26, 0.08, 0), muslo_i=k(0, -0.22, -0.18, -0.05, 0),
                muslo_d=k(0, 0.22, 0.2, 0.06, 0), rodilla_d=k(0, 0.25, 0.3, 0.1, 0))


def encaje_brazos(t):
    # sin arma en las manos los brazos salen despedidos
    k = lambda *v: tramos(t, list(zip(GOLPE_T, v)))
    return dict(brazo_i=k(0, -0.75, -0.6, -0.2, 0), brazo_d=k(0, -0.55, -0.45, -0.15, 0), abre_i=k(0, 0.5, 0.42, 0.12, 0),
                abre_d=k(0, 0.6, 0.5, 0.15, 0), codo_i=k(0, -0.5, -0.4, -0.1, 0), codo_d=k(0, -0.4, -0.35, -0.1, 0))


# LA MUERTE: el respingo, las rodillas ceden, se vence hacia atras, da en el suelo, rebota y se queda. 'caida' es el cuerpo
# entero girando sobre los pies; 'avance' lo recoloca para que quepa en el lienzo (y nadie cae con los pies clavados).
MUERTE = {
    #            0.0   0.12   0.26   0.42   0.56   0.68   0.76   0.86   1.0
    'caida':    (0.0,  0.0,  -0.05, -0.35, -0.85, -1.35, -1.5,  -1.38, -1.44),
    'inclina':  (0.0, -0.32,  0.1,  -0.05, -0.2,  -0.1,   0.0,   0.06,  0.0),
    'cabeceo':  (0.0,  0.1,  -0.1,  -0.15, -0.3,  -0.45, -0.3,  -0.5,  -0.5),   # la barbilla al pecho: se le ve la cara
    'perfil':   (0.0,  0.0,   0.0,   0.3,   0.7,   1.0,   1.0,   1.0,   1.0),   # se vuelve de lado al caer
    'avance':   (0.0, -0.4,   0.2,   2.0,   5.0,   8.0,   9.0,   9.2,   9.4),
    'muslo_i':  (-0.04, -0.25, -0.75, -1.0, -1.0,  -0.7,  -0.35, -0.3,  -0.22),
    'rodilla_i': (0.06, 0.3,   1.3,   1.5,   1.2,   0.8,   0.45,  0.5,   0.4),
    'muslo_d':  (0.02, 0.15,  -0.6,  -0.8,  -0.75, -0.45, -0.1,  -0.12, -0.03),
    'rodilla_d': (0.06, 0.3,   1.25,  1.35,  1.0,   0.5,   0.12,  0.2,   0.06),
    'brazo_i':  (-0.05, -0.7, -0.35, -0.8,  -1.1,  -0.7,  -0.1,   0.0,   0.1),
    'brazo_d':  (-0.05, -0.5, -0.3,  -0.7,  -0.95, -0.6,  -0.1,   0.0,   0.1),
    'abre_i':   (0.2,  0.55,  0.35,  0.6,   0.8,   0.9,   0.85,  0.8,   0.8),
    'abre_d':   (0.2,  0.65,  0.35,  0.5,   0.65,  0.6,   0.5,   0.5,   0.5),
    'codo_i':   (-0.22, -0.6, -0.5,  -0.6,  -0.6,  -0.5,  -0.35, -0.35, -0.3),
    'codo_d':   (-0.22, -0.5, -0.5,  -0.6,  -0.6,  -0.5,  -0.35, -0.35, -0.3),
}
MUERTE_T = (0.0, 0.12, 0.26, 0.42, 0.56, 0.68, 0.76, 0.86, 1.0)


def de_perfil(dir_i, k):
    """Hacia que lado del motor mira al caer: se va volviendo al ESTE o al OESTE, el que tenga mas cerca (como en el
    juego: visto desde los pies, un caido parecia estar de pie)."""
    fin = {0: 2, 1: 2, 2: 2, 3: 2, 4: 6, 5: 6, 6: 6, 7: 6}[dir_i]
    return int(math.floor(dir_i + (fin - dir_i) * k + 0.5))


def muerte(t):
    return dict({c: tramos(t, list(zip(MUERTE_T, v))) for c, v in MUERTE.items()}, piernas=0.1)

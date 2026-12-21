# ============================================================
#  personaje_hacha_hab.py -- EL GOLPE Y LAS HABILIDADES DEL HACHA GRANDE del personaje 3D (21/12), habladas con el jefe antes.
#  "El mandoble atraviesa y el hacha muerde": cargan mucho, caen de golpe, se paran EN SECO y cuesta sacarla. Pesa como el
#  mandoble (nada ultra rapido). Cada clave, con el cuerpo SIN girar (+Y = el blanco, +X = su izquierda):
#      (fotograma, puño, mango, filo, giro, inclina, piernas, avance[, desliza])
#    hendedura    casi vertical; se queda clavada y la arranca echando el cuerpo atras
#    hachazo      se enrosca entero, entra de lado con todo el peso, se pasa y da un traspie. Nodo Arco completo: hachazo_arco
#    sed          baja el hacha, se encorva, respira fuerte y levanta la cabeza despacio, mirando
#    carniceria   tres golpes sucios en DIAGONAL o de lado ("pega a todos": ninguno vertical), cada uno desde donde acabo el
#                 otro. Nodos: Un golpe mas (_4), Ultimo tajo (_ultimo: el final cargado y cayendo), los dos (_4_ultimo)
#    desgarro     la lanza atada a una cuerda, engancha y tira con todo el cuerpo. Nodo Tiron largo: desgarro_largo, tres tirones
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
from personaje_mandoble import ADELANTA
from personaje_mandoble_hab import PIERNAS, _fluido
from personaje_hacha import transformada_filo, GUARDIA
from personaje_arco import _al_tronco
import personaje_piernas as piernas

V = np.array
G = (*GUARDIA, 0.0, 0.0, 'guardia', 0.0)


def _de(a, z, s, caida=0.0):
    """La cabeza en el angulo 'a' (0 = delante, + = su izquierda) y altura z, moviendose hacia el lado s: (mango, filo)."""
    return (math.sin(a), math.cos(a), z), (math.cos(a) * s, -math.sin(a) * s, caida)


ATACAR = [   # el basico: del hombro derecho, en diagonal, y se para en seco
    (0, *G), (3, (-1.7, 2.8, 13.6), (-0.7, -0.5, 0.5), (0.3, 0.75, 0.6), 0.5, -0.12, 'atras', 0.0),
    (4.2, (-1.8, 2.7, 13.7), (-0.68, -0.6, 0.42), (0.3, 0.7, 0.65), 0.55, -0.15, 'atras', 0.0),
    (5.2, (-0.8, 4.3, 12.6), (-0.4, 0.45, 0.8), (0.4, 0.8, -0.3), 0.15, 0.08, 'fondo', 0.4),
    (6, (0.4, 4.8, 10.2), (0.3, 0.9, -0.2), (0.6, -0.1, -0.8), -0.25, 0.3, 'fondo', 0.7),
    (8, (0.6, 4.6, 9.7), (0.45, 0.8, -0.4), (0.55, -0.1, -0.8), -0.35, 0.33, 'fondo', 0.7),
    (9.4, (0.2, 4.3, 10.4), (0.1, 0.85, 0.2), (0.1, 0.1, -0.9), -0.15, 0.12, 'carga', 0.3), (11, *G)]

HENDEDURA = [
    (0, *G), (4, (-1.0, 3.7, 14.0), (-0.42, -0.5, 0.75), (0.25, 0.75, 0.6), 0.3, -0.14, 'atras', -0.2),
    (6.5, (-1.0, 3.5, 14.1), (-0.4, -0.72, 0.56), (0.25, 0.6, 0.75), 0.36, -0.2, 'atras', -0.3),          # aguanta: se ve venir
    (8, (-0.6, 4.5, 13.0), (-0.2, 0.45, 0.87), (0.2, 0.86, -0.4), 0.1, 0.08, 'fondo', 0.5),
    (9, (0.0, 5.0, 10.0), (0.03, 0.93, -0.36), (0.12, -0.35, -0.93), -0.15, 0.38, 'fondo', 0.9),
    (10, (0.05, 4.9, 9.1), (0.06, 0.84, -0.54), (0.12, -0.5, -0.84), -0.18, 0.46, 'fondo', 1.0),
    (13, (0.05, 4.9, 9.1), (0.06, 0.84, -0.54), (0.12, -0.5, -0.84), -0.18, 0.45, 'fondo', 1.0),            # clavada
    (15, (0.0, 4.3, 9.5), (0.05, 0.86, -0.5), (0.12, -0.5, -0.84), -0.05, 0.14, 'pisa', 0.5),              # el pie delante y a tirar
    (16.5, (0.05, 4.2, 9.4), (0.05, 0.86, -0.5), (0.12, -0.5, -0.84), -0.1, 0.02, 'pisa', 0.2),
    (18, (-0.2, 3.7, 11.2), (-0.05, 0.92, 0.35), (0.05, 0.3, -0.9), 0.1, -0.2, 'atras', -0.3),              # se suelta de golpe
    (22, *G)]


def _hachazo(a0, a1, pasa):
    """Se enrosca hasta a0, barre hasta a1 y se pasa hasta 'pasa', con el traspie."""
    return [(0, *G), (4, (-1.7, 3.5, 11.6), *_de(a0 * 0.75, 0.3, 1), 0.7, 0.0, 'atras', -0.2),
            (8, (-2.0, 3.0, 11.3), *_de(a0, 0.25, 1), 1.0, 0.06, 'atras', -0.3), (9.5, (-2.0, 3.0, 11.2), *_de(a0 * 1.03, 0.22, 1), 1.05, 0.08, 'atras', -0.3),
            (11.5, (-1.6, 4.0, 10.6), *_de(-1.15, 0.08, 1), 0.5, 0.2, 'fondo', 0.6), (13, (0.1, 4.9, 10.0), *_de(0.0, -0.06, 1), -0.05, 0.32, 'fondo', 1.2),
            (14.5, (1.5, 4.2, 9.8), *_de(a1 * 0.72, -0.1, 1), -0.55, 0.32, 'agacha', 1.5), (16.5, (1.8, 3.7, 9.8), *_de(a1, -0.1, 1), -0.9, 0.3, 'agacha', 1.7),
            (19, (1.9, 3.6, 9.7), *_de(pasa, -0.18, 1), -1.0, 0.36, 'fondo_m', 2.4),       # el peso se lo lleva: traspie
            (21.5, (1.5, 4.0, 9.5), *_de(pasa * 0.6, -0.5, 1), -0.6, 0.28, 'fondo_m', 2.3), (24, (0.5, 4.3, 10.2), *_de(0.3, 0.2, 1, -0.6), -0.2, 0.1, 'carga', 1.1), (27, *G)]


SED = [   # la mirada: abajo el hacha, la cabeza hundida, y la levanta despacio
    (0, *G), (4, (-0.5, 4.8, 9.5), (-0.62, 0.55, -0.45), (-0.2, 0.3, -0.9), 0.1, 0.34, 'hundido', 0.0),
    (13, (-0.5, 4.8, 9.4), (-0.62, 0.55, -0.48), (-0.2, 0.3, -0.9), 0.1, 0.36, 'hundido', 0.0),
    (19, (-0.4, 4.3, 9.7), (-0.66, 0.62, -0.25), (-0.2, 0.3, -0.9), 0.0, 0.14, 'firme', 0.0), (24, (-0.4, 4.3, 9.7), (-0.66, 0.62, -0.25), (-0.2, 0.3, -0.9), 0.0, 0.14, 'firme', 0.0), (28, *G)]

# CARNICERIA: (lado del que viene, angulo de salida y de parada, altura del mango al salir y al parar, puño al salir y al parar,
# inclina al parar, piernas al parar). Cada uno a su manera, y todos cruzan el cono de lado a lado.
TAJOS = [(1, 2.0, 1.25, 0.6, -0.45, 12.6, 9.2, 0.36, 'fondo'),       # diagonal, de arriba a la derecha a abajo a la izquierda
         (-1, 1.45, 1.35, -0.5, 0.45, 9.0, 12.0, 0.04, 'firme'),     # de vuelta, SUBIENDO
         (1, 2.2, 1.6, 0.3, -0.2, 11.6, 8.6, 0.42, 'agacha')]        # plano y bajo, con todo el cuerpo
CUARTO = (-1, 1.75, 1.7, -0.1, 0.05, 9.0, 10.2, 0.25, 'fondo')        # nodo Un golpe mas: horizontal, de vuelta
ULTIMO = 0.95, -0.62, 14.0, 8.7, 0.5, 'rodilla'                       # nodo Ultimo tajo: cargado en alto, cae en diagonal al suelo
POR_TAJO = 11


def _carniceria(veces, ultimo=False):
    k = [(0, *G)]; f0 = 3
    for i, (s, a0, a1, z0, z1, h0, h1, inc, pies) in enumerate((TAJOS + [CUARTO])[:veces]):
        lento = 0
        if ultimo and i == veces - 1:
            z0, z1, h0, h1, inc, pies = ULTIMO; a0, a1, lento = 2.1, 0.95, 4
        m = '' if s > 0 else '_m'
        x = lambda v: v * s if s > 0 else v * s - 0.3
        fx = 0.7 if lento else 1.3   # al suelo, el puño mas por el centro: si no el brazo cruza el pecho
        dz = -0.5 if z1 < z0 - 0.2 else 0.5 if z1 > z0 + 0.2 else 0.0
        c = lambda f, a, z, h, px, py, giro, inclina, p, av: k.append((f0 + f, (x(px), py, h), *_de(a * s, z, s, dz), giro * s, inclina, p + m, av))
        sube = min(inc, 0.1) - (0.14 if lento else 0.0)
        c(0, -a0 * 0.9, z0, h0, -1.8, 3.4, 0.7, sube, 'atras' if lento else 'firme', 0.2 * i)
        c(3 + lento, -a0, z0 + 0.05, h0 + 0.1, -2.0, 3.1, 0.95, sube - 0.03, 'atras' if lento else 'firme', 0.2 * i)
        c(4.6 + lento, -0.95, z0 * 0.7 + z1 * 0.3, h0 * 0.7 + h1 * 0.3, -1.4, 4.2, 0.4, (sube + inc) / 2, 'fondo', 0.2 * i + 0.6)
        c(5.8 + lento, 0.1, z0 * 0.3 + z1 * 0.7, h0 * 0.3 + h1 * 0.7, 0.1, 4.8, -0.15, inc, 'fondo', 0.2 * i + 0.9)
        c(7 + lento, a1, z1, h1, fx, 4.3 if fx > 1 else 4.8, -0.6, inc, pies, 0.2 * i + 1.0)          # se para EN SECO
        c(8.6 + lento, a1 + 0.06, z1, h1 - 0.1, fx, 4.3 if fx > 1 else 4.8, -0.63, inc, pies, 0.2 * i + 1.0)
        f0 += POR_TAJO + lento
    return k + [(k[-1][0] + 3, (-0.2, 4.7, 10.2), (-0.35, 0.8, 0.35), (-0.4, 0.3, -0.85), 0.0, 0.14, 'carga', 0.4), (k[-1][0] + 6, *G)]


# EL DESGARRO CON CUERDA (21/12, el jefe: "no usa el hacha para atrapar al enemigo; que la lance con una cuerda atada y tire"):
# carga, la LANZA (sale de las manos y vuela, personaje_hacha_lanza.py), se planta al engancharla y tira de la cuerda con todo el
# cuerpo, dos veces (con Tiron largo, tres y dando pasos atras); al final la recoge al vuelo. Mientras vuela, las manos llevan
# la cuerda: el hueso del arma sigue ahi (las manos van a el) pero el hacha no se pinta.
# VUELO: (la suelta, llega, empieza a tirar, la recoge) y lo que ha vuelto en cada momento del tiron
VUELO = {'desgarro': (8, 11, 12.5, 20.5, [(12.5, 0.0), (15, 0.45), (16.5, 0.5), (19, 0.93), (20.5, 1.0)]),
         'desgarro_largo': (8, 11.5, 13, 24, [(13, 0.0), (15.5, 0.3), (17, 0.33), (19, 0.62), (20.5, 0.66), (22.5, 0.94), (24, 1.0)])}
_LADO = (-1.0, 0.0, 0.0)


def _desgarro(largo):
    k = [HENDEDURA[0], HENDEDURA[1], HENDEDURA[2],   # la carga, la de la Hendedura (por detras del hombro, sin tocar la cabeza)
         (8, (-0.2, 5.2, 12.2), (0.0, 0.92, 0.38), _LADO, -0.1, 0.3, 'fondo', 0.6),                   # la suelta
         (10, (0.0, 5.3, 11.0), (0.0, 1.0, 0.0), _LADO, -0.15, 0.32, 'fondo', 0.8),
         (13 if largo else 12.5, (0.0, 4.8, 11.0), (0.0, 1.0, 0.05), _LADO, 0.0, 0.08, 'firme', 0.5)]   # ha enganchado: se planta
    tiros = [(15.5, 17, -0.5), (19, 20.5, -1.3), (22.5, None, -2.1)] if largo else [(15, 16.5, -0.4), (19, None, -0.9)]
    for fin, otra, av in tiros:
        k.append((fin, (-0.7, 3.1, 10.3), (0.0, 1.0, 0.12), _LADO, 0.38, -0.26, 'tira', av))
        if otra:   # vuelve a agarrar la cuerda mas adelante
            k.append((otra, (-0.2, 4.6, 10.7), (0.0, 1.0, 0.05), _LADO, 0.1, -0.02, 'tira', av))
    f = k[-1][0]
    return k + [(f + 1.5, (-0.4, 4.4, 11.4), (-0.4, 0.6, 0.7), (-0.7, 0.4, -0.5), 0.15, 0.05, 'carga', av + 0.3),
                (f + 5, *GUARDIA, 0.0, 0.0, 'guardia', av + 0.3)]


PIERNAS_H = dict(PIERNAS, pisa=dict(muslo_i=-1.25, rodilla_i=0.95, muslo_d=0.3, rodilla_d=0.85, piernas=0.08),    # el pie delante, clavado; el peso atras
                 tira=dict(muslo_i=-0.95, rodilla_i=0.35, muslo_d=0.1, rodilla_d=0.95, piernas=0.12), hundido=dict(muslo_i=-0.6, rodilla_i=0.65, muslo_d=0.05, rodilla_d=0.65, piernas=0.18))
CLAVES = {'atacar': ATACAR, 'hendedura': HENDEDURA, 'hachazo': _hachazo(-2.15, 1.55, 1.8), 'hachazo_arco': _hachazo(-2.75, 2.25, 2.6), 'sed': SED,
          'carniceria': _carniceria(3), 'carniceria_4': _carniceria(4), 'carniceria_ultimo': _carniceria(3, True), 'carniceria_4_ultimo': _carniceria(4, True),
          'desgarro': _desgarro(False), 'desgarro_largo': _desgarro(True)}
MS = {'hendedura': 62, 'hachazo': 62, 'hachazo_arco': 66, 'sed': 95, 'carniceria': 62, 'carniceria_4': 62, 'carniceria_ultimo': 62, 'carniceria_4_ultimo': 62, 'desgarro': 65, 'desgarro_largo': 68}
FOTOGRAMAS = {n: int(round(k[-1][0])) + 1 for n, k in CLAVES.items()}
SE_QUEDAN = tuple(n for n in CLAVES if n != 'atacar')


def en(claves, f):
    """(puño, mango, filo) en el fotograma f, con el cuerpo sin girar. Lo usan tambien los efectos (personaje_efectos.py)."""
    return tuple(V([_fluido(f, [(k[0], k[n][j]) for k in claves]) for j in range(3)]) for n in (1, 2, 3))


def pose(nombre, t, POSE, m):
    k = CLAVES[nombre]; f = t * (FOTOGRAMAS[nombre] - 1)
    c = lambda g, h=_fluido: h(f, [(q[0], g(q)) for q in k])
    puno, mango, filo = en(k, f)
    giro, inclina = c(lambda q: q[4]), c(lambda q: q[5])
    p = POSE(giro=giro, mira=giro, inclina=inclina, **{n: c(lambda q, n=n: PIERNAS_H[q[6]][n], tramos) for n in piernas.GUARDIA})
    p.update(avance=c(lambda q: q[7]), desliza=c(lambda q: q[8] if len(q) > 8 else 0.0))
    if nombre == 'sed':   # jadea encorvado, y la cabeza sube lo ultimo: la mirada
        baja = tramos(f, [(0, 0.0), (4, 1.0), (13, 1.0), (19, 0.0)])
        jadeo = -0.55 * baja * (0.5 - 0.5 * math.cos(2 * math.pi * (f - 4) / 4.5))
        p.update(respira=jadeo, cabeceo=0.32 * tramos(f, [(0, 0.0), (4, 1.0), (15, 1.0), (21, -0.25), (24, -0.25), (28, 0.0)]))
        puno = puno + V((0.0, 0.0, -0.5 * jadeo))
    if nombre in VUELO and VUELO[nombre][0] < f < VUELO[nombre][3]:
        p['sin_arma'] = True   # vuela: lo pinta personaje_hacha_lanza.py
    p['espada_T'] = _al_tronco(p, transformada_filo(puno, mango, filo, m))
    p.update(ADELANTA)
    return p

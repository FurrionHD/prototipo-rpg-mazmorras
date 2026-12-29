# ============================================================
#  personaje_martillo_hab.py -- EL GOLPE Y LAS HABILIDADES DEL MARTILLO GRANDE del personaje 3D (21/12), habladas con el jefe
#  antes. El martillo golpea EL SUELO: lo que hace daño es lo que se propaga. El mas lento de todos. Claves como las del hacha
#  (personaje_hacha_hab.py), con el cuerpo SIN girar (+Y = el blanco, +X = su izquierda):
#      (fotograma, puño, mango, cara, giro, inclina, piernas, avance)      cara = hacia donde mira la cara que golpea
#    atacar        el mazazo: del hombro derecho en diagonal al suelo, rebota un poco
#    sismico       lo sube por encima de la cabeza y lo estrella VERTICAL delante (un punto de impacto que revienta alrededor)
#    onda          rasante de lado: pega en el suelo y empuja hacia delante (la onda que barre)
#    rompecorazas  el unico que pega ARRIBA: horizontal a la altura del pecho, con el PICO por delante, que se clava
#    guerra_*      el Martillo de guerra, como el verdugo del mandoble: alzar, en alto (bucle, el turno de espera) y caida.
#                  Nodo Sin aviso: guerra_sin_aviso (alzar y caer, sin esperar)
#    temblor       tres golpes seguidos al suelo, cada uno mas fuerte. Nodo Segunda onda: temblor_2 (un cuarto, el mas grande)
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
from personaje_mandoble import ADELANTA
from personaje_hacha_hab import PIERNAS_H, _de, _fluido
from personaje_martillo import transformada_filo, GUARDIA
from personaje_arco import _al_tronco
import personaje_piernas as piernas

V = np.array
G = (*GUARDIA, 0.0, 0.0, 'guardia', 0.0)
RECOGE = ((0.2, 4.3, 10.6), (0.1, 0.85, 0.25), (0.1, 0.1, -0.9))   # lo levanta del suelo

ATACAR = [
    (0, *G), (3.5, (-1.7, 2.8, 13.6), (-0.7, -0.5, 0.5), (0.3, 0.75, 0.6), 0.5, -0.12, 'atras', 0.0),
    (5.5, (-1.8, 2.7, 13.8), (-0.68, -0.6, 0.42), (0.3, 0.7, 0.65), 0.55, -0.16, 'atras', 0.0),       # arriba: el peso
    (6.8, (-0.8, 4.3, 12.6), (-0.4, 0.45, 0.8), (0.4, 0.8, -0.3), 0.15, 0.08, 'fondo', 0.4),
    (7.8, (0.3, 4.9, 9.2), (0.3, 0.75, -0.65), (0.55, -0.2, -0.8), -0.25, 0.34, 'fondo', 0.7),       # al suelo
    (8.6, (0.3, 4.8, 9.8), (0.3, 0.8, -0.5), (0.55, -0.2, -0.8), -0.22, 0.3, 'fondo', 0.7),         # rebota
    (9.6, (0.3, 4.9, 9.2), (0.3, 0.75, -0.65), (0.55, -0.2, -0.8), -0.25, 0.33, 'fondo', 0.7),
    (11.5, *RECOGE, -0.1, 0.1, 'carga', 0.3), (14, *G)]

SISMICO = [
    (0, *G), (1.5, (-1.0, 4.2, 10.6), (-0.8, 0.25, 0.55), (-0.55, 0.45, -0.7), 0.15, 0.0, 'guardia', 0.0),   # sube por la derecha
    (2.8, (-1.5, 3.4, 13.0), (-0.7, -0.2, 0.7), (0.3, 0.8, 0.5), 0.25, -0.08, 'atras', -0.1), (4.5, (-0.9, 3.6, 15.2), (-0.32, -0.35, 0.88), (0.2, 0.85, 0.45), 0.25, -0.16, 'atras', -0.2),
    (7, (-0.9, 3.3, 15.6), (-0.3, -0.55, 0.78), (0.2, 0.75, 0.6), 0.3, -0.24, 'atras', -0.3),          # aguanta POR ENCIMA de la cabeza
    (8.5, (-0.6, 4.5, 13.0), (-0.2, 0.45, 0.87), (0.2, 0.86, -0.4), 0.1, 0.08, 'fondo', 0.5),
    (9.5, (0.0, 5.0, 9.2), (0.03, 0.8, -0.7), (0.05, -0.7, -0.75), -0.1, 0.42, 'fondo', 0.9),          # VERTICAL al suelo
    (13, (0.0, 5.0, 9.2), (0.03, 0.8, -0.7), (0.05, -0.7, -0.75), -0.1, 0.42, 'fondo', 0.9),           # aguanta: revienta
    (15.5, *RECOGE, -0.05, 0.12, 'carga', 0.5), (19, *G)]


def _onda():
    """(21/12, el jefe: "la onda se lanza hacia delante por el suelo y el golpe era de lado, nunca toca el suelo") Del hombro
    derecho, lo ESTRELLA contra el suelo delante y lo arrastra hacia delante: de ahi sale la onda."""
    return [(0, *G), (1.5, (-1.0, 4.2, 10.6), (-0.8, 0.25, 0.55), (-0.55, 0.45, -0.7), 0.15, 0.0, 'guardia', 0.0),
            (3.5, (-1.7, 2.8, 13.6), (-0.7, -0.5, 0.5), (0.3, 0.75, 0.6), 0.5, -0.12, 'atras', 0.0),
            (6, (-1.8, 2.7, 13.8), (-0.68, -0.6, 0.42), (0.3, 0.7, 0.65), 0.55, -0.16, 'atras', -0.1),
            (7.2, (-0.8, 4.3, 12.6), (-0.4, 0.45, 0.8), (0.4, 0.8, -0.3), 0.15, 0.08, 'fondo', 0.4),
            (8.2, (0.0, 5.0, 9.2), (0.0, 0.74, -0.68), (0.0, -0.68, -0.74), -0.1, 0.4, 'fondo', 0.9),           # al suelo, delante
            (10, (0.0, 5.6, 9.2), (0.0, 0.8, -0.6), (0.0, -0.6, -0.8), -0.05, 0.42, 'fondo', 1.8),               # y lo arrastra
            (12, (0.0, 5.6, 9.2), (0.0, 0.8, -0.6), (0.0, -0.6, -0.8), -0.05, 0.4, 'fondo', 1.8),
            (15, *RECOGE, -0.05, 0.1, 'carga', 0.8), (18, *G)]


def _rompecorazas():
    """Horizontal al pecho y el PICO por delante (la cara mira atras: s = -1), se clava y lo arranca."""
    return [(0, *G), (4, (-1.8, 3.0, 12.2), *_de(-1.9, 0.1, -1), 0.9, -0.05, 'atras', -0.2),
            (6.5, (-2.0, 2.8, 12.3), *_de(-2.1, 0.12, -1), 1.0, -0.05, 'atras', -0.3),
            (8, (-1.2, 4.3, 11.6), *_de(-1.0, 0.05, -1), 0.5, 0.12, 'fondo', 0.5),
            (9, (-0.2, 5.0, 11.4), *_de(-0.05, 0.02, -1), 0.05, 0.2, 'fondo', 1.0),                      # se clava en la chapa
            (12, (-0.2, 5.0, 11.4), *_de(-0.05, 0.02, -1), 0.05, 0.2, 'fondo', 1.0),
            (14, (-0.6, 4.2, 11.6), *_de(-0.15, 0.05, -1), 0.15, 0.05, 'pisa', 0.6),                     # lo arranca
            (16, (-0.4, 4.4, 11.4), (-0.4, 0.6, 0.7), (-0.7, 0.4, -0.5), 0.1, 0.05, 'carga', 0.4), (19, *G)]


ALTO = ((-0.9, 4.3, 15.6), (-0.22, -0.1, 0.97), (0.2, 0.95, 0.2))   # el Martillo de guerra, aguantado sobre la cabeza
GUERRA_ALZAR = [(0, *G), (2, (-1.3, 3.6, 13.0), (-0.65, -0.1, 0.75), (0.3, 0.85, 0.4), 0.2, -0.04, 'guardia', 0.0),
                (5, *ALTO, 0.1, -0.12, 'firme', 0.0)]
GUERRA_CAIDA = [(0, *ALTO, 0.1, -0.12, 'firme', 0.0), (2, (-1.2, 3.0, 14.8), (-0.45, -0.45, 0.77), (0.2, 0.85, 0.5), 0.12, -0.2, 'atras', -0.2),
                (3.3, (-0.5, 4.6, 13.2), (-0.1, 0.6, 0.8), (0.1, 0.8, -0.6), 0.05, 0.1, 'fondo', 0.3),
                (4.3, (0.0, 5.0, 9.8), (0.0, 0.85, -0.53), (0.0, -0.5, -0.85), -0.1, 0.44, 'rodilla', 0.9),     # desde muy arriba
                (9, (0.0, 5.0, 9.8), (0.0, 0.85, -0.53), (0.0, -0.5, -0.85), -0.1, 0.42, 'rodilla', 0.9),
                (11, (-0.1, 4.4, 10.6), (-0.2, 0.8, 0.35), (-0.4, 0.3, -0.85), -0.05, 0.12, 'carga', 0.4), (14, *G)]


def _seguidas(claves, desde):
    return [(k[0] + desde, *k[1:]) for k in claves]


def _temblor(veces):
    """Golpes seguidos al suelo, cada uno desde mas arriba; el cuarto (Segunda onda), por encima de la cabeza."""
    k = [(0, *G), (1.5, (-1.0, 4.2, 10.6), (-0.8, 0.25, 0.55), (-0.55, 0.45, -0.7), 0.15, 0.0, 'guardia', 0.0)]; f = 1.5   # se abre a la derecha
    abajo = ((0.0, 5.0, 9.3), (0.0, 0.72, -0.7), (0.0, -0.7, -0.72))
    for i in range(veces):
        sube = 2.6 + 0.6 * i
        # (subirlo derecho por delante le metia la cabeza del martillo en la suya) por encima del hombro derecho, cada vez mas
        arriba = ((-1.5, 3.4 - 0.2 * i, 12.2 + 0.6 * i), (-0.7, -0.1 - 0.15 * i, 0.65 + 0.05 * i), (0.3, 0.8, 0.5)) if i < 3 else \
            ((-1.8, 2.7, 13.8), (-0.68, -0.6, 0.42), (0.3, 0.7, 0.65))
        k.append((f + sube, *arriba, 0.3 + 0.08 * i, -0.08 - 0.03 * i, 'firme' if i < 3 else 'atras', 0.0))
        k.append((f + sube + 1.3, *abajo, -0.05, 0.36 + 0.03 * i, 'fondo', 0.4 + 0.15 * i))                  # al suelo
        k.append((f + sube + 2.3, *abajo, -0.05, 0.34 + 0.03 * i, 'fondo', 0.4 + 0.15 * i))
        f += sube + 2.3
    return k + [(f + 2.5, *RECOGE, -0.05, 0.1, 'carga', 0.3), (f + 5, *G)]


CLAVES = {'atacar': ATACAR, 'sismico': SISMICO, 'onda': _onda(), 'rompecorazas': _rompecorazas(),
          'guerra_alzar': GUERRA_ALZAR, 'guerra_caida': GUERRA_CAIDA,
          'guerra_sin_aviso': GUERRA_ALZAR[:-1] + [(4, *GUERRA_ALZAR[-1][1:])] + _seguidas(GUERRA_CAIDA[1:], 4),
          'temblor': _temblor(3), 'temblor_2': _temblor(4)}
MS = {'sismico': 66, 'onda': 64, 'rompecorazas': 62, 'guerra_alzar': 70, 'guerra_en_alto': 160, 'guerra_caida': 60,
      'guerra_sin_aviso': 64, 'temblor': 64, 'temblor_2': 64}
FOTOGRAMAS = dict({n: int(round(k[-1][0])) + 1 for n, k in CLAVES.items()}, guerra_en_alto=8)
SE_QUEDAN = tuple(n for n in CLAVES if n != 'atacar')   # la espera en alto es un bucle


def en(claves, f):
    """(puño, mango, cara) en el fotograma f, con el cuerpo sin girar (tambien para los efectos)."""
    return tuple(V([_fluido(f, [(k[0], k[n][j]) for k in claves]) for j in range(3)]) for n in (1, 2, 3))


def pose(nombre, t, POSE, m):
    if nombre == 'guerra_en_alto':   # aguanta arriba: respira hondo y el peso le hunde un poco
        k, f = GUERRA_ALZAR, GUERRA_ALZAR[-1][0]
        r = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    else:
        k = CLAVES[nombre]; f = t * (FOTOGRAMAS[nombre] - 1); r = 0.0
    c = lambda g, h=_fluido: h(f, [(q[0], g(q)) for q in k])
    puno, mango, cara = en(k, f)
    puno = puno - V((0.0, 0.0, 0.35 * r))
    giro, inclina = c(lambda q: q[4]), c(lambda q: q[5])
    p = POSE(giro=giro, mira=giro, inclina=inclina, respira=-0.36 * r, **{n: c(lambda q, n=n: PIERNAS_H[q[6]][n], tramos) for n in piernas.GUARDIA})
    p.update(avance=c(lambda q: q[7]))
    p['espada_T'] = _al_tronco(p, transformada_filo(puno, mango, cara, m))
    p.update(ADELANTA)
    return p

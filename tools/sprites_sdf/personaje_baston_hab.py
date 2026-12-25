# ============================================================
#  personaje_baston_hab.py -- EL GOLPE Y LAS HABILIDADES DEL BASTON del personaje 3D (25/12), hablados con el jefe antes.
#  Claves como las del martillo (personaje_martillo_hab.py), con el cuerpo SIN girar (+Y = el blanco, +X = su izquierda):
#      (fotograma, puño, mango, cara, giro, inclina, piernas, avance)      mango = del puño hacia el cristal
#  La vara es LARGA (la contera queda 9,4 por debajo del puño): en todos, la contera va por FUERA del cuerpo, a su derecha.
#    atacar     el basico: un empujon corto con la cabeza del baston, como una lanza corta
#    bastonazo  golpe seco en arco a dos manos, de su derecha a la izquierda (el "plan B" del mago)
#    foco       Foco arcano: lo clava en el suelo delante, se apoya y concentra (el cristal se carga)
#    sello      Sello arcano: traza un circulo en el aire con la cabeza y lo cierra con un golpe seco hacia delante
#    velo       Velo umbrio: se cruza el baston por delante y se encoge, como tapandose
#    viento     Viento limpio: lo agita de pie delante de el, de un lado a otro, abanicando a los suyos (tumbado, la contera le pasaba por la espalda)
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
from personaje_mandoble import ADELANTA
from personaje_hacha_hab import PIERNAS_H, _fluido
from personaje_baston import transformada_filo, GUARDIA
from personaje_arco import _al_tronco
import personaje_piernas as piernas

V = np.array
G = (*GUARDIA, 0.0, 0.0, 'guardia', 0.0)
C = (0.0, 0.0, 1.0)   # la cara del cristal, cuando da igual (que no sea paralela al mango)


def _n(v):
    v = V(v, dtype=float)
    return tuple(v / np.linalg.norm(v))


def _cara(mango):
    """Una cara que no sea paralela al mango."""
    m = V(mango, dtype=float)
    c = V((0.0, 0.0, 1.0)) if abs(m[2]) < 0.8 else V((0.0, 1.0, 0.0))
    return tuple(c)


def _k(f, puno, mango, giro, inclina, pie, avance=0.0):
    m = _n(mango)
    return (f, puno, m, _cara(m), giro, inclina, pie, avance)


ATACAR = [(0, *G),
          _k(3, (-2.2, 2.4, 10.2), (0.37, 0.89, 0.28), 0.2, -0.05, 'carga'),                 # se recoge en la linea del empujon
          _k(5, (-1.4, 5.6, 10.8), (0.37, 0.89, 0.28), -0.1, 0.12, 'fondo', 0.6),            # empuja con la cabeza
          _k(7, (-1.4, 5.5, 10.8), (0.37, 0.89, 0.28), -0.1, 0.12, 'fondo', 0.6),
          (10, *G)]

BASTONAZO = [(0, *G),
             _k(3, (-2.4, 1.6, 12.2), (-0.3, -0.55, 0.78), 0.45, -0.1, 'atras'),             # por encima del hombro derecho
             _k(5, (-2.6, 1.0, 12.6), (-0.3, -0.6, 0.75), 0.55, -0.14, 'atras'),             # aguanta
             _k(6.5, (-0.4, 4.6, 11.0), (0.75, 0.62, 0.1), -0.25, 0.14, 'fondo', 0.5),         # el golpe, la cabeza delante
             _k(7.5, (0.6, 4.2, 10.6), (0.95, 0.15, 0.1), -0.5, 0.16, 'fondo', 0.5),           # sigue hasta la izquierda
             _k(9.5, (0.4, 4.2, 10.6), (0.9, 0.2, 0.2), -0.45, 0.12, 'fondo', 0.5),
             (13, *G)]

PLANTADO = ((0.0, 5.6, 9.8), _n((0.0, 0.12, 0.99)))   # clavado en el suelo delante, el cristal delante de la cara
FOCO = [(0, *G),
        _k(3, (-0.6, 5.0, 11.6), (0.0, 0.12, 0.99), 0.05, 0.0, 'guardia'),                     # lo levanta
        _k(5, *PLANTADO, 0.0, 0.05, 'firme'),                                                    # y lo clava
        _k(8, *PLANTADO, 0.0, 0.08, 'firme'),                                                   # se apoya y concentra
        _k(14, *PLANTADO, 0.0, 0.1, 'firme'),
        _k(16, *PLANTADO, 0.0, 0.06, 'firme'),
        (19, *G)]


def _sello():
    """La cabeza apunta delante y traza un circulo (cuatro puntos) y luego lo cierra con un golpe seco hacia delante."""
    k = [(0, *G), _k(3, (-0.8, 4.4, 11.0), (0.5, 0.75, 0.45), 0.05, 0.05, 'guardia')]
    f = 3.0
    for i in range(5):
        a = 2 * math.pi * i / 4
        f += 1.6
        k.append(_k(f, (-0.8 + 0.5 * math.cos(a), 4.4, 11.0 + 0.6 * math.sin(a)), (0.5 + 0.12 * math.cos(a), 0.75, 0.45 + 0.18 * math.sin(a)),
                    0.05, 0.05, 'guardia'))
    k.append(_k(f + 1.5, (-1.2, 3.0, 10.6), (0.5, 0.75, 0.45), 0.15, -0.05, 'carga'))          # recoge
    k.append(_k(f + 2.5, (-1.0, 5.8, 11.0), (0.45, 0.83, 0.33), -0.1, 0.14, 'fondo', 0.5))     # y lo cierra de golpe
    k.append(_k(f + 5.0, (-1.0, 5.7, 11.0), (0.45, 0.83, 0.33), -0.1, 0.14, 'fondo', 0.5))
    return k + [(f + 8.0, *G)]


CRUZADO = ((-1.4, 3.8, 10.2), (-0.97, 0.1, 0.2))   # tendido por delante, la cabeza a su derecha
VELO = [(0, *G),
        _k(3, (-1.4, 3.6, 11.0), (-0.6, 0.2, 0.78), 0.1, 0.05, 'guardia'),
        _k(6, *CRUZADO, 0.0, 0.26, 'agacha'),                                                    # se encoge detras
        _k(12, *CRUZADO, 0.0, 0.3, 'agacha'),
        (16, *G)]

VIENTO = [(0, *G),
          _k(3, (-1.6, 6.0, 11.0), (-0.6, 0.05, 0.8), 0.25, 0.0, 'guardia'),                     # de pie, la cabeza a su derecha
          _k(7, (-0.6, 6.0, 11.0), (0.6, 0.05, 0.8), -0.25, 0.0, 'guardia'),                     # la agita hasta la izquierda
          _k(11, (-1.6, 6.0, 11.0), (-0.6, 0.05, 0.8), 0.25, 0.0, 'guardia'),                    # y vuelve
          (14, *G)]

# LOS GESTOS DE LANZAR HECHIZOS (25/12, hablados con el jefe): no uno por hechizo, sino por la FORMA del hechizo.
#    h_apuntar  rayos, chorros y lineas: adelanta el baston apuntando al blanco y aguanta (sale de la punta)
#    h_alzar    circulos lejanos: lo alza a su derecha, traza un circulo con el cristal en lo alto y lo baja señalando el sitio
#    h_clavar   campos y zonas propias: lo planta de un golpe en el suelo
#    h_propio   mantos y filos: lo sube vertical pegado al cuerpo y lo baja despacio por delante (de arriba abajo)
#    h_curar    curas: alza el cristal hacia delante y arriba, hacia el aliado, y lo aguanta suave
H_APUNTAR = [(0, *G),
             _k(3, (-2.2, 2.4, 10.2), (0.37, 0.89, 0.28), 0.2, -0.05, 'carga'),
             _k(6, (-1.2, 5.4, 11.0), (0.37, 0.89, 0.28), -0.05, 0.1, 'fondo', 0.4),
             _k(7, (-1.0, 5.8, 11.0), (0.37, 0.89, 0.28), -0.05, 0.12, 'fondo', 0.5),           # el empujon al soltarlo
             _k(13, (-1.1, 5.6, 11.0), (0.37, 0.89, 0.28), -0.05, 0.1, 'fondo', 0.4),
             _k(15, (-2.2, 2.6, 10.2), (0.37, 0.89, 0.28), 0.1, 0.0, 'carga'),               # lo recoge antes de volver
             (18, *G)]


def _alzar():
    k = [(0, *G), _k(3, (-3.6, 3.0, 13.2), (0.2, 0.3, 1.0), 0.15, -0.08, 'firme')]
    for i in range(5):
        a = 2 * math.pi * i / 4
        k.append(_k(4.5 + 1.4 * i, (-3.6, 3.0, 13.2), (0.2 + 0.15 * math.cos(a), 0.3 + 0.15 * math.sin(a), 1.0), 0.15, -0.08, 'firme'))
    return k + [_k(12.5, (-1.4, 5.2, 10.6), (0.35, 0.85, -0.3), -0.05, 0.16, 'fondo', 0.4),   # y lo baja señalando el sitio
                _k(16, (-1.4, 5.1, 10.6), (0.35, 0.85, -0.3), -0.05, 0.14, 'fondo', 0.4),
                _k(18.5, (-3.2, 3.4, 12.0), (0.15, 0.3, 1.0), 0.1, 0.0, 'guardia'), (21, *G)]   # lo sube por su derecha antes de volver


H_CLAVAR = [(0, *G),
            _k(3, (-0.6, 5.0, 11.8), (0.0, 0.12, 0.99), 0.05, -0.04, 'guardia'),
            _k(5, *PLANTADO, 0.0, 0.1, 'firme'),                                                 # de golpe
            _k(10, *PLANTADO, 0.0, 0.08, 'firme'),
            (13, *G)]

H_PROPIO = [(0, *G),
            _k(3, (-1.6, 4.4, 12.0), (-0.15, 0.15, 1.0), 0.05, -0.05, 'firme'),                 # arriba, pegado al cuerpo
            _k(6, (-1.6, 4.4, 12.0), (-0.15, 0.15, 1.0), 0.05, -0.05, 'firme'),
            _k(11, (-1.6, 4.4, 9.6), (-0.15, 0.15, 1.0), 0.0, 0.08, 'firme'),                   # y lo baja despacio por delante
            (14, *G)]

H_CURAR = [(0, *G),
           _k(4, (-1.4, 5.0, 11.2), (0.35, 0.55, 0.75), -0.05, -0.04, 'guardia'),             # el cristal hacia el aliado
           _k(12, (-1.4, 5.0, 11.4), (0.35, 0.55, 0.75), -0.05, -0.05, 'guardia'),
           (16, *G)]

CLAVES = {'atacar': ATACAR, 'bastonazo': BASTONAZO, 'foco': FOCO, 'sello': _sello(), 'velo': VELO, 'viento': VIENTO,
          'h_apuntar': H_APUNTAR, 'h_alzar': _alzar(), 'h_clavar': H_CLAVAR, 'h_propio': H_PROPIO, 'h_curar': H_CURAR}
MS = {'bastonazo': 64, 'foco': 70, 'sello': 66, 'velo': 70, 'viento': 70, 'h_apuntar': 66, 'h_alzar': 66, 'h_clavar': 66, 'h_propio': 70, 'h_curar': 70}
FOTOGRAMAS = {n: int(round(k[-1][0])) + 1 for n, k in CLAVES.items()}
SE_QUEDAN = tuple(n for n in CLAVES if n != 'atacar')
RECITA = ('foco', 'sello', 'velo', 'viento', 'h_apuntar', 'h_alzar', 'h_clavar', 'h_propio', 'h_curar')   # los que se recitan
HABLA = ('o', 'abierta', 'recta', 'abierta', 'o', 'recta')   # la boca al recitar (los dibujos de personaje_cara.BOCAS)


def en(claves, f):
    """(puño, mango, cara) en el fotograma f, con el cuerpo sin girar (tambien para los efectos)."""
    return tuple(V([_fluido(f, [(k[0], k[n][j]) for k in claves]) for j in range(3)]) for n in (1, 2, 3))


def pose(nombre, t, POSE, m):
    k = CLAVES[nombre]; f = t * (FOTOGRAMAS[nombre] - 1)
    c = lambda g, h=_fluido: h(f, [(q[0], g(q)) for q in k])
    puno, mango, cara = en(k, f)
    giro, inclina = c(lambda q: q[4]), c(lambda q: q[5])
    p = POSE(giro=giro, mira=giro, inclina=inclina, **{n: c(lambda q, n=n: PIERNAS_H[q[6]][n], tramos) for n in piernas.GUARDIA})
    p.update(avance=c(lambda q: q[7]))
    p['espada_T'] = _al_tronco(p, transformada_filo(puno, mango, cara, m))
    p.update(ADELANTA)
    if nombre in RECITA and 2.0 <= f <= FOTOGRAMAS[nombre] - 4:   # (25/12, el jefe) recita: la boca se abre y se cierra
        p['boca'] = HABLA[int(f / 1.5) % len(HABLA)]
    return p

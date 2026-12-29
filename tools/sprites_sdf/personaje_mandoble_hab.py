# ============================================================
#  personaje_mandoble_hab.py -- LAS HABILIDADES DEL MANDOBLE del personaje 3D (21/12, pedidas por el jefe: "segar y molinete
#  de la gran espada"). Manda el arma, como en personaje_mandoble.py. Cada clave, con el cuerpo SIN girar (+Y = el blanco):
#      (fotograma, puño, hoja, giro, inclina, piernas)
#    devastador  se carga atras con todo el cuerpo, cae y la hoja se queda CLAVADA en el suelo; hay que arrancarla
#    alzar / en_alto / verdugo   subirla, la espera (bucle: el turno que tarda) y la caida con una rodilla en tierra.
#                El nodo "Sin esperar" es alzar + verdugo, sin en_alto en medio
#    molinete    arranque + vueltas + freno. Una vuelta son 16 fotogramas (dos por direccion): el nodo "Un giro mas" = 16 mas
#    segar       en aspa, agachandose, cada uno desde donde acabo el anterior. "Tercer barrido" = uno mas (segar_3)
#    grito       alza la hoja y grita, con la boca abierta
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
from personaje_mandoble import transformada, ADELANTA, GUARDIA
from personaje_arco import _al_tronco
import personaje_piernas as piernas

V = np.array
PIERNAS = {
    'guardia': piernas.GUARDIA, 'carga': piernas.CARGA,
    'atras': dict(muslo_i=-0.5, rodilla_i=0.25, muslo_d=0.35, rodilla_d=0.7, piernas=0.08),      # el peso en la de atras
    'fondo': dict(muslo_i=-1.05, rodilla_i=0.95, muslo_d=0.6, rodilla_d=0.3, piernas=0.05),
    'rodilla': dict(muslo_i=-1.4, rodilla_i=1.4, muslo_d=0.0, rodilla_d=1.55, piernas=0.06),     # la de atras, en el suelo
    'agacha': dict(muslo_i=-1.3, rodilla_i=1.5, muslo_d=-0.3, rodilla_d=1.45, piernas=0.24),
    'firme': dict(muslo_i=-0.28, rodilla_i=0.2, muslo_d=0.22, rodilla_d=0.2, piernas=0.16),
    'giro_a': dict(muslo_i=-0.5, rodilla_i=0.55, muslo_d=0.25, rodilla_d=0.55, piernas=0.1),     # los pies se van cambiando
    'giro_b': dict(muslo_i=0.2, rodilla_i=0.6, muslo_d=-0.5, rodilla_d=0.55, piernas=0.1),
}
# las mismas con el otro pie delante (acabadas en '_m')
PIERNAS.update({n + '_m': {c: d[c[:-1] + {'i': 'd', 'd': 'i'}[c[-1]]] if c[-2:] in ('_i', '_d') else v for c, v in d.items()} for n, d in list(PIERNAS.items())})
G = (GUARDIA[0], GUARDIA[1])
ALTO = ((-1.1, 4.0, 14.2), (-0.34, -0.16, 0.92))
_c = lambda a, z=0.0: (math.sin(a), math.cos(a), z)

DEVASTADOR = [
    (0, *G, 0.0, 0.0, 'guardia'), (4, (-1.9, 2.8, 13.9), (-0.62, -0.7, 0.35), 0.6, -0.16, 'atras'),
    (6, (-1.9, 2.7, 14.0), (-0.6, -0.76, 0.22), 0.66, -0.2, 'atras'),                 # aguanta un pelo: se ve venir
    (7, (-1.0, 4.2, 13.0), (-0.3, 0.35, 0.89), 0.2, 0.05, 'fondo'), (8, (0.1, 5.0, 10.0), (0.1, 0.9, -0.42), -0.25, 0.4, 'fondo'),
    (9, (0.2, 4.9, 9.2), (0.16, 0.8, -0.72), -0.3, 0.46, 'fondo'), (12, (0.2, 4.9, 9.2), (0.16, 0.8, -0.72), -0.28, 0.42, 'fondo'),
    (13, (0.0, 4.5, 10.4), (0.05, 0.9, -0.1), -0.15, 0.1, 'carga'), (15, *G, 0.0, 0.0, 'guardia')]
ALZAR = [(0, *G, 0.0, 0.0, 'guardia'), (2, (-0.4, 4.3, 12.8), (-0.4, 0.05, 0.92), 0.08, -0.02, 'guardia'), (4, *ALTO, 0.12, -0.12, 'firme')]
VERDUGO = [
    (0, *ALTO, 0.12, -0.12, 'firme'), (2, (-1.3, 3.7, 14.3), (-0.5, -0.45, 0.74), 0.16, -0.2, 'atras'),
    (3, (-0.6, 4.6, 12.8), (-0.12, 0.6, 0.8), 0.05, 0.1, 'fondo'), (4, (0.0, 5.0, 9.6), (0.0, 0.92, -0.38), -0.1, 0.4, 'rodilla'),
    (5, (0.0, 4.8, 9.9), (0.02, 0.82, -0.64), -0.12, 0.5, 'rodilla'), (9, (0.0, 4.8, 9.9), (0.02, 0.82, -0.64), -0.12, 0.46, 'rodilla'),
    (11, (-0.1, 4.5, 10.4), (-0.2, 0.8, 0.35), -0.05, 0.12, 'carga'), (13, *G, 0.0, 0.0, 'guardia')]
GRITO = [
    (0, *G, 0.0, 0.0, 'guardia'), (2, (-0.3, 4.2, 10.2), (-0.5, 0.4, 0.75), 0.0, 0.2, 'agacha'), (4, *ALTO, 0.05, -0.22, 'firme'),
    (10, *ALTO, 0.05, -0.2, 'firme'), (13, *G, 0.0, 0.0, 'guardia')]
BOCA_ABIERTA = (3.5, 10.5)

# EL PESO (el jefe: "molinete y segar hay que ralentizarlo, es imposible mover una gran espada a esa velocidad"): el doble de
# fotogramas y mas de tiempo cada uno. Una vuelta: 0,36 s -> 0,85 s; un corte de segar: 0,33 s -> 0,75 s.
ARRANQUE, FRENO, POR_DIR = 8, 10, 2   # del molinete: fotogramas de antes, de despues, y los que esta en cada direccion


def _molinete(vueltas):
    n = 8 * vueltas * POR_DIR
    k = [(0, *G, 0.0, 0.0, 'guardia'), (4, (1.2, 4.2, 11.0), (0.95, 0.2, 0.15), -0.45, 0.0, 'atras'),   # se echa a un lado y coge impulso
         (6, (1.4, 4.0, 10.7), (0.98, 0.05, 0.05), -0.62, 0.06, 'atras')]
    for i in range(n):   # el tronco tira y la hoja va detras, tendida; sube y baja un poco. Dentro de cada direccion la hoja sigue barriendo
        s = 0.5 - i % POR_DIR
        lento = max(0.0, 1.0 - i / 8.0)   # en la primera media vuelta la hoja aun se queda atras: cuesta moverla
        k.append((ARRANQUE + i, (0.3 + 0.5 * lento, 4.8, 10.3), _c(0.62 + 0.39 * s + 0.35 * lento, 0.1 * math.sin(i * math.pi / 8)), 0.3 - 0.2 * s, 0.16 + 0.06 * lento,
                  'giro_a' if i // 4 % 2 == 0 else 'giro_b'))
    f = ARRANQUE + n
    return k + [(f + 2, (-1.7, 4.3, 9.7), _c(-1.0, -0.25), 0.5, 0.24, 'agacha'), (f + 4, (-1.9, 4.0, 9.4), _c(-1.4, -0.3), 0.65, 0.26, 'agacha'),
                (f + 6, (-1.9, 4.0, 9.5), _c(-1.35, -0.28), 0.6, 0.2, 'agacha'), (f + FRENO, *G, 0.0, 0.0, 'guardia')]


# (el jefe, con un dibujo: "no quiero que en segar sean todos los cortes iguales") EN ASPA: baja cruzando de su derecha a su
# izquierda, sube por ese lado y baja cruzando al otro; el tercero (nodo "Tercer barrido"), recto de lado a lado.
# (lado del que viene: 1 = su derecha; alto de la hoja al empezar y al acabar; altura del puño al empezar y al acabar)
SIEGA = [(1, 0.55, -0.55, 11.6, 8.6), (-1, 0.55, -0.55, 11.6, 8.6), (1, -0.1, -0.1, 9.4, 9.2)]
# (fotograma, angulo, lateral del puño, delante, cuanto ha bajado, giro, inclina, piernas, avance): se alza al cargar, da el
# paso y se hunde con el corte; cada corte, con el otro pie ("para que tenga mas movimiento")
CORTE = 12   # fotogramas de cada corte: carga y aguanta arriba (0-3), arranca pesado, pasa (6) y la hoja se va de largo (9)
PASOS = [(0, -1.85, -2.0, 3.5, 0.0, 0.75, -0.06, 'firme', 0.0), (3, -2.05, -2.1, 3.4, -0.06, 0.9, -0.1, 'firme', 0.0),
         (4.6, -1.0, -1.5, 4.3, 0.22, 0.45, 0.16, 'fondo', 0.7), (6, 0.0, 0.0, 4.8, 0.55, -0.05, 0.32, 'fondo', 1.2),
         (7.4, 1.05, 1.3, 4.3, 0.85, -0.35, 0.32, 'agacha', 1.3), (9, 1.6, 1.6, 3.9, 1.0, -0.8, 0.32, 'agacha', 1.3)]


def _segar(veces):
    k = [(0, *G, 0.0, 0.0, 'guardia')]
    for i in range(veces):
        s, z0, z1, h0, h1 = SIEGA[i]
        for f, a, x, y, w, giro, inclina, pies, av in PASOS:
            k.append((4 + CORTE * i + f, (x if s > 0 else -x - 0.3, y, h0 + (h1 - h0) * w), _c(a * s, z0 + (z1 - z0) * w), giro * s, inclina,
                      ('agacha' if i == 2 and f else pies) + ('' if s > 0 else '_m'), av))
    return k + [(k[-1][0] + 5, *G, 0.0, 0.0, 'guardia')]


CLAVES = {'devastador': DEVASTADOR, 'alzar': ALZAR, 'verdugo': VERDUGO, 'grito': GRITO, 'molinete': _molinete(2), 'molinete_3': _molinete(3),
          'segar': _segar(2), 'segar_3': _segar(3)}
MS = {'devastador': 60, 'alzar': 65, 'en_alto': 160, 'verdugo': 60, 'grito': 85, 'molinete': 35, 'molinete_3': 35, 'segar': 62, 'segar_3': 62}
FOTOGRAMAS = dict({n: k[-1][0] + 1 for n, k in CLAVES.items()}, en_alto=8)
SE_QUEDAN = tuple(CLAVES)   # todas menos la espera, que es un bucle


def _fluido(f, claves):
    """Pasa por las claves SIN PARARSE en cada una (tramos se frena en todas: con mas fotogramas la hoja iba a tirones)."""
    if f <= claves[0][0]:
        return claves[0][1]
    if f >= claves[-1][0]:
        return claves[-1][1]
    T, Y = V([k[0] for k in claves], dtype=float), V([k[1] for k in claves], dtype=float)
    d = np.diff(Y) / np.diff(T)
    m = np.zeros(len(T))
    for i in range(1, len(T) - 1):
        if d[i - 1] * d[i] > 0:
            m[i] = 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    i = int(np.searchsorted(T, f, side='right') - 1); h = T[i + 1] - T[i]; u = (f - T[i]) / h
    return float((1 + 2 * u) * (1 - u) ** 2 * Y[i] + u * (1 - u) ** 2 * h * m[i] + u * u * (3 - 2 * u) * Y[i + 1] + u * u * (u - 1) * h * m[i + 1])


def _en(claves, f, fluido=False):
    c = lambda g: (_fluido if fluido else tramos)(f, [(k[0], g(k)) for k in claves])
    puno = V([c(lambda k, j=j: k[1][j]) for j in range(3)]); hoja = V([c(lambda k, j=j: k[2][j]) for j in range(3)])
    return puno, hoja, c(lambda k: k[3]), c(lambda k: k[4]), {n: c(lambda k, n=n: PIERNAS[k[5]][n]) for n in piernas.GUARDIA}


def pose(nombre, t, POSE, m):
    if nombre == 'en_alto':   # aguanta arriba: respira hondo y el peso de la hoja le puede un poco
        r = 0.5 - 0.5 * math.cos(2 * math.pi * t)
        puno, hoja, giro, inclina, pies = _en(ALZAR, 4)
        puno = puno - V((0.0, 0.0, 0.3 * r)); hoja = hoja + V((0.0, -0.1 * r, 0.0))
        p = POSE(giro=giro, mira=giro, inclina=inclina, respira=-0.36 * r, **pies)
    else:
        f = t * (FOTOGRAMAS[nombre] - 1)
        puno, hoja, giro, inclina, pies = _en(CLAVES[nombre], f, nombre.startswith(('molinete', 'segar')))
        p = POSE(giro=giro, mira=giro, inclina=inclina, **pies)
        p['avance'] = tramos(f, [(k[0], k[6] if len(k) > 6 else 0.0) for k in CLAVES[nombre]])
        if nombre == 'grito' and BOCA_ABIERTA[0] < f < BOCA_ABIERTA[1]:
            p['boca'] = 'grito'
            hoja = hoja + V((0.05 * (-1) ** int(round(f)), 0.0, 0.0))   # le tiembla la hoja del grito
        if nombre.startswith('molinete'):
            p['vuelta'] = -(min(max(int(round(f)) - ARRANQUE + POR_DIR, 0), FOTOGRAMAS[nombre] - 1 - ARRANQUE - FRENO) // POR_DIR)
    p['espada_T'] = _al_tronco(p, transformada(puno, hoja, m))
    p.update(ADELANTA)
    return p   # las dos manos las pone huesos() (personaje_mandoble.agarrar)

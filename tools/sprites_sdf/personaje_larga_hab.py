# ============================================================
#  personaje_larga_hab.py -- LAS HABILIDADES DE LA ESPADA LARGA A DOS MANOS (22/12, hablado con el jefe). Las de escudo (Guardia
#  rota, Voto de guardia, Voz de mando, y Tajo pesado / desarmante / Estocada a una mano) van despues. Claves como el mandoble
#  (personaje_mandoble_hab.py): (fotograma, puño, hoja, giro, inclina, piernas[, avance]), el cuerpo SIN girar, +Y = el blanco,
#  -X = su derecha. Mas ligera que el mandoble: menos carga, pero que se lea (el jefe: "demasiado rapidas no se entienden").
#    tajo_pesado    de arriba abajo con todo el peso, en linea
#    desarmante     tajo corto y seco de lado, al brazo, y la hoja sigue apartando hacia fuera
#    estocada       (el jefe, con un dibujo) la sube en HORIZONTAL por encima de la cabeza, la punta al enemigo, aguanta tensa...
#                   y se lanza adelante en estocada
#    media_espada   la izquierda coge la HOJA por la mitad y clava con todo el cuerpo detras
#    buey_alzar / buey   la Guardia del buey: subirla junto a la cabeza, la punta al enemigo, y quedarse (bucle)
#    cruz / cruz_3  dos tajos en diagonal que se cruzan delante (el segundo entra por el primero); con Cruz del buey, un tercero
#                   de lado a lado
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
from personaje_mandoble import transformada, ADELANTA, GUARDIA, AGARRE_I
from personaje_mandoble_hab import _en
from personaje_arco import _al_tronco

V = np.array
G = (GUARDIA[0], GUARDIA[1])
# (con los brazos del muñeco la mano no pasa de 15,7 de alto: a la altura de la cara) lo mas alto que llega, junto a la cabeza
BUEY = ((-2.0, 3.0, 15.4), (0.15, 0.95, -0.25))          # el puño junto a la cabeza, a su derecha; la punta a la cara del otro
ALTA = ((-1.9, 2.8, 15.6), (0.06, 1.0, -0.02))           # la estocada: en HORIZONTAL a la altura de la cabeza, tendida

TAJO_PESADO = [
    (0, *G, 0.0, 0.0, 'guardia'), (4, (-1.6, 3.0, 14.2), (-0.5, -0.6, 0.62), 0.5, -0.14, 'atras'),
    (6, (-1.6, 2.9, 14.3), (-0.48, -0.64, 0.6), 0.54, -0.16, 'atras'),                  # aguanta un pelo arriba
    (7.5, (-0.6, 4.6, 13.0), (-0.15, 0.6, 0.78), 0.15, 0.05, 'fondo', 0.4),
    (9, (0.0, 5.2, 10.2), (0.0, 0.95, -0.3), -0.15, 0.35, 'fondo', 0.8),
    (11, (0.0, 5.1, 10.0), (0.0, 0.92, -0.38), -0.15, 0.36, 'fondo', 0.8), (15, *G, 0.0, 0.0, 'guardia')]
DESARMANTE = [
    (0, *G, 0.0, 0.0, 'guardia'), (3, (-2.2, 3.6, 11.6), (-0.95, 0.3, 0.1), 0.55, -0.04, 'atras'),
    (5, (-0.6, 5.0, 11.2), (-0.2, 0.98, 0.0), 0.1, 0.1, 'fondo', 0.4), (6, (1.4, 4.4, 11.0), (0.9, 0.42, 0.05), -0.45, 0.12, 'fondo', 0.5),
    (7, (1.9, 3.8, 11.0), (0.98, 0.05, 0.15), -0.55, 0.1, 'fondo', 0.5),                # aparta hacia fuera
    (9, (1.9, 3.8, 11.0), (0.98, 0.05, 0.15), -0.55, 0.1, 'fondo', 0.5), (13, *G, 0.0, 0.0, 'guardia')]
ESTOCADA = [
    (0, *G, 0.0, 0.0, 'guardia'), (4, *ALTA, 0.3, -0.1, 'atras'),
    (8, (-1.9, 2.3, 15.6), (0.06, 1.0, 0.0), 0.36, -0.14, 'atras'),                      # tensa, tirando un poco atras
    (9.5, (-1.2, 4.4, 14.4), (0.03, 1.0, -0.06), -0.05, 0.18, 'fondo', 1.0),
    (11, (-0.6, 5.8, 13.4), (0.0, 1.0, -0.1), -0.2, 0.3, 'fondo', 1.7),
    (14, (-0.6, 5.8, 13.4), (0.0, 1.0, -0.1), -0.2, 0.3, 'fondo', 1.7), (19, *G, 0.0, 0.0, 'guardia')]
MEDIA = [
    (0, *G, 0.0, 0.0, 'guardia'), (4, (-1.0, 1.4, 11.4), (0.05, 1.0, 0.05), 0.45, -0.05, 'atras'),   # recogida al costado
    (6, (-1.0, 1.3, 11.4), (0.05, 1.0, 0.06), 0.48, -0.06, 'atras'),
    (8, (-0.6, 3.6, 11.2), (0.0, 1.0, -0.05), -0.15, 0.3, 'fondo', 1.4),
    (11, (-0.6, 3.6, 11.2), (0.0, 1.0, -0.05), -0.15, 0.3, 'fondo', 1.4), (15, *G, 0.0, 0.0, 'guardia')]
# la izquierda: (fotograma, por donde coge: negativo = en el puño, positivo = en la hoja)
# (con los brazos del muñeco, la mitad de la hoja no la alcanza: la coge a un palmo de la guarda)
MEDIA_IZQ = [(0, -AGARRE_I), (2, -AGARRE_I), (4, 3.2), (11, 3.2), (13, -AGARRE_I)]
BUEY_ALZAR = [(0, *G, 0.0, 0.0, 'guardia'), (2, (-0.9, 3.8, 12.8), (-0.3, 0.5, 0.8), 0.15, -0.02, 'guardia'), (5, *BUEY, 0.3, -0.06, 'firme')]
_C1 = [(4, (-1.8, 3.0, 13.6), (-0.6, -0.45, 0.66), 0.5, -0.1, 'atras'),             # de arriba a su derecha...
       (6, (-0.4, 4.8, 11.8), (-0.1, 0.85, 0.5), 0.1, 0.15, 'fondo', 0.4),
       (7, (0.8, 4.6, 9.6), (0.6, 0.55, -0.58), -0.35, 0.3, 'fondo', 0.6)]             # ...abajo a su izquierda
_C2 = [(10, (1.4, 3.4, 13.4), (0.6, -0.4, 0.7), -0.45, -0.05, 'atras_m', 0.6),      # de arriba a su izquierda...
       (12, (0.3, 4.8, 11.8), (0.1, 0.85, 0.5), 0.0, 0.15, 'fondo', 0.8),
       (13, (-1.0, 4.6, 9.6), (-0.6, 0.55, -0.58), 0.35, 0.3, 'fondo', 0.9)]           # ...abajo a su derecha: la cruz
_C3 = [(16, (-2.0, 3.8, 11.2), (-0.95, 0.3, 0.05), 0.55, 0.05, 'atras', 0.9),        # el tercero, de lado a lado
       (18, (0.0, 5.0, 11.0), (0.0, 1.0, 0.0), 0.0, 0.15, 'fondo', 1.1),
       (19, (1.6, 4.2, 11.0), (0.95, 0.3, 0.05), -0.5, 0.15, 'fondo', 1.1)]
CRUZ = [(0, *G, 0.0, 0.0, 'guardia')] + _C1 + _C2 + [(15, (-1.0, 4.6, 9.6), (-0.6, 0.55, -0.58), 0.35, 0.3, 'fondo', 0.9), (19, *G, 0.0, 0.0, 'guardia')]
CRUZ_3 = [(0, *G, 0.0, 0.0, 'guardia')] + _C1 + _C2 + _C3 + [(21, (1.6, 4.2, 11.0), (0.95, 0.3, 0.05), -0.5, 0.15, 'fondo', 1.1), (25, *G, 0.0, 0.0, 'guardia')]

# (22/12) el nodo Tercer trazo y la Cruz del buey suman los dos: CUATRO. El cuarto, de arriba abajo por el medio (una estrella)
# (25/12, el jefe: "el ultimo golpe se le atraviesa la cabeza, tiene que ponerse por el lado") alzada a su derecha, junto a la
# cabeza (como BUEY), la hoja atras por fuera del hombro, y baja por ese lado
_C4 = [(20, (-0.6, 5.0, 12.0), (-0.5, 0.7, 0.5), 0.0, 0.1, 'fondo', 1.1),
       (21, (-2.0, 3.6, 14.0), (-0.45, 0.2, 0.87), 0.2, 0.0, 'atras', 1.1),
       (22, (-2.2, 2.4, 14.6), (-0.5, -0.55, 0.67), 0.35, -0.1, 'atras', 1.1),
       (24, (-1.5, 4.6, 12.6), (-0.3, 0.7, 0.65), 0.1, 0.1, 'fondo', 1.3),
       (25, (-0.7, 5.2, 10.2), (-0.12, 0.95, -0.3), -0.1, 0.35, 'fondo', 1.4)]
CRUZ_4 = [(0, *G, 0.0, 0.0, 'guardia')] + _C1 + _C2 + _C3 + _C4 + [(27, (-0.6, 5.1, 10.0), (-0.1, 0.92, -0.38), -0.15, 0.36, 'fondo', 1.4), (31, *G, 0.0, 0.0, 'guardia')]
CLAVES = {'tajo_pesado': TAJO_PESADO, 'desarmante': DESARMANTE, 'estocada': ESTOCADA, 'media_espada': MEDIA, 'buey_alzar': BUEY_ALZAR,
          'cruz': CRUZ, 'cruz_3': CRUZ_3, 'cruz_4': CRUZ_4}
MS = {'tajo_pesado': 60, 'desarmante': 55, 'estocada': 60, 'media_espada': 60, 'buey_alzar': 65, 'buey': 160, 'cruz': 55, 'cruz_3': 55, 'cruz_4': 55}
FOTOGRAMAS = dict({n: k[-1][0] + 1 for n, k in CLAVES.items()}, buey=8)
SE_QUEDAN = tuple(CLAVES)   # todas menos la espera del buey, que es un bucle


def pose(nombre, t, POSE, m):
    if nombre == 'buey':   # en guardia del buey: respira y la punta no se mueve del otro
        r = 0.5 - 0.5 * math.cos(2 * math.pi * t)
        puno, hoja, giro, inclina, pies = _en(BUEY_ALZAR, BUEY_ALZAR[-1][0])
        puno = puno - V((0.0, 0.0, 0.15 * r))
        p = POSE(giro=giro, mira=giro, inclina=inclina, respira=-0.3 * r, **pies)
    else:
        f = t * (FOTOGRAMAS[nombre] - 1)
        puno, hoja, giro, inclina, pies = _en(CLAVES[nombre], f)
        p = POSE(giro=giro, mira=giro, inclina=inclina, **pies)
        p['avance'] = tramos(f, [(k[0], k[6] if len(k) > 6 else 0.0) for k in CLAVES[nombre]])
        if nombre == 'media_espada':
            p['izq_y'] = tramos(f, MEDIA_IZQ)
    p['espada_T'] = _al_tronco(p, transformada(puno, hoja, m))
    p.update(ADELANTA)
    return p   # las dos manos las pone huesos() (personaje_mandoble.agarrar; la izquierda en la hoja con izq_y)

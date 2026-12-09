# HORNEAR LAS BALDOSAS DE LAS RUINAS (09/12, fase 2 de las zonas secretas). Los tres estilos que aprobo el jefe en la
# lamina (tools/arte_ruinas_ideas.py: "puede ser random, las 3 estan bien"), cortados en BALDOSAS de 16x16 px de arte (una
# celda; en el juego, x2) con los MISMOS pintores, para que el juego las ponga celda a celda (scripts/world/piso/ruinas_vista.gd).
#   fila 0 y 1: SUELO de losas, 8 variantes, para las filas pares e impares (las losas al tresbolillo cambian de fila a fila;
#               las juntas caen siempre en la misma rejilla, asi que cualquier variante casa con su vecina)
#   filas 2-5 : MURO, 16 mascaras (por que lados toca suelo: 1 arriba, 2 derecha, 4 abajo, 8 izquierda) x 2 variantes:
#               el REMATE (la piedra de arriba, oscura) y, si da al sur, su CARA de ladrillo en la parte de abajo; el canto
#               negro por los lados que dan al suelo
# Sale en assets/sprites/ruinas/ruinas_A|B|C.png (128x96).
#   py -3.14 tools/hornear_ruinas.py
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_ruinas_ideas as R  # noqa: E402
import arte_recolectables_ideas as B  # noqa: E402

T = 16
CARA = 10          # alto de la cara de ladrillo dentro de la baldosa de muro
VARIANTES = 8
SALIDA = os.path.join(B.RAIZ, "assets", "sprites", "ruinas")
# Lo que cambia respecto a la lamina para que case con la rejilla de 16: losas de 8 o 16 y ladrillos que llenen la cara.
AJUSTE = {"A": {"ladrillo": (5, 10), "losa_lado": 8}, "B": {"ladrillo": (10, 16), "losa_lado": 16},
          "C": {"ladrillo": (5, 10), "losa_lado": 8}}


def _suelo(v, rnd):
    """Una tira de VARIANTES x 2 celdas de losas pintada de una vez (fila par arriba, impar abajo)."""
    L = B.Lienzo(T * VARIANTES, T * 2)
    R._losas(L, 0, 0, T * VARIANTES, T * 2, v, rnd)
    if v["musgo"]:
        for _ in range(int(30 * v["musgo"])):
            B.bola(L, rnd.randrange(L.w), rnd.randrange(L.h), 1.2 + rnd.random(), R.MUSGO, rnd, 0.4)
    return L


def _muro(v, mascara, variante, rnd):
    L = B.Lienzo(T, T)
    tmp = B.Lienzo(T * 40, T * 40)   # el remate se pinta en su sitio de una rejilla grande (cx, cy cambian sus piedras)
    cx, cy = variante * 7 + 3, mascara % 30 + 3
    R._remate(tmp, cx, cy, v, rnd)
    L.p[:, :, :] = tmp.p[cy * T:(cy + 1) * T, cx * T:(cx + 1) * T]
    if mascara & 4:   # da al sur: la cara de ladrillo abajo, con el canto entre remate y cara
        R._ladrillos(L, 0, T - CARA, T, CARA, v, rnd)
        for x in range(T):
            L.px(x, T - CARA - 1, R.CONTORNO)
    for x in range(T):
        if mascara & 1:
            L.px(x, 0, R.CONTORNO)
    for y in range(T - (CARA + 1 if mascara & 4 else 0)):
        if mascara & 2:
            L.px(T - 1, y, R.CONTORNO)
        if mascara & 8:
            L.px(0, y, R.CONTORNO)
    if v["musgo"] and mascara & 4 and rnd.random() < 0.6:
        B.bola(L, rnd.randrange(T), T - 1, 1.5 + rnd.random(), R.MUSGO, rnd, 0.4)
    L.p[:, :, 3] = 255
    return L


def atlas(clave):
    v = dict(R.VERSIONES[clave])
    v.update(AJUSTE[clave])
    rnd = random.Random(1000 + ord(clave))
    img = np.zeros((T * 6, T * 8, 4), dtype=np.uint8)
    s = _suelo(v, rnd)
    s.p[:, :, 3] = 255
    img[0:T * 2, 0:T * VARIANTES] = s.p
    for m in range(16):
        for k in range(2):
            i = m * 2 + k
            fila, col = 2 + i // 8, i % 8
            img[fila * T:(fila + 1) * T, col * T:(col + 1) * T] = _muro(v, m, k, rnd).p
    return Image.fromarray(img, "RGBA")


def main():
    os.makedirs(SALIDA, exist_ok=True)
    for k in "ABC":
        atlas(k).save(os.path.join(SALIDA, "ruinas_%s.png" % k))
    print("hecho en", SALIDA)


if __name__ == "__main__":
    main()

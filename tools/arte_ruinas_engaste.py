"""ENGASTAR LOS MECANISMOS EN EL MURO (10/12, el jefe: "algunas parecen pegados encima en vez de ser parte de ella"). Se pinta
EN EL FONDO antes de pegar la pieza: el hueco tallado (nicho), la grieta donde entra la espada, el hollin y la luz de la
antorcha, el agujero del anclaje, y la sombra de contacto que cae abajo a la derecha (luz por la izquierda). Y las PLACAS DE
PRESION del suelo (losa suelta con su junta; pisada: hundida y su glifo encendido).
Lo usa tools/arte_ruinas_mecanismos.py.
"""
import numpy as np
from PIL import Image

import arte_recolectables_ideas as B


def _arr(fondo):
    return np.array(fondo).astype(np.float32)


def _guardar(fondo, a):
    fondo.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"))


def _mult(a, x, y, f):
    if 0 <= y < a.shape[0] and 0 <= x < a.shape[1]:
        a[y, x, :3] *= f


def sombra(fondo, L, x, ybase, dx=1, dy=1, f=0.4):
    """La sombra de la pieza sobre el muro: su silueta corrida abajo a la derecha, solo donde la pieza no tapa."""
    a = _arr(fondo)
    al = L.p[:, :, 3] > 0
    y0 = ybase - L.h
    for yy, xx in zip(*np.nonzero(al)):
        tx, ty = x + xx + dx, y0 + yy + dy
        if 0 <= yy + dy < L.h and 0 <= xx + dx < L.w and al[yy + dy, xx + dx]:
            continue
        _mult(a, tx, ty, f)
    _guardar(fondo, a)


def nicho(fondo, x0, y0, x1, y1):
    """Un hueco tallado en el muro: fondo oscuro, el labio de arriba y la izquierda echan sombra, el alfeizar de abajo
    coge luz. Sin borde negro propio: el canto es la propia piedra mas oscura."""
    a = _arr(fondo)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if y == y0 or x == x0:
                f = 0.22                              # el labio: sombra dura
            elif y == y0 + 1 or x == x0 + 1:
                f = 0.32
            elif y == y1:
                f = 1.35                              # el alfeizar, con luz
            elif x == x1:
                f = 0.55
            else:
                f = 0.42
            _mult(a, x, y, f)
    _guardar(fondo, a)


def grieta(fondo, cx, cy, rnd):
    """Donde entra la espada: el agujero, dos o tres grietas que salen de el y lascas claras de piedra saltada."""
    a = _arr(fondo)
    for dx, dy in ((0, 0), (-1, 0), (0, 1), (-1, 1), (0, -1)):
        _mult(a, cx + dx, cy + dy, 0.15)
    for ang in rnd.sample([(-1, -1), (-1, 1), (1, 1), (-1, 0), (0, 1)], 3):
        x, y = cx, cy
        for _ in range(rnd.randrange(4, 8)):
            x += ang[0] if rnd.random() < 0.8 else 0
            y += ang[1] if rnd.random() < 0.8 else rnd.choice((-1, 1))
            _mult(a, x, y, 0.25)
    for dx, dy in ((-2, -1), (1, 2), (-2, 2)):        # lascas: la piedra rota coge luz
        _mult(a, cx + dx, cy + dy, 1.4)
    _guardar(fondo, a)


def hollin_y_luz(fondo, fx, fy, radio=9):
    """Encima de la llama el muro esta tiznado; alrededor, la luz calida de la antorcha (transicion, sin anillos duros)."""
    a = _arr(fondo)
    calido = np.array([1.0, 0.62, 0.25])
    for y in range(fy - radio, fy + radio + 1):
        for x in range(fx - radio, fx + radio + 1):
            if not (0 <= y < a.shape[0] and 0 <= x < a.shape[1]):
                continue
            d = ((x - fx) ** 2 + (y - fy) ** 2) ** 0.5
            if d > radio:
                continue
            u = 1.0 - d / radio
            a[y, x, :3] += a[y, x, :3] * calido * (1.1 * u * u)
            if y < fy - 1 and abs(x - fx) <= 2 - (fy - y) // 4:     # el tizne, una lengua oscura hacia arriba
                a[y, x, :3] *= 0.55 + 0.1 * (fy - y) / radio
    _guardar(fondo, a)


def anclaje(fondo, x0, y0, x1, y1):
    """El agujero del muro donde va metida la placa del soporte: un marco de mortero roto, mas oscuro."""
    a = _arr(fondo)
    for y in range(y0 - 1, y1 + 2):
        for x in range(x0 - 1, x1 + 2):
            if x in (x0 - 1, x1 + 1) or y in (y0 - 1, y1 + 1):
                _mult(a, x, y, 0.4 if (x + y) % 3 else 0.6)
    _guardar(fondo, a)


GLIFOS = {                                            # 5x5, el dibujo tallado en la losa
    "sol": ["..#..", ".###.", "##.##", ".###.", "..#.."],
    "luna": [".##..", "##...", "#....", "##...", ".##.."],
    "ojo": [".....", ".###.", "#.#.#", ".###.", "....."],
}
LUZ_GLIFO = B.rampa("#3a2a08", "#8a6410", "#e0a82a", "#ffe08a")


def placa_presion(clave, pisada, glifo, VERSIONES, fila=0, semilla=0):
    """(10/12, el jefe: "no tienen nada que ver con el patron del suelo, destacan") LA MISMA BALDOSA DEL SUELO DEL JUEGO
    (sus losas, con el AJUSTE de tools/hornear_ruinas.py y su fila par/impar por el tresbolillo), con solo: la junta de
    alrededor un poco mas honda y el glifo tallado flojito. Pisada: toda un punto mas oscura, el canto de arriba y la
    izquierda en sombra (ha bajado) y el glifo con un brillo apagado."""
    import random as _r
    import hornear_ruinas as H
    v = dict(VERSIONES[clave])
    v.update(H.AJUSTE[clave])
    v["viejo"] = 0.0                                  # (sin rajas: la placa esta entera)
    T = 16
    tira = B.Lienzo(T, T * 2)
    import arte_ruinas_ideas as R
    R._losas(tira, 0, 0, T, T * 2, v, _r.Random(semilla * 7 + ord(clave)))
    L = B.Lienzo(T, T)
    L.p[:, :] = tira.p[fila * T:(fila + 1) * T, :]
    p = L.p.astype("float32")
    for y in range(T):
        for x in range(T):
            f = 1.0
            if x in (0, T - 1) or y in (0, T - 1):
                f = 0.62                              # la junta de la placa, algo mas honda
            if pisada:
                f *= 0.85
                if y == 1 or x == 1:
                    f *= 0.75                         # ha bajado: el canto de arriba y la izquierda en sombra
            p[y, x, :3] *= f
    for gy, fila_g in enumerate(GLIFOS[glifo]):
        for gx, c in enumerate(fila_g):
            if c == "#":
                if pisada:
                    luz = LUZ_GLIFO[1]
                    p[5 + gy, 5 + gx, :3] = p[5 + gy, 5 + gx, :3] * 0.4 + np.array(luz[:3], dtype="float32") * 0.6
                else:
                    p[5 + gy, 5 + gx, :3] *= 0.7      # tallado, flojito
    L.p[:, :] = np.clip(p, 0, 255).astype("uint8")
    return L

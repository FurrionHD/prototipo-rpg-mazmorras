# IDEAS DE RECOLECTABLES (08/12, el jefe: "los arboles parecen arbustos guarros, los minerales son rancios, los
# recolectables de ingredientes una mierda"; las menas "pueden salir de las paredes como protuberancias, del suelo o de la
# esquina entre suelo y pared"). Dibuja en pixel de la mazmorra (1 px aqui = 1 px de arte = 2 px de mundo) tres ideas de
# cada familia y las deja en material/recolectables/cand/. La lamina (tools/lamina_recolectables.tscn) las pone sobre el
# piso de verdad con un muñeco de verdad al lado.
#   py -3.14 tools/arte_recolectables_ideas.py
import math
import os
import random

import numpy as np
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "material", "recolectables", "cand")


def hexa(h):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def rampa(*hs):
    return [hexa(h) for h in hs]


CONTORNO = hexa("#0d0b12")
ROCA = rampa("#15131b", "#24212c", "#36323f", "#4b4657", "#625c71", "#7c7590")
COBRE = rampa("#3e1a10", "#6e3219", "#a44f25", "#d27a3a", "#f2ad66", "#ffe0b0")
HIERRO = rampa("#22242b", "#3e424c", "#5f6470", "#8a909c", "#b7bdc7", "#e8ecf2")
# la roca de la PARED de la cueva (sacada de la captura): lo que sale de ella es de su misma piedra
ROCA_MURO = rampa("#2a2733", "#423e4d", "#575466", "#6c667d", "#827c96", "#9a94ad")
OXIDO = rampa("#4a2414", "#7a3c1c", "#a45a2a")


class Lienzo:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = np.zeros((h, w, 4), dtype=np.uint8)

    def px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y, x] = c

    def lleno(self, x, y):
        x, y = int(x), int(y)
        return 0 <= x < self.w and 0 <= y < self.h and self.p[y, x, 3] > 0

    def contorno(self, color=CONTORNO, abajo=True):
        a = self.p[:, :, 3] > 0
        borde = np.zeros_like(a)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if not abajo and dy == -1:
                continue
            m = np.zeros_like(a)   # correr la mascara SIN dar la vuelta por el borde
            h, w = a.shape
            m[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
            borde |= m
        borde &= ~a
        self.p[borde] = color

    def sombra_suelo(self, cx, cy, rx, ry, alfa=90):
        for y in range(self.h):
            for x in range(self.w):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0 and self.p[y, x, 3] == 0:
                    self.p[y, x] = (8, 6, 12, alfa)

    def guardar(self, nombre):
        os.makedirs(SALIDA, exist_ok=True)
        Image.fromarray(self.p, "RGBA").save(os.path.join(SALIDA, nombre + ".png"))


def tono(ramp, t):
    """t en 0..1 -> color de la rampa (sin mezclar: pixel)."""
    i = int(round(max(0.0, min(1.0, t)) * (len(ramp) - 1)))
    return ramp[i]


def bola(L, cx, cy, r, ramp, rnd, textura=0.0, luz=(-0.6, -0.8)):
    """Un circulo sombreado (luz arriba-izquierda), con grumos de hoja si textura > 0."""
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            dx, dy = (x + 0.5 - cx) / r, (y + 0.5 - cy) / r
            d = dx * dx + dy * dy
            if d > 1.0:
                continue
            z = math.sqrt(max(0.0, 1.0 - d))
            ilum = 0.55 * (-(dx * luz[0] + dy * luz[1])) + 0.45 * z
            if textura > 0:
                ilum += (rnd.random() - 0.5) * textura
            L.px(x, y, tono(ramp, 0.5 + 0.55 * (ilum - 0.35)))


# ---------------------------------------------------------------- ARBOLES (40x54 de arte = 80x108 de mundo, 2,5 celdas)

HOJA_CUEVA = rampa("#0e1a15", "#16291f", "#1f3a2a", "#2b5236", "#3c6b40", "#5a8c4c")
CORTEZA = rampa("#1d130f", "#2e1f17", "#432c1f", "#5c3e2a", "#77533a")


def tronco(L, x0, y_base, y_top, ancho_base, ancho_top, curva, ramp, rnd, grietas=True):
    alto = y_base - y_top
    for y in range(y_top, y_base + 1):
        t = (y_base - y) / max(alto, 1)
        w = ancho_base + (ancho_top - ancho_base) * t
        cx = x0 + curva * math.sin(t * math.pi * 1.2)
        for x in range(int(cx - w / 2), int(cx + w / 2) + 1):
            u = (x + 0.5 - (cx - w / 2)) / max(w, 1)
            c = tono(ramp, 0.85 - u * 0.75)
            if grietas and rnd.random() < 0.12:
                c = ramp[0]
            L.px(x, y, c)


def raices(L, x0, y_base, ramp, lados):
    for sx, largo in lados:
        for k in range(largo):
            x = x0 + sx * (3 + k)
            y = y_base - max(0, 2 - k // 2)
            L.px(x, y, ramp[2])
            L.px(x, y + 1, ramp[1])
            if k < largo - 2:
                L.px(x, y - 1, ramp[3] if sx < 0 else ramp[1])


def arbol_roble(sem):
    rnd = random.Random(sem)
    L = Lienzo(40, 54)
    L.sombra_suelo(20, 51, 15, 3)
    tronco(L, 20, 51, 26, 7, 4, 1.5, CORTEZA, rnd)
    raices(L, 20, 50, CORTEZA, [(-1, 5), (1, 6), (-1, 3)])
    # ramas que asoman entre la copa
    for k in range(6):
        L.px(16 - k, 28 - k, CORTEZA[2])
        L.px(24 + k, 27 - k, CORTEZA[1])
    for cx, cy, r in [(13, 22, 8), (27, 22, 8), (20, 15, 10), (10, 14, 7), (30, 14, 7), (20, 25, 7), (20, 7, 7)]:
        bola(L, cx, cy, r, HOJA_CUEVA, rnd, textura=0.35)
    # brillos de hoja (grumos de 2 px arriba-izquierda de cada bola)
    for cx, cy, r in [(12, 19, 8), (19, 10, 10), (26, 19, 8), (9, 11, 7), (29, 11, 7)]:
        for _ in range(4):
            x, y = cx - rnd.randint(1, int(r * 0.6)), cy - rnd.randint(0, int(r * 0.5))
            if L.lleno(x, y):
                L.px(x, y, HOJA_CUEVA[5])
                L.px(x + 1, y, HOJA_CUEVA[4])
    L.contorno()
    return L


SAUCE_HOJA = rampa("#132a2b", "#1d4141", "#2c5f5a", "#457f75", "#6aa595", "#9fd0bd")
SAUCE_CORTEZA = rampa("#2a2830", "#47444f", "#6b6672", "#948e98", "#bdb6bd")
LUZ_PUNTA = hexa("#c8fff0")


def arbol_sauce(sem):
    rnd = random.Random(sem)
    L = Lienzo(42, 54)
    L.sombra_suelo(21, 51, 15, 3)
    tronco(L, 21, 51, 18, 6, 3, -2.0, SAUCE_CORTEZA, rnd)
    raices(L, 21, 50, SAUCE_CORTEZA, [(-1, 4), (1, 5)])
    bola(L, 21, 14, 11, SAUCE_HOJA, rnd, textura=0.3)
    # las hebras que cuelgan: desde el borde de la copa hacia abajo, de largos distintos
    for x in range(6, 37):
        dx = (x - 21) / 15.0
        y0 = int(14 + 9 * math.sqrt(max(0.0, 1 - dx * dx)) - 2)
        largo = int(10 + 14 * (1 - abs(dx)) * rnd.random() + 4)
        if (x - 21) % 2 == 0 and abs(x - 21) < 4:
            largo //= 2   # delante del tronco, mas cortas
        for k in range(largo):
            y = y0 + k
            sway = int(round(math.sin((k + x) * 0.5) * 0.6))
            c = SAUCE_HOJA[3 if k < largo * 0.3 else 2 if k < largo * 0.7 else 1]
            if (x + k) % 5 == 0:
                c = SAUCE_HOJA[4]
            L.px(x + sway, y, c)
        if rnd.random() < 0.45:
            L.px(x + int(round(math.sin((largo + x) * 0.5) * 0.6)), y0 + largo, LUZ_PUNTA)
    L.contorno()
    return L


PINO_HOJA = rampa("#0b1517", "#112426", "#19383a", "#245050", "#346a64", "#4d8a7c")


def arbol_pino(sem):
    rnd = random.Random(sem)
    L = Lienzo(36, 56)
    L.sombra_suelo(18, 53, 13, 3)
    tronco(L, 18, 53, 40, 5, 4, 0.0, CORTEZA, rnd)
    raices(L, 18, 52, CORTEZA, [(-1, 3), (1, 4)])
    pisos = [(44, 15), (34, 13), (25, 10), (17, 8), (10, 5)]
    for base, semi in pisos:
        alto = 13
        for y in range(base - alto, base + 1):
            t = (y - (base - alto)) / alto
            w = semi * t
            for x in range(int(18 - w), int(18 + w) + 1):
                u = (x - (18 - w)) / max(2 * w, 1)
                ilum = 0.9 - u * 0.8 - (1 - t) * 0.1
                if y >= base - 1:
                    ilum -= 0.35   # la sombra bajo cada piso
                if (x * 7 + y * 3) % 11 == 0:
                    ilum += 0.25
                L.px(x, y, tono(PINO_HOJA, ilum))
        # puntas que caen en el borde de cada piso
        for x in range(int(18 - semi), int(18 + semi) + 1, 3):
            L.px(x, base + 1, PINO_HOJA[1])
    L.contorno()
    return L


# ---------------------------------------------------------------- MENAS (cobre y hierro)

def pepita(L, x, y, ramp, rnd, r=1.6):
    for yy in range(int(y - r), int(y + r) + 1):
        for xx in range(int(x - r), int(x + r) + 1):
            if (xx - x) ** 2 + (yy - y) ** 2 <= r * r + rnd.random():
                ilum = 0.65 - 0.25 * (xx - x) / r - 0.3 * (yy - y) / r
                L.px(xx, yy, tono(ramp, ilum))
    L.px(x - 1, y - 1, ramp[-1])   # el brillo


def roca_grumo(L, cx, cy, rx, ry, rnd, aspereza=0.18, ramp=ROCA):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            d = dx * dx + dy * dy
            ang = math.atan2(dy, dx)
            borde = 1.0 + aspereza * math.sin(ang * 5 + rx) + aspereza * 0.6 * math.sin(ang * 9)
            if d > borde:
                continue
            z = math.sqrt(max(0.0, 1.0 - d / borde))
            ilum = 0.5 * (0.6 * -dx + 0.8 * -dy) + 0.5 * z + (rnd.random() - 0.5) * 0.12
            L.px(x, y, tono(ramp, 0.15 + 0.75 * ilum))


def mena_pared(ramp, sem):
    """Protuberancia que SALE DE LA PARED: el bulto de roca nace del borde de abajo de la pared (arriba del lienzo,
    sin contorno: se funde con ella) y cae sobre el suelo, con las pepitas incrustadas."""
    rnd = random.Random(sem)
    L = Lienzo(30, 22)
    roca_grumo(L, 15, 6, 13, 11, rnd, 0.12, ROCA_MURO)
    for (x, y, r) in [(9, 8, 2.0), (15, 5, 1.6), (20, 10, 2.2), (12, 13, 1.5), (18, 15, 1.4), (24, 6, 1.3)]:
        pepita(L, x, y, ramp, rnd, r)
    # grietas que llevan de una pepita a otra
    for (a, b) in [((9, 8), (12, 13)), ((15, 5), (20, 10))]:
        n = 6
        for k in range(n):
            x = a[0] + (b[0] - a[0]) * k / n
            y = a[1] + (b[1] - a[1]) * k / n
            L.px(x, y, ROCA[0])
    L.contorno(abajo=False)
    # de arriba recortado recto: se pega a la pared
    L.p[0:1, :, :] = 0
    return L


def cristal(L, x, y_base, alto, ancho, incl, ramp):
    for k in range(alto):
        t = k / max(alto - 1, 1)
        w = ancho if t < 0.75 else max(1, int(ancho * (1 - (t - 0.75) / 0.25)))
        cx = x + incl * t * alto
        for i in range(w):
            u = i / max(w - 1, 1)
            ilum = 0.95 - u * 0.75
            L.px(cx - w / 2 + i, y_base - k, tono(ramp, ilum))
    L.px(x - ancho / 2 + 1, y_base - alto + 3, ramp[-1])


def mena_suelo(ramp, sem):
    """Cristales que crecen del suelo, con su piedra al pie."""
    rnd = random.Random(sem)
    L = Lienzo(24, 24)
    L.sombra_suelo(12, 21, 10, 2.5)
    roca_grumo(L, 12, 19, 9, 4, rnd, 0.2)
    for (x, alto, ancho, incl) in [(7, 9, 4, -0.25), (12, 15, 5, 0.0), (17, 10, 4, 0.3), (10, 6, 3, -0.4), (15, 7, 3, 0.45)]:
        cristal(L, x, 19, alto, ancho, incl, ramp)
    L.contorno()
    return L


def mena_esquina(ramp, sem):
    """En la ESQUINA entre la pared y el suelo: un afloramiento ancho de roca apoyado en la pared, con la veta en zigzag
    y pepitas, y piedras sueltas al pie."""
    rnd = random.Random(sem)
    L = Lienzo(34, 24)
    roca_grumo(L, 17, 8, 15, 10, rnd, 0.15, ROCA_MURO)
    roca_grumo(L, 7, 18, 4, 3, rnd, 0.25)
    roca_grumo(L, 27, 19, 3, 2.5, rnd, 0.25)
    # la veta: una franja en zigzag con brillo
    x, y = 4.0, 6.0
    for k in range(26):
        y += rnd.choice((-1, 0, 1)) * 0.8
        y = max(3, min(13, y))
        L.px(x + k, y, ramp[2])
        L.px(x + k, y + 1, ramp[3] if k % 3 else ramp[4])
    for (px_, py_) in [(8, 7), (16, 9), (25, 6)]:
        pepita(L, px_, py_, ramp, rnd, 1.8)
    pepita(L, 7, 17, ramp, rnd, 1.0)
    L.contorno(abajo=False)
    L.p[0:1, :, :] = 0
    return L


# ---------------------------------------------------------------- HUERTO (ingredientes)

TIERRA = rampa("#1d140f", "#2c1f17", "#3f2c20", "#57402d", "#6e543b")
HOJA_HUERTO = rampa("#12230f", "#1d3a17", "#2c5420", "#41732c", "#5f9640", "#86b85a")
ZANAHORIA = rampa("#5a1f0c", "#93380f", "#cc5a19", "#ef8a32", "#ffbb6e")
PUERRO = rampa("#3f4a2e", "#6f7d4a", "#a7b37a", "#dfe3c4", "#f7f6ea")


def monticulo(L, cx, cy, rx, ry, rnd):
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                ilum = 0.6 - 0.35 * dy - 0.2 * dx + (rnd.random() - 0.5) * 0.25
                L.px(x, y, tono(TIERRA, ilum))


def hoja_pluma(L, x, y, largo, ang, rnd):
    for k in range(largo):
        xx = x + math.cos(ang) * k
        yy = y - math.sin(ang) * k
        L.px(xx, yy, HOJA_HUERTO[3 if k < largo // 2 else 4])
        if k % 2 == 0 and k > 1:
            L.px(xx + math.sin(ang), yy + math.cos(ang) * 0.5, HOJA_HUERTO[2])


def huerto_raices(sem):
    """Mata de zanahorias y puerro: el monticulo de tierra, los hombros naranjas asomando y sus plumas."""
    rnd = random.Random(sem)
    L = Lienzo(24, 22)
    L.sombra_suelo(12, 19, 10, 2.5)
    monticulo(L, 12, 17, 10, 4, rnd)
    for cx in (6, 12, 18):
        if cx == 12:
            # el puerro: tallo blanco a verde
            for k in range(10):
                c = PUERRO[3] if k < 4 else PUERRO[2] if k < 7 else HOJA_HUERTO[3]
                L.px(cx, 16 - k, c)
                L.px(cx + 1, 16 - k, PUERRO[1] if k < 7 else HOJA_HUERTO[2])
            for ang, lar in ((1.9, 6), (1.2, 6)):
                hoja_pluma(L, cx + 0.5, 7, lar, ang, rnd)
            continue
        for i in range(3):
            L.px(cx - 1 + i, 15, ZANAHORIA[3 - (i == 2)])
            L.px(cx - 1 + i, 16, ZANAHORIA[2 - (i == 2)])
        for ang in (1.2, 1.57, 1.95):
            hoja_pluma(L, cx, 14, 6 + rnd.randint(0, 2), ang, rnd)
    L.contorno()
    return L


SIMA = rampa("#1c1028", "#311b47", "#4c2b6c", "#6e4293", "#9566ba", "#c9a3e3")
TALLO = rampa("#4a4248", "#7a7078", "#aaa0a6", "#d6ced0")
AZUFRE = rampa("#3d3008", "#6e5a12", "#a88c1e", "#d8bd3c", "#f6e27c")


def seta(L, x, y_base, alto, r_som, ramp, rnd, motas=True):
    for k in range(alto):
        L.px(x, y_base - k, TALLO[2])
        L.px(x + 1, y_base - k, TALLO[1])
    cy = y_base - alto
    for yy in range(int(cy - r_som * 0.7), int(cy + 2)):
        for xx in range(int(x - r_som), int(x + r_som + 2)):
            dx = (xx + 0.5 - (x + 0.5)) / r_som
            dy = (yy + 0.5 - cy) / (r_som * 0.7)
            if dx * dx + dy * dy <= 1.0 and yy <= cy + 1:
                ilum = 0.7 - 0.4 * dx - 0.4 * dy
                if yy >= cy:
                    ilum = 0.15   # el borde de abajo, en sombra
                L.px(xx, yy, tono(ramp, ilum))
    if motas:
        for _ in range(int(r_som)):
            L.px(x + rnd.randint(-int(r_som) + 1, int(r_som) - 1), cy - rnd.randint(1, max(1, int(r_som * 0.5))), TALLO[3])


def huerto_setas(sem):
    """Setas de gruta: la seta de las simas (violeta, motas palidas) y hongos de azufre pequeños al pie."""
    rnd = random.Random(sem)
    L = Lienzo(24, 24)
    L.sombra_suelo(12, 21, 10, 2.5)
    seta(L, 9, 20, 9, 6, SIMA, rnd)
    seta(L, 16, 20, 6, 4, SIMA, rnd)
    seta(L, 4, 20, 3, 2.5, AZUFRE, rnd, motas=False)
    seta(L, 20, 20, 3, 2.5, AZUFRE, rnd, motas=False)
    seta(L, 13, 21, 2, 2, AZUFRE, rnd, motas=False)
    L.contorno()
    return L


PALIDO = rampa("#4a423a", "#7a6e60", "#a89b88", "#d1c6b2", "#efe8da")


def huerto_tuberculo(sem):
    """Tuberculo palido: hojas anchas y la raiz gorda medio enterrada."""
    rnd = random.Random(sem)
    L = Lienzo(24, 22)
    L.sombra_suelo(12, 19, 10, 2.5)
    monticulo(L, 12, 17, 9, 3.5, rnd)
    # el tuberculo, asomando de la tierra
    for (cx, cy, r) in [(9, 16, 3.2), (14, 15, 3.6), (17, 17, 2.4)]:
        bola(L, cx, cy, r, PALIDO, rnd, textura=0.15)
        L.px(cx - 1, cy, PALIDO[1])   # un ojo del tuberculo
    # hojas anchas: elipses inclinadas
    for (cx, cy, rx, ry, ang) in [(8, 9, 5, 2.5, 0.5), (16, 8, 5, 2.5, -0.5), (12, 6, 4, 2.2, 0.0)]:
        for y in range(int(cy - rx), int(cy + rx) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                u = (x - cx) * math.cos(ang) + (y - cy) * math.sin(ang)
                v = -(x - cx) * math.sin(ang) + (y - cy) * math.cos(ang)
                if (u / rx) ** 2 + (v / ry) ** 2 <= 1.0:
                    ilum = 0.65 - 0.3 * (v / ry) + (0.2 if abs(v) < 0.6 else 0.0)
                    L.px(x, y, tono(HOJA_HUERTO, ilum))
    L.contorno()
    return L


def main():
    hechos = {
        "arbol_a_roble": arbol_roble(3),
        "arbol_b_sauce": arbol_sauce(5),
        "arbol_c_pino": arbol_pino(7),
        "mena_a_pared_cobre": mena_pared(COBRE, 11),
        "mena_a_pared_hierro": mena_pared(HIERRO, 12),
        "mena_b_suelo_cobre": mena_suelo(COBRE, 13),
        "mena_b_suelo_hierro": mena_suelo(HIERRO, 14),
        "mena_c_esquina_cobre": mena_esquina(COBRE, 15),
        "mena_c_esquina_hierro": mena_esquina(HIERRO, 16),
        "huerto_a_raices": huerto_raices(21),
        "huerto_b_setas": huerto_setas(22),
        "huerto_c_tuberculo": huerto_tuberculo(23),
    }
    for n, L in hechos.items():
        L.guardar(n)
    print("ideas:", len(hechos), "en", SALIDA)


if __name__ == "__main__":
    main()

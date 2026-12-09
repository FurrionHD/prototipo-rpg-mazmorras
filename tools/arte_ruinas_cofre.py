"""LAS PIEZAS DEL PUZLE DE LAS RUINAS (fase 6a, 09/12): el COFRE (cerrado y abierto), los BARROTES que salen del suelo y
cierran una entrada (de frente y de lado, en 5 pasos) y la PALANCA en su base de piedra (arriba y bajada). En los tres
estilos de tools/arte_ruinas_ideas.py y como las piezas de ambiente (tools/arte_ruinas_ambiente.py): en 3/4, luz por la
izquierda, contorno negro UNA vez y por fuera.
Salida: material/mazmorra/ruinas/puzle_ruinas.png (ignorado). Uso: python tools/arte_ruinas_cofre.py
"""
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402
import arte_ruinas_ambiente as A  # noqa: E402

MADERA = B.rampa("#1e120b", "#33200f", "#4d3016", "#6b431f", "#8a5a2b", "#a9733a")
HIERRO = A.HIERRO
# el metal de los herrajes, por estilo: A hierro, B bronce, C hierro oxidado
HERRAJE = {"A": B.rampa("#15161c", "#262833", "#3b3e4c", "#575b6c", "#7a7f92", "#a3a8ba"),
           "B": B.rampa("#2a1a08", "#4a2f0e", "#6e4714", "#94641d", "#bb8a2e", "#e0b552"),
           "C": B.rampa("#1c120d", "#2f1d12", "#4a2c17", "#6a3c1b", "#8a5226", "#a86c3a")}
CRISTAL = B.rampa("#0c2a3a", "#145070", "#1f78a0", "#3aa6cc", "#7fd4ec", "#d8f6ff")


# ------------------------------------------------------------
#  EL COFRE
# ------------------------------------------------------------
def cofre(clave, abierto):
    """Un arcon de madera con flejes y cerradura, en 3/4: la tapa curva (su cara de arriba) y el frente. Abierto: la tapa
    echada hacia atras y dentro el brillo de lo que lleva."""
    v = R.VERSIONES[clave]
    met = HERRAJE[clave]
    rnd = random.Random(301 + ord(clave))
    L = B.Lienzo(32, 32)
    x0, x1 = 3, 29
    frente_y, base_y = 17, 29          # el frente, de frente_y a base_y
    for y in range(frente_y, base_y):  # el FRENTE: tablas horizontales
        for x in range(x0, x1):
            tt = 0.55 - (x - x0) / (x1 - x0) * 0.22 + (rnd.random() - 0.5) * 0.06
            if (y - frente_y) % 4 == 3:
                tt -= 0.18             # la junta entre tablas
            if y == frente_y:
                tt += 0.15             # la arista
            L.px(x, y, B.tono(MADERA, tt))
    for fx in (x0 + 3, x1 - 4):        # los FLEJES de metal
        for y in range(frente_y, base_y):
            for x in (fx, fx + 1):
                L.px(x, y, B.tono(met, 0.7 if x == fx else 0.5))
    for x in range(x0, x1):            # el canto de abajo
        L.px(x, base_y - 1, B.tono(MADERA, 0.2))
    if not abierto:
        for y in range(6, frente_y):   # la TAPA curva: medio cilindro tumbado
            u = (y - 6) / (frente_y - 6)
            for x in range(x0, x1):
                tt = 0.85 - u * 0.35 - (x - x0) / (x1 - x0) * 0.12 + (rnd.random() - 0.5) * 0.05
                if (x - x0) % 6 == 5:
                    tt -= 0.12         # tablas de la tapa
                L.px(x, y, B.tono(MADERA, tt))
            for fx in (x0 + 3, x1 - 4):
                L.px(fx, y, B.tono(met, 0.85 - u * 0.3))
                L.px(fx + 1, y, B.tono(met, 0.65 - u * 0.3))
        for x in range(x0, x1):        # el borde de la tapa sobre el frente
            L.px(x, frente_y - 1, B.tono(met, 0.45))
        for y in range(frente_y - 2, frente_y + 4):   # la CERRADURA
            for x in range(14, 18):
                L.px(x, y, B.tono(met, 0.8 - (y - frente_y + 2) * 0.06))
        L.px(15, frente_y + 1, B.tono(met, 0.05))
        L.px(15, frente_y + 2, B.tono(met, 0.05))
    else:
        for y in range(1, 9):          # la tapa ECHADA HACIA ATRAS: se ve su cara de dentro, oscura
            for x in range(x0, x1):
                tt = 0.32 - (y - 1) * 0.015 - (x - x0) / (x1 - x0) * 0.1 + (rnd.random() - 0.5) * 0.05
                L.px(x, y, B.tono(MADERA, tt))
            for fx in (x0 + 3, x1 - 4):
                L.px(fx, y, B.tono(met, 0.5))
        for y in range(9, frente_y):   # la BOCA del arcon: el canto de las paredes y el hueco
            for x in range(x0, x1):
                canto = x in (x0, x1 - 1) or y in (9, frente_y - 1)
                if canto:
                    L.px(x, y, B.tono(MADERA, 0.7 if y == 9 else 0.45))
                else:
                    L.px(x, y, B.tono(MADERA, 0.08))
        for _ in range(9):             # lo que brilla dentro: cristales asomando
            cx, cy = rnd.randrange(x0 + 3, x1 - 3), rnd.randrange(11, frente_y - 1)
            for d in range(3):
                L.px(cx, cy - d, B.tono(CRISTAL, 0.95 - d * 0.25))
            L.px(cx + 1, cy, B.tono(CRISTAL, 0.5))
        for y in range(frente_y, frente_y + 4):   # la cerradura, abierta (la hembrilla cuelga)
            for x in range(14, 18):
                L.px(x, y, B.tono(met, 0.6))
    if v["musgo"]:
        for _ in range(8):
            L.px(rnd.randrange(x0, x1), rnd.randrange(base_y - 4, base_y), B.tono(R.MUSGO, 0.6))
    L.contorno()
    return L


# ------------------------------------------------------------
#  LOS BARROTES
# ------------------------------------------------------------
ALTO_BARROTE = 16   # (09/12, el jefe: "lo de arriba de la valla alineado con lo de arriba de la pared") = la celda: el muro
                    # de las ruinas es su remate y su cara dentro de la celda (tools/hornear_ruinas.py)


def _ranura(L, x0, x1, y):
    """La ranura del suelo por donde salen: una raja oscura con el canto de abajo claro."""
    for x in range(x0, x1):
        L.px(x, y, B.tono(HIERRO, 0.02))
        L.px(x, y + 1, B.tono(HIERRO, 0.35))


def barrotes_frente(clave, paso):
    """Una entrada de 3 celdas vista DE FRENTE (la pared va de lado a lado): los barrotes suben del suelo. paso 0..4
    (0 = solo la ranura, 4 = arriba del todo, con su travesano). Arriba del todo, la punta en la fila 0 (lo alto del
    muro); la ranura en la fila ALTO_BARROTE (el pie del muro)."""
    met = HERRAJE[clave]
    W = 3 * R.CEL
    L = B.Lienzo(W, ALTO_BARROTE + 2)
    suelo = ALTO_BARROTE
    alto = int(ALTO_BARROTE * paso / 4)
    if alto > 0:
        for bx in range(3, W - 2, 5):
            for y in range(suelo - alto, suelo):
                L.px(bx, y, B.tono(HIERRO, 0.75))
                L.px(bx + 1, y, B.tono(HIERRO, 0.45))
            L.px(bx, suelo - alto, B.tono(HIERRO, 0.95))   # la punta
        tr = suelo - alto + 3                               # el travesano viaja con ellos
        if paso >= 2:
            for x in range(1, W - 1):
                L.px(x, tr, B.tono(met, 0.8))
                L.px(x, tr + 1, B.tono(met, 0.45))
        L.contorno()
    _ranura(L, 1, W - 1, suelo)
    return L


def barrotes_lado(clave, paso, n=3):
    """Una entrada de n celdas vista DE LADO (la pared va de arriba abajo): los barrotes en fila, cada uno un poco mas
    abajo, y el travesano en diagonal. El dibujo empieza una celda por encima de la entrada (el muro de arriba): el pie
    del primero al principio de la entrada, asi que su punta llega a lo alto de ese muro; el del ultimo, en la ultima celda."""
    met = HERRAJE[clave]
    H = n * R.CEL
    L = B.Lienzo(12, ALTO_BARROTE + H + 2)
    alto = int(ALTO_BARROTE * paso / 4)
    pies = list(range(ALTO_BARROTE + 2, ALTO_BARROTE + H, 5))
    if alto > 0:
        for pie in pies:
            for y in range(pie - alto, pie):
                L.px(4, y, B.tono(HIERRO, 0.85))
                L.px(5, y, B.tono(HIERRO, 0.65))
                L.px(6, y, B.tono(HIERRO, 0.4))
            L.px(5, pie - alto, B.tono(HIERRO, 0.95))
        if paso >= 2:
            for pie in range(pies[0], pies[-1] + 1):
                for x, t in ((3, 0.9), (4, 0.8), (5, 0.65), (6, 0.5), (7, 0.4)):
                    L.px(x, pie - alto + 3, B.tono(met, t))
                    L.px(x, pie - alto + 4, B.tono(met, t - 0.25))
        L.contorno()
    for pie in pies:                                  # la ranura (del suelo: sin contorno)
        for x in (4, 5, 6):
            L.px(x, pie, B.tono(HIERRO, 0.02))
            L.px(x, pie + 1, B.tono(HIERRO, 0.35))
    return L


# ------------------------------------------------------------
#  LA PALANCA
# ------------------------------------------------------------
def palanca(clave, bajada):
    """Una palanca de hierro en un bloque de piedra (en 3/4, con su cara de arriba y la ranura por donde corre). Arriba
    = sin tirar; bajada = tirada hacia delante. El pomo del color de los herrajes de la ruina."""
    v = R.VERSIONES[clave]
    met = HERRAJE[clave]
    rnd = random.Random(401 + ord(clave))
    L = B.Lienzo(30, 42)
    x0, x1 = 3, 23
    arriba, cara, abajo = 27, 33, 41
    for y in range(arriba, abajo):                    # el BLOQUE
        for x in range(x0, x1):
            if y < cara:
                tt = 0.88 - (y - arriba) * 0.02
            else:
                tt = 0.6 - (x - x0) / (x1 - x0) * 0.2 - (0.12 if y == cara else 0.0)
            L.px(x, y, B.tono(v["piedra"], tt + (rnd.random() - 0.5) * 0.05))
    for y in range(arriba + 1, cara - 1):             # la RANURA de la cara de arriba
        for x in (12, 13):
            L.px(x, y, B.tono(v["piedra"], 0.05))
    eje = (12.5, arriba + 3.0)
    # arriba: de pie e inclinada hacia atras; bajada: tirada hacia nosotros (baja por delante del bloque, mas corta en 3/4)
    fin = (15.0, 4.0) if not bajada else (25.0, cara + 1.0)
    n = 24
    for k in range(n + 1):                            # la VARA, de 3 px
        u = k / n
        x = eje[0] + (fin[0] - eje[0]) * u
        y = eje[1] + (fin[1] - eje[1]) * u
        L.px(int(x) - 1, int(y), B.tono(HIERRO, 0.85))
        L.px(int(x), int(y), B.tono(HIERRO, 0.65))
        L.px(int(x) + 1, int(y), B.tono(HIERRO, 0.4))
    for dy in range(-3, 4):                           # el POMO
        for dx in range(-3, 4):
            d = dx * dx + dy * dy
            if d <= 9:
                L.px(int(fin[0]) + dx, int(fin[1]) + dy, B.tono(met, 0.95 - (dy + 3) * 0.07 - (dx + 3) * 0.04))
    if v["musgo"]:
        for _ in range(6):
            L.px(rnd.randrange(x0, x1), rnd.randrange(cara + 3, abajo), B.tono(R.MUSGO, 0.6))
    L.contorno()
    return L


# ------------------------------------------------------------
#  LA LAMINA
# ------------------------------------------------------------
def tira(clave):
    """Un trozo de sala: el muro arriba con una ENTRADA de 3 celdas y suelo de losas. En la entrada, los barrotes subidos;
    luego los 5 pasos de frente y de lado, el cofre cerrado y abierto y la palanca arriba y bajada."""
    v = R.VERSIONES[clave]
    rnd = random.Random(11)
    W, H = 38 * R.CEL, 6 * R.CEL
    L = B.Lienzo(W, H)
    pared = 2 * R.CEL
    R._ladrillos(L, 0, 0, W, pared, v, rnd)
    R._losas(L, 0, pared, W, H - pared, v, rnd)
    for y in range(pared):                            # la entrada: hueco en el muro (suelo)
        for x in range(1 * R.CEL, 4 * R.CEL):
            L.px(x, y, B.tono(v["piedra"], 0.22))
    fondo = Image.fromarray(L.p, "RGBA")
    A._pegar(fondo, barrotes_frente(clave, 4), 1 * R.CEL, pared + 2)
    for k in range(5):
        A._pegar(fondo, barrotes_frente(clave, k), 5 * R.CEL + k * (3 * R.CEL + 4), H - 2 * R.CEL + 2)
    for k in range(5):
        A._pegar(fondo, barrotes_lado(clave, k), 21 * R.CEL + k * 20, H - 2)
    A._pegar(fondo, cofre(clave, False), 28 * R.CEL, H - 6)
    A._pegar(fondo, cofre(clave, True), 30 * R.CEL + 8, H - 6)
    A._pegar(fondo, palanca(clave, False), 33 * R.CEL + 8, H - 4)
    A._pegar(fondo, palanca(clave, True), 35 * R.CEL + 8, H - 4)
    return fondo


def main():
    os.makedirs(R.SALIDA, exist_ok=True)
    tiras = [tira(k) for k in R.VERSIONES]
    sep = 6
    out = Image.new("RGBA", (tiras[0].width, sum(t.height for t in tiras) + sep * 2), (12, 12, 14, 255))
    y = 0
    for t in tiras:
        out.alpha_composite(t, (0, y))
        y += t.height + sep
    out = out.resize((out.width * 3, out.height * 3), Image.NEAREST)
    ruta = os.path.join(R.SALIDA, "puzle_ruinas.png")
    out.save(ruta)
    print("hecho:", ruta)


if __name__ == "__main__":
    main()

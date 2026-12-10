"""EL COFRE Y LA PALANCA DE LAS RUINAS, OTRA VEZ (10/12, playtest, el jefe: "la palanca no pega una mierda con la zona";
"el cofre no tiene el estilo de lo demas de las ruinas para nada"). Los de tools/arte_ruinas_cofre.py eran un baul de madera
naranja y un palo con pomo sobre un bloque liso: nada que ver con la PIEDRA de cada estilo con la que estan hechas la columna,
el tambor y el pedestal (tools/arte_ruinas_ambiente.py). Aqui, VERSIONES para elegir, hechas con lo mismo que esas piezas
(caja en 3/4, cilindro, la piedra del estilo, el metal de sus herrajes) y en el MISMO lienzo que las de ahora (cofre 32x32,
palanca 30x42) para que en el juego caigan igual. Luz por la izquierda, contorno negro UNA vez y por fuera.
  COFRE 1  ARCA DE PIEDRA: losa de tapa con su canto, frente con un panel tallado y el emblema de metal; abierta, la losa
           corrida hacia atras y dentro el brillo.
  COFRE 2  RELICARIO: base de piedra y tapa abombada con flejes y una cerradura grande del metal del estilo.
  PALANCA 1 EN SU PEDESTAL: el bloque del pedestal (sus dos caras y su arista), una placa de metal con la ranura y una vara
           gruesa con mango en cruz.
  PALANCA 2 EN UN TAMBOR: el tambor de columna caido (como el del ambiente) con la palanca saliendo de su tapa y un aro de
           metal.
Salida: material/mazmorra/ruinas/puzle_ruinas_v2.png (ignorado). Uso: python tools/arte_ruinas_puzle_v2.py
"""
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402
import arte_ruinas_ambiente as A  # noqa: E402
import arte_ruinas_cofre as C  # noqa: E402

MET = C.HERRAJE
CRISTAL = C.CRISTAL


def _p(v, t, rnd, ruido=0.05):
    return B.tono(v["piedra"], t + (rnd.random() - 0.5) * ruido)


def _musgo(L, v, rnd, x0, x1, y0, y1, n):
    if v["musgo"]:
        for _ in range(n):
            L.px(rnd.randrange(x0, x1), rnd.randrange(y0, y1), B.tono(R.MUSGO, 0.6))


def _rombo(L, cx, cy, r, ramp, brillo=True):
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            d = abs(dx) + abs(dy)
            if d <= r:
                t = 0.95 if (d == r and dy < 0 and dx <= 0) else (0.35 if d == r else 0.7 - (dy + dx) * 0.04)
                L.px(cx + dx, cy + dy, B.tono(ramp, t))
    if brillo:
        L.px(cx - 1, cy - 1, B.tono(ramp, 1.0))


def _dentro(L, rnd, x0, x1, y0, y1):
    """La boca abierta: hueco oscuro y los cristales asomando."""
    for y in range(y0, y1):
        for x in range(x0, x1):
            L.px(x, y, (10, 10, 14, 255))
    for _ in range(8):
        cx, cy = rnd.randrange(x0 + 2, x1 - 2), rnd.randrange(y0 + 2, y1)
        for d in range(3):
            L.px(cx, cy - d, B.tono(CRISTAL, 0.95 - d * 0.25))
        L.px(cx + 1, cy, B.tono(CRISTAL, 0.5))


# ------------------------------------------------------------
#  COFRE 1: ARCA DE PIEDRA
# ------------------------------------------------------------
def arca(clave, abierto):
    v = R.VERSIONES[clave]
    met = MET[clave]
    rnd = random.Random(501 + ord(clave))
    L = B.Lienzo(32, 32)
    x0, x1 = 4, 28
    frente, base = 18, 30
    for y in range(frente, base):                     # el cuerpo: frente oscuro con pilastras en las esquinas
        for x in range(x0, x1):
            t = 0.55 - (x - x0) / (x1 - x0) * 0.2
            if x in (x0, x0 + 1, x1 - 3, x1 - 2):
                t += 0.1                              # las pilastras, salientes
            if x in (x0 + 2, x1 - 4):
                t -= 0.12                             # su sombra
            if y >= base - 2:
                t -= 0.12                             # el zocalo
            L.px(x, y, _p(v, t, rnd))
    for y in range(frente + 2, base - 3):             # el PANEL tallado (hundido, con bisel)
        for x in range(x0 + 5, x1 - 6):
            borde_l = x == x0 + 5 or y == frente + 2
            borde_d = x == x1 - 7 or y == base - 4
            t = 0.28 if borde_l else (0.62 if borde_d else 0.4)
            L.px(x, y, _p(v, t, rnd))
    _rombo(L, (x0 + x1) // 2 - 1, (frente + base) // 2 - 1, 3, met)   # el emblema
    if not abierto:
        for y in range(10, frente):                   # la LOSA de la tapa: cara de arriba y su canto, sobresale 1 px
            for x in range(x0 - 1, x1 + 1):
                if y < frente - 3:
                    t = 0.9 - (y - 10) * 0.025 - (x - x0) / (x1 - x0) * 0.08
                    if y == 11 and x0 + 1 < x < x1 - 2 or (x in (x0 + 1, x1 - 2) and 11 <= y < frente - 4):
                        t -= 0.14                     # la moldura tallada de la cara de arriba
                else:
                    t = 0.66 - (x - x0) / (x1 - x0) * 0.18 + (0.1 if y == frente - 3 else 0.0)
                L.px(x, y, _p(v, t, rnd))
    else:
        for y in range(4, 11):                        # la losa CORRIDA hacia atras (se ve mas arriba y en escorzo)
            for x in range(x0 - 1, x1 + 1):
                t = 0.8 - (y - 4) * 0.03 if y < 9 else 0.55
                L.px(x, y, _p(v, t, rnd))
        for y in range(11, frente):                   # el canto de las paredes del arca y la boca
            for x in range(x0, x1):
                L.px(x, y, _p(v, 0.75 if y == 11 else 0.5, rnd))
        _dentro(L, rnd, x0 + 2, x1 - 2, 12, frente - 1)
    _musgo(L, v, rnd, x0, x1, base - 5, base, 10)
    L.contorno()
    return L


# ------------------------------------------------------------
#  COFRE 2: RELICARIO (base de piedra, tapa abombada con herrajes)
# ------------------------------------------------------------
def relicario(clave, abierto):
    v = R.VERSIONES[clave]
    met = MET[clave]
    rnd = random.Random(601 + ord(clave))
    L = B.Lienzo(32, 32)
    x0, x1 = 4, 28
    cint, base = 19, 30
    for y in range(cint, base):                       # la base de piedra, con su cara de arriba (el borde) y el frente
        for x in range(x0, x1):
            t = (0.82 if y < cint + 2 else 0.52 - (x - x0) / (x1 - x0) * 0.2) - (0.12 if y >= base - 2 else 0.0)
            L.px(x, y, _p(v, t, rnd))
    for y in range(cint + 3, base - 2):               # cuatro columnillas talladas en el frente
        for cx in (x0 + 3, x0 + 9, x1 - 10, x1 - 4):
            L.px(cx, y, _p(v, 0.7, rnd))
            L.px(cx + 1, y, _p(v, 0.32, rnd))
    if not abierto:
        for y in range(8, cint):                      # la TAPA abombada: piedra mas clara arriba y flejes de metal
            u = (y - 8) / (cint - 8)
            m = 0 if u > 0.35 else int((0.35 - u) * 8)   # se estrecha arriba (la curva)
            for x in range(x0 + m, x1 - m):
                t = 0.9 - u * 0.35 - (x - x0) / (x1 - x0) * 0.12
                L.px(x, y, _p(v, t, rnd))
            for fx in (x0 + 5, x1 - 7):
                if x0 + m <= fx < x1 - m:
                    L.px(fx, y, B.tono(met, 0.85 - u * 0.3))
                    L.px(fx + 1, y, B.tono(met, 0.6 - u * 0.3))
        for x in range(x0, x1):                       # el aro de metal entre la tapa y la base
            L.px(x, cint - 1, B.tono(met, 0.75 - (x - x0) / (x1 - x0) * 0.3))
        for y in range(cint - 3, cint + 5):           # la CERRADURA grande, con su ojo
            for x in range(13, 19):
                L.px(x, y, B.tono(met, 0.9 - (y - cint + 3) * 0.06 - (x - 13) * 0.03))
        L.px(15, cint + 1, B.tono(met, 0.05))
        L.px(15, cint + 2, B.tono(met, 0.05))
        L.px(16, cint + 2, B.tono(met, 0.05))
    else:
        for y in range(2, 10):                        # la tapa echada atras: su cara de dentro, oscura, con los flejes
            for x in range(x0 + 1, x1 - 1):
                L.px(x, y, _p(v, 0.3 - (y - 2) * 0.01, rnd))
            for fx in (x0 + 5, x1 - 7):
                L.px(fx, y, B.tono(met, 0.45))
        for y in range(10, cint):                     # el canto y la boca
            for x in range(x0, x1):
                L.px(x, y, _p(v, 0.72 if y == 10 else 0.48, rnd))
        _dentro(L, rnd, x0 + 2, x1 - 2, 11, cint - 1)
        for y in range(cint, cint + 5):               # la cerradura abierta, colgando
            for x in range(14, 18):
                L.px(x, y, B.tono(met, 0.6))
    _musgo(L, v, rnd, x0, x1, base - 4, base, 8)
    L.contorno()
    return L


# ------------------------------------------------------------
#  LA PALANCA: la vara con su mango en cruz (comun a las dos)
# ------------------------------------------------------------
def _vara(L, met, eje, fin):
    n = 28
    for k in range(n + 1):
        u = k / n
        x = eje[0] + (fin[0] - eje[0]) * u
        y = eje[1] + (fin[1] - eje[1]) * u
        for dx, t in ((-1, 0.8), (0, 0.6), (1, 0.35)):
            L.px(int(x) + dx, int(y), B.tono(met, t))
    fx, fy = int(fin[0]), int(fin[1])
    for dx in range(-4, 5):                           # el MANGO en cruz
        for dy in (-1, 0):
            L.px(fx + dx, fy + dy, B.tono(met, (0.95 if dy < 0 else 0.6) - abs(dx) * 0.04))


def palanca_pedestal(clave, bajada):
    v = R.VERSIONES[clave]
    met = MET[clave]
    rnd = random.Random(701 + ord(clave))
    L = B.Lienzo(30, 42)
    x0, x1 = 3, 25
    arriba, cara, abajo = 26, 33, 41
    for y in range(arriba, abajo):                    # el bloque, como el pedestal: cara de arriba, arista y frente
        for x in range(x0, x1):
            if y < cara:
                t = 0.88 - (y - arriba) / 7 * 0.1
            else:
                t = 0.6 - (x - x0) / (x1 - x0) * 0.2 - (0.12 if y == cara else 0.0) - (0.1 if y > abajo - 3 else 0.0)
            L.px(x, y, _p(v, t, rnd))
    for y in range(cara + 2, abajo - 3):              # una runa tallada en el frente
        L.px(13, y, _p(v, 0.3, rnd))
    for x in range(10, 17):
        L.px(x, cara + 4, _p(v, 0.3, rnd))
    for y in range(arriba + 1, cara - 1):             # la PLACA de metal con su ranura
        for x in range(10, 18):
            L.px(x, y, B.tono(met, 0.75 - (x - 10) * 0.04))
    for y in range(arriba + 2, cara - 2):
        L.px(13, y, B.tono(met, 0.05))
        L.px(14, y, B.tono(met, 0.05))
    eje = (13.5, arriba + 3.0)
    _vara(L, met, eje, (17.0, 5.0) if not bajada else (17.0, cara + 5.0))
    _musgo(L, v, rnd, x0, x1, cara + 3, abajo, 8)
    L.contorno()
    return L


def palanca_tambor(clave, bajada):
    v = R.VERSIONES[clave]
    met = MET[clave]
    rnd = random.Random(801 + ord(clave))
    L = B.Lienzo(30, 42)
    cx, r = 14.0, 10.0
    top, bot = 30, 40
    A._cilindro(L, cx, top, bot, r, v["piedra"], rnd, 0.75, tambores=0, acanalado=True)
    A._tapa(L, cx, top, r, v["piedra"], 0.9, rnd)
    for k in range(-7, 8):                            # el aro de metal en la tapa
        L.px(int(cx) + k, top - 2, B.tono(met, 0.8 - abs(k) * 0.03))
        L.px(int(cx) + k, top + 2, B.tono(met, 0.45))
    for k in (-8, 8):
        for dy in range(-1, 2):
            L.px(int(cx) + k, top + dy, B.tono(met, 0.6))
    eje = (cx, top - 0.5)
    _vara(L, met, eje, (cx + 4.0, 5.0) if not bajada else (cx + 3.0, top + 8.0))
    _musgo(L, v, rnd, int(cx - r), int(cx + r), top + 4, bot, 10)
    L.contorno()
    return L


# ------------------------------------------------------------
#  LA LAMINA: por estilo, un trozo de sala con los de AHORA (para comparar) y las versiones nuevas
# ------------------------------------------------------------
def tira(clave):
    v = R.VERSIONES[clave]
    rnd = random.Random(21)
    W, H = 30 * R.CEL, 5 * R.CEL
    L = B.Lienzo(W, H)
    pared = 2 * R.CEL
    R._ladrillos(L, 0, 0, W, pared, v, rnd)
    R._losas(L, 0, pared, W, H - pared, v, rnd)
    fondo = Image.fromarray(L.p, "RGBA")
    y = H - 6
    x = 8
    piezas = [C.cofre(clave, False), C.cofre(clave, True), None,
              arca(clave, False), arca(clave, True), None,
              relicario(clave, False), relicario(clave, True), None,
              C.palanca(clave, False), None,
              palanca_pedestal(clave, False), palanca_pedestal(clave, True), None,
              palanca_tambor(clave, False), palanca_tambor(clave, True)]
    for p in piezas:
        if p is None:
            x += 14
            continue
        A._pegar(fondo, p, x, y + (2 if p.p.shape[0] == 42 else 0))
        x += p.p.shape[1] + 4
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
    out = out.resize((out.width * 4, out.height * 4), Image.NEAREST)
    ruta = os.path.join(R.SALIDA, "puzle_ruinas_v2.png")
    out.save(ruta)
    print("hecho:", ruta)


if __name__ == "__main__":
    main()

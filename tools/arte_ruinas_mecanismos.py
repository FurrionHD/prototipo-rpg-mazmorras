"""LOS MECANISMOS DE PARED DE LAS RUINAS (10/12, el jefe: "una cosa colocada en la pared, no tan grande, una palanquita y no
un palancon; o una antorcha de la que tiras, una espada clavada en la pared o un libro en una estanteria, las tipicas"). Van
en la CARA del muro (una celda de alto, como los barrotes de frente): pequeños, cada uno NORMAL y TIRADO, en los tres estilos
de tools/arte_ruinas_ideas.py, y la NOTA del acertijo (un pergamino en el suelo). Luz por la izquierda, contorno negro UNA vez
y por fuera. Memoria ruinas-puzle-mecanismos-pared.
  ANTORCHA   soporte de metal y la antorcha encendida; tirada: se inclina hacia abajo (la llama sigue)
  ESPADA     clavada en el muro, la empuñadura asomando; tirada: sale un palmo y baja
  LIBRO      un estante pequeño con lomos; tirado: uno se inclina hacia fuera
  PALANQUITA una placa con una palanca corta arriba; tirada: abajo
  NOTA       un pergamino enrollado en el suelo, con su lazo
Salida: material/mazmorra/ruinas/mecanismos_ruinas.png (ignorado). Uso: python tools/arte_ruinas_mecanismos.py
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
import arte_ruinas_engaste as E  # noqa: E402

MET = C.HERRAJE
MADERA = C.MADERA
ACERO = B.rampa("#1a1c22", "#2e313a", "#4a4e5a", "#6d7280", "#9aa0ae", "#d0d5df")
LLAMA = B.rampa("#5a1606", "#a3300a", "#e0600f", "#f59a1f", "#ffd25a", "#fff4c0")
PAPEL = B.rampa("#4a3a24", "#6e5a3a", "#958058", "#bba67c", "#ddcda3", "#f2e8c8")
LOMOS = [B.rampa("#2a0c0c", "#4a1414", "#6e2020", "#94302c"), B.rampa("#0c1a2a", "#14304a", "#204a6e", "#2c6494"),
         B.rampa("#14240c", "#1f3a14", "#2e5420", "#40702c"), B.rampa("#2a200c", "#4a3814", "#6e5420", "#94722c"),
         B.rampa("#221022", "#3a1a3a", "#552855", "#723a72")]
W, H = 18, 22      # el lienzo de cada mecanismo: el pie (y = H - 1) cae al pie del muro


def _linea(L, a, b, ramp, grueso=((0, 0.7),)):
    n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) * 2 + 1
    for k in range(n + 1):
        u = k / n
        x = a[0] + (b[0] - a[0]) * u
        y = a[1] + (b[1] - a[1]) * u
        for dx, t in grueso:
            L.px(int(round(x)) + dx, int(round(y)), B.tono(ramp, t))


def antorcha(clave, tirada):
    met = MET[clave]
    L = B.Lienzo(W, H)
    for y in range(12, 18):                           # la placa del soporte, en el muro
        for x in range(7, 11):
            L.px(x, y, B.tono(met, 0.7 - (x - 7) * 0.1))
    base = (9, 13)
    punta = (9, 4) if not tirada else (15, 9)         # la antorcha: de pie, o inclinada hacia fuera y abajo
    _linea(L, base, punta, MADERA, ((-1, 0.7), (0, 0.45)))
    for k in range(-1, 2):                            # el aro del soporte
        L.px(base[0] + k, base[1] - 2, B.tono(met, 0.85))
    fx, fy = punta
    for dy in range(-4, 1):                           # la LLAMA: hacia arriba siempre
        w = 1 if dy < -2 else 2
        for dx in range(-w, w + 1):
            t = 0.95 - abs(dx) * 0.25 - (dy + 4) * 0.08 if dy > -4 else 0.6
            L.px(fx + dx, fy + dy - 1, B.tono(LLAMA, t))
    L.contorno()
    return L


def espada(clave, tirada):
    L = B.Lienzo(W, H)
    sale = 0 if not tirada else 3
    for y in range(13, 16):                           # la grieta donde entra la hoja
        L.px(5, y, B.tono(R.VERSIONES[clave]["piedra"], 0.08))
    hoja_a = (5, 14)
    hoja_b = (9 + sale, 10 - sale)                    # lo que asoma de la hoja, en diagonal hacia fuera y arriba
    _linea(L, hoja_a, hoja_b, ACERO, ((0, 0.9), (1, 0.55)))
    gx, gy = hoja_b
    for k in range(-2, 3):                            # la GUARDA, de traves a la hoja
        L.px(gx + k, gy + k, B.tono(MET[clave], 0.9 - abs(k) * 0.08))
        L.px(gx + k + 1, gy + k, B.tono(MET[clave], 0.55))
    _linea(L, (gx + 1, gy - 1), (gx + 3, gy - 3), MADERA, ((0, 0.65), (1, 0.4)))   # la empuñadura, siguiendo la hoja
    for dx, dy in ((4, -4), (5, -4), (4, -5), (5, -5)):   # el pomo
        L.px(gx + dx, gy + dy, B.tono(MET[clave], 0.95 if (dx, dy) == (4, -5) else 0.65))
    L.contorno()
    return L


def libro(clave, tirado):
    rnd = random.Random(31 + ord(clave))
    L = B.Lienzo(W, H)
    x0, x1 = 2, 16
    for x in range(x0, x1):                           # la tabla del estante y sus escuadras
        L.px(x, 17, B.tono(MADERA, 0.75))
        L.px(x, 18, B.tono(MADERA, 0.45))
    for x in (x0 + 1, x1 - 2):
        L.px(x, 19, B.tono(MET[clave], 0.6))
    x = x0
    k = 0
    while x < x1 - 1:
        w = 2 if rnd.random() < 0.7 else 1
        alto = rnd.randrange(7, 10)
        ramp = LOMOS[k % len(LOMOS)]
        elegido = k == 3                              # el libro que se tira
        incl = 4 if (elegido and tirado) else 0
        for dy in range(alto):
            yy = 16 - dy
            dx = int(incl * dy / alto)
            for ww in range(w):
                L.px(x + ww + dx, yy, B.tono(ramp, 0.85 - ww * 0.3))
        if elegido:                                   # su banda de oro: el que es "distinto" si te fijas
            L.px(x + int(incl * 0.5), 16 - alto // 2, B.tono(MET["B"], 0.9))
        x += w + (1 if rnd.random() < 0.15 else 0)
        k += 1
    L.contorno()
    return L


def palanquita(clave, tirada):
    v = R.VERSIONES[clave]
    met = MET[clave]
    L = B.Lienzo(W, H)
    for y in range(9, 19):                            # la placa de piedra con su marco de metal
        for x in range(5, 13):
            borde = x in (5, 12) or y in (9, 18)
            if borde:
                L.px(x, y, B.tono(met, 0.8 if (x == 5 or y == 9) else 0.4))
            else:
                L.px(x, y, B.tono(v["piedra"], 0.62 - (x - 5) * 0.04))
    for y in range(11, 17):                           # la ranura
        L.px(9, y, (8, 8, 10, 255))
    eje = (9, 11) if not tirada else (9, 16)
    fin = (12, 3) if not tirada else (12, 21)
    _linea(L, eje, fin, met, ((0, 0.85), (1, 0.5)))
    for dx in range(-1, 2):                           # el pomo, redondo y grande
        for dy in range(-1, 2):
            if abs(dx) + abs(dy) < 2:
                L.px(fin[0] + dx, fin[1] + dy, B.tono(met, 1.0 - (dy + 1) * 0.15 - (dx + 1) * 0.08))
    L.contorno()
    return L


def nota():
    L = B.Lienzo(16, 10)
    for x in range(2, 14):                            # el rollo, tumbado en el suelo
        for y in range(3, 7):
            L.px(x, y, B.tono(PAPEL, 0.85 - (y - 3) * 0.12 - (0.1 if x in (2, 13) else 0.0)))
    for y in range(2, 8):                             # los dos extremos enrollados
        L.px(2, y, B.tono(PAPEL, 0.55))
        L.px(13, y, B.tono(PAPEL, 0.55))
    for y in range(3, 7):                             # el lazo rojo
        L.px(8, y, B.tono(LOMOS[0], 0.8))
    L.px(9, 7, B.tono(LOMOS[0], 0.6))
    L.px(7, 7, B.tono(LOMOS[0], 0.6))
    L.contorno()
    return L


def tira(clave):
    v = R.VERSIONES[clave]
    rnd = random.Random(41)
    Wt, Ht = 20 * R.CEL, 4 * R.CEL
    L = B.Lienzo(Wt, Ht)
    pared = 2 * R.CEL
    R._ladrillos(L, 0, 0, Wt, pared, v, rnd)
    R._losas(L, 0, pared, Wt, Ht - pared, v, rnd)
    fondo = Image.fromarray(L.p, "RGBA")
    x = 10
    y0 = pared + 1 - H                                # la esquina de arriba de cada pieza
    for f in (antorcha, espada, libro, palanquita):
        for t in (False, True):
            pieza = f(clave, t)
            if f is antorcha:                         # engastar: lo que hace que sea PARTE del muro, no una pegatina
                E.anclaje(fondo, x + 7, y0 + 12, x + 10, y0 + 17)
                fx, fy = (9, 4) if not t else (15, 9)
                E.hollin_y_luz(fondo, x + fx, y0 + fy - 3, radio=13)
            elif f is espada:
                E.grieta(fondo, x + 5, y0 + 14, random.Random(7 + x))
            elif f is libro:
                E.nicho(fondo, x, y0 + 4, x + 18, y0 + 20)
            else:
                E.nicho(fondo, x + 3, y0 + 7, x + 15, y0 + 20)
            E.sombra(fondo, pieza, x, pared + 1)
            A._pegar(fondo, pieza, x, pared + 1)
            x += W + 6
        x += 12
    px = 10                                           # las PLACAS DE PRESION del suelo: sueltas y pisadas, con su glifo
    for g in E.GLIFOS:
        for t in (False, True):
            A._pegar(fondo, E.placa_presion(clave, t, g, R.VERSIONES), px, pared + 26)
            px += 22
        px += 10
    A._pegar(fondo, nota(), x, pared + 22)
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
    out = out.resize((out.width * 5, out.height * 5), Image.NEAREST)
    ruta = os.path.join(R.SALIDA, "mecanismos_ruinas.png")
    out.save(ruta)
    print("hecho:", ruta)


if __name__ == "__main__":
    main()

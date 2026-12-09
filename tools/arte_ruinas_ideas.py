# IDEAS DE LAS RUINAS (09/12, fase 0 de las ZONAS SECRETAS; memoria ideas-mazmorra-tras-optimizacion). El jefe: "una
# extension grande de mapa que sea como unas ruinas con paredes regulares tipo ladrillo"; dentro "salas cuadradas como
# antes"; cerrada "una pared cualquiera"; al abrirse "la pared se abre desde el centro hacia los lados".
# Tres versiones, cada una con su sala (14x10 celdas), el PASILLO INICIAL (el que deja el tapon al abrirse), columnas
# (entera y rota) y escombros:
#   A  ladrillo pequeño gris azulado, losas cuadradas pequeñas, limpio
#   B  sillares grandes de arenisca, losas grandes al tresbolillo
#   C  ladrillo viejo y oscuro con musgo, huecos de ladrillos caidos y losas rotas
# Y la TIRA DEL TAPON: la pared de la cueva que se raja por el medio y se abre hacia los lados (8 fotogramas).
# A pixel gordo: 1 celda = 16 px de arte (en el juego, 1 px de arte = 2 de mundo). Salen en material/mazmorra/ruinas/.
#   py -3.14 tools/arte_ruinas_ideas.py
#   godot --path . res://tools/lamina_ruinas.tscn -- A|B|C
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402

SALIDA = os.path.join(B.RAIZ, "material", "mazmorra", "ruinas")
CEL = 16
CONTORNO = B.CONTORNO
MUSGO = B.rampa("#14241a", "#1d3523", "#2a4a2e", "#3c6339", "#557f49")

# Por version: piedra, losa, ladrillo (alto, ancho), losa (lado, al tresbolillo), y lo viejo que esta.
VERSIONES = {
    "A": {"piedra": B.rampa("#24232d", "#383745", "#4d4b5c", "#646174", "#7e7a8f", "#9d98ad"),
          "losa": B.rampa("#1e1d25", "#2c2b35", "#3b3a46", "#4b4a58", "#5d5b6b"),
          "ladrillo": (5, 10), "losa_lado": 8, "tresbolillo": False, "viejo": 0.05, "musgo": 0.0},
    "B": {"piedra": B.rampa("#2c221c", "#45362a", "#614c39", "#7f644b", "#9d7f60", "#bd9f7d"),
          "losa": B.rampa("#221a15", "#33271f", "#45362a", "#584536", "#6c5644"),
          "ladrillo": (7, 14), "losa_lado": 16, "tresbolillo": True, "viejo": 0.10, "musgo": 0.0},
    "C": {"piedra": B.rampa("#1a1d1e", "#2a2f30", "#3c4344", "#50595a", "#66706f", "#7f8a87"),
          "losa": B.rampa("#151819", "#202425", "#2c3132", "#393f40", "#474e4e"),
          "ladrillo": (5, 10), "losa_lado": 10, "tresbolillo": True, "viejo": 0.35, "musgo": 0.5},
}

# EL PLANO (celdas): '#' muro, '.' suelo, ' ' fuera (la roca de la cueva). El pasillo entra por la izquierda (donde estaba
# el tapon) y llega a la puerta de la sala.
PLANO = [
    "      ##############",
    "      #............#",
    "      #............#",
    "#######............#",
    "...................#",
    "...................#",
    "...................#",
    "#######............#",
    "      #............#",
    "      ##############",
]
PLANO_SALA = PLANO
# (09/12, el jefe: "que mientras se abre se vea mezclado con ladrillo") EL MARCO DE LADRILLO que deja ver el tapon al
# retirarse la roca: el pasillo con sus dos muros, una celda mas ancho por cada lado que el hueco del tapon.
MARCO_NORTE = ["#...#"] * 6          # tapon en la pared de arriba: el pasillo sube
MARCO_ESTE = ["###", "...", "...", "...", "###"]   # tapon en la pared de la derecha: el pasillo va hacia las ruinas
FACE = 20   # alto (px de arte) de la cara de un muro que mira al sur


def _celda(x, y):
    if 0 <= y < len(PLANO) and 0 <= x < len(PLANO[0]):
        return PLANO[y][x]
    return " "


def _ladrillos(L, x0, y0, w, h, v, rnd, cara=True):
    """Un paño de ladrillos (la cara de un muro): hiladas alternas, junta oscura, luz arriba y sombra abajo."""
    bh, bw = v["ladrillo"]
    ramp = v["piedra"]
    fila = 0
    y = y0
    while y < y0 + h:
        off = (bw // 2) * (fila % 2) - rnd.randrange(0, 2)
        x = x0 - off
        while x < x0 + w:
            hueco = rnd.random() < v["viejo"] * 0.25
            base = 0.35 + rnd.random() * 0.3 - (0.12 if cara else 0.0)
            for yy in range(y, min(y + bh, y0 + h)):
                for xx in range(max(x, x0), min(x + bw, x0 + w)):
                    if yy == y + bh - 1 or xx == x + bw - 1:
                        L.px(xx, yy, ramp[0])                       # la junta
                    elif hueco:
                        L.px(xx, yy, CONTORNO if yy > y + 1 else ramp[0])   # ladrillo caido: el hueco negro
                    else:
                        t = base + (0.18 if yy == y else 0.0) + (0.1 if xx == x else 0.0) - (0.12 if yy == y + bh - 2 else 0.0)
                        t += (rnd.random() - 0.5) * 0.12
                        L.px(xx, yy, B.tono(ramp, t))
            if not hueco and rnd.random() < v["viejo"]:            # una grieta en el ladrillo
                gx = rnd.randrange(max(x, x0), max(x + 1, min(x + bw - 1, x0 + w)))
                for k in range(bh - 1):
                    L.px(gx + (k % 2) * rnd.choice((0, 1)), y + k, ramp[0])
            x += bw
        y += bh
        fila += 1


def _losas(L, x0, y0, w, h, v, rnd):
    """El suelo de losas: cada una de su tono, junta oscura, alguna rota y, en la vieja, musgo en las juntas."""
    lado = v["losa_lado"]
    ramp = v["losa"]
    fila = 0
    for y in range(y0, y0 + h, lado):
        off = (lado // 2) * (fila % 2) if v["tresbolillo"] else 0
        for x in range(x0 - off, x0 + w, lado):
            base = 0.4 + rnd.random() * 0.35
            rota = rnd.random() < v["viejo"]
            for yy in range(y, min(y + lado, y0 + h)):
                for xx in range(max(x, x0), min(x + lado, x0 + w)):
                    junta = yy == y or xx == x
                    if junta:
                        verde = v["musgo"] > 0 and rnd.random() < v["musgo"] * 0.6
                        L.px(xx, yy, B.tono(MUSGO, 0.3 + rnd.random() * 0.3) if verde else ramp[0])
                    else:
                        t = base + (0.12 if yy == y + 1 or xx == x + 1 else 0.0) + (rnd.random() - 0.5) * 0.1
                        L.px(xx, yy, B.tono(ramp, t))
            if rota:   # una raja de lado a lado
                gy = y + rnd.randrange(2, max(3, lado - 2))
                for xx in range(max(x, x0) + 1, min(x + lado, x0 + w)):
                    gy += rnd.choice((-1, 0, 0, 1))
                    gy = max(y + 1, min(y + lado - 1, gy))
                    L.px(xx, gy, ramp[0])
        fila += 1


def _remate(L, cx, cy, v, rnd):
    """La parte de arriba de un muro (vista desde arriba): oscura, de piedras planas de varios tamaños (no una rejilla)."""
    ramp = v["piedra"]
    r2 = random.Random(cx * 131 + cy * 71)
    cortes_x = sorted({0, CEL} | {r2.randrange(4, CEL - 4)})
    for yy in range(cy * CEL, cy * CEL + CEL):
        fila = (yy - cy * CEL) // 6
        dx = (fila * 5 + cx * 3) % CEL
        for xx in range(cx * CEL, cx * CEL + CEL):
            lx = (xx - cx * CEL + dx) % CEL
            junta = (yy - cy * CEL) % 6 == 0 or lx in cortes_x
            t = 0.22 + ((lx // 5 + fila) % 3) * 0.05 + (rnd.random() - 0.5) * 0.08
            L.px(xx, yy, ramp[0] if junta else B.tono(ramp, t))
            if v["musgo"] and rnd.random() < v["musgo"] * 0.12:
                L.px(xx, yy, B.tono(MUSGO, 0.4 + rnd.random() * 0.4))


def pieza(clave, plano):
    """Lo mismo que la sala de las ruinas, con otro plano (el marco de un tapon)."""
    global PLANO
    PLANO = plano
    try:
        return ruina(clave)
    finally:
        PLANO = PLANO_SALA


def ruina(clave):
    v = VERSIONES[clave]
    rnd = random.Random(77 + ord(clave))
    W, H = len(PLANO[0]) * CEL, len(PLANO) * CEL
    L = B.Lienzo(W, H)
    for cy in range(len(PLANO)):
        for cx in range(len(PLANO[0])):
            if _celda(cx, cy) == ".":
                _losas(L, cx * CEL, cy * CEL, CEL, CEL, v, rnd)
    # las losas por celda dejan una rejilla fija: se repintan de una vez por zonas (sala y pasillo) para que corran
    if PLANO is PLANO_SALA:
        _losas(L, 7 * CEL, 1 * CEL, 12 * CEL, 8 * CEL, v, rnd)
        _losas(L, 0, 4 * CEL, 7 * CEL, 3 * CEL, v, rnd)
    for cy in range(len(PLANO)):
        for cx in range(len(PLANO[0])):
            if _celda(cx, cy) == "#":
                _remate(L, cx, cy, v, rnd)
    # LAS CARAS: un muro con suelo al sur enseña su cara de ladrillo, encima de la primera fila de suelo
    for cy in range(len(PLANO)):
        for cx in range(len(PLANO[0])):
            if _celda(cx, cy) == "#" and _celda(cx, cy + 1) == ".":
                _ladrillos(L, cx * CEL, (cy + 1) * CEL, CEL, FACE, v, rnd)
                for xx in range(cx * CEL, cx * CEL + CEL):           # la sombra que echa en el suelo
                    for k in range(3):
                        y = (cy + 1) * CEL + FACE + k
                        c = L.p[y, xx]
                        L.px(xx, y, tuple(int(c[i] * (0.55 + 0.15 * k)) for i in range(3)) + (255,))
    # el canto oscuro donde el remate toca el suelo por los lados (la luz viene de arriba a la izquierda)
    for cy in range(len(PLANO)):
        for cx in range(len(PLANO[0])):
            if _celda(cx, cy) != "#":
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, -1)):
                if _celda(cx + dx, cy + dy) == ".":
                    for k in range(CEL):
                        x = cx * CEL + (CEL - 1 if dx == 1 else 0 if dx == -1 else k)
                        y = cy * CEL + (0 if dy == -1 else k)
                        L.px(x, y, CONTORNO)
    # musgo al pie de los muros y bajo las caras en la vieja
    if v["musgo"]:
        for _ in range(int(160 * v["musgo"])):
            cx, cy = rnd.randrange(len(PLANO[0])), rnd.randrange(len(PLANO))
            if _celda(cx, cy) == "." and (_celda(cx, cy - 1) == "#" or _celda(cx - 1, cy) == "#" or _celda(cx + 1, cy) == "#"):
                B.bola(L, cx * CEL + rnd.randrange(CEL), cy * CEL + rnd.randrange(4, CEL), 1.5 + rnd.random() * 2, MUSGO, rnd, 0.4)
    L.p[:, :, 3] = np.where(L.p[:, :, 3] > 0, 255, 0)
    return L


def columna(clave, rota):
    v = VERSIONES[clave]
    rnd = random.Random(5 + ord(clave) + (100 if rota else 0))
    ramp = v["piedra"]
    w, h = 20, 56
    L = B.Lienzo(w, h)
    alto = 26 if rota else 46
    cx = w / 2
    for y in range(h - alto, h):
        rel = (y - (h - alto)) / alto
        r = 5.0
        if y > h - 7:
            r = 8.0                       # la basa
        elif not rota and y < h - alto + 6:
            r = 7.5                       # el capitel
        if rota and y < h - alto + 4:     # la rotura: dentada
            r = 5.0 - abs(math.sin(y * 3.1)) * 2
        for x in range(int(cx - r), int(cx + r) + 1):
            u = (x + 0.5 - cx) / r
            t = 0.75 - 0.55 * (u + 1) / 2 + (rnd.random() - 0.5) * 0.08   # cilindro: luz a la izquierda
            if (y - (h - alto)) % 9 == 0 and 7 < y - (h - alto) < alto - 7:
                t -= 0.25                 # los tambores
            L.px(x, y, B.tono(ramp, t))
        if v["musgo"] and rel > 0.7 and rnd.random() < v["musgo"]:
            L.px(cx - r + rnd.randrange(int(2 * r)), y, B.tono(MUSGO, 0.6))
    if rota:
        for y in range(h - alto, h - alto + 3):  # la cara rota de arriba, mas clara
            for x in range(int(cx - 4), int(cx + 4)):
                if rnd.random() < 0.7:
                    L.px(x, y, B.tono(ramp, 0.8))
    L.contorno()
    return L


def escombros(clave):
    v = VERSIONES[clave]
    rnd = random.Random(9 + ord(clave))
    L = B.Lienzo(40, 22)
    bh, bw = v["ladrillo"]
    for _ in range(9):   # trozos de ladrillo amontonados, de mas grandes abajo a mas pequeños arriba
        x = rnd.randrange(4, 30)
        y = rnd.randrange(8, 18)
        ww, hh = max(3, bw - rnd.randrange(0, 4)), max(2, bh - rnd.randrange(0, 2))
        for yy in range(y, y + hh):
            for xx in range(x, x + ww):
                t = 0.45 + (0.2 if yy == y else 0.0) - (0.15 if yy == y + hh - 1 else 0.0) + (rnd.random() - 0.5) * 0.1
                L.px(xx, yy, B.tono(v["piedra"], t))
    for _ in range(14):  # gravilla
        L.px(rnd.randrange(2, 38), rnd.randrange(16, 21), B.tono(v["piedra"], 0.3 + rnd.random() * 0.4))
    L.contorno()
    return L


def tapon():
    """8 fotogramas: la pared de la cueva entera, la raja en el medio, y las dos mitades abriendose a los lados; detras
    asoma el pasillo de ladrillo (version A) a oscuras. Polvo y piedrecitas en la raja."""
    W, H = 96, 64
    v = VERSIONES["A"]
    ramp = B.ROCA
    abre = [0, 0, 2, 6, 12, 20, 30, 40]
    tira = Image.new("RGBA", ((W + 6) * len(abre), H), (0, 0, 0, 0))   # 6 px entre fotogramas
    for f, s in enumerate(abre):
        rnd = random.Random(31)
        L = B.Lienzo(W, H)
        fondo = random.Random(3)
        _losas(L, 0, 0, W, H, v, fondo)                 # detras: el pasillo, a oscuras
        L.p[:, :, :3] = (L.p[:, :, :3] * 0.45).astype(np.uint8)
        borde = [int(2 * math.sin(y * 0.9) + rnd.choice((-1, 0, 1))) for y in range(H)]   # la raja, dentada
        for y in range(H):
            mid = W // 2 + borde[y]
            for x in range(W):
                izq = x < mid - s
                der = x >= mid + s
                if not (izq or der):
                    continue
                # cada mitad es la roca de la cueva (grumos), con su canto oscuro en la raja
                ox = x + s if izq else x - s
                n = math.sin(ox * 0.37 + y * 0.21) + math.sin(ox * 0.11 - y * 0.43) + random.Random(ox * 997 + y).random() * 0.8
                t = 0.45 + n * 0.12 - y / H * 0.2
                canto = (izq and x >= mid - s - 1) or (der and x <= mid + s)
                L.px(x, y, CONTORNO if canto and s > 0 else B.tono(ramp, t))
            if f == 1 and y % 2 == 0:
                L.px(mid, y, CONTORNO)                    # solo la raja
        if 1 <= f <= 6:                                   # polvo y piedrecitas cayendo por la raja
            for _ in range(10 + f * 3):
                x = W // 2 + rnd.randrange(-s - 3, s + 4)
                y = rnd.randrange(0, H)
                L.px(x, y, (150, 140, 160, 160) if rnd.random() < 0.6 else B.tono(ramp, 0.7))
        tira.paste(Image.fromarray(L.p, "RGBA"), (f * (W + 6), 0))
    return tira


def main():
    os.makedirs(SALIDA, exist_ok=True)
    for k in VERSIONES:
        Image.fromarray(ruina(k).p, "RGBA").save(os.path.join(SALIDA, "ruina_%s.png" % k))
        for rota in (False, True):
            Image.fromarray(columna(k, rota).p, "RGBA").save(
                os.path.join(SALIDA, "columna_%s_%s.png" % (k, "rota" if rota else "entera")))
        Image.fromarray(escombros(k).p, "RGBA").save(os.path.join(SALIDA, "escombros_%s.png" % k))
        for nombre, plano in (("norte", MARCO_NORTE), ("este", MARCO_ESTE)):
            Image.fromarray(pieza(k, plano).p, "RGBA").save(os.path.join(SALIDA, "marco_%s_%s.png" % (nombre, k)))
    t = tapon()
    t.save(os.path.join(SALIDA, "tapon_tira.png"))
    t.resize((t.width * 3, t.height * 3), Image.NEAREST).save(os.path.join(SALIDA, "tapon_tira_x3.png"))
    print("hecho en", SALIDA)


if __name__ == "__main__":
    main()

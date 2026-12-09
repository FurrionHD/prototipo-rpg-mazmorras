# LO QUE ATA EL AMBIENTE DE LAS RUINAS AL SITIO (09/12, fase 3b; el jefe: "parecen pegados encima y ya"; eligio "el suelo
# reacciona", "muro roto con sus ladrillos" y "puestos con sentido"). Piezas que van DEBAJO de los objetos o en el muro,
# en los tres estilos (tools/arte_ruinas_ideas.py):
#   grietas   (suelo, bajo cada objeto grande): losas rajadas desde la base, algun trozo de losa levantado, arenilla y
#             polvo; en el estilo C, musgo. Ancho de casi tres celdas: la base asienta en el suelo.
#   hueco     (en la cara de ladrillo del muro): faltan ladrillos, se ve lo oscuro de detras con los cantos rotos.
# Las hornea tools/hornear_ruinas_ambiente.py (importa de aqui).
import math
import random

import arte_recolectables_ideas as B
import arte_ruinas_ambiente as A
import arte_ruinas_ideas as R


def grietas(clave, semilla=0, musgo=False):
    v = R.VERSIONES[clave]
    rnd = random.Random(201 + ord(clave) * 7 + semilla)
    W, H = 44, 24
    L = B.Lienzo(W, H)
    cx, cy = W / 2, H / 2
    oscuro = B.tono(v["losa"], 0.02)
    claro = B.tono(v["losa"], 0.9)
    # las grietas: rayas quebradas que salen de la base (aplastadas: el suelo va en 3/4)
    for k in range(5):
        ang = k / 5 * math.tau + rnd.uniform(-0.4, 0.4)
        x, y = cx + math.cos(ang) * 4, cy + math.sin(ang) * 2
        largo = rnd.randint(7, 13)
        for _ in range(largo):
            ang += rnd.uniform(-0.6, 0.6)
            x += math.cos(ang) * 1.4
            y += math.sin(ang) * 0.7
            xi, yi = int(x), int(y)
            if 0 <= xi < W and 0 <= yi < H - 1:
                L.px(xi, yi, oscuro)
                if L.p[yi + 1, xi, 3] == 0:
                    L.px(xi, yi + 1, claro)              # el filo de luz de la grieta
    # trozos de losa levantados: con su cara de arriba
    for _ in range(rnd.randint(1, 2)):
        x = int(cx + rnd.choice((-1, 1)) * rnd.uniform(8, 15))
        y = int(cy + rnd.uniform(-2, 4))
        w = rnd.randint(5, 7)
        A._caja(L, x, y, w, 2, 2, v["losa"], rnd)
        for xx in range(x, x + w):                   # su sombra en el suelo, debajo
            L.px(xx, y + 4, oscuro)
    # arenilla y polvo alrededor de la base
    for _ in range(40):
        r = abs(rnd.gauss(0, 6))
        a = rnd.uniform(0, math.tau)
        x, y = int(cx + math.cos(a) * r * 1.6), int(cy + math.sin(a) * r * 0.7)
        if 0 <= x < W and 0 <= y < H and L.p[y, x, 3] == 0:
            L.px(x, y, B.tono(v["piedra"], 0.45 + rnd.random() * 0.35))
    if v["musgo"] or musgo:
        # (09/12, el jefe: el musgo del suelo hace la colocacion "mucho mas suave") con musgo, una alfombra que rodea la
        # base y se deshilacha hacia fuera
        for _ in range(int(30 * max(v["musgo"], 3.0 if musgo else 0.0))):
            r = abs(rnd.gauss(0, 6.5 if musgo else 5))
            a = rnd.uniform(0, math.tau)
            x, y = int(cx + math.cos(a) * r * 1.8), int(cy + math.sin(a) * r * 0.8)
            if 0 <= x < W and 0 <= y < H:
                L.px(x, y, B.tono(R.MUSGO, 0.35 + rnd.random() * 0.4))
    return L


def hueco(clave, semilla=0):
    """Ladrillos que faltan en la cara del muro (10 px de alto: la cara de tools/hornear_ruinas.py): por hileras, uno
    arriba y dos o tres abajo, asi el borde sale ESCALONADO como el ladrillo; dentro, lo oscuro de detras, y el canto de
    los que quedan: claro arriba (les da la luz) y oscuro al lado."""
    v = R.VERSIONES[clave]
    rnd = random.Random(303 + ord(clave) * 5 + semilla)
    bh, bw = v["ladrillo"]
    bh = 5                                            # en la cara caben dos hileras
    W, H = bw * 3, 10
    L = B.Lienzo(W, H)
    huecos = [(0, rnd.randint(bw // 2, bw + bw // 2), 1), (1, rnd.randint(0, bw // 2), rnd.randint(2, 3) if bw < 14 else 2)]
    for fila, x0, n in huecos:
        for y in range(fila * bh, fila * bh + bh):
            for x in range(x0, min(W, x0 + n * bw - (0 if fila else 1))):
                L.px(x, y, B.tono(v["losa"], 0.02 if fila else 0.1))
    for y in range(H):
        for x in range(W):
            if L.p[y, x, 3] == 0:
                continue
            if y == 0 or L.p[y - 1, x, 3] == 0:
                L.px(x, y, B.tono(v["piedra"], 0.2))        # la sombra del ladrillo de encima
            if x + 1 < W and L.p[y, x + 1, 3] == 0:
                L.px(x, y, B.tono(v["piedra"], 0.55))       # el canto del de al lado
    for _ in range(3):                                  # migas en el canto
        x, y = rnd.randrange(0, W), rnd.randrange(0, H)
        if L.p[y, x, 3]:
            L.px(x, y, B.tono(v["piedra"], 0.4))
    if v["musgo"]:
        for _ in range(4):
            x, y = rnd.randrange(0, W), rnd.randrange(0, H)
            if L.p[y, x, 3]:
                L.px(x, y, B.tono(R.MUSGO, 0.5))
    return L

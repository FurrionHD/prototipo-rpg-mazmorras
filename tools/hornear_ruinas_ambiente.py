# HORNO DEL AMBIENTE DE LAS RUINAS (09/12, fase 3b; el jefe, de la lamina de tools/arte_ruinas_ambiente.py: "mucho
# mejor"). Saca cada pieza en los tres estilos a assets/sprites/ambiente/ruinas/<pieza>_<A|B|C>.png; las lee
# scripts/world/piso/ruinas_ambiente.gd (por ambiente._dibujo, tramo "ruinas").
# Las DE PARED van mas cortas que en la lamina: en el juego el muro de las ruinas es UNA celda y su cara de ladrillo son
# 10 px de arte (tools/hornear_ruinas.py, CARA); el estandarte cuelga de lo alto de la cara y los grilletes con su
# calavera en el suelo. Y las que lo atan al sitio (tools/arte_ruinas_suelo.py), en VARIANTES y SIN recortar (van por su
# centro): grietas_<A|B|C>_<n> bajo los grandes y hueco_<A|B|C>_<n> en la cara del muro. Tras tocar el arte, volver a pasar esto y abrir Godot (o --import).
#   py -3.14 tools/hornear_ruinas_ambiente.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ambiente as A  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402
import arte_ruinas_suelo as S  # noqa: E402
import arte_ruinas_cofre as P  # noqa: E402  (fase 6a: cofre, palanca y barrotes)

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "ambiente", "ruinas")


def estandarte_corto(clave):
    """El estandarte de la lamina, de 18 de alto: la barra arriba (en lo alto de la cara del muro) y la tela rasgada."""
    rnd = random.Random(74 + ord(clave))
    tela = A.TELA[clave]
    L = B.Lienzo(14, 20)
    for x in range(1, 13):
        L.px(x, 1, B.tono(A.HIERRO, 0.7))
        L.px(x, 2, B.tono(A.HIERRO, 0.4))
    cortes = [16 + int(2 * math.sin(x * 1.7)) - rnd.randrange(0, 4) for x in range(14)]
    for x in range(2, 12):
        for y in range(3, cortes[x]):
            t = 0.7 - (y - 3) / 16 * 0.4 + (0.12 if x % 3 == 1 else 0.0)
            if rnd.random() < 0.04 + R.VERSIONES[clave]["viejo"] * 0.2:
                continue
            L.px(x, y, B.tono(tela, t))
    for y in range(6, 11):                                  # el emblema
        w = 2 - abs(y - 8)
        for x in range(7 - w, 7 + w):
            L.px(x, y, B.tono(A.HUESO, 0.35))
    L.contorno()
    return L


def grilletes_cortos(clave):
    """Los grilletes de la lamina con la cadena corta (en la cara del muro) y la calavera en el suelo."""
    rnd = random.Random(85 + ord(clave))
    L = B.Lienzo(20, 20)
    for cx in (5, 14):
        L.px(cx, 1, B.tono(A.HIERRO, 0.8))
        for y in range(2, 7):
            L.px(cx + (y % 2), y, B.tono(A.HIERRO, 0.55 if y % 2 else 0.75))
        for y in range(7, 10):
            L.px(cx - 2, y, B.tono(A.HIERRO, 0.6))
            L.px(cx + 2, y, B.tono(A.HIERRO, 0.5))
        for x in range(cx - 2, cx + 3):
            L.px(x, 10, B.tono(A.HIERRO, 0.45))
    for y in range(12, 19):                                 # la calavera
        for x in range(6, 14):
            if ((x - 9.5) / 4.0) ** 2 + ((y - 15) / 3.4) ** 2 <= 1.0:
                L.px(x, y, B.tono(A.HUESO, 0.8 - (y - 12) / 7 * 0.4))
    for x, y in ((8, 15), (11, 15), (9, 17), (10, 17)):
        L.px(x, y, B.tono(A.HUESO, 0.05))
    x = rnd.randrange(14, 17)
    L.px(x, 18, B.tono(A.HUESO, 0.7))
    L.px(x + 1, 18, B.tono(A.HUESO, 0.6))
    L.contorno()
    return L


VARIANTES = 3   # de las grietas y los huecos

PIEZAS = {
    "columna_entera": lambda k: A.columna(k, False),
    "columna_rota": lambda k: A.columna(k, True),
    "pedestal": A.pedestal,
    "brasero": A.brasero,
    "tambor": A.tambor,
    "vasija": A.vasija,
    "escombros": A.escombros,
    "ladrillos": A.ladrillos_sueltos,
    "estandarte": estandarte_corto,
    "grilletes": grilletes_cortos,
    "cofre_cerrado": lambda k: P.cofre(k, False),
    "cofre_abierto": lambda k: P.cofre(k, True),
    "palanca_arriba": lambda k: P.palanca(k, False),
    "palanca_bajada": lambda k: P.palanca(k, True),
}
PASOS_BARROTES = 5   # (fase 6b) barrotes_frente_<A|B|C>_<0..4> y barrotes_lado_<A|B|C>_<n>_<0..4> (n celdas de entrada,
                     # 1..LADO_MAX): SIN recortar (el mismo lienzo en los 5 pasos)
LADO_MAX = 6


# (09/12, el jefe: "no le vas a poner musgo a veces tambien?") la version CON MUSGO de lo que es piedra o barro: manchas
# que crecen desde abajo (donde se junta la humedad) y por las caras de arriba, con el tono del musgo segun lo claro que
# este el pixel de debajo (asi conserva el volumen). Sin musgo el hierro y la tela.
CON_MUSGO = ["columna_entera", "columna_rota", "pedestal", "tambor", "vasija", "escombros", "ladrillos"]


def _musgo(im, semilla):
    """El musgo de las piezas de la cueva de ayer (tools/arte_musgo.py): se agarra a la cara de arriba y le asoman matas."""
    import numpy as np
    import arte_musgo
    from arte_ambiente_ideas import MUSGO
    p = np.array(im.convert("RGBA"))
    return Image.fromarray(arte_musgo.con_musgo(p, MUSGO["roca"], semilla, 0.45 if p.shape[0] * p.shape[1] < 600 else 0.75), "RGBA")


SUELO = ["columna_entera", "columna_rota", "pedestal", "brasero", "tambor", "vasija", "escombros", "ladrillos",
         "cofre_cerrado", "cofre_abierto", "palanca_arriba", "palanca_bajada"]


def _recortar(L, sombra=False):
    """Sin el aire de alrededor; los pies (la fila de abajo del dibujo) a 3 px del borde de abajo (ambiente.PIES). Con
    sombra, la mancha suave en el suelo bajo los pies (como las piezas de la cueva: B.Lienzo.sombra_suelo)."""
    import numpy as np
    im = Image.fromarray(L.p, "RGBA")
    caja = im.getbbox()
    if caja is None:
        return im
    x0, y0, x1, y1 = caja
    pad = 6
    p = np.zeros((L.h + pad * 2, L.w + pad * 2, 4), dtype=np.uint8)
    p[pad:pad + L.h, pad:pad + L.w] = L.p
    G = B.Lienzo(p.shape[1], p.shape[0])
    G.p = p
    pies = y1 - 1 + pad
    if sombra:
        G.sombra_suelo((x0 + x1) / 2 + pad, pies - 1, (x1 - x0) * 0.42, 2.5)
    x0, x1 = x0 + pad - 3, x1 + pad + 3
    return Image.fromarray(G.p, "RGBA").crop((x0, y0 + pad, x1, pies + 4))


def main():
    os.makedirs(SALIDA, exist_ok=True)
    n = 0
    for nombre, pintor in PIEZAS.items():
        for k in R.VERSIONES:
            im = _recortar(pintor(k), nombre in SUELO)
            im.save(os.path.join(SALIDA, "%s_%s.png" % (nombre, k)))
            n += 1
            if nombre in CON_MUSGO:
                _musgo(im, 300 + sum(map(ord, nombre + k))).save(os.path.join(SALIDA, "%s_%s_musgo.png" % (nombre, k)))
                n += 1
    for k in R.VERSIONES:
        for s in range(VARIANTES):
            Image.fromarray(S.grietas(k, s).p, "RGBA").save(os.path.join(SALIDA, "grietas_%s_%d.png" % (k, s)))
            Image.fromarray(S.grietas(k, s, musgo=True).p, "RGBA").save(os.path.join(SALIDA, "grietas_%s_%d_musgo.png" % (k, s)))
            Image.fromarray(S.hueco(k, s).p, "RGBA").save(os.path.join(SALIDA, "hueco_%s_%d.png" % (k, s)))
            n += 2
        for paso in range(PASOS_BARROTES):
            Image.fromarray(P.barrotes_frente(k, paso).p, "RGBA").save(os.path.join(SALIDA, "barrotes_frente_%s_%d.png" % (k, paso)))
            n += 1
            for ancho in range(1, LADO_MAX + 1):
                Image.fromarray(P.barrotes_lado(k, paso, ancho).p, "RGBA").save(
                    os.path.join(SALIDA, "barrotes_lado_%s_%d_%d.png" % (k, ancho, paso)))
                n += 1
    print("hecho:", n, "piezas en", SALIDA)


if __name__ == "__main__":
    main()

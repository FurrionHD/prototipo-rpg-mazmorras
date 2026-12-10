"""LOS MECANISMOS DE PARED, BAJOS (10/12, el jefe: "redibujalos mas bajos"). En el juego la CARA de ladrillo del muro solo
mide 10 px de arte (encima va la roca); los de tools/arte_ruinas_mecanismos.py median 15-17 y asomaban por encima, sobre la
roca. Estos caben en la cara (la llama y el pomo asoman un poco, como mucho). Lienzo W x H: la fila de abajo es el pie del
muro (1 px dentro del suelo, como antes); la cara son las filas CARA. El engaste (nicho, grieta, hollin, anclaje, sombra)
sale de tools/arte_ruinas_engaste.py.
Lamina con el muro A SU ALTURA DE VERDAD (roca, cara de 10, suelo): material/mazmorra/ruinas/mecanismos_bajos.png
Uso: python tools/arte_ruinas_mecanismos_bajos.py
"""
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402
import arte_ruinas_ambiente as A  # noqa: E402
import arte_ruinas_engaste as E  # noqa: E402
import arte_ruinas_mecanismos as M  # noqa: E402  (rampas: MET, MADERA, ACERO, LLAMA, LOMOS; _linea)

# (10/12, el jefe: "mira como estan hechos otros objetos para que queden con el entorno") LAS PALETAS DEL AMBIENTE
# (tools/arte_ruinas_ambiente.py): el metal es HIERRO viejo y oscuro (nada de herrajes brillantes), la madera vieja y
# apagada, los lomos desvaidos por el polvo, GRANO en cada pixel y musgo en la ruina vieja (C).
import arte_ruinas_puzle_v2 as V2  # noqa: E402
HIERRO = A.HIERRO
MADERA = B.rampa("#160f0a", "#24180f", "#352417", "#4a3320", "#60442c", "#78593b")
ACERO = B.rampa("#17181c", "#26282e", "#383b43", "#4d5059", "#666a74", "#858994")
ORO_VIEJO = B.rampa("#2a2210", "#4a3c1a", "#6e5a28", "#94793a")
LOMOS = [B.rampa("#1f1010", "#311817", "#462220", "#5a2d29"), B.rampa("#10151f", "#182133", "#212e46", "#2b3b58"),
         B.rampa("#111a12", "#1a281c", "#243727", "#2f4632"), B.rampa("#221c10", "#352b18", "#4a3c22", "#5e4d2c")]
PAPEL = M.PAPEL
LLAMA = M.LLAMA


def _grano(L, rnd, f=0.07):
    """Como el ambiente: cada pixel un punto mas claro u oscuro (la piedra y el hierro no son lisos)."""
    import numpy as np
    a = L.p[:, :, 3] > 0
    ruido = 1.0 + (np.array([[rnd.random() for _ in range(L.w)] for _ in range(L.h)]) - 0.5) * 2 * f
    p = L.p[:, :, :3].astype("float32")
    p[a] *= ruido[a][:, None]
    L.p[:, :, :3] = np.clip(p, 0, 255).astype("uint8")


W, H = 16, 20
CARA = (9, 18)   # filas de la cara de ladrillo (10)


def antorcha(clave, tirada):
    met = HIERRO
    L = B.Lienzo(W, H)
    for y in range(13, 17):                           # la placa del soporte
        for x in range(7, 10):
            L.px(x, y, B.tono(met, 0.7 - (x - 7) * 0.12))
    base = (8, 14)
    punta = (8, 9) if not tirada else (12, 12)
    M._linea(L, base, punta, MADERA, ((0, 0.6),))
    L.px(base[0] - 1, base[1] - 1, B.tono(met, 0.85))
    L.px(base[0] + 1, base[1] - 1, B.tono(met, 0.6))
    fx, fy = punta
    for dy in range(-3, 1):                           # la LLAMA, corta
        w = 0 if dy == -3 else 1
        for dx in range(-w, w + 1):
            L.px(fx + dx, fy + dy - 1, B.tono(LLAMA, 0.95 - abs(dx) * 0.3 - (dy + 3) * 0.1 if dy > -3 else 0.6))
    _grano(L, random.Random(97 + ord(clave)))
    L.contorno()
    return L


def espada(clave, tirada):
    L = B.Lienzo(W, H)
    sale = 0 if not tirada else 2
    a = (5, 15)                                       # donde entra en el muro
    b = (8 + sale, 12 - sale)
    M._linea(L, a, b, ACERO, ((0, 0.9),))
    gx, gy = b
    for k in range(-1, 2):                            # la guarda
        L.px(gx + k, gy + k, B.tono(HIERRO, 0.9 - abs(k) * 0.1))
    L.px(gx + 1, gy - 1, B.tono(MADERA, 0.6))       # la empuñadura
    L.px(gx + 2, gy - 2, B.tono(MADERA, 0.45))
    L.px(gx + 3, gy - 3, B.tono(HIERRO, 0.95))  # el pomo
    _grano(L, random.Random(97 + ord(clave)))
    L.contorno()
    return L


def libro(clave, tirado):
    """(10/12, el jefe: "las estanterias no son estanterias, son un png guarro"; "no son en 3/4") Un MUEBLE de pie en el
    suelo, contra el muro, EN 3/4 como el arca: la TAPA de arriba vista desde encima (con su fondo), el frente con los
    laterales y tres baldas; cada balda ensena su cara de arriba (donde se apoyan los libros) y los libros la suya. El bueno
    lleva su banda de oro; tirado, sale inclinado hacia fuera y deja el hueco negro."""
    rnd = random.Random(31 + ord(clave))
    Wl, Hl = 18, 32
    L = B.Lienzo(Wl, Hl)
    x0, x1 = 1, 17
    tapa = 5                                          # lo que se ve de la tapa (su fondo hacia el muro)
    frente, bot = tapa, 31
    for y in range(0, tapa):                          # LA TAPA, desde arriba: clara, con la veta a lo largo
        for x in range(x0, x1):
            t = 0.62 if y == 0 else (0.85 if (y == 2 and x % 5 != 0) else 0.75)   # el fondo, la veta y lo demas
            L.px(x, y, B.tono(MADERA, t))
    for x in range(x0, x1):                           # su canto de delante
        L.px(x, frente, B.tono(MADERA, 0.55))
    for y in range(frente + 1, bot):                  # el fondo de dentro, en sombra
        for x in range(x0 + 2, x1 - 2):
            L.px(x, y, B.tono(MADERA, 0.1 + (0.04 if (x + y) % 6 == 0 else 0.0)))
    for y in range(frente, bot):                      # los laterales: el de la izquierda con luz
        L.px(x0, y, B.tono(MADERA, 0.7))
        L.px(x0 + 1, y, B.tono(MADERA, 0.5))
        L.px(x1 - 2, y, B.tono(MADERA, 0.38))
        L.px(x1 - 1, y, B.tono(MADERA, 0.28))
    baldas = [13, 21, 29]                             # la cara de DELANTE de cada balda; encima, su cara de arriba (2 px)
    for yb in baldas:
        for x in range(x0 + 2, x1 - 2):
            L.px(x, yb - 2, B.tono(MADERA, 0.6))     # la cara de arriba, al fondo mas oscura
            L.px(x, yb - 1, B.tono(MADERA, 0.72))
            L.px(x, yb, B.tono(MADERA, 0.48))        # el canto
    for x in range(x0, x1):                           # el zocalo
        L.px(x, bot - 1, B.tono(MADERA, 0.42))
        L.px(x, bot - 2, B.tono(MADERA, 0.52))
    fuera = None
    techo = frente + 2
    for n_b, yb in enumerate(baldas):
        apoyo = yb - 2                                # los libros se apoyan en la cara de arriba (un poco hacia el fondo)
        x = x0 + 2
        k = 0
        while x < x1 - 2:
            w = 2 if rnd.random() < 0.65 else 1
            if x + w > x1 - 2:
                break
            if rnd.random() < 0.1:
                x += 1
                continue
            alto = min(rnd.randrange(4, 7), apoyo - techo)
            ramp = LOMOS[rnd.randrange(len(LOMOS))]
            for dy in range(alto):
                for ww in range(w):
                    L.px(x + ww, apoyo - dy, B.tono(ramp, 0.8 - ww * 0.3))
            for ww in range(w):                       # la cara de arriba del libro (3/4): mas clara
                L.px(x + ww, apoyo - alto, B.tono(ramp, 0.95 - ww * 0.25))
            if n_b == 1 and k == 2:
                for ww in range(w):
                    L.px(x + ww, apoyo - alto // 2, B.tono(ORO_VIEJO, 0.9 - ww * 0.3))
                if tirado:
                    for dy in range(alto + 1):
                        for ww in range(w):
                            L.px(x + ww, apoyo - dy, (10, 8, 8, 255))
                    fuera = (x, apoyo, alto, w, ramp)
            x += w
            k += 1
        techo = yb + 1
    V2._musgo(L, R.VERSIONES[clave], rnd, x0, x1, bot - 4, bot, 8)   # (la ruina vieja: musgo al pie, como el arca)
    for _ in range(10):                               # polvo en la tapa y en las baldas
        yy = rnd.choice([1, 2, 3, baldas[0] - 2, baldas[1] - 2])
        L.px(rnd.randrange(x0 + 2, x1 - 2), yy, B.tono(A.CENIZA, 0.9))
    if tirado and fuera:                              # sacado: hacia fuera (abajo en 3/4) e inclinado
        x, apoyo, alto, w, ramp = fuera
        for dy in range(alto):
            dx = (dy * 2) // alto
            for ww in range(w):
                L.px(x + ww + dx, apoyo + 2 - dy, B.tono(ramp, 0.95 - ww * 0.3))
        for ww in range(w):
            L.px(x + ww + 2, apoyo + 2 - alto, B.tono(PAPEL, 0.85))   # el canto de las hojas
        L.px(x + 1, apoyo + 2 - alto // 2, B.tono(ORO_VIEJO, 1.0))
    _grano(L, random.Random(97 + ord(clave)))
    L.contorno()
    return L


def palanquita(clave, tirada):
    v = R.VERSIONES[clave]
    met = HIERRO
    L = B.Lienzo(W, H)
    for y in range(11, 18):                           # la placa
        for x in range(5, 11):
            borde = x in (5, 10) or y in (11, 17)
            L.px(x, y, B.tono(met, 0.8 if (x == 5 or y == 11) else 0.4) if borde else B.tono(v["piedra"], 0.6 - (x - 5) * 0.05))
    for y in range(12, 17):
        L.px(8, y, (8, 8, 10, 255))                   # la ranura
    eje = (8, 13) if not tirada else (8, 16)
    fin = (10, 8) if not tirada else (10, 19)
    V2._musgo(L, v, random.Random(5 + ord(clave)), 5, 11, 15, 18, 3)
    M._linea(L, eje, fin, met, ((0, 0.8),))
    for dx, dy, t in ((0, 0, 1.0), (1, 0, 0.7), (0, 1, 0.6), (1, 1, 0.45)):   # el pomo
        L.px(fin[0] + dx - 1, fin[1] + dy - 1, B.tono(met, t))
    _grano(L, random.Random(97 + ord(clave)))
    L.contorno()
    return L


PIEZAS = {"antorcha": antorcha, "espada": espada, "libro": libro, "palanquita": palanquita}


# El engaste de cada una, en px del lienzo (x, y de su esquina de arriba a la izquierda sumados fuera).
def engastar(fondo, tipo, t, x, y0):
    if tipo == "antorcha":
        E.anclaje(fondo, x + 7, y0 + 13, x + 9, y0 + 16)
        fx, fy = (8, 9) if not t else (12, 12)
        E.hollin_y_luz(fondo, x + fx, y0 + fy - 2, radio=8)
    elif tipo == "espada":
        E.grieta(fondo, x + 5, y0 + 15, random.Random(7))
    elif tipo == "libro":
        pass                                          # (es un mueble de pie: solo su sombra)
    else:
        E.nicho(fondo, x + 4, y0 + 10, x + 11, y0 + CARA[1])


def tira(clave):
    """El trozo de ruina COMO EN EL JUEGO: roca, la cara de 10 px y el suelo."""
    import hornear_ruinas as Hr
    v = dict(R.VERSIONES[clave])
    v.update(Hr.AJUSTE[clave])                        # las losas y ladrillos COMO EN EL JUEGO (rejilla de 16)
    rnd = random.Random(41)
    Wt, roca, cara, suelo = 14 * R.CEL, 22, 10, 2 * R.CEL
    Ht = roca + cara + suelo
    L = B.Lienzo(Wt, Ht)
    for y in range(roca):                             # la roca de encima del muro
        for x in range(Wt):
            L.px(x, y, B.tono(v["losa"], rnd.choice((0.0, 0.1, 0.2, 0.25))))
    R._ladrillos(L, 0, roca, Wt, cara, v, rnd)
    R._losas(L, 0, roca + cara, Wt, suelo, v, rnd)
    fondo = Image.fromarray(L.p, "RGBA")
    pie = roca + cara                                 # el pie del muro
    y0 = pie + 1 - H
    x = 8
    for tipo, f in PIEZAS.items():
        for t in (False, True):
            pieza = f(clave, t)
            base = pie + (7 if tipo == "libro" else 1)   # el mueble, de pie en el suelo delante del muro
            engastar(fondo, tipo, t, x, y0)
            E.sombra(fondo, pieza, x, base)
            A._pegar(fondo, pieza, x, base)
            x += pieza.w + 6
        x += 8
    for n, (g, t) in enumerate([(g, t) for g in E.GLIFOS for t in (False, True)]):   # EN LA REJILLA del suelo (fila 1)
        cx = 1 + n * 2
        fondo.alpha_composite(Image.fromarray(E.placa_presion(clave, t, g, R.VERSIONES, 1, n).p, "RGBA"),
                              (cx * R.CEL, pie + R.CEL))
    return fondo


def main():
    tiras = [tira(k) for k in R.VERSIONES]
    sep = 6
    out = Image.new("RGBA", (tiras[0].width, sum(t.height for t in tiras) + sep * 2), (12, 12, 14, 255))
    y = 0
    for t in tiras:
        out.alpha_composite(t, (0, y))
        y += t.height + sep
    out = out.resize((out.width * 5, out.height * 5), Image.NEAREST)
    ruta = os.path.join(R.SALIDA, "mecanismos_bajos.png")
    out.save(ruta)
    print("hecho:", ruta)


if __name__ == "__main__":
    main()

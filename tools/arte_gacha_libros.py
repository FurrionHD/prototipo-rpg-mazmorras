# ============================================================
# EL GACHA DE LOS LIBROS EN PIXEL ART (09/12, el jefe: "primera persona hacia la libreria y ver como sale de la estanteria,
# se gira y se abre como ahora pero en pixel art; y los libros de dentro en pixel tambien"; "cuando va a por el libro ya
# esta el hueco vacio de base").
# LAMINA DE PRUEBA (no toca el juego): la estanteria a pantalla entera (320 x 180 px de arte, en el juego x4) y el tomo
# paso a paso: en su sitio, saliendo (el hueco aparece AHORA), fuera, girando, de cara, cerca, abriendose, abierto y
# pasando pagina; y la carta del resultado (dorso y frente) con su marco en pixel.
#   python tools/arte_gacha_libros.py             -> material/maestro/gacha_libros.png
#   python tools/arte_gacha_libros.py --hornear   -> ademas las piezas del juego en assets/sprites/gacha_libros
#                                                    (las usa scripts/ui/gacha_ritual.gd; los SITIOS del tomo los imprime)
# Contorno negro UNA vez y por fuera (los lomos se separan con la sombra de su madera, no con contorno propio).
# ============================================================
import os
import random
import sys

from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 320, 180
NEGRO = (16, 11, 9, 255)

# madera de la estanteria (oscuro .. claro)
MADERA = [(38, 24, 16, 255), (62, 40, 26, 255), (88, 58, 36, 255), (116, 80, 50, 255), (142, 102, 66, 255)]
FONDO = [(14, 10, 8, 255), (22, 16, 12, 255), (30, 21, 15, 255)]   # el fondo de cada hueco (sombra)
PARED = (20, 17, 22, 255)
# lomos: colores apagados de cuero viejo
LOMOS = [(98, 34, 30), (64, 82, 46), (40, 58, 88), (112, 78, 40), (76, 44, 70), (54, 70, 72), (120, 96, 60),
         (88, 52, 34), (46, 46, 52), (104, 60, 48)]
ORO = [(120, 88, 30, 255), (186, 146, 60, 255), (236, 206, 120, 255)]
CUERO = [(52, 26, 18, 255), (86, 44, 28, 255), (122, 66, 40, 255), (158, 96, 58, 255)]   # el tomo
PAPEL = [(150, 128, 96, 255), (198, 178, 140, 255), (232, 218, 184, 255), (246, 238, 214, 255)]
TINTA = (70, 52, 40, 255)

BALDAS_Y = [16, 55, 94, 133, 172]   # lo alto de cada tabla (la de arriba es la corona)
TABLA = 5
POSTE = (14, 306)                    # x de los laterales (por dentro)
HUECO = (2, 150)                     # balda (0..3) y x del tomo
TOMO_LOMO = (9, 29)                  # ancho, alto del lomo en su sitio


def tono(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def rect(px, x0, y0, x1, y1, col):
    for y in range(max(0, y0), min(H, y1)):
        for x in range(max(0, x0), min(W, x1)):
            px[x, y] = col


def lomo(px, x, base, w, h, col, rng, bandas=True):
    """Un lomo de w x h con el pie en 'base'."""
    y0 = base - h
    for y in range(y0, base):
        for xx in range(x, x + w):
            k = 1.0
            if xx == x:
                k = 1.18          # canto claro (la luz viene de la izquierda)
            elif xx == x + w - 1:
                k = 0.62          # canto oscuro
            elif xx == x + 1:
                k = 1.06
            px[xx, y] = tono(col, k)
    # la cabeza del libro algo mas oscura (el canto de arriba)
    for xx in range(x, x + w):
        px[xx, y0] = tono(col, 0.75)
    if bandas and w >= 4:
        for yb in (y0 + 3, base - 4):
            for xx in range(x + 1, x + w - 1):
                px[xx, yb] = ORO[1] if rng.random() < 0.5 else tono(col, 0.5)
        if h > 22 and rng.random() < 0.5:   # la etiqueta
            ye = y0 + h // 2 - 2
            for yy in range(ye, ye + 4):
                for xx in range(x + 1, x + w - 1):
                    px[xx, yy] = tono((190, 170, 130), 0.9 if yy > ye else 1.05)


def estanteria(rng_semilla=7, con_tomo=True, hueco=False):
    img = Image.new("RGBA", (W, H), PARED)
    px = img.load()
    rng = random.Random(rng_semilla)
    # la pared, con un tramado suave
    for y in range(H):
        for x in range(W):
            if (x + y * 3) % 7 == 0:
                px[x, y] = (24, 20, 26, 255)
    # los laterales y la corona
    rect(px, POSTE[0] - 10, 0, POSTE[0], H, MADERA[2])
    rect(px, POSTE[1], 0, POSTE[1] + 10, H, MADERA[2])
    for x0 in (POSTE[0] - 10, POSTE[1]):
        for y in range(H):
            px[x0, y] = MADERA[3]
            px[x0 + 9, y] = MADERA[0]
            if y % 23 == 5:
                px[x0 + 4, y] = MADERA[1]   # veta
    # los huecos: fondo en sombra, mas oscuro arriba (debajo de la tabla)
    for b in range(4):
        y0 = BALDAS_Y[b] + TABLA
        y1 = BALDAS_Y[b + 1]
        for y in range(y0, y1):
            for x in range(POSTE[0], POSTE[1]):
                d = y - y0
                px[x, y] = FONDO[0] if d < 3 else (FONDO[1] if d < 8 or (d < 12 and (x + y) % 2 == 0) else FONDO[2])
    # las tablas
    for yb in BALDAS_Y:
        rect(px, POSTE[0] - 10, yb, POSTE[1] + 10, yb + TABLA, MADERA[2])
        for x in range(POSTE[0] - 10, POSTE[1] + 10):
            px[x, yb] = MADERA[4]
            px[x, yb + 1] = MADERA[3]
            px[x, yb + TABLA - 1] = MADERA[0]
            if (x * 7) % 31 == 0:
                px[x, yb + 2] = MADERA[1]
    # los libros
    tomo_rect = None
    for b in range(4):
        base = BALDAS_Y[b + 1]
        alto_hueco = base - (BALDAS_Y[b] + TABLA)
        x = POSTE[0] + rng.randint(0, 3)
        while x < POSTE[1] - 4:
            if b == HUECO[0] and x <= HUECO[1] < x + 12:
                # EL TOMO (o su hueco)
                tw, th = TOMO_LOMO
                if con_tomo:
                    lomo(px, HUECO[1], base, tw, th, CUERO[2][:3], random.Random(99))   # su dado: sin el, la estanteria saldria otra
                    # su lomo es especial: tres bandas de oro y un rombo
                    for yb in (base - th + 3, base - th // 2, base - 4):
                        for xx in range(HUECO[1] + 1, HUECO[1] + tw - 1):
                            px[xx, yb] = ORO[1]
                    cy = base - th // 2 - 6
                    for dy in range(-2, 3):
                        for dx in range(-(2 - abs(dy)), 3 - abs(dy)):
                            px[HUECO[1] + tw // 2 + dx, cy + dy] = ORO[2] if dy < 0 else ORO[1]
                elif hueco:
                    pass   # el fondo ya esta pintado: el hueco es solo sombra
                tomo_rect = (HUECO[1], base - TOMO_LOMO[1], TOMO_LOMO[0], TOMO_LOMO[1])
                x = HUECO[1] + TOMO_LOMO[0] + 1
                continue
            if rng.random() < 0.06:   # un hueco
                x += rng.randint(3, 8)
                continue
            w = rng.randint(4, 9)
            h = rng.randint(alto_hueco - 14, alto_hueco - 3)
            col = rng.choice(LOMOS)
            if rng.random() < 0.07 and x + 14 < POSTE[1]:   # uno tumbado
                for yy in range(base - w, base):
                    for xx in range(x, x + 14):
                        px[xx, yy] = tono(col, 1.1 if yy == base - w else (0.6 if yy == base - 1 else 1.0))
                x += 15
                continue
            lomo(px, x, base, w, h, col, rng)
            # la sombra entre libro y libro
            for yy in range(base - h, base):
                if x + w < POSTE[1]:
                    px[x + w, yy] = FONDO[0]
            x += w + 1
    return img, tomo_rect


# ---- EL TOMO SUELTO, a cualquier tamaño (dibujado a su tamaño, nunca ampliado) ----
def tapa(w, h, sello=True):
    """La tapa de frente: cuero, marco de oro, esquinas de metal y el sello del centro."""
    img = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    px = img.load()
    for y in range(1, h + 1):
        for x in range(1, w + 1):
            luz = 1.0 - ((x - w * 0.3) ** 2 + (y - h * 0.3) ** 2) ** 0.5 / (max(w, h) * 1.1)
            i = 3 if luz > 0.75 else 2 if luz > 0.45 else 1
            px[x, y] = CUERO[i]
    # el lomo a la izquierda, mas oscuro, con sus nervios
    lw = max(2, w // 8)
    for y in range(1, h + 1):
        for x in range(1, 1 + lw):
            px[x, y] = CUERO[1] if x < lw else CUERO[0]
    for k in range(1, 4):
        y = 1 + h * k // 4
        for x in range(1, 1 + lw):
            px[x, y] = ORO[0]
    # el marco de oro
    m = max(2, w // 7)
    for x in range(lw + m, w + 1 - m):
        px[x, m] = ORO[2]
        px[x, h + 1 - m] = ORO[0]
    for y in range(m, h + 2 - m):
        px[lw + m, y] = ORO[1]
        px[w + 1 - m, y] = ORO[0]
    # las esquinas
    c = max(2, w // 9)
    for (cx, cy) in ((w + 1 - c, 1), (w + 1 - c, h + 1 - c)):
        for y in range(cy, cy + c):
            for x in range(cx, cx + c):
                px[x, y] = ORO[1] if (x + y) % 3 else ORO[2]
    if sello:   # sin el, el tomo de las cartas que no son grimorio
        # el sello del centro: un rombo con su gema (la gema la enciende el juego con el color de la tirada)
        mx, my = (lw + w) // 2 + 1, h // 2 + 1
        r = max(3, w // 5)
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                d = abs(dx) + abs(dy)
                if d <= r:
                    px[mx + dx, my + dy] = ORO[2] if d == r and dy < 0 else (ORO[1] if d >= r - 1 else ORO[0])
        g = max(1, r // 2)
        for dy in range(-g, g + 1):
            for dx in range(-g, g + 1):
                if abs(dx) + abs(dy) <= g:
                    px[mx + dx, my + dy] = (230, 220, 200, 255) if (dx < 0 and dy < 0) else (180, 170, 160, 255)
    contorno(img)
    return img


def lomo_suelto(w, h):
    img = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    px = img.load()
    for y in range(1, h + 1):
        for x in range(1, w + 1):
            k = 1.18 if x == 1 else (0.62 if x == w else 1.0)
            px[x, y] = tono(CUERO[2][:3], k)
    for yb in (1 + 3 * h // 29 + 2, 1 + h // 2, h - 3):
        for x in range(2, w):
            px[x, yb] = ORO[1]
    contorno(img)
    return img


def tres_cuartos(w, h, giro):
    """Girando: el lomo se estrecha y la tapa se abre en perspectiva (giro 0..1)."""
    lw = max(2, int(round(w * (1 - giro) * 0.9)) + 2)
    tw = max(2, int(round(w * 2.2 * giro)))
    img = Image.new("RGBA", (lw + tw + 2, h + 4), (0, 0, 0, 0))
    lo = lomo_suelto(lw, h)
    ta = tapa(max(12, int(round(w * 2.2))), h).resize((tw + 2, h + 2), Image.NEAREST) if tw >= 3 else None   # la tapa entera, de canto
    img.alpha_composite(lo, (0, 1))
    if ta is not None:
        img.alpha_composite(ta, (lw, 1))
    contorno(img, rehacer=True)
    return img


def abierto(w, h, paso):
    """El tomo abierto: dos paginas de w x h; paso 0 = cerrado a medias (la tapa levantada), 1 = abierto, 2 = pasa pagina."""
    img = Image.new("RGBA", (w * 2 + 8, h + 8), (0, 0, 0, 0))
    px = img.load()
    if paso == 0:
        # media abierta: la tapa de la derecha levantada (mas estrecha), la pagina de la izquierda ya se ve
        _tapa_borde(px, 2, 2, w + 2, h + 4)   # la tapa de la izquierda, abierta, y encima su primera hoja
        _pagina(px, 4, 4, w - 2, h, izquierda=True)
        t = tapa(w, h)
        img.alpha_composite(t, (w + 3, 3))
        contorno(img, rehacer=True)
        return img
    _tapa_borde(px, 2, 2, w * 2 + 4, h + 4)
    _pagina(px, 4, 4, w, h, izquierda=True)
    _pagina(px, 4 + w, 4, w, h, izquierda=False)
    if paso == 2:   # una hoja a medio pasar: se levanta y se estrecha
        fw = w // 2
        for y in range(4, 4 + h - 2):
            curva = int(2 * (1 - abs((y - 4) - h / 2) / (h / 2)))
            for x in range(4 + w, 4 + w + fw):
                px[x, y - curva] = PAPEL[3] if x < 4 + w + fw - 2 else PAPEL[1]
            px[4 + w + fw, y - curva] = PAPEL[0]
    contorno(img, rehacer=True)
    return img


def _tapa_borde(px, x0, y0, w, h):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            px[x, y] = CUERO[1] if (y in (y0, y0 + h - 1) or x in (x0, x0 + w - 1)) else CUERO[2]


def _pagina(px, x0, y0, w, h, izquierda):
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            d = (x - x0) if not izquierda else (x0 + w - 1 - x)   # distancia al lomo
            px[x, y] = PAPEL[0] if d < 1 else (PAPEL[1] if d < 3 else PAPEL[2])
    # el canto de las hojas abajo
    for x in range(x0, x0 + w):
        px[x, y0 + h - 1] = PAPEL[0] if x % 2 else PAPEL[1]
    # las lineas de texto y una capitular
    for k, y in enumerate(range(y0 + 5, y0 + h - 6, 3)):
        largo = w - 10 - (k * 7) % 6
        for x in range(x0 + 4, x0 + 4 + largo):
            if (x * 5 + k) % 9 != 0:
                px[x, y] = TINTA
    if izquierda:
        for y in range(y0 + 4, y0 + 10):
            for x in range(x0 + 4, x0 + 9):
                px[x, y] = (150, 40, 34, 255) if (x + y) % 2 else (190, 70, 50, 255)


def contorno(img, rehacer=False):
    px = img.load()
    w, h = img.size
    if rehacer:   # quita el negro de dentro (piezas pegadas) y lo vuelve a poner solo por fuera
        for y in range(h):
            for x in range(w):
                if px[x, y] == NEGRO:
                    vecinos = [px[xx, yy][3] > 0 and px[xx, yy] != NEGRO for xx, yy in ((x+1, y), (x-1, y), (x, y+1), (x, y-1)) if 0 <= xx < w and 0 <= yy < h]
                    if sum(vecinos) >= 3:
                        px[x, y] = CUERO[0]
    lleno = [[px[x, y][3] > 0 for x in range(w)] for y in range(h)]
    for y in range(h):
        for x in range(w):
            if lleno[y][x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < w and 0 <= yy < h and lleno[yy][xx]:
                    px[x, y] = NEGRO
                    break


# ---- LA CARTA DEL RESULTADO (dorso y frente), 48 x 68 ----
CW, CH = 48, 68


def carta_dorso():
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    px = img.load()
    for y in range(CH):
        for x in range(CW):
            borde = min(x, y, CW - 1 - x, CH - 1 - y)
            if borde == 0:
                px[x, y] = NEGRO
            elif borde < 3:
                px[x, y] = ORO[1] if borde == 1 else ORO[0]
            else:
                px[x, y] = CUERO[1] if (x // 4 + y // 4) % 2 else CUERO[0]   # el damero del cuero
    # el rombo del centro
    mx, my = CW // 2, CH // 2
    for dy in range(-10, 11):
        for dx in range(-10, 11):
            d = abs(dx) + abs(dy)
            if d in (10, 9):
                px[mx + dx, my + dy] = ORO[2] if dy < 0 else ORO[1]
            elif d < 4:
                px[mx + dx, my + dy] = ORO[1]
    return img


def carta_frente(color_marco):
    img = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    px = img.load()
    claro = tono(color_marco, 1.35)
    oscuro = tono(color_marco, 0.6)
    for y in range(CH):
        for x in range(CW):
            borde = min(x, y, CW - 1 - x, CH - 1 - y)
            if borde == 0:
                px[x, y] = NEGRO
            elif borde == 1:
                px[x, y] = claro if (x < CW // 2 or y < 2) else oscuro
            elif borde == 2:
                px[x, y] = tono(color_marco, 1.0)
            else:
                px[x, y] = PAPEL[2] if y < CH - 18 else PAPEL[1]
    # la ventana del libro (32 x 32: el de libros_pixel, aqui un hueco marcado)
    for y in range(8, 42):
        for x in range(7, 41):
            if x in (7, 40) or y in (8, 41):
                px[x, y] = oscuro
            else:
                px[x, y] = PAPEL[0] if (x + y) % 2 else PAPEL[1]
    # la cinta del nombre y las estrellas
    for y in range(CH - 16, CH - 11):
        for x in range(4, CW - 4):
            px[x, y] = tono(color_marco, 0.85 if y > CH - 14 else 1.1)
    for k in range(3):
        sx = CW // 2 - 8 + k * 8
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            px[sx + dx, CH - 7 + dy] = ORO[2] if (dx, dy) == (0, 0) else ORO[1]
    return img


def main():
    salida = os.path.join(RAIZ, "material", "maestro")
    os.makedirs(salida, exist_ok=True)
    esc = 2
    piezas = []
    est, (tx, ty, tw, th) = estanteria()
    est_hueco, _ = estanteria(con_tomo=False, hueco=True)
    # 1. en su sitio  2. saliendo: el hueco aparece ahora  3. fuera  4-5. girando  6. de cara  7. cerca  8. abriendose
    # 9. abierto  10. pasa pagina
    fotos = []
    f = est.copy()
    fotos.append(("en su sitio", f))
    for k, (s, dy) in enumerate(((1.35, 6), (1.8, 14))):
        f = est_hueco.copy()
        lo = lomo_suelto(int(tw * s), int(th * s))
        f.alpha_composite(lo, (tx + tw // 2 - lo.width // 2, ty + dy - int(th * (s - 1) / 2)))
        fotos.append(("sale (el hueco, ahora)" if k == 0 else "fuera", f))
    vel = est_hueco.copy()
    vp = vel.load()
    for y in range(H):   # el velo: la estanteria se apaga entera (sin damero: ensucia)
        for x in range(W):
            vp[x, y] = tono(vp[x, y], 0.42)
    for k, g in enumerate((0.35, 0.7)):
        f = vel.copy()
        t3 = tres_cuartos(20, 56, g)
        f.alpha_composite(t3, (W // 2 - t3.width // 2, H // 2 - t3.height // 2))
        fotos.append(("gira", f))
    for nombre, (cw, ch) in (("de cara", (40, 56)), ("cerca", (64, 90))):
        f = vel.copy()
        t = tapa(cw, ch)
        f.alpha_composite(t, (W // 2 - t.width // 2, H // 2 - t.height // 2))
        fotos.append((nombre, f))
    for nombre, paso in (("se abre", 0), ("abierto", 1), ("pasa pagina", 2)):
        f = vel.copy()
        a = abierto(64, 90, paso)
        f.alpha_composite(a, (W // 2 - a.width // 2, H // 2 - a.height // 2))
        fotos.append((nombre, f))
    # la lamina: 3 columnas de fotogramas x2, y abajo las cartas x4
    col = 3
    filas = (len(fotos) + col - 1) // col
    lw = W * esc * col + 8 * (col + 1)
    cartas = [carta_dorso(), carta_frente((90, 90, 96)), carta_frente((60, 110, 190)), carta_frente((140, 70, 190)),
              carta_frente((230, 160, 40)), carta_frente((240, 110, 30))]
    alto_cartas = CH * 4 + 16
    lam = Image.new("RGBA", (lw, (H * esc + 22) * filas + 8 + alto_cartas), (40, 40, 46, 255))
    d = ImageDraw.Draw(lam)
    for i, (nombre, f) in enumerate(fotos):
        x = 8 + (i % col) * (W * esc + 8)
        y = 8 + (i // col) * (H * esc + 22)
        lam.paste(f.resize((W * esc, H * esc), Image.NEAREST), (x, y + 14))
        d.text((x, y), "%d. %s" % (i + 1, nombre), fill=(230, 230, 230))
    y = (H * esc + 22) * filas + 8
    for i, c in enumerate(cartas):
        lam.alpha_composite(c.resize((CW * 4, CH * 4), Image.NEAREST), (8 + i * (CW * 4 + 12), y))
    lam.save(os.path.join(salida, "gacha_libros.png"))
    print("lamina:", os.path.join(salida, "gacha_libros.png"))


def hornear():
    dst = os.path.join(RAIZ, "assets", "sprites", "gacha_libros")
    os.makedirs(dst, exist_ok=True)
    est, (tx, ty, tw, th) = estanteria()
    est_hueco, _ = estanteria(con_tomo=False, hueco=True)
    piezas = {"estanteria": est, "estanteria_hueco": est_hueco, "abierto": abierto(64, 90, 1)}
    sitios = {"tomo": [tx, ty, tw, th]}
    import arte_gacha_libros_pasos as pasos   # los pasos de cada movimiento (su archivo)
    piezas.update(pasos.piezas(sys.modules[__name__], tw, th))
    piezas["carta_dorso"] = carta_dorso()
    piezas["tomo_carta"] = tapa(24, 32)            # el tomo de las cartas sin libro propio: grimorio (con su rombo)
    piezas["tomo_liso"] = tapa(24, 32, sello=False)   # y los demas
    for nombre, img in piezas.items():
        img.save(os.path.join(dst, nombre + ".png"))
    print("horneadas %d piezas en %s" % (len(piezas), dst))
    print("SITIOS (copiar a gacha_ritual.gd si cambian):", sitios)


if __name__ == "__main__":
    main()
    if "--hornear" in os.sys.argv:
        hornear()

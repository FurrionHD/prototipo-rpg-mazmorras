# LAS PIEZAS de la animacion de mandar una expedicion (17/12): tablon de encargos, mostrador, papel, sello y marca.
#   python tools/arte_expedicion.py   -> assets/sprites/expedicion/*.png  y una hoja en material/expedicion/
# 1 px de aqui = 1 px de arte (la escena lo amplia todo a la vez; el muñeco mide 60). Contorno UNA vez y por fuera.
import math
import os
import random
from PIL import Image, ImageDraw
from arte_talleres import AC, BORDE, MA, contorno

DESTINO = "assets/sprites/expedicion"
HOJA = "material/expedicion"
PA = [(150, 118, 78, 255), (190, 158, 108, 255), (218, 190, 138, 255), (236, 214, 166, 255), (248, 234, 198, 255)]
TINTA = (84, 60, 44, 255)
RO = [(92, 18, 24, 255), (140, 28, 32, 255), (184, 44, 42, 255), (220, 84, 68, 255)]
PI = [(128, 74, 52, 255), (176, 112, 78, 255), (212, 150, 108, 255), (236, 184, 142, 255)]
CU = [(58, 34, 26, 255), (88, 52, 34, 255), (122, 76, 46, 255), (156, 104, 62, 255)]
CORCHO = [(112, 76, 48, 255), (134, 94, 58, 255), (152, 110, 70, 255)]
NADA = (0, 0, 0, 0)


def lienzo(w, h):
    im = Image.new("RGBA", (w, h), NADA)
    return im, ImageDraw.Draw(im)


def tabla(d, x0, y0, x1, y1, az, tono=2):
    """Un liston tumbado: canto claro arriba, oscuro abajo y vetas."""
    d.rectangle((x0, y0, x1, y1), fill=MA[tono])
    d.line((x0, y0, x1, y0), fill=MA[min(4, tono + 2)])
    d.line((x0, y1, x1, y1), fill=MA[max(0, tono - 2)])
    for _ in range(max(1, (x1 - x0) * (y1 - y0) // 90)):
        x, y = az.randint(x0 + 1, max(x0 + 1, x1 - 9)), az.randint(y0 + 1, max(y0 + 1, y1 - 1))
        d.line((x, y, min(x1 - 1, x + az.randint(4, 12)), y), fill=MA[tono - 1])


def nota(w, h, az, dibujo=0, tono=0):
    """Un encargo clavado: renglones, esquina doblada y, en algunos, un dibujito."""
    im, d = lienzo(w, h)
    claro, medio, oscuro = PA[4 - tono], PA[3 - tono], PA[1]
    d.rectangle((0, 0, w - 1, h - 1), fill=medio)
    d.line((0, 0, w - 1, 0), fill=claro)
    d.line((0, 0, 0, h - 1), fill=claro)
    d.line((w - 1, 1, w - 1, h - 1), fill=oscuro)
    d.line((1, h - 1, w - 1, h - 1), fill=oscuro)
    d.polygon([(w - 4, h - 1), (w - 1, h - 4), (w - 1, h - 1)], fill=NADA)
    d.line((w - 4, h - 1, w - 1, h - 4), fill=oscuro)
    d.line((3, 4, w - 4, 4), fill=TINTA)
    y = 7
    if dibujo == 1:      # un slime
        c = w // 2
        d.rectangle((c - 3, 8, c + 2, 11), fill=(86, 140, 78, 255))
        d.line((c - 2, 7, c + 1, 7), fill=(120, 176, 98, 255))
        d.point([(c - 2, 9), (c + 1, 9)], fill=TINTA)
        y = 14
    elif dibujo == 2:    # una mena
        c = w // 2
        d.polygon([(c - 3, 11), (c - 1, 7), (c + 2, 8), (c + 3, 11)], fill=AC[2])
        d.point((c, 8), fill=AC[4])
        y = 14
    elif dibujo == 3:    # unas espadas cruzadas
        c = w // 2
        for k in (-1, 1):
            d.line((c - 3 * k, 6, c + 2 * k, 11), fill=AC[1])   # la hoja
            d.point([(c + 3 * k, 10), (c + k, 12)], fill=MA[0])   # la guarda
            d.point((c + 3 * k, 12), fill=MA[2])                  # el puño
        y = 15
    while y < h - 3:
        d.line((3, y, w - 4 - az.randint(0, w // 3), y), fill=PA[0])
        y += 2 if h < 16 else 3
    return im


def clavo(d, x, y):
    d.rectangle((x, y, x + 1, y + 1), fill=RO[2])
    d.point((x, y), fill=RO[3])


# Donde cuelga el papel que arrancan (esquina de arriba a la izquierda, en el tablon) y lo que mide.
HUECO = (86, 66)
NOTA = (16, 20)


def tablon():
    """Dos postes, tejadillo y corcho lleno de encargos. El hueco del que arrancan va vacio (papel_clavado.png encima)."""
    az = random.Random(5)
    im, d = lienzo(172, 124)
    for x in (12, 151):                               # los postes
        d.rectangle((x, 12, x + 8, 121), fill=MA[2])
        d.rectangle((x, 12, x + 1, 121), fill=MA[3])
        d.rectangle((x + 7, 12, x + 8, 121), fill=MA[0])
        for y in range(18, 120, 13):
            d.line((x + 3, y, x + 3, y + 6), fill=MA[1])
        d.rectangle((x - 2, 115, x + 10, 121), fill=MA[1])
        d.line((x - 2, 115, x + 10, 115), fill=MA[3])
    tabla(d, 16, 26, 155, 31, az)                     # el marco
    tabla(d, 16, 94, 155, 100, az)
    for x in (16, 150):
        d.rectangle((x, 26, x + 5, 100), fill=MA[2])
        d.line((x, 26, x, 100), fill=MA[4])
        d.line((x + 5, 32, x + 5, 94), fill=MA[0])
        for y in (28, 97):
            d.rectangle((x + 2, y, x + 3, y + 1), fill=AC[3])
    d.rectangle((22, 32, 149, 93), fill=CORCHO[1])    # el corcho
    for _ in range(760):
        d.point((az.randint(22, 149), az.randint(32, 93)), fill=az.choice(CORCHO))
    d.rectangle((22, 32, 149, 33), fill=(78, 50, 34, 255))
    d.rectangle((22, 32, 23, 93), fill=(92, 60, 40, 255))
    # los papeles: los de detras torcidos, los de delante derechos
    sitios = [(26, 37, 18, 22, 1, 0), (47, 35, 14, 16, 0, 1), (64, 36, 13, 13, 0, 2), (79, 40, 15, 19, 2, 1), (97, 36, 18, 20, 2, 0),
              (117, 35, 13, 15, 0, 1), (132, 37, 15, 21, 3, 0), (27, 63, 15, 18, 0, 1), (44, 55, 17, 22, 3, 0),
              (64, 60, 15, 18, 0, 2), (104, 61, 14, 17, 0, 1), (115, 54, 17, 21, 1, 0), (133, 62, 14, 18, 0, 1),
              (46, 80, 13, 11, 0, 2), (116, 78, 14, 13, 0, 2), (30, 83, 12, 9, 0, 0)]
    for i, (x, y, w, h, dib, tono) in enumerate(sitios):
        n = nota(w, h, az, dib, tono)
        for sy in range(h):                           # su sombra en el corcho
            for sx in range(w):
                if n.getpixel((sx, sy))[3] and x + sx + 1 < 150 and y + sy + 1 < 94:
                    im.putpixel((x + sx + 1, y + sy + 1), (84, 56, 38, 255))
        im.paste(n, (x, y), n)
        clavo(d, x + w // 2 - 1, y + 1)
    # el hueco: lo que tapaba el papel no ha perdido color, y la chincheta se queda
    x, y = HUECO
    d.rectangle((x, y, x + NOTA[0] - 1, y + NOTA[1] - 1), fill=(166, 124, 82, 255))
    d.line((x, y, x + NOTA[0] - 1, y), fill=CORCHO[2])
    d.polygon([(x + 5, y), (x + 10, y), (x + 9, y + 3), (x + 7, y + 2)], fill=PA[3])   # el trocito que se queda en la chincheta
    clavo(d, x + 7, y + 1)
    for k in range(4):                                # el tejadillo, a dos tablas con su alero
        tabla(d, 4 + 3 * (3 - k) - 3, 4 + k * 5, 167 - 3 * (3 - k) + 3, 8 + k * 5, az, 2 if k % 2 else 3)
    d.rectangle((4, 24, 167, 25), fill=MA[0])
    return contorno(im)


def papel_clavado():
    im = nota(NOTA[0], NOTA[1], random.Random(9), 3, 0)
    clavo(ImageDraw.Draw(im), 7, 1)
    return im


def papel_mano():
    """El mismo, ya arrancado: con la muesca de la chincheta."""
    im = nota(NOTA[0], NOTA[1], random.Random(9), 3, 0)
    d = ImageDraw.Draw(im)
    d.polygon([(5, 0), (10, 0), (9, 3), (7, 2)], fill=NADA)
    return contorno(im.crop((-1, -1, NOTA[0] + 1, NOTA[1] + 1)))


def papel_grande():
    """El de cerca, en el mostrador. Arriba y en medio queda limpio: ahi escribe el juego el piso y las horas."""
    az = random.Random(3)
    w, h = 104, 128
    im, d = lienzo(w, h)
    d.rectangle((2, 2, w - 3, h - 3), fill=PA[3])
    for _ in range(420):
        x, y = az.randint(3, w - 4), az.randint(3, h - 4)
        d.point((x, y), fill=az.choice([PA[4], PA[2], PA[3]]))
    d.rectangle((2, 2, w - 3, 3), fill=PA[4])
    d.rectangle((2, 2, 3, h - 3), fill=PA[4])
    d.rectangle((w - 4, 4, w - 3, h - 3), fill=PA[1])
    d.rectangle((4, h - 4, w - 3, h - 3), fill=PA[1])
    for x in range(2, w - 2):                          # cantos gastados
        if az.random() < .16:
            d.point((x, h - 3), fill=NADA)
        if az.random() < .10:
            d.point((x, 2), fill=NADA)
    for y in (43, 86):                                # los dobleces de haber estado plegado
        d.line((4, y, w - 5, y), fill=PA[2])
        d.line((4, y + 1, w - 5, y + 1), fill=PA[4])
    d.polygon([(46, 2), (58, 2), (56, 9), (52, 6), (49, 8)], fill=NADA)   # donde lo arrancaron
    for x0, x1 in ((9, w - 10),):                     # orla
        d.rectangle((x0, 12, x1, h - 11), outline=PA[0])
    for cx, cy in ((9, 12), (w - 10, 12), (9, h - 11), (w - 10, h - 11)):
        d.rectangle((cx - 1, cy - 1, cx + 1, cy + 1), fill=PA[0])
    for y in (64, 69, 74, 79):                        # renglones
        x = 16
        while x < w - 20 - (y % 3) * 9:
            largo = az.randint(4, 11)
            d.line((x, y, min(w - 17, x + largo), y), fill=TINTA if az.random() < .7 else PA[0])
            x += largo + 3
    d.line((16, 106, 46, 106), fill=PA[0])            # la firma
    for i in range(26):
        d.point((18 + i, 102 + round(2.4 * math.sin(i * .9) * (1 - i / 34))), fill=TINTA)
    return contorno(im)


def marca():
    """La tinta del sello: un aro con la espada y la escalera de la mazmorra. Con calvas, que no es un pegote."""
    az = random.Random(11)
    n = 39
    im, d = lienzo(n, n)
    c = n // 2
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - c, y - c)
            if 16.2 < r < 19.2 or 13.2 < r < 14.2:
                im.putpixel((x, y), RO[2])
    d.rectangle((c - 1, 8, c + 1, 24), fill=RO[2])       # la hoja
    d.point((c, 7), fill=RO[2])
    d.rectangle((c - 5, 24, c + 5, 25), fill=RO[2])      # la guarda
    d.rectangle((c - 1, 26, c + 1, 30), fill=RO[2])
    for k in range(3):                                   # escalones a los dos lados
        d.rectangle((c - 10 + k * 2, 15 + k * 3, c - 4, 16 + k * 3), fill=RO[2])
        d.rectangle((c + 4, 15 + k * 3, c + 10 - k * 2, 16 + k * 3), fill=RO[2])
    for _ in range(105):
        x, y = az.randint(0, n - 1), az.randint(0, n - 1)
        if im.getpixel((x, y))[3]:
            im.putpixel((x, y), az.choice([NADA, RO[1], RO[1], RO[3]]))
    return im


# TODO LO DEL MOSTRADOR SE VE DESDE ARRIBA, como el papel (17/12, el jefe: "tiene que tener logica en la perspectiva").
def disco(im, cx, cy, r, rampa, canto=2.0):
    """Algo redondo visto desde arriba: plano por dentro y con el canto iluminado arriba a la izquierda."""
    for y in range(im.height):
        for x in range(im.width):
            q = math.hypot(x - cx, y - cy)
            if q > r + .3:
                continue
            t = 2
            if q > r - canto:
                l = -((x - cx) + (y - cy)) / (q * 1.414)
                t = 4 if l > .55 else 3 if l > .05 else 1 if l > -.6 else 0
            im.putpixel((x, y), rampa[min(t, len(rampa) - 1)])


def dedo(im, puntos, g, rampa):
    """Un dedo: un tubo que sigue los puntos, con la luz de arriba a la izquierda."""
    for y in range(im.height):
        for x in range(im.width):
            mejor = None
            for (ax, ay), (bx, by) in zip(puntos, puntos[1:]):
                u = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
                dx, dy = x - ax - u * (bx - ax), y - ay - u * (by - ay)
                q = math.hypot(dx, dy)
                if mejor is None or q < mejor[0]:
                    mejor = (q, dx, dy)
            q, dx, dy = mejor
            if q > g:
                continue
            l = -(dx + dy) / (g * 1.414)
            t = 0 if q > g - 1 and l < .1 else 3 if l > .42 else 2 if l > -.35 else 1
            im.putpixel((x, y), rampa[t])


# El centro del disco dentro de sello.png: lo que cae justo encima de la marca.
SELLO_CENTRO = (37, 172)


def sello():
    """La mano que sella, desde arriba: el brazo viene del otro lado del mostrador y el mango apunta hacia nosotros."""
    cx, cy = SELLO_CENTRO
    im, d = lienzo(74, 204)
    disco(im, cx, cy, 27, MA, 3.4)                      # la base redonda; debajo, la goma, que no se ve
    d.ellipse((cx - 21, cy - 21, cx + 21, cy + 21), outline=MA[1])
    d.arc((cx - 20, cy - 20, cx + 20, cy + 20), 20, 80, fill=MA[3])
    mano = Image.new("RGBA", im.size, NADA)
    d = ImageDraw.Draw(mano)
    for x in range(25, 50):                             # la manga
        u = (x - 25) / 24
        t = 1 if u < .07 else 3 if u < .3 else 2 if u < .7 else 1 if u < .92 else 0
        d.line((x, 0, x, 116), fill=CU[t])
    for y in range(12, 112, 17):
        d.line((27, y, 35, y + 3), fill=CU[1])
        d.line((39, y + 7, 47, y + 4), fill=CU[0])
    d.rectangle((22, 114, 52, 123), fill=CU[2])
    d.rectangle((22, 114, 26, 123), fill=CU[3])
    d.line((22, 114, 52, 114), fill=CU[3])
    d.rectangle((48, 115, 52, 123), fill=CU[1])
    d.line((22, 123, 52, 123), fill=CU[0])
    for x in range(25, 51, 4):
        d.line((x, 118, x + 1, 118), fill=PA[1])
    # el dorso de la mano, de la muñeca a los nudillos
    d.polygon([(28, 124), (46, 124), (48, 135), (53, 146), (54, 158), (20, 158), (21, 146), (26, 135)], fill=PI[2])
    d.polygon([(28, 124), (31, 124), (29, 136), (25, 147), (24, 158), (20, 158), (21, 146), (26, 135)], fill=PI[3])
    d.polygon([(44, 124), (46, 124), (48, 135), (53, 146), (54, 158), (50, 158), (49, 147)], fill=PI[1])
    d.rectangle((28, 124, 46, 125), fill=PI[0])         # la sombra del puño de la manga
    for x0, y0, x1, y1 in ((32, 136, 29, 147), (37, 135, 36, 147), (42, 136, 44, 146)):   # tendones
        d.line((x0, y0, x1, y1), fill=PI[1])
    # LOS DEDOS abrazan el mango, cada uno con su linea: corazon por fuera, indice encima y el pulgar, que los cierra
    for puntos, g, u in (([(22, 155), (18, 166), (20, 177), (27, 184), (34, 186)], 4.4, [PI[0], PI[1], PI[1], PI[2]]),
            ([(25, 152), (23, 163), (25, 173), (31, 179), (40, 180)], 4.8, PI),
            ([(51, 152), (54, 162), (52, 171), (46, 177)], 5.4, PI)):
        dedo(mano, puntos, g + 1.1, [PI[0]] * 4)
        dedo(mano, puntos, g, u)
    d.line((21, 170, 25, 168), fill=PI[0])              # la falange del indice y la del pulgar
    d.line((51, 163, 57, 163), fill=PI[1])
    d.rectangle((43, 177, 46, 180), fill=(246, 214, 184, 255))   # la uña
    d.line((43, 181, 46, 181), fill=PI[1])
    d.polygon([(27, 150), (47, 150), (47, 158), (27, 158)], fill=PI[2])   # la piel entre el indice y el pulgar
    d.line((29, 150, 33, 153), fill=PI[1])
    d.line((46, 150, 42, 153), fill=PI[1])
    # el mango, de punta: solo se le ve la cabeza redonda
    disco(mano, cx, cy - 6, 10.4, [PI[0]] * 5, 1)
    disco(mano, cx, cy - 6, 9.4, [BORDE] * 5, 1)
    disco(mano, cx, cy - 6, 8.4, MA, 2.4)
    d.ellipse((cx - 5, cy - 11, cx + 5, cy - 1), outline=MA[1])
    d.ellipse((cx - 2, cy - 8, cx + 2, cy - 4), outline=MA[3])
    d.rectangle((cx - 4, cy - 12, cx - 2, cy - 11), fill=MA[4])
    for y in range(im.height):                          # la sombra de la mano sobre la madera del sello
        for x in range(im.width):
            if im.getpixel((x, y))[3] and x > 2 and y > 2 and mano.getpixel((x - 3, y - 3))[3]:
                im.putpixel((x, y), MA[0])
    im.alpha_composite(contorno(mano))
    return contorno(im)


def mostrador():
    """El mostrador visto desde arriba, a todo lo ancho: tablones, nudos, manchas y el canto de delante."""
    az = random.Random(21)
    w, h = 400, 230
    im, d = lienzo(w, h)
    y = 0
    k = 0
    while y < h:
        alto = (31, 27, 33, 29)[k % 4]
        t = (2, 1, 2, 2)[k % 4]
        d.rectangle((0, y, w, y + alto), fill=MA[t])
        d.line((0, y, w, y), fill=MA[t + 1])
        d.line((0, y + alto - 1, w, y + alto - 1), fill=MA[0])
        for _ in range(38):
            x, yy = az.randint(-10, w), az.randint(y + 3, y + alto - 4)
            largo = az.randint(10, 46)
            d.line((x, yy, x + largo, yy), fill=MA[t - 1] if az.random() < .65 else MA[t + 1])
        for _ in range(1 + k % 2):                     # nudos
            x, yy = az.randint(20, w - 20), y + alto // 2
            d.ellipse((x - 6, yy - 3, x + 6, yy + 3), fill=MA[t - 1])
            d.ellipse((x - 3, yy - 1, x + 3, yy + 1), fill=MA[0])
        junta = az.randint(60, w - 60)                 # donde acaba un tablon y empieza otro
        d.line((junta, y + 1, junta, y + alto - 2), fill=MA[0])
        for yy in (y + 6, y + alto - 8):
            for x in (junta - 5, junta + 4):
                d.rectangle((x, yy, x + 1, yy + 1), fill=AC[1])
                d.point((x, yy), fill=AC[3])
        y += alto
        k += 1
    return im


def tintero():
    """Desde arriba: la boca redonda del frasco, con la tinta dentro."""
    im, d = lienzo(32, 32)
    disco(im, 15, 15, 13.4, AC, 3)
    disco(im, 15, 15, 8.4, [AC[4], AC[4], AC[1], AC[0], AC[0]], 2)
    disco(im, 15, 15, 6.2, [(22, 20, 34, 255)] * 5, 1)
    d.line((11, 12, 14, 10), fill=(84, 88, 130, 255))      # el brillo de la tinta
    d.point((10, 14), fill=(84, 88, 130, 255))
    return contorno(im)


def pluma():
    """Tumbada en la madera, al lado del tintero."""
    im, d = lienzo(30, 62)
    d.polygon([(9, 42), (5, 31), (6, 18), (13, 7), (21, 2), (24, 10), (22, 24), (16, 36)], fill=PA[4])
    d.polygon([(9, 42), (21, 2), (24, 10), (22, 24), (16, 36)], fill=PA[2])
    for x0, y0, x1, y1 in ((5, 28, 10, 31), (7, 17, 13, 21), (23, 16, 18, 17), (20, 29, 16, 28)):   # cortes de las barbas
        d.line((x0, y0, x1, y1), fill=PA[0])
    d.line((5, 59, 9, 42), fill=PA[0])
    d.line((9, 42, 20, 4), fill=PA[0])
    d.line((4, 59, 5, 56), fill=BORDE)                     # la punta, manchada
    return contorno(im)


def vela():
    """Desde arriba: el plato con su asa y el redondel de cera. La llama la pone la escena, que se mueve."""
    im, d = lienzo(48, 42)
    d.ellipse((35, 14, 46, 26), outline=AC[1], width=3)
    d.arc((35, 14, 46, 26), 180, 300, fill=AC[3])
    disco(im, 19, 20, 18, AC, 3)
    disco(im, 19, 20, 13, [AC[1]] * 2 + [AC[1], AC[0], AC[0]], 1.5)
    disco(im, 19, 20, 9.6, [PA[0]] * 5, 1)
    disco(im, 19, 20, 8.6, [PA[2], PA[2], PA[3], PA[4], PA[4]], 2.4)
    d.ellipse((27, 25, 30, 27), fill=PA[2])                # una gota de cera que se ha escurrido
    disco(im, 19, 20, 5, [(255, 226, 150, 255)] * 5, 1)
    d.rectangle((19, 19, 20, 20), fill=BORDE)
    return contorno(im)


# LOS FONDOS. Se pintan mas grandes que la pantalla (320x180) y van centrados: en una ancha se ve mas sala, no un borde.
FONDO = (560, 260)


def iluminar(im, focos, sombra, pasos=6):
    """Luz por escalones, sin degradado: cada foco es (x, y, radio); 'sombra' es el color y lo oscuro que queda lejos."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            f = max(max(0, 1 - math.hypot(x - fx, (y - fy) * 1.25) / r) for fx, fy, r in focos)
            f = min(1, f * 1.7)
            a = (1 - math.ceil(f * pasos) / pasos) * sombra[3] / 255
            c = px[x, y]
            px[x, y] = tuple(round(c[i] * (1 - a) + sombra[i] * a) for i in range(3)) + (255,)
    return im


def sala():
    """La pared de entablado con vigas y el suelo de tablones. El suelo empieza 22 px por debajo del centro."""
    az = random.Random(8)
    w, h = FONDO
    im, d = lienzo(w, h)
    suelo = h // 2 + 22
    x = 0
    while x < w:                                       # entablado de pie
        ancho = az.randint(13, 18)
        t = az.choice([0, 1, 1])
        d.rectangle((x, 0, x + ancho, suelo), fill=[(66, 46, 38, 255), (76, 54, 43, 255)][t])
        d.line((x, 0, x, suelo), fill=(92, 67, 52, 255))
        d.line((x + ancho, 0, x + ancho, suelo), fill=(44, 30, 28, 255))
        for _ in range(7):
            y = az.randint(0, suelo - 10)
            xx = az.randint(x + 3, x + ancho - 3)
            d.line((xx, y, xx, y + az.randint(6, 24)), fill=(56, 39, 34, 255))
        x += ancho + 1
    for x in (w // 2 - 130, w // 2 + 120):             # dos postes
        d.rectangle((x, 0, x + 11, suelo), fill=MA[1])
        d.rectangle((x, 0, x + 1, suelo), fill=MA[3])
        d.rectangle((x + 10, 0, x + 11, suelo), fill=MA[0])
        for y in range(6, suelo, 19):
            d.line((x + 5, y, x + 5, y + 9), fill=MA[0])
    d.rectangle((0, suelo - 8, w, suelo), fill=MA[1])  # el rodapie
    d.line((0, suelo - 8, w, suelo - 8), fill=MA[3])
    d.line((0, suelo, w, suelo), fill=BORDE)
    y, alto, k = suelo + 1, 9, 0
    while y < h:                                       # tablones del suelo, mas anchos cuanto mas cerca
        t = (2, 1, 2)[k % 3]
        d.rectangle((0, y, w, y + alto), fill=MA[t])
        d.line((0, y, w, y), fill=MA[t + 1])
        d.line((0, y + alto - 1, w, y + alto - 1), fill=MA[0])
        for _ in range(26):
            xx, yy = az.randint(-10, w), az.randint(y + 2, y + alto - 3)
            d.line((xx, yy, xx + az.randint(8, 34), yy), fill=MA[t - 1])
        for xx in range(az.randint(10, 90), w, az.randint(90, 130)):
            d.line((xx, y + 1, xx, y + alto - 2), fill=MA[0])
            d.point([(xx - 3, y + alto // 2), (xx + 3, y + alto // 2)], fill=AC[1])
        y += alto
        alto += 2
        k += 1
    return iluminar(im, [(w // 2, h // 2 - 4, 250)], (16, 10, 18, 215))


def plaza():
    """El empedrado de la plaza, de dia: la noche va aparte (noche.png), encima de todos."""
    az = random.Random(4)
    w, h = FONDO
    GR = [(74, 72, 76, 255), (98, 95, 98, 255), (120, 116, 116, 255), (138, 134, 131, 255)]
    im, d = lienzo(w, h)
    d.rectangle((0, 0, w, h), fill=GR[0])
    y, k = -3, 0
    while y < h:
        x = -az.randint(0, 14)
        while x < w:
            a = az.randint(11, 19)
            t = az.choice([1, 1, 2, 2, 2, 3])
            d.rounded_rectangle((x, y, x + a - 2, y + 8), 2, fill=GR[t])
            d.line((x + 2, y, x + a - 4, y), fill=GR[min(3, t + 1)])
            d.line((x + 2, y + 8, x + a - 4, y + 8), fill=GR[max(0, t - 1)])
            if az.random() < .3:
                d.point((az.randint(x + 2, x + a - 4), az.randint(y + 2, y + 6)), fill=GR[t - 1])
            x += a
        y += 10
        k += 1
    return im


# Los postes con antorcha, del centro del fondo a su pie (los usa tambien la escena: anim_expedicion.gd).
POSTES = [(-78, 34), (78, 34)]


def noche():
    """Azul oscuro con los corros de luz de las dos antorchas, por escalones. Va por encima de los personajes."""
    w, h = FONDO
    im = Image.new("RGBA", FONDO)
    px = im.load()
    for y in range(h):
        for x in range(w):
            f = max(max(0, 1 - math.hypot(x - w // 2 - fx, (y - h // 2 - fy + 8) * 1.3) / 118) for fx, fy in POSTES)
            paso = math.ceil(min(1, f * 1.45) * 7) / 7
            px[x, y] = (12 + round(30 * paso), 14 + round(14 * paso), 38 - round(20 * paso), round(205 * (1 - paso * .82)))
    return im


PIEZAS = {"tablon": tablon, "papel_clavado": papel_clavado, "papel_mano": papel_mano, "papel_grande": papel_grande,
          "marca": marca, "sello": sello, "mostrador": mostrador, "tintero": tintero, "pluma": pluma, "vela": vela, "sala": sala, "plaza": plaza, "noche": noche}


def ampliar(im, k):
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def main():
    os.makedirs(DESTINO, exist_ok=True)
    os.makedirs(HOJA, exist_ok=True)
    p = {n: f() for n, f in PIEZAS.items()}
    for n, im in p.items():
        im.save("%s/%s.png" % (DESTINO, n))
    # BOCETO del plano del sello, a la medida de la pantalla (384x216)
    bo = p["mostrador"].crop((0, 0, 384, 216))
    def pon(n, x, y, sombra=3):
        im = p[n]
        if sombra:
            s = Image.new("RGBA", im.size, (20, 10, 8, 110))
            s.putalpha(im.getchannel("A").point(lambda a: 110 if a else 0))
            bo.alpha_composite(s, (x + sombra, y + sombra))
        bo.alpha_composite(im, (x, y))
    pon("papel_grande", 140, 50, 2)
    pon("tintero", 284, 60)
    pon("pluma", 318, 64, 2)
    pon("vela", 62, 56)
    limpio = bo.copy()
    mx, my = 197 + 19, 125 + 19                       # el centro de la marca
    cx, cy = SELLO_CENTRO
    pon("sello", mx - cx - 1, my - cy - 34, 12)       # bajando
    a = bo
    bo = limpio.copy()
    pon("sello", mx - cx - 1, my - cy - 1, 2)         # el golpe
    b = bo
    bo = limpio
    pon("marca", 197, 125, 0)                         # y lo que deja
    tira = Image.new("RGBA", (384, 216 * 3 + 8), (20, 18, 26, 255))
    for i, x in enumerate((a, b, bo)):
        tira.paste(x, (0, i * 220))
    ampliar(tira, 3).save(HOJA + "/boceto_sello.png")
    hoja = Image.new("RGBA", (330, 270), (62, 62, 74, 255))
    t = p["tablon"].copy()
    t.alpha_composite(p["papel_clavado"], HUECO)
    for im, x, y in ((t, 4, 4), (p["tablon"], 4, 140), (p["papel_mano"], 186, 8), (p["marca"], 212, 6), (p["sello"].crop((0, 74, 74, 204)), 254, 0),
                     (p["papel_grande"], 186, 136), (p["tintero"], 180, 50), (p["pluma"], 230, 66), (p["vela"], 178, 88)):
        hoja.alpha_composite(im, (x, y))
    ampliar(hoja, 4).save(HOJA + "/HOJA_piezas.png")


if __name__ == "__main__":
    main()

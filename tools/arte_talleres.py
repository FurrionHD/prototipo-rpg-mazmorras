# LAS MESAS Y HERRAMIENTAS de las animaciones de crear (15/12): scripts/ui/taller/anim_{forja,carpinteria,costura}.gd.
#   python tools/arte_talleres.py   -> assets/sprites/taller/*.png
# 1 px de aqui = 1 px de arte (la animacion lo amplia todo a la vez). Contorno oscuro UNA vez y por fuera.
from PIL import Image, ImageDraw

BORDE = (20, 18, 26, 255)
AC = [(52, 55, 68, 255), (78, 83, 100, 255), (112, 119, 138, 255), (158, 166, 184, 255), (206, 213, 226, 255)]
MA = [(58, 36, 26, 255), (86, 54, 36, 255), (118, 77, 48, 255), (152, 104, 64, 255), (188, 138, 88, 255)]


def contorno(im):
    out = im.copy()
    for y in range(im.height):
        for x in range(im.width):
            if im.getpixel((x, y))[3]:
                continue
            if any(0 <= x + a < im.width and 0 <= y + b < im.height and im.getpixel((x + a, y + b))[3]
                   for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), BORDE)
    return out


def yunque():
    im = Image.new("RGBA", (88, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # el tocon: corteza por columnas, tapa clara con sus anillos, dos aros de hierro
    for x in range(22, 67):
        u = (x - 22) / 44
        t = 3 if u < .12 else 2 if u < .45 else 1 if u < .8 else 0
        if x % 7 == 3:
            t = max(0, t - 1)
        d.line((x, 37, x, 57 - (1 if x in (22, 66) else 0)), fill=MA[t])
    d.rectangle((24, 34, 64, 37), fill=MA[4])
    d.line((28, 36, 60, 36), fill=MA[3])
    for y in (43, 53):
        for x in range(22, 67):
            u = (x - 22) / 44
            d.line((x, y, x, y + 1), fill=AC[3 if u < .12 else 2 if u < .5 else 1 if u < .82 else 0])
    # el pie y la cintura
    d.polygon([(27, 34), (30, 30), (58, 30), (61, 34)], fill=AC[1])
    d.line((30, 30, 58, 30), fill=AC[2])
    d.polygon([(34, 29), (37, 23), (37, 19), (52, 19), (52, 23), (55, 29)], fill=AC[1])
    d.polygon([(34, 29), (37, 23), (37, 19), (41, 19), (41, 24), (39, 29)], fill=AC[2])
    d.polygon([(49, 19), (52, 19), (52, 23), (55, 29), (51, 29), (49, 24)], fill=AC[0])
    # el cuerpo, con el cuerno a la izquierda
    d.rectangle((24, 8, 80, 18), fill=AC[2])
    d.polygon([(24, 8), (24, 17), (14, 14), (7, 11), (2, 8)], fill=AC[2])
    d.polygon([(24, 13), (24, 18), (16, 15), (9, 12)], fill=AC[1])
    d.rectangle((24, 15, 80, 18), fill=AC[1])
    d.line((25, 18, 80, 18), fill=AC[0])
    d.rectangle((76, 9, 80, 18), fill=AC[1])
    d.rectangle((24, 6, 80, 8), fill=AC[4])
    d.rectangle((24, 8, 80, 9), fill=AC[3])
    d.line((4, 8, 24, 8), fill=AC[4])
    d.rectangle((70, 6, 72, 7), fill=AC[0])   # el agujero de la mesa
    for p in ((31, 12), (45, 13), (63, 11), (54, 14)):   # mellas de uso
        d.line((p[0], p[1], p[0] + 2, p[1]), fill=AC[1])
    return contorno(im)


def martillo():
    # el mango sale a la derecha; gira por su punta derecha (62, 12). La cara que golpea, abajo.
    im = Image.new("RGBA", (64, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((14, 11, 61, 14), fill=MA[2])
    d.line((14, 11, 61, 11), fill=MA[4])
    d.line((14, 14, 61, 14), fill=MA[0])
    for x in range(46, 61, 3):
        d.line((x, 11, x + 1, 14), fill=MA[1])
    d.rectangle((4, 3, 15, 21), fill=AC[2])
    d.rectangle((4, 3, 6, 21), fill=AC[3])
    d.rectangle((13, 3, 15, 21), fill=AC[1])
    d.rectangle((3, 19, 16, 23), fill=AC[2])
    d.rectangle((3, 19, 5, 23), fill=AC[4])
    d.rectangle((14, 19, 16, 23), fill=AC[0])
    d.line((3, 23, 16, 23), fill=AC[1])
    d.line((5, 3, 14, 3), fill=AC[4])
    d.rectangle((4, 10, 15, 10), fill=AC[1])
    return contorno(im)


def mesa(d, x0, x1, y, abajo):
    """Tablero grueso con vetas y dos patas con su travesaño."""
    d.rectangle((x0, y, x1, y + 1), fill=MA[4])
    d.rectangle((x0, y + 2, x1, y + 3), fill=MA[3])
    d.rectangle((x0, y + 4, x1, y + 8), fill=MA[2])
    d.line((x0, y + 8, x1, y + 8), fill=MA[0])
    for x in range(x0 + 5, x1 - 8, 17):
        d.line((x, y + 5, x + 8, y + 5), fill=MA[1])
        d.line((x + 6, y + 7, x + 12, y + 7), fill=MA[1])
    d.rectangle((x0 + 4, y + 9, x1 - 4, y + 13), fill=MA[0])
    for x in (x0 + 6, x1 - 13):
        d.rectangle((x, y + 9, x + 7, abajo), fill=MA[2])
        d.rectangle((x, y + 9, x + 1, abajo), fill=MA[3])
        d.rectangle((x + 6, y + 9, x + 7, abajo), fill=MA[0])
    d.rectangle((x0 + 14, abajo - 11, x1 - 14, abajo - 8), fill=MA[1])
    d.line((x0 + 14, abajo - 11, x1 - 14, abajo - 11), fill=MA[2])


def banco():
    im = Image.new("RGBA", (104, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    mesa(d, 10, 100, 6, 57)
    # el tornillo de banco, a la izquierda
    d.rectangle((2, 5, 9, 18), fill=MA[2])
    d.rectangle((2, 5, 3, 18), fill=MA[4])
    d.rectangle((8, 5, 9, 18), fill=MA[1])
    d.rectangle((4, 12, 13, 13), fill=AC[3])
    d.line((1, 9, 1, 17), fill=AC[2])
    # la sierra, colgada bajo el tablero
    d.polygon([(40, 20), (66, 20), (66, 22), (40, 27)], fill=AC[3])
    d.line((40, 20, 66, 20), fill=AC[4])
    for x in range(41, 66, 2):
        d.point((x, 27 - int((x - 40) * 5 / 26)), fill=AC[1])
    d.rectangle((66, 18, 72, 25), fill=MA[3])
    d.rectangle((68, 20, 70, 23), fill=(0, 0, 0, 0))
    return contorno(im)


def costura():
    im = Image.new("RGBA", (104, 60), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    mesa(d, 10, 100, 6, 57)
    CU = [(74, 40, 26, 255), (104, 58, 34, 255), (140, 82, 46, 255), (176, 112, 66, 255)]
    # la piel que cuelga por delante
    d.polygon([(30, 6), (72, 6), (70, 20), (64, 24), (58, 20), (50, 26), (42, 21), (35, 24), (32, 18)], fill=CU[2])
    d.rectangle((30, 6, 72, 8), fill=CU[3])
    d.line((36, 11, 38, 20), fill=CU[1])
    d.line((54, 11, 53, 21), fill=CU[1])
    d.line((66, 10, 65, 20), fill=CU[1])
    # el carrete, a la derecha
    d.rectangle((86, -1, 95, 0), fill=MA[4])
    d.rectangle((86, 4, 95, 5), fill=MA[3])
    d.rectangle((87, 0, 94, 4), fill=(226, 210, 170, 255))
    for x in (88, 90, 92):
        d.line((x, 0, x, 4), fill=(186, 166, 122, 255))
    # unas tijeras
    d.line((14, 5, 22, 5), fill=AC[4])
    d.line((14, 4, 18, 5), fill=AC[3])
    d.rectangle((22, 4, 24, 5), fill=AC[1])
    return contorno(im)


def cepillo():
    # la suela abajo (fila 13); anda hacia la derecha
    im = Image.new("RGBA", (30, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((2, 7, 27, 13), fill=MA[3])
    d.line((2, 7, 27, 7), fill=MA[4])
    d.rectangle((2, 11, 27, 12), fill=MA[2])
    d.line((2, 13, 27, 13), fill=AC[3])
    d.polygon([(3, 7), (4, 2), (7, 2), (9, 7)], fill=MA[2])          # la empuñadura
    d.line((4, 2, 3, 7), fill=MA[4])
    d.rectangle((21, 3, 24, 6), fill=MA[2])                            # el pomo
    d.line((21, 3, 23, 3), fill=MA[4])
    d.polygon([(12, 7), (10, 1), (12, 1), (15, 7)], fill=AC[3])       # la cuchilla
    d.line((10, 1, 12, 7), fill=AC[4])
    return contorno(im)


def mazo():
    # como el martillo: gira por (62, 12) y golpea con la cara de abajo
    im = Image.new("RGBA", (64, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((16, 11, 61, 14), fill=MA[1])
    d.line((16, 11, 61, 11), fill=MA[3])
    d.line((16, 14, 61, 14), fill=MA[0])
    d.rectangle((2, 1, 18, 24), fill=MA[3])
    d.rectangle((2, 1, 5, 24), fill=MA[4])
    d.rectangle((15, 1, 18, 24), fill=MA[2])
    for y in (6, 18):
        d.rectangle((2, y, 18, y + 1), fill=MA[1])
    d.line((8, 2, 8, 23), fill=MA[2])
    d.line((12, 8, 12, 16), fill=MA[2])
    d.line((3, 24, 18, 24), fill=MA[1])
    return contorno(im)


if __name__ == "__main__":
    for f in (yunque, martillo, banco, costura, cepillo, mazo):
        f().save("assets/sprites/taller/%s.png" % f.__name__)

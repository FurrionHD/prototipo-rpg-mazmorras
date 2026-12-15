# EL YUNQUE GRANDE Y EL MARTILLO de la animacion de forjar (15/12): scripts/ui/taller/anim_forja.gd.
#   python tools/arte_taller_forja.py   -> assets/sprites/taller/{yunque,martillo}.png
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


if __name__ == "__main__":
    yunque().save("assets/sprites/taller/yunque.png")
    martillo().save("assets/sprites/taller/martillo.png")

# Los PASOS del tomo para el gacha de los libros (09/12, el jefe: "va como a 2 fps, no se nota la animacion ni la
# pasada de paginas"). Cada movimiento en muchos dibujos, cada uno dibujado a su tamaño (nunca un dibujo ampliado):
#   sale_0..7    el lomo se viene hacia ti (crece)
#   gira_0..9    de lomo a tapa, en perspectiva
#   cerca_0..7   la tapa se acerca
#   abre_0..9    la tapa gira sobre el lomo y se tumba a la izquierda (lienzo fijo: el del libro abierto)
#   pasa_0..7    una hoja de la derecha pasa a la izquierda (lienzo fijo; el juego la repite en bucle)
# Lo llama arte_gacha_libros.hornear(). Lo que el juego tiene que saber sale en N_* (copiarlo a gacha_ritual.gd).
import math

from PIL import Image

N_SALE, N_GIRA, N_CERCA, N_ABRE, N_PASA = 8, 10, 8, 10, 8
LIBRO = (64, 90)   # una pagina del libro abierto (ancho, alto)


def _suave(u):
    return u * u * (3 - 2 * u)


def piezas(A, tw, th):
    """A = el modulo arte_gacha_libros (sus dibujos); tw, th = el lomo en su sitio."""
    p = {}
    for k in range(N_SALE):   # de 1,05 a 1,8 veces el lomo
        s = 1.05 + 0.75 * k / (N_SALE - 1)
        p["sale_%d" % k] = A.lomo_suelto(int(round(tw * s)), int(round(th * s)))
    for k in range(N_GIRA):   # lomo de 16 x 52 a tres cuartos casi de cara, creciendo un poco
        u = (k + 1) / (N_GIRA + 1)
        h = int(round(52 + 8 * u))
        p["gira_%d" % k] = A.tres_cuartos(int(round(h * 0.31)), h, 0.08 + 0.9 * u)
    for k in range(N_CERCA):   # la tapa de 60 a 90 de alto
        h = int(round(60 + 30 * _suave(k / (N_CERCA - 1))))
        p["cerca_%d" % k] = A.tapa(int(round(h * LIBRO[0] / LIBRO[1])), h)
    w, h = LIBRO
    abierto = A.abierto(w, h, 1)
    lomo_x = 4 + w
    izq = abierto.crop((0, 0, lomo_x, abierto.height))
    der = abierto.crop((lomo_x, 0, abierto.width, abierto.height))
    tapa = A.tapa(w, h)
    for k in range(N_ABRE):
        ang = math.pi * _suave((k + 1) / N_ABRE)
        c = math.cos(ang)
        img = Image.new("RGBA", abierto.size, (0, 0, 0, 0))
        img.alpha_composite(der, (lomo_x, 0))
        if c > 0:   # la tapa aun por la derecha, de canto
            ancho = max(2, int(round(tapa.width * c)))
            img.alpha_composite(tapa.resize((ancho, tapa.height), Image.NEAREST), (lomo_x - 1, 1))
        else:       # ya por la izquierda: se ve su cara de dentro con la primera hoja
            ancho = max(2, int(round(izq.width * -c)))
            img.alpha_composite(izq.resize((ancho, izq.height), Image.NEAREST), (lomo_x - ancho, 0))
        p["abre_%d" % k] = img
    hoja = der.crop((0, 2, w + 2, h + 6))   # la pagina de la derecha suelta (con su texto)
    dorso = hoja.transpose(Image.FLIP_LEFT_RIGHT)
    for k in range(N_PASA):
        ang = math.pi * (k + 0.5) / N_PASA
        c = math.cos(ang)
        sube = int(round(3 * math.sin(ang)))   # la hoja se levanta un poco al pasar
        img = abierto.copy()
        if abs(c) < 0.06:   # de canto: una raya de papel
            for y in range(4 - sube, 4 + h - 2 - sube):
                img.putpixel((lomo_x, y), A.PAPEL[0])
        elif c > 0:
            ancho = max(1, int(round(hoja.width * c)))
            img.alpha_composite(_sombreada(hoja.resize((ancho, hoja.height), Image.NEAREST), c), (lomo_x, 2 - sube))
        else:
            ancho = max(1, int(round(dorso.width * -c)))
            img.alpha_composite(_sombreada(dorso.resize((ancho, dorso.height), Image.NEAREST), -c), (lomo_x - ancho, 2 - sube))
        p["pasa_%d" % k] = img
    return p


def _sombreada(img, c):
    """Cuanto mas de canto, mas oscura (a escalones: 3 tonos)."""
    k = 1.0 if c > 0.66 else (0.86 if c > 0.33 else 0.72)
    if k == 1.0:
        return img
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = (int(r * k), int(g * k), int(b * k), a)
    return img

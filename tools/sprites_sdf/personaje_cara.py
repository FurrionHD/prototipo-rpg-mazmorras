# ============================================================
#  personaje_cara.py -- LOS OJOS Y LA BOCA DEL PERSONAJE 3D, COMO SELLOS DE PIXELES (18/12/2026).
#  El jefe: "le ocurren cosas raras en los ojos... como con los slimes, que los ojos van por separado". Un ojo a este
#  tamaño son 2-3 pixeles y pintado en 3D cambia de forma en cada fotograma. Asi que la cabeza se pinta SIN cara y aqui
#  se estampa encima un dibujo FIJO en el punto donde cae la cara en ese fotograma: lo mismo que hace el juego con el
#  jugador de hoy (scripts/fx/cara_sprites.gd y boca_sprites.gd, cuyos dibujos se copian tal cual: son los que se eligen
#  en el creador de personajes). Reglas de alli: de perfil UN solo ojo; de espaldas, nada.
# ============================================================
import numpy as np
from sdf_comun import a_pantalla, aplica, giro_de

# Los dibujos de cara_sprites.gd / boca_sprites.gd (de arriba abajo; el del ojo IZQUIERDO de la pantalla se refleja).
OJOS = {
    "puntos": ["LL", "II"], "chibi": ["HL", "II", "LL"], "linea": ["LIL"], "serios": ["LLL", "III"],
    "cansados": ["LLL", "IPI"], "felices": [".I.", "I.I"], "enfadados": ["..L", "LLI", ".II"],
    "grandes": [".LL.", "LHII", ".IP."], "altivos": ["LLLL", "WHII", ".II."],
}
BOCAS = {
    "recta": ["BBB"], "sonrisa": ["B..B", ".BB."], "abierta": ["BBBB", "BDDB", ".BB."], "o": ["BB", "BB"],
    "lengua": ["BBBB", ".TT."], "media": ["...B", "BBB."], "triste": [".BB.", "B..B"],
}
import personaje_cara_extra as _extra   # (18/12 noche) los nuevos, en su archivo
OJOS.update(_extra.OJOS)
BOCAS.update(_extra.BOCAS)
LINEA = (0.13, 0.09, 0.11)
COLORES = {"L": LINEA, "W": (0.96, 0.96, 0.98), "H": (1.0, 1.0, 1.0), "B": (0.40, 0.18, 0.18),
           "D": (0.45, 0.10, 0.14), "T": (0.90, 0.48, 0.52)}

# Donde estan en la cabeza (en reposo, colgados del hueso de la cabeza): sobre la piel de delante.
OJO = np.array((1.3, 3.4, 18.1))
BOCA = np.array((0.0, 3.5, 16.55))
ESPALDAS = (3, 4, 5)     # NE, N, NO: la nuca
PERFIL = (2, 6)          # E, O
TRES_CUARTOS = (1, 7)    # SE, SO


def _estrechar(dibujo, por_izq):
    # (el jefe: "no los puedes dibujar igual de frente que de medio lado, las perspectivas no funcionan asi") de 3/4 lo
    # que se aleja se ve MAS ESTRECHO: se le quitan columnas por el lado que se va (por_izq = el de la izquierda)
    w = len(dibujo[0])
    if w < 2:
        return dibujo
    quita = max(1, int(round(w * 0.35)))
    return [f[quita:] if por_izq else f[:w - quita] for f in dibujo]


def _sello(px, x0, y0, dibujo, colores, espejo):
    alto, ancho = px.shape[0], px.shape[1]
    for j, fila in enumerate(dibujo):
        f = fila[::-1] if espejo else fila
        for i, ch in enumerate(f):
            if ch == '.' or ch not in colores:
                continue
            x, y = x0 + i, y0 + j
            if 0 <= x < ancho and 0 <= y < alto and px[y, x, 3] > 0:   # solo sobre la piel que se ve
                px[y, x, :3] = [int(c * 255) for c in colores[ch]]


def estampar(img, mo, X, dir_i, ojos="chibi", boca="recta", iris=(0.28, 0.48, 0.80)):
    """Pone los ojos y la boca en 'img' (el fotograma ya pintado de la cabeza sin cara)."""
    if dir_i in ESPALDAS:
        return img
    px = np.array(img)
    col = dict(COLORES)
    col["I"] = iris
    col["P"] = tuple(c * 0.48 for c in iris)
    ca, sa = giro_de(dir_i)
    # Hacia donde cae cada ojo: el mas cercano a la camara es el que tiene mas 'y' girada (la camara mira desde +Y).
    puestos = []
    for s in (-1, 1):
        p = aplica(X['cabeza'], OJO * np.array((s, 1, 1)))
        cerca = -p[0] * sa + p[1] * ca
        puestos.append((cerca, s, a_pantalla(mo, p, dir_i)))
    if dir_i in PERFIL:
        puestos = [max(puestos)]
    izq = min(q[2][0] for q in puestos)
    lejos = min(puestos)                     # el ojo que se aleja de la camara
    lejos_izq = lejos[2][0] == izq           # el lado por donde se va la cara
    for cerca, s, (x, y) in puestos:
        espejo = len(puestos) == 2 and x == izq
        d = [f[::-1] for f in OJOS[ojos]] if espejo else OJOS[ojos]
        if dir_i in TRES_CUARTOS and (cerca, s) == lejos[:2]:
            d = _estrechar(d, lejos_izq)
        x0 = int(round(x - len(d[0]) / 2.0)); y0 = int(round(y - len(d) / 2.0))
        _sello(px, x0, y0, d, col, False)
    if boca and dir_i not in PERFIL:
        b = BOCAS[boca]
        if dir_i in TRES_CUARTOS:
            b = _estrechar(b, lejos_izq)
        x, y = a_pantalla(mo, aplica(X['cabeza'], BOCA), dir_i)
        _sello(px, int(round(x - len(b[0]) / 2.0)), int(round(y - len(b) / 2.0)), b, col, False)
    from PIL import Image
    return Image.fromarray(px, 'RGBA')

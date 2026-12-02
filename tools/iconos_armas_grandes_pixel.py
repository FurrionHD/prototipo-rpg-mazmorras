# ============================================================
#  iconos_armas_grandes_pixel.py -- LOS ICONOS DE LAS TRES ARMAS GRANDES: martillo, hacha y mandoble (02/12, memorias
#  arboles-martillo, arboles-hacha, arboles-mandoble y estado-02-12-fin). Mismo estilo y piezas que los de la daga, la maza
#  y la espada larga (tools/iconos_habilidades_pixel.py): 12 x 12, contorno oscuro que sale solo, sombra, medio, luz y brillo.
#
#  Ideas aprobadas por el jefe (02/12): en los NODOS, el dibujo de su habilidad + una marca pequeña de lo que hace; los
#  comunes (Recarga corta, Golpe barato, Lento, Sangrado, Derribado) comparten marca entre armas. Y un SELLO por arma para
#  su esencia: martillo = la GRIETA en el suelo, hacha = el CORAZON a medio llenar (perder y recuperar vida), mandoble =
#  los 3 PUNTITOS del Impulso.
#
#  Uso: python tools/iconos_armas_grandes_pixel.py [--abrir]           -> Desktop/iconos_habilidades/lamina_armas_grandes.png
#       python tools/iconos_armas_grandes_pixel.py --nodos [--abrir]   -> .../lamina_nodos_<arma>.png (las tres)
#       python tools/iconos_armas_grandes_pixel.py --hornear           -> assets/ui/habilidades/ (SOLO tras su visto bueno)
# ============================================================
import os
import subprocess
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import (Lienzo, _n, icono, rc, RELOJ, PIE, SILUETA, GOTA)  # noqa: E402,F401
import iconos_estoque_pixel  # noqa: E402,F401  (sus colores de mas: c/C presteza, b/B guardia, u/U nervios, x/X marca)
import iconos_maza_pixel as maza  # noqa: E402,F401  (sus colores de mas: j/J Derribado, f/z Fortaleza; y sus piezas)
from iconos_maza_pixel import estrellas, cargas, barra_atras, onda, grito, cabeza, lento, fortaleza, menos, mas  # noqa: E402,F401
from iconos_espada_larga_pixel import larga  # noqa: E402

# colores de mas (el PAL es comun: se añaden, no se pisan)
base.PAL.update({
    'T': (150, 120, 88), 'D': (92, 70, 50),        # el SUELO (tierra y piedra) y sus grietas
    'Y': (255, 150, 50), 'Z': (170, 74, 20),       # el IMPULSO del mandoble (naranja vivo)
})

ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrr"]
ENEMIGO_C = [".r.", "rrr", "rrr"]   # el mas chico, para meter varios
FIGURA = ["..r..", ".rrr.", "rrrrr", ".r.r.", ".r.r."]   # un enemigo pequeño CON PIERNAS (Segar)
CORAZON = [".rr.rr.", "rpprrrr", "rprrrrR", ".rrrrR.", "..rrR..", "...R..."]
# el hacha dibujada a mano (de pie, filo a la izquierda, cabeza arriba): con un disco salia una bola
HACHA_V = [
    "....dh.",
    ".wlmdh.",
    "wllmdh.",
    "wllmdh.",
    "wllmdh.",
    ".wlmdh.",
    "....dh.",
    ".....h.",
    ".....H.",
    ".....h.",
    ".....a.",
]
HACHA_G = [   # la grande (Hachazo brutal)
    ".....dh",
    "..wlmdh",
    ".wllmdh",
    "wlllmdh",
    "wlllmdh",
    "wlllmdh",
    ".wllmdh",
    "..wlmdh",
    ".....dh",
    "......h",
    "......H",
    "......a",
]


# ------------------------------------------------------------------ piezas
def _dir(x0, y0, x1, y1):
    return (1 if x1 > x0 else -1 if x1 < x0 else 0), (1 if y1 > y0 else -1 if y1 < y0 else 0)


def martillo(L, x0, y0, x1, y1, ancho=2, largo=1):
    """Un martillo de guerra del pomo (x0,y0) a la cabeza (x1,y1): mango largo y una cabeza CUADRADA de hierro, cruzada.
    Solo en horizontal o vertical (en diagonal la cabeza sale rota)."""
    L.linea(x0, y0, x1, y1, ['H', 'h', 'h', 'h'])
    L.px(x0, y0, 'a')
    dx, dy = _dir(x0, y0, x1, y1)
    px_, py_ = -dy, dx   # lo perpendicular al mango
    for s in range(-1, largo + 1):          # a lo largo del mango (la cabeza tiene grosor)
        for t in range(-ancho, ancho + 1):  # a lo ancho (la cabeza es mas ancha que el mango)
            c = 'm'
            if t == -ancho or s == -1:
                c = 'l'
            if t == ancho or s == largo:
                c = 'd'
            L.px(x1 + s * dx + t * px_, y1 + s * dy + t * py_, c)
    L.px(x1 - dx - ancho * px_, y1 - dy - ancho * py_, 'w')


def hacha_v(L, x, y, abajo=False, espejo=False, grande=False):
    """El hacha de pie; abajo = la cabeza abajo (cayendo); espejo = el filo a la derecha."""
    f = HACHA_G if grande else HACHA_V
    if abajo:
        f = f[::-1]
    if espejo:
        f = [r[::-1] for r in f]
    L.filas(x, y, f)


def mandoble(L, x0, y0, x1, y1):
    """El mandoble: la espada larga de dos manos (la pieza de la espada larga)."""
    larga(L, x0, y0, x1, y1)


def suelo(L, y, x0=0, x1=11):
    L.linea(x0, y, x1, y, ['T'])
    if y + 1 <= 11:
        L.linea(x0, y + 1, x1, y + 1, ['D'])


def grieta(L, x, y, filas=None):
    """EL SELLO DEL MARTILLO: la grieta en el suelo (zigzag oscuro)."""
    L.filas(x, y, filas or ["TTkTTT", "TDDkDT", "DDDDkD"])


def corazon(L, x, y, lleno=0.5):
    """EL SELLO DEL HACHA: el corazon a medio llenar. 'lleno' de 0 (vacio, gris) a 1 (lleno, rojo); se llena desde abajo."""
    alto = len(CORAZON)
    vacias = int(round(alto * (1.0 - lleno)))
    filas = [rc([f], {'r': 'S', 'p': 's', 'R': 'S'})[0] if j < vacias else f for j, f in enumerate(CORAZON)]
    L.filas(x, y, filas)


def impulso(L, x, y, llenas=3, total=3, vertical=False):
    """EL SELLO DEL MANDOBLE: los puntitos del Impulso (2 x 2), llenos en naranja."""
    for k in range(total):
        c, s = ('Y', 'Z') if k < llenas else ('S', 'S')
        xx, yy = (x, y + k * 3) if vertical else (x + k * 3, y)
        L.filas(xx, yy, [c + c, s + s])


def raja(L, x0, y0, x1, y1):
    """Una herida abierta (raja roja con su borde oscuro)."""
    L.linea(x0, y0, x1, y1, ['p', 'r', 'r', 'R'])


def tajo_sangre(L, x0, y0, x1, y1):
    L.linea(x0, y0, x1, y1, ['w', 'p', 'r', 'R'])


# ------------------------------------------------------------------ EL MARTILLO: 5 habilidades
def golpe_sismico():
    """El martillo clavado en el suelo y el anillo de grietas alrededor."""
    L = Lienzo()
    onda(L, 6.0, 10.5, 5.5, 'l')
    L.filas(0, 10, ["TTkTTTTTTkTT", "DkDDkDDkDDkD"])
    L.filas(0, 8, ["D..........D"])
    martillo(L, 6, 0, 6, 8, ancho=2, largo=1)
    return L.hecho()


def onda_expansiva():
    """El martillo de lado y 3 arcos que se abren en cono."""
    L = Lienzo()
    martillo(L, 0, 6, 3, 6, ancho=2, largo=1)
    for k, c in enumerate(['w', 'l', 's']):
        L.arco(4.5, 6.5, 3.4 + 2.4 * k, -40, 40, [c], paso=5)
    return L.hecho()


def rompecorazas():
    """El peto partido en dos, con esquirlas que saltan."""
    L = Lienzo()
    L.filas(1, 2, ["mm....mm.", "mlmm.mmmd", "mlmmmmmmd", "mlmmmmmmd", ".lmmmmmd.", ".lmmmmmd.", ".mmmmmmd.", "..ddddd.."])
    L.linea(5, 3, 4, 5, ['k'])
    L.linea(4, 5, 6, 7, ['k'])
    L.linea(6, 7, 5, 9, ['k'])
    L.px(5, 10, 'k')
    L.filas(10, 0, [".w", "w."])
    L.filas(0, 0, ["w."])
    L.px(11, 4, 'l')
    return L.hecho()


def martillo_de_guerra():
    """El martillo en alto, brillando de carga, y la flecha que dice que va a caer."""
    L = Lienzo()
    L.disco(4.5, 3.0, 3.6, 'E', luz='w', sombra='F')
    martillo(L, 4, 11, 4, 2, ancho=2, largo=1)
    L.filas(8, 4, [".w.", ".w.", ".w.", "www", ".w."])
    return L.hecho()


def temblor():
    """El suelo que tiembla: la onda en zigzag y las piedras que saltan."""
    L = Lienzo()
    L.filas(0, 0, ["......TT....",
                   "......DD....",
                   "......s.....",
                   ".TT...s.....",
                   ".DD.......TT",
                   ".s........DD",
                   ".s.........s",
                   "............",
                   "w..w..w..w..",
                   ".ll.ll.ll.ll",
                   "TTTTTTTTTTTT",
                   "DDkDDDDDkDDD"])
    return L.hecho()


MARTILLO = [
    ("golpe_sismico", "Golpe sísmico", golpe_sismico),
    ("onda_expansiva", "Onda expansiva", onda_expansiva),
    ("rompecorazas", "Rompecorazas", rompecorazas),
    ("martillo_de_guerra", "Martillo de guerra", martillo_de_guerra),
    ("temblor", "Temblor", temblor),
]


# ------------------------------------------------------------------ EL HACHA: 5 habilidades
def hendedura():
    """El hacha bajando en vertical y la raja larga que deja detras."""
    L = Lienzo()
    raja(L, 2, 1, 2, 11)
    L.px(1, 5, 'R')
    L.px(3, 8, 'R')
    L.filas(9, 0, ["l", "s"])
    hacha_v(L, 5, 1, abajo=True)
    return L.hecho()


def hachazo_brutal():
    """El hacha grande con su arco ancho de corte."""
    L = Lienzo()
    L.arco(9.0, 6.0, 8.0, 125, 235, ['s', 'l', 'w'], paso=5)
    hacha_v(L, 5, 0, grande=True)
    return L.hecho()


def sed_de_sangre():
    """Los ojos rojos de la furia, los colmillos y la gota de sangre."""
    L = Lienzo()
    L.filas(0, 1, ["..kkkkkk..", ".kkkkkkkk.", "kkKkkkkKkk", "kpprkkrppk", "kkrRkkRrkk", "kkkkkkkkkk",
                   ".kwkkkkwk.", ".kwKKKKwk.", "..kkkkkk.."])
    L.filas(9, 8, rc(GOTA, {}))
    return L.hecho()


def carniceria():
    """Tres tajos cruzados."""
    L = Lienzo()
    tajo_sangre(L, 0, 2, 9, 11)
    tajo_sangre(L, 2, 0, 11, 9)
    tajo_sangre(L, 11, 1, 1, 11)
    return L.hecho()


def desgarro():
    """La herida abierta, estirada hacia un lado (la flecha dice hacia donde tiran)."""
    L = Lienzo()
    L.filas(0, 1, ["..rrrr......",
                   ".rpprrrrr...",
                   "rpRRRRRrrrrr",
                   "rrRRRRrrrrrr",
                   ".rrrrrrrr...",
                   "..RRRR......",
                   ".R...R......",
                   "............",
                   ".........w..",
                   "...wwwwwwww.",
                   ".........w.."])
    return L.hecho()


HACHA = [
    ("hendedura", "Hendedura", hendedura),
    ("hachazo_brutal", "Hachazo brutal", hachazo_brutal),
    ("sed_de_sangre", "Sed de sangre", sed_de_sangre),
    ("carniceria", "Carnicería", carniceria),
    ("desgarro", "Desgarro", desgarro),
]


# ------------------------------------------------------------------ EL MANDOBLE: 5 habilidades
def tajo_devastador():
    """El mandoble en horizontal y la estela recta que lo atraviesa todo."""
    L = Lienzo()
    L.linea(0, 3, 11, 3, ['S', 's', 'l', 'w'])
    L.linea(0, 9, 11, 9, ['S', 's', 'l', 'w'])
    mandoble(L, 3, 6, 11, 6)
    return L.hecho()


def molinete():
    """El mandoble girando: un circulo de estela entero."""
    L = Lienzo()
    L.arco(6.0, 6.0, 5.2, 0, 330, ['S', 's', 'l', 'l', 'w'], paso=4)
    mandoble(L, 6, 6, 11, 1)
    return L.hecho()


def grito_de_guerra():
    """La boca abierta con sus ondas y el mandoble de pie detras."""
    L = Lienzo()
    mandoble(L, 10, 3, 10, 11)
    cabeza(L, 0, 3)
    grito(L, 4, 5.5, 2)
    return L.hecho()


def tajo_del_verdugo():
    """La hoja que baja, ancha arriba y fina abajo: la sentencia."""
    L = Lienzo()
    L.filas(0, 0, ["......aA....",
                   "......hH....",
                   "...aaaaaaA..",
                   "...lllwwll..",
                   "s...mllwl..s",
                   "s...mlwl...s",
                   "....mlw.....",
                   ".....mw.....",
                   ".....w......",
                   "............",
                   "TTTTTkTTTTTT",
                   "DDDDkDkDDDDD"])
    return L.hecho()


def segar():
    """El barrido bajo en media luna, a ras de suelo: a las piernas."""
    L = Lienzo()
    L.filas(0, 2, FIGURA)
    L.filas(7, 1, FIGURA)
    L.arco(6.0, 1.0, 9.2, 40, 140, ['S', 's', 'l', 'w', 'w'], paso=3)
    L.arco(6.0, 1.0, 8.4, 45, 135, ['s', 'l'], paso=3)
    L.filas(0, 11, ["TTTTTTTTTTTT"])
    return L.hecho()


MANDOBLE = [
    ("tajo_devastador", "Tajo devastador", tajo_devastador),
    ("molinete", "Molinete", molinete),
    ("grito_de_guerra", "Grito de guerra", grito_de_guerra),
    ("tajo_del_verdugo", "Tajo del verdugo", tajo_del_verdugo),
    ("segar", "Segar", segar),
]

ARMAS = [("martillo", "Martillo", MARTILLO), ("hacha", "Hacha", HACHA), ("mandoble", "Mandoble", MANDOBLE)]


# ================================================================== LOS NODOS
# Cada nodo va por su NOMBRE (el que sale en el arbol): al hornear se busca su id en tools/arboles_habilidades.py, asi los
# repetidos (_a / _b, o el mismo en dos niveles) llevan el mismo dibujo sin apuntarlos a mano.

# ------------------------------------------------------------------ piezas pequeñas
MART_P = ["lmmmd", "lmmmd", "..h..", "..h..", "..H..", "..h..", "..a.."]          # martillo de pie, 5 x 7
HACHA_P = ["...dh", ".wldh", "wlldh", ".wldh", "...dh", "....h", "....H", "....a"]  # hacha de pie, 5 x 8
PETO = ["mm..mm", "mlmmmd", "mlmmmd", ".lmmd.", ".lmmd.", "..dd.."]               # la coraza del enemigo, 6 x 6
VULNERABLE = ["rrr", "rRr", ".r."]
MIEDO = [".uuu.", "uiuiu", "uuuuu", "uiiiu", ".uuu."]
CURA = ["..g..", "..g..", "ggggg", "..g..", "..g.."]
TUMBADO = maza.TUMBADO
OJOS = ["kkkkkkk", "pr.k.rp", "rR.k.Rr", "kkkkkkk"]
FLECHA_D = ["....w..", "....ww.", "wwwwwww", "....ww.", "....w.."]                 # a la derecha
ALCANCE = ["w........w", "ww......ww", "wwwwwwwwww", "ww......ww", "w........w"]     # la doble flecha (mas largo)
VUELVE = [".www.", "w...w", "w....", "w..w.", ".www."]                           # la flecha que vuelve (Replica)


def mart_p(L, x, y):
    L.filas(x, y, MART_P)


def hacha_p(L, x, y):
    L.filas(x, y, HACHA_P)


def mand_p(L, x0=1, y0=10, x1=8, y1=3):
    mandoble(L, x0, y0, x1, y1)


def peto(L, x, y, roto=True):
    L.filas(x, y, PETO)
    if roto:
        L.linea(x + 3, y + 1, x + 2, y + 3, ['k'])
        L.px(x + 3, y + 4, 'k')


def zigzag(L, y, c1='w', c2='l'):
    L.filas(0, y, [(c1 + "..") * 4, ("." + c2 + c2) * 4])


def arcos_cono(L, cx, cy, radios, a=40, colores=('w', 'l', 's')):
    for k, r in enumerate(radios):
        L.arco(cx, cy, r, -a, a, [colores[min(k, len(colores) - 1)]], paso=5)


def circulo(L, r=5.2, cx=6.0, cy=6.0):
    L.arco(cx, cy, r, 0, 330, ['S', 's', 'l', 'l', 'w'], paso=4)


def esquiva_no(L, x, y):
    """La esquiva tachada: la flecha azul que se aparta, con la raya roja."""
    L.filas(x, y, ["..bb.", ".b..b", "b....", "b....", ".b..."])
    L.linea(x, y + 4, x + 4, y, ['r'])


def calavera(L, x, y):
    L.filas(x, y, base.CALAVERA)


def vida_baja(L, x, y, n=6):
    """La barra de vida casi vacia."""
    L.filas(x, y, ["rr" + "S" * (n - 2), "RR" + "S" * (n - 2)])


# ------------------------------------------------------------------ los comunes de las tres armas
def _recarga_corta(L):
    maza._recarga_corta(L)


def _barato(arma):
    def f(L):
        maza.energia(L, 1, 3)
        menos(L, 6, 5, 'E')
        arma(L)
    return f


_golpe_barato_mart = _barato(lambda L: mart_p(L, 7, 5))
_barato_hacha = _barato(lambda L: L.filas(9, 7, rc(GOTA, {})))     # Sed barata: la gota de la sed
_barato_mand = _barato(lambda L: mand_p(L, 6, 11, 11, 6))


def _rabia(L):
    """La comun del hacha: mas daño cuanta menos vida (el corazon casi vacio y el puño)."""
    corazon(L, 0, 4, 0.34)
    fortaleza(L, 7, 1)
    mas(L, 8, 7, 'E')


def _fuerza_que_no_se_reparte(L):
    L.filas(0, 7, ENEMIGO_P)
    L.filas(7, 7, ENEMIGO_P)
    L.filas(4, 3, ENEMIGO_P)
    mas(L, 9, 0, 'E')
    L.filas(0, 0, ["EE", "EE"][0:1])


def _replica(L):
    grieta(L, 0, 9, ["TTkTTTTTkTTT", "DDDkDDDkDDDD", "DDkDDDDDkDDD"])
    onda(L, 6.0, 9.5, 3.5, 'l')
    L.filas(6, 0, VUELVE)
    L.px(4, 4, 'w')


# ------------------------------------------------------------------ MARTILLO
def _onda_ancha(L):
    mart_p(L, 4, 0)
    onda(L, 6.0, 12.0, 4.0, 'l')
    onda(L, 6.0, 12.0, 6.0, 'w')
def _epicentro(L):
    suelo(L, 10)
    L.disco(6.0, 9.6, 2.4, 'E', luz='w', sombra='F')
    mart_p(L, 4, 0)
def _suelo_traicionero(L):
    grieta(L, 0, 9, ["TTkTTTTkTTTT", "DkDDkDDDkDkD", "DDDDDkDDDDDD"])
    L.filas(0, 3, FIGURA)
    esquiva_no(L, 6, 2)
def _sin_perder_fuerza(L):
    onda(L, 5.0, 12.0, 3.0, 'w')
    onda(L, 5.0, 12.0, 5.5, 'w')
    L.filas(0, 10, ["TTTTTTTTTTTT"])
    mas(L, 9, 0, 'E')
def _onda_que_agrieta(L):
    peto(L, 0, 0)
    L.filas(8, 1, [".w.", ".w.", "www", ".w."])
    onda(L, 6.0, 12.5, 4.5, 'l')
def _mareo_en_la_onda(L):
    estrellas(L, [(2, 1), (8, 2)])
    onda(L, 6.0, 12.0, 4.5, 'l')
    cargas(L, 2, 6, 1, 3)
def _todos_al_suelo(L):
    L.filas(0, 1, TUMBADO)
    L.filas(1, 6, TUMBADO)
    L.filas(0, 10, ["TTkTTTTTkTTT", "DDDkDDDkDDDD"])


def _empujon(L):
    L.filas(7, 3, ENEMIGO_P)
    L.filas(0, 4, rc(FLECHA_D, {}))
    L.filas(7, 8, ["s.s.s"])
def _lento_seguro(L):
    arcos_cono(L, 0.0, 6.0, [3.0, 5.5])
    lento(L, 6, 0)
    mas(L, 6, 8, 'E')
def _barra_atras_onda(L):
    arcos_cono(L, 0.0, 3.0, [2.5, 4.5])
    barra_atras(L, 5, 1)
def _tramo_extra(L):
    arcos_cono(L, 0.0, 6.0, [2.0, 4.5, 7.0, 9.5], colores=('E', 'w', 'l', 's'))
def _fuerza_que_no_baja(L):
    arcos_cono(L, 0.0, 6.0, [3.0, 6.0, 9.0], colores=('w', 'w', 'w'))
    mas(L, 0, 0, 'E')
def _mas_ancha(L):
    arcos_cono(L, 0.0, 6.0, [4.0, 7.0, 10.0], a=65)
def _cono_estrecho(L):
    arcos_cono(L, 0.0, 6.0, [4.0, 7.0, 10.0], a=18)
    mas(L, 4, 0, 'E')
def _contra_la_pared(L):
    L.filas(9, 0, ["mdm", "ddd", "dmd", "ddd", "mdm", "ddd", "dmd", "ddd", "mdm", "ddd", "dmd", "ddd"])
    L.filas(4, 4, ENEMIGO_P)
    estrellas(L, [(5, 1)])
    L.filas(0, 5, ["www", "..."])
def _derribar_al_lento(L):
    lento(L, 0, 0)
    L.filas(1, 8, TUMBADO)
    L.filas(8, 2, ["..j..", "jjjjj", ".jjj.", "..j.."])


def _hecha_anicos(L):
    L.filas(2, 2, PETO)
    L.linea(4, 3, 4, 7, ['k'])
    L.linea(6, 3, 6, 7, ['k'])
    L.filas(0, 0, ["l.", ".w"])
    L.filas(9, 0, [".l", "w."])
    L.filas(0, 9, ["m.", "..", ".l"])
    L.filas(10, 9, [".m", "l."])
def _abrir_para_todos(L):
    peto(L, 3, 0)
    L.filas(0, 7, ["mm.m", "mlmd", ".ld."])
    L.filas(8, 7, ["m.mm", "mlmd", ".ld."])
    L.px(1, 8, 'k')
    L.px(10, 8, 'k')
def _sin_coraza_que_valga(L):
    L.filas(3, 2, rc(PETO, {'m': 's', 'l': 't', 'd': 'S'}))
    L.filas(0, 5, ["wwwwwwwww.", ".........."][0:1])
    L.filas(9, 4, ["w..", "ww.", "w.."][0:3])
def _rotura_segura(L):
    peto(L, 0, 2)
    L.filas(7, 4, ["....g", "...g.", "g.g..", ".g..."])
def _rompe_y_marea(L):
    peto(L, 0, 5)
    estrellas(L, [(8, 2), (9, 7)])
def _lo_roto_roto(L):
    L.filas(0, 4, PETO)
    L.filas(1, 10, ["g...g."])
    L.filas(2, 7, ["g", "g"])
    mas(L, 8, 0, 'E')
def _contra_el_acorazado(L):
    L.filas(0, 2, ["dddddddd", "dmmmmmmd", "dmllmmmd", "dmlmmmmd", ".dmmmmd.", ".dmmmmd.", "..dmmd..", "...dd..."])
    mas(L, 9, 0, 'E')
    mas(L, 9, 4, 'E')


def _aguante_de_hierro(L):
    L.disco(3.0, 2.0, 2.6, 'E', luz='w', sombra='F')
    mart_p(L, 1, 1)
    maza.baluarte(L, 7, 5)
def _crater(L):
    L.filas(0, 8, ["TT........TT", "DTTk....kTTD", "DDDDTTTTDDDD", "DDDDDDDDDDDD"])
    L.arco(6.0, 7.0, 5.0, 200, 340, ['l'], paso=6)
    mart_p(L, 4, 0)
def _imparable(L):
    L.disco(3.0, 2.0, 2.6, 'E', luz='w', sombra='F')
    mart_p(L, 1, 1)
    cargas(L, 3, 10, 2, 3)
    menos(L, 8, 6, 'w')
def _rabia_contenida(L):
    fortaleza(L, 0, 2)
    L.filas(6, 1, ["r.r", ".r.", "r.r"])
    L.filas(6, 6, ["r.r", ".r.", "r.r"])
    mas(L, 9, 3, 'E')
def _aplastar(L):
    L.filas(0, 8, TUMBADO)
    mart_p(L, 5, 0)
    L.filas(2, 6, ["w...", "...."][0:1])
def _onda_de_choque(L):
    onda(L, 6.0, 12.0, 4.0, 'l')
    onda(L, 6.0, 12.0, 6.5, 'w')
    barra_atras(L, 3, 0)
def _sin_aviso(L):
    mart_p(L, 0, 2)
    maza.barra_alante(L, 6, 4)
    L.filas(7, 0, ["E.E", ".E.", "E.E"])
def _contra_el_caido(L):
    L.filas(0, 8, TUMBADO)
    estrellas(L, [(3, 5)])
    mas(L, 0, 0, 'E')
    mart_p(L, 7, 0)


def _segunda_onda(L):
    zigzag(L, 3)
    zigzag(L, 7)
    L.filas(0, 10, ["TTTTTTTTTTTT", "DDkDDDDDkDDD"])
def _barra_atras_temblor(L):
    barra_atras(L, 3, 0)
    zigzag(L, 7)
    L.filas(0, 10, ["TTTTTTTTTTTT", "DDkDDDDDkDDD"])
def _temblor_que_sigue(L):
    grieta(L, 0, 9, ["TTkTTTTTkTTT", "DDDkDDDkDDDD", "DDkDDDDDkDDD"])
    zigzag(L, 6)
    L.filas(3, 0, RELOJ)
def _mareo_del_suelo(L):
    estrellas(L, [(2, 1), (9, 1)])
    cargas(L, 2, 4, 1, 3)
    zigzag(L, 7)
    L.filas(0, 10, ["TTTTTTTTTTTT", "DDkDDDDDkDDD"])
def _temblor_ancho(L):
    L.filas(1, 1, ALCANCE)
    zigzag(L, 7)
    L.filas(0, 10, ["TTTTTTTTTTTT", "DDkDDDDDkDDD"])
def _grietas_que_atrapan(L):
    L.filas(3, 0, FIGURA)
    L.filas(2, 5, ["G.G.G.G", ".GGGGG."])
    grieta(L, 0, 9, ["TTkTTTTTkTTT", "DDDkDDDkDDDD", "DDkDDDDDkDDD"])
def _sin_pie_firme(L):
    lento(L, 0, 0)
    L.filas(1, 6, TUMBADO)
    zigzag(L, 9)


NODOS_MARTILLO = [
    ("golpe_sismico", [("Onda ancha", _onda_ancha), ("Epicentro", _epicentro), ("Suelo traicionero", _suelo_traicionero),
                       ("Sin perder fuerza", _sin_perder_fuerza), ("Onda que agrieta", _onda_que_agrieta),
                       ("Mareo en la onda", _mareo_en_la_onda), ("Golpe barato", _golpe_barato_mart), ("Réplica", _replica),
                       ("Todos al suelo", _todos_al_suelo)]),
    ("onda_expansiva", [("Empujón", _empujon), ("Lento seguro", _lento_seguro), ("Barra atrás", _barra_atras_onda),
                        ("Tramo extra", _tramo_extra), ("Fuerza que no baja", _fuerza_que_no_baja), ("Más ancha", _mas_ancha),
                        ("Cono estrecho", _cono_estrecho), ("Contra la pared", _contra_la_pared),
                        ("Derribar al lento", _derribar_al_lento), ("Recarga corta", _recarga_corta)]),
    ("rompecorazas", [("Hecha añicos", _hecha_anicos), ("Abrir para todos", _abrir_para_todos),
                      ("Sin coraza que valga", _sin_coraza_que_valga), ("Rotura segura", _rotura_segura),
                      ("Rompe y marea", _rompe_y_marea), ("Lo roto, roto se queda", _lo_roto_roto),
                      ("Contra el acorazado", _contra_el_acorazado)]),
    ("martillo_de_guerra", [("Aguante de hierro", _aguante_de_hierro), ("Cráter", _crater), ("Imparable", _imparable),
                            ("Rabia contenida", _rabia_contenida), ("Aplastar", _aplastar), ("Onda de choque", _onda_de_choque),
                            ("Recarga corta", _recarga_corta), ("Golpe barato", _golpe_barato_mart), ("Sin aviso", _sin_aviso),
                            ("Contra el caído", _contra_el_caido)]),
    ("temblor", [("Segunda onda", _segunda_onda), ("Barra atrás", _barra_atras_temblor),
                 ("Temblor que sigue", _temblor_que_sigue), ("Réplica", _replica), ("Mareo del suelo", _mareo_del_suelo),
                 ("Temblor ancho", _temblor_ancho), ("Grietas que atrapan", _grietas_que_atrapan),
                 ("Sin pie firme", _sin_pie_firme)]),
]


# ------------------------------------------------------------------ HACHA (el corazon en todo lo de vida)
def _herida_abierta(L):
    raja(L, 1, 1, 1, 10)
    L.filas(5, 2, VULNERABLE)
    mas(L, 8, 1, 'E')
    hacha_p(L, 6, 4)
def _beber_la_herida(L):
    raja(L, 1, 0, 1, 11)
    L.filas(3, 4, [".w.", "www", ".w."][0:0] or ["....w", "wwwww", "....w"])
    corazon(L, 5, 6, 0.75)
    L.px(2, 3, 'R')
def _de_par_en_par(L):
    raja(L, 1, 1, 1, 10)
    raja(L, 3, 1, 3, 10)
    L.filas(5, 2, ["rrrrr", "rrRrr", ".rRr.", "..r.."])
    mas(L, 8, 7, 'E')
def _hendedura_larga(L):
    raja(L, 1, 1, 1, 11)
    L.filas(4, 0, [".w.", "www", ".w.", ".w.", ".w.", ".w.", ".w.", ".w.", "www", ".w."])
    hacha_p(L, 7, 2)
def _partir_en_dos(L):
    L.filas(0, 2, ENEMIGO_P)
    L.filas(6, 6, ENEMIGO_P)
    L.linea(0, 0, 11, 11, ['w', 'p', 'r', 'R'])
def _sacrificio(L):
    corazon(L, 0, 4, 0.5)
    menos(L, 2, 1, 'r')
    hacha_p(L, 7, 0)
    mas(L, 8, 9, 'E')
def _sangre_en_los_ojos(L):
    L.filas(2, 1, OJOS)
    corazon(L, 2, 6, 0.34)
    mas(L, 9, 7, 'E')


def _sobre_lo_abierto(L):
    L.filas(0, 1, VULNERABLE)
    L.filas(0, 6, ["rrr", "rRr", ".r."])
    hacha_p(L, 6, 1)
    mas(L, 1, 9, 'E')
def _precio_de_sangre(L):
    maza.energia(L, 0, 0)
    menos(L, 5, 2, 'E')
    corazon(L, 4, 6, 0.5)
    menos(L, 0, 8, 'r')
def _festin(L):
    calavera(L, 0, 0)
    corazon(L, 5, 6, 1.0)
    mas(L, 9, 1, 'g')
def _no_se_frena(L):
    calavera(L, 0, 0)
    maza.energia(L, 7, 6)
    mas(L, 9, 1, 'E')
def _arco_completo(L):
    L.arco(6.0, 6.0, 5.2, 120, 400, ['S', 's', 'l', 'w'], paso=4)
    hacha_p(L, 4, 2)
def _brazo_largo(L):
    L.filas(1, 9, ALCANCE[:5])
    hacha_p(L, 4, 0)
def _ejecucion(L):
    calavera(L, 0, 3)
    hacha_p(L, 7, 0)
def _todo_o_nada(L):
    corazon(L, 0, 5, 0.5)
    menos(L, 2, 2, 'r')
    L.filas(7, 3, [".EE.", ".EE.", "EEEE", "EEEE", ".EE.", ".EE."][0:0] or ["..E..", "..E..", "EEEEE", "..E..", "..E.."])


def _sangre_por_fuerza(L):
    corazon(L, 0, 5, 0.5)
    menos(L, 2, 2, 'r')
    fortaleza(L, 7, 4)
def _mirada_de_verdad(L):
    L.filas(0, 0, OJOS)
    L.filas(3, 6, MIEDO)
    mas(L, 9, 6, 'E')
def _sed_que_cura(L):
    fortaleza(L, 0, 0)
    corazon(L, 4, 6, 0.75)
    L.filas(7, 0, ["..g..", "..g..", "ggggg", "..g..", "..g.."][0:0] or [".g.", "ggg", ".g."])
def _ojos_inyectados(L):
    L.filas(0, 4, OJOS)
    estrellas(L, [(9, 1)])
    L.filas(8, 9, ["E.E", ".E."])
def _que_lo_vean_todos(L):
    L.filas(0, 4, ["kkkk", "pr.k", "rR.k", "kkkk"])
    arcos_cono(L, 4.0, 5.5, [3.0, 5.5, 8.0], a=60, colores=('p', 'r', 'R'))
def _el_miedo_debilita(L):
    L.filas(0, 1, MIEDO)
    L.filas(6, 5, ["uuuuu", "u.u.u", "....."][0:2] or [])
    L.filas(7, 5, [".w.", ".w.", "www", ".w."])
def _cuanto_peor_mas_fuerte(L):
    corazon(L, 0, 5, 0.17)
    fortaleza(L, 6, 0)
    mas(L, 8, 7, 'f')
def _alimentarse_del_miedo(L):
    L.filas(0, 0, MIEDO)
    L.filas(4, 6, [".w", "ww"][0:1] or [])
    L.filas(5, 6, ["....w", "wwwww", "....w"][0:0] or [])
    corazon(L, 5, 6, 0.75)
    L.filas(6, 2, ["w..", ".w.", "..w"])


def _carniceria_ancha(L):
    for x0, y0, x1, y1 in ((0, 6, 11, 6), (1, 1, 10, 11), (10, 1, 1, 11)):
        tajo_sangre(L, x0, y0, x1, y1)
def _sangrado_seguro(L):
    L.filas(0, 2, base.GOTA_G)
    mas(L, 7, 4, 'E')
def _cuantos_mas_mejor(L):
    L.filas(0, 7, ENEMIGO_P)
    L.filas(4, 4, ENEMIGO_P)
    L.filas(7, 8, ENEMIGO_P)
    mas(L, 0, 0, 'E')
    mas(L, 8, 0, 'E')
def _todos_abren(L):
    tajo_sangre(L, 0, 0, 7, 7)
    tajo_sangre(L, 4, 0, 11, 7)
    L.filas(0, 8, VULNERABLE)
    L.filas(5, 8, VULNERABLE)
def _sangre_que_alimenta(L):
    L.filas(0, 0, rc(GOTA, {}))
    L.filas(0, 6, ["w..", ".w.", "..w"])
    corazon(L, 4, 5, 0.75)
def _ultimo_tajo(L):
    tajo_sangre(L, 0, 4, 4, 0)
    tajo_sangre(L, 0, 8, 4, 4)
    L.linea(4, 11, 11, 4, ['E', 'w', 'w', 'p'])
    L.linea(5, 11, 11, 5, ['E', 'w', 'l'])
def _un_golpe_mas(L):
    for k in range(4):
        tajo_sangre(L, k * 3, 0, k * 3, 11)
def _frenesi(L):
    corazon(L, 0, 5, 0.5)
    menos(L, 2, 2, 'r')
    tajo_sangre(L, 6, 0, 11, 5)
    tajo_sangre(L, 8, 0, 11, 3)
    mas(L, 8, 8, 'E')


def _contra_el_que_se_cura(L):
    L.filas(0, 4, ENEMIGO_P)
    L.filas(6, 0, CURA)
    mas(L, 7, 8, 'E')
def _sangrado_profundo(L):
    L.filas(0, 2, base.GOTA_G)
    L.filas(6, 6, base.GOTA_G)
    mas(L, 8, 0, 'E')
def _tiron_largo(L):
    L.filas(0, 1, ["..rr.....", ".rprrrrr.", "rpRRRrrrr", ".rrrrr...", "..RR....."])
    L.filas(1, 7, ALCANCE)
def _desgarro_ancho(L):
    L.filas(0, 4, [".rr.", "rprr", "rRRr", ".RR."])
    arcos_cono(L, 3.0, 6.0, [4.0, 6.5, 9.0], a=55)
def _arrancar_la_vida(L):
    L.filas(0, 0, [".rr.", "rprr", "rRRr", ".RR."])
    L.filas(3, 4, ["w..", ".w.", "..w"])
    corazon(L, 5, 6, 0.75)
def _cura_que_duele(L):
    L.filas(0, 0, CURA)
    L.linea(0, 0, 4, 4, ['r'])
    L.linea(0, 4, 4, 0, ['r'])
    L.filas(6, 5, ["..rr.", ".rpr.", "rprrr", "rrrrR", ".RRR."])
def _lo_que_pierde_lo_ganas(L):
    L.filas(0, 0, base.GOTA_G)
    L.filas(4, 6, ["w..", ".w.", "..w"])
    corazon(L, 5, 6, 0.75)


NODOS_HACHA = [
    ("hendedura", [("Herida abierta", _herida_abierta), ("Beber la herida", _beber_la_herida),
                   ("De par en par", _de_par_en_par), ("Hendedura larga", _hendedura_larga), ("Partir en dos", _partir_en_dos),
                   ("Recarga corta", _recarga_corta), ("Sacrificio", _sacrificio), ("Sangre en los ojos", _sangre_en_los_ojos)]),
    ("hachazo_brutal", [("Sobre lo abierto", _sobre_lo_abierto), ("Precio de sangre", _precio_de_sangre), ("Festín", _festin),
                        ("No se frena", _no_se_frena), ("Rabia", _rabia), ("Arco completo", _arco_completo),
                        ("Brazo largo", _brazo_largo), ("Ejecución", _ejecucion), ("Todo o nada", _todo_o_nada)]),
    ("sed_de_sangre", [("Sangre por fuerza", _sangre_por_fuerza), ("Mirada de verdad", _mirada_de_verdad),
                       ("Sed que cura", _sed_que_cura), ("Ojos inyectados", _ojos_inyectados),
                       ("Que lo vean todos", _que_lo_vean_todos), ("El miedo debilita", _el_miedo_debilita),
                       ("Sed barata", _barato_hacha), ("Cuanto peor, más fuerte", _cuanto_peor_mas_fuerte),
                       ("Alimentarse del miedo", _alimentarse_del_miedo)]),
    ("carniceria", [("Carnicería ancha", _carniceria_ancha), ("Sangrado seguro", _sangrado_seguro),
                    ("Cuantos más, mejor", _cuantos_mas_mejor), ("Todos abren", _todos_abren),
                    ("Sangre que alimenta", _sangre_que_alimenta), ("Último tajo", _ultimo_tajo), ("Rabia", _rabia),
                    ("Un golpe más", _un_golpe_mas), ("Frenesí", _frenesi)]),
    ("desgarro", [("Contra el que se cura", _contra_el_que_se_cura), ("Sangrado profundo", _sangrado_profundo),
                  ("Tirón largo", _tiron_largo), ("Desgarro ancho", _desgarro_ancho), ("Arrancar la vida", _arrancar_la_vida),
                  ("Rabia", _rabia), ("Cura que duele", _cura_que_duele), ("Lo que pierde, lo ganas", _lo_que_pierde_lo_ganas)]),
]


# ------------------------------------------------------------------ MANDOBLE (los puntitos del Impulso en todo lo de la racha)
def _comprometido(L):
    mand_p(L, 1, 11, 8, 4)
    L.filas(10, 0, ["E", "E", "E", ".", "E"])
    mas(L, 0, 0, 'E')
def _cargar_el_impulso(L):
    impulso(L, 0, 8, 2, 3)
    mas(L, 1, 2, 'Y')
    mand_p(L, 6, 7, 11, 2)
def _para_el_que_venga(L):
    L.filas(1, 1, ["rrrrr", "rrRrr", ".rRr.", "..r.."])
    mas(L, 8, 1, 'E')
    L.linea(0, 9, 11, 9, ['S', 's', 'l', 'w'])
def _tajo_largo(L):
    L.filas(1, 0, ALCANCE)
    mandoble(L, 3, 8, 11, 8)
def _hoja_ancha(L):
    L.filas(0, 3, ["....aA......", "hHaaaAwwwww.", "hHaaaAlllllw", "hHaaaAmmmmm.", "....aA......"])
    L.filas(4, 0, ["w.", "w."])
    L.filas(4, 10, [".w", ".w"])
def _sin_perder_fuerza_mand(L):
    for x in (0, 4, 8):
        L.filas(x, 2, ENEMIGO_C)
    L.linea(0, 6, 11, 6, ['w'])
    mas(L, 4, 8, 'E')
def _descargar_el_impulso(L):
    impulso(L, 0, 0, 3, 3)
    L.filas(2, 3, [".w.", ".w.", "www", ".w."])
    mand_p(L, 1, 11, 9, 7)
def _corte_que_sigue(L):
    calavera(L, 0, 0)
    L.filas(7, 1, ENEMIGO_P)
    L.linea(0, 8, 11, 8, ['s', 'l', 'w'])
    impulso(L, 7, 10, 1, 1)


def _molinete_ancho(L):
    circulo(L, 5.6)
    L.filas(4, 4, [".ww.", "w..w", "w..w", ".ww."])
def _abrir_heridas(L):
    circulo(L, 5.2)
    L.filas(4, 3, base.GOTA_G)
def _remolino(L):
    circulo(L, 5.6)
    L.filas(3, 3, ENEMIGO_C)
    L.filas(7, 4, ENEMIGO_C)
    L.filas(4, 7, ENEMIGO_C)
    impulso(L, 10, 10, 1, 1)
def _acierto_para_la_siguiente(L):
    est_blanco(L, 4.0, 4.0)
    L.filas(7, 7, rc(FLECHA_D, {})[0:5])
def _un_giro_mas(L):
    circulo(L, 5.5)
    circulo(L, 3.2)
    L.filas(5, 5, ["ww", "ww"])
def _giro_que_no_para(L):
    circulo(L, 5.2)
    impulso(L, 3, 5, 2, 2)
    mas(L, 9, 0, 'E')


def est_blanco(L, cx, cy, r=3.6):
    iconos_estoque_pixel.blanco(L, cx, cy, r)


def _grito_que_hiela(L):
    cabeza(L, 0, 2)
    grito(L, 4, 4.5, 2)
    L.filas(6, 6, MIEDO)
    mas(L, 0, 9, 'E')
def _grito_que_llena(L):
    cabeza(L, 0, 0)
    grito(L, 4, 2.5, 2)
    impulso(L, 1, 9, 2, 3)
    mas(L, 9, 8, 'Y')
def _se_les_va_el_turno(L):
    cabeza(L, 0, 0)
    grito(L, 4, 2.5, 2)
    barra_atras(L, 5, 6)
def _grito_largo(L):
    cabeza(L, 0, 0)
    grito(L, 4, 2.5, 4)
    L.filas(1, 8, ALCANCE[:5])
def _sangre_caliente(L):
    cabeza(L, 0, 4)
    grito(L, 4, 6.5, 2)
    fortaleza(L, 7, 0)
def _que_os_oigan(L):
    cabeza(L, 0, 0)
    grito(L, 4, 2.5, 2)
    L.filas(0, 7, maza.ALIADO_P)
    maza.barra_alante(L, 6, 7)
def _rugido_de_racha(L):
    impulso(L, 0, 0, 3, 3)
    L.filas(2, 4, MIEDO)
    L.filas(8, 7, ["E", "E", "E", ".", "E"])
def _pierden_la_guardia(L):
    L.filas(0, 0, MIEDO)
    L.filas(6, 5, ["rrrrr", "rrRrr", ".rRr.", "..r.."])


def _sentencia(L):
    L.filas(3, 0, ENEMIGO_P)
    vida_baja(L, 2, 5, 7)
    mas(L, 9, 0, 'E')
    L.filas(3, 8, ["wwwww", ".mlw.", "..w.."])
def _firme_en_la_carga(L):
    L.disco(3.0, 3.0, 2.8, 'E', luz='w', sombra='F')
    mand_p(L, 3, 11, 3, 3)
    maza.baluarte(L, 7, 4)
def _no_hay_escapatoria(L):
    esquiva_no(L, 0, 0)
    L.filas(5, 3, ["wwwwwww", ".lllll.", "..mlw..", "...w..."])
    L.filas(0, 9, ENEMIGO_P[:3])
def _descargar_en_la_hoja(L):
    impulso(L, 0, 0, 3, 3)
    L.filas(2, 4, ["wwwwwwww", ".llllll.", "..mllw..", "...mw...", "....w..."])
def _lo_ven_venir(L):
    L.filas(0, 0, ENEMIGO_P)
    L.filas(1, 1, ["...", "i.i"][0:0] or [])
    barra_atras(L, 5, 1)
    L.filas(2, 7, ["wwwwwww", ".lllll.", "..mlw..", "...w..."])
def _sin_esperar(L):
    impulso(L, 0, 0, 3, 3)
    L.filas(4, 4, RELOJ)
    L.linea(3, 11, 11, 3, ['r'])
def _cabeza_fuera(L):
    calavera(L, 0, 0)
    L.filas(7, 6, MIEDO)
    L.filas(1, 9, ["w.w", ".w."])


def _segar_las_piernas(L):
    L.filas(0, 1, FIGURA)
    lento(L, 6, 0)
    L.arco(6.0, 0.0, 9.0, 50, 130, ['s', 'l', 'w'], paso=4)
def _desangrar(L):
    L.filas(0, 0, base.GOTA_G)
    mas(L, 7, 1, 'E')
    L.arco(6.0, 0.0, 9.5, 45, 135, ['s', 'l', 'w'], paso=4)
def _cosecha_ancha(L):
    L.arco(6.0, -2.0, 11.0, 20, 160, ['S', 's', 'l', 'w', 'w'], paso=3)
    L.arco(6.0, -2.0, 10.2, 25, 155, ['s', 'l'], paso=3)
    L.filas(4, 1, FIGURA)
def _racha_de_siega(L):
    L.filas(0, 0, FIGURA)
    L.filas(6, 0, FIGURA)
    L.filas(3, 4, FIGURA)
    L.arco(6.0, 0.0, 9.5, 40, 140, ['s', 'l', 'w'], paso=4)
    impulso(L, 10, 0, 1, 1)
def _herida_que_no_cierra(L):
    L.filas(0, 2, base.GOTA_G)
    L.filas(6, 4, base.GOTA_G)
    L.filas(7, 0, [".E.", "EEE", ".E."])
def _siega_que_sigue(L):
    L.filas(0, 1, FIGURA)
    L.filas(1, 7, rc(GOTA, {}))
    L.filas(6, 1, FIGURA)
    mas(L, 7, 7, 'E')
def _caer_segado(L):
    lento(L, 0, 0)
    L.filas(1, 8, TUMBADO)
    L.arco(6.0, 2.0, 7.5, 40, 140, ['s', 'l', 'w'], paso=4)
def _tercer_barrido(L):
    for k, r in enumerate((4.0, 6.5, 9.0)):
        L.arco(6.0, 0.0, r, 35, 145, [('w', 'l', 's')[k]], paso=4)


NODOS_MANDOBLE = [
    ("tajo_devastador", [("Comprometido", _comprometido), ("Cargar el impulso", _cargar_el_impulso),
                         ("Para el que venga", _para_el_que_venga), ("Tajo largo", _tajo_largo), ("Hoja ancha", _hoja_ancha),
                         ("Sin perder fuerza", _sin_perder_fuerza_mand), ("Descargar el impulso", _descargar_el_impulso),
                         ("Corte que sigue", _corte_que_sigue)]),
    ("molinete", [("Molinete ancho", _molinete_ancho), ("Abrir heridas", _abrir_heridas),
                  ("Fuerza que no se reparte", _fuerza_que_no_se_reparte), ("Remolino", _remolino),
                  ("Acierto para la siguiente", _acierto_para_la_siguiente), ("Molinete barato", _barato_mand),
                  ("Recarga corta", _recarga_corta), ("Un giro más", _un_giro_mas), ("Giro que no para", _giro_que_no_para)]),
    ("grito_de_guerra", [("Grito que hiela", _grito_que_hiela), ("Grito que llena", _grito_que_llena),
                         ("Se les va el turno", _se_les_va_el_turno), ("Grito largo", _grito_largo),
                         ("Sangre caliente", _sangre_caliente), ("Que os oigan", _que_os_oigan), ("Recarga corta", _recarga_corta),
                         ("Rugido de racha", _rugido_de_racha), ("Pierden la guardia", _pierden_la_guardia)]),
    ("tajo_del_verdugo", [("Sentencia", _sentencia), ("Firme en la carga", _firme_en_la_carga),
                          ("No hay escapatoria", _no_hay_escapatoria), ("Descargar en la hoja", _descargar_en_la_hoja),
                          ("Lo ven venir", _lo_ven_venir), ("Recarga corta", _recarga_corta), ("Sin esperar", _sin_esperar),
                          ("Cabeza fuera", _cabeza_fuera)]),
    ("segar", [("Segar las piernas", _segar_las_piernas), ("Desangrar", _desangrar), ("Cosecha ancha", _cosecha_ancha),
               ("Racha de siega", _racha_de_siega), ("Herida que no cierra", _herida_que_no_cierra),
               ("Siega que sigue", _siega_que_sigue), ("Fuerza que no se reparte", _fuerza_que_no_se_reparte),
               ("Caer segado", _caer_segado), ("Tercer barrido", _tercer_barrido)]),
]

NODOS_ARMA = {"martillo": NODOS_MARTILLO, "hacha": NODOS_HACHA, "mandoble": NODOS_MANDOBLE}


def _slug(nombre):
    t = nombre.lower()
    for a, b in (("á", "a"), ("é", "e"), ("í", "i"), ("ó", "o"), ("ú", "u"), ("ñ", "n"), (",", ""), ("¡", ""), ("!", "")):
        t = t.replace(a, b)
    return t.replace(" ", "_")


def lamina_nodos_arma(arma):
    lista = dict((c, l) for c, _n2, l in ARMAS)[arma]
    base.HABILIDADES = lista
    base.NODOS = [(hab, [(_slug(n), n, fn) for n, fn in nodos]) for hab, nodos in NODOS_ARMA[arma]]
    return base.lamina_nodos('lamina_nodos_%s.png' % arma)


def hornear():
    """Las 15 habilidades y todos sus nodos a assets/ui/habilidades (el nodo, por su NOMBRE en arboles_habilidades.py: los
    repetidos llevan el mismo dibujo), y el chip del Impulso (el sello del mandoble) a assets/ui/estados."""
    import arboles_habilidades as A
    carpeta = os.path.join(base.RAIZ, 'assets', 'ui', 'habilidades')
    os.makedirs(carpeta, exist_ok=True)
    n_nodos, faltan, sobran = 0, [], []
    for _clave, _nombre, lista in ARMAS:
        for hab, _nom, fn in lista:
            icono(fn()).save(os.path.join(carpeta, hab + '.png'))
    for arma in NODOS_ARMA:
        for hab, nodos in NODOS_ARMA[arma]:
            por_nombre = {n: fn for n, fn in nodos}
            usados = set()
            for nodo in A.ARBOLES[hab]:
                nid, nombre = nodo[0], nodo[4]
                if nombre not in por_nombre:
                    faltan.append("%s: %s (%s)" % (hab, nombre, nid))
                    continue
                usados.add(nombre)
                icono(_n(por_nombre[nombre])()).save(os.path.join(carpeta, '%s__%s.png' % (hab, nid)))
                n_nodos += 1
            sobran += ["%s: %s" % (hab, n) for n in por_nombre if n not in usados]
    icono(_n(_cargar_el_impulso)()).save(os.path.join(base.RAIZ, 'assets', 'ui', 'estados', 'impulso.png'))
    print("%d nodos horneados" % n_nodos)
    if faltan or sobran:
        raise SystemExit("SIN DIBUJO: %s | DIBUJO SIN NODO: %s" % (faltan, sobran))
    return carpeta


# ------------------------------------------------------------------ salida
def lamina_habilidades(archivo):
    """Las 15 en una lamina: una tira por arma (la de base.lamina), una debajo de otra."""
    carpeta = os.path.join(os.path.expanduser('~'), 'Desktop', 'iconos_habilidades')
    tiras = []
    for clave, _nombre, lista in ARMAS:
        ruta_t = base.lamina(lista, '_tira_%s.png' % clave)
        tiras.append(Image.open(ruta_t).copy())
        os.remove(ruta_t)
    lam = Image.new('RGB', (max(t.width for t in tiras), sum(t.height for t in tiras)), (13, 14, 19))
    y = 0
    for t in tiras:
        lam.paste(t, (0, y))
        y += t.height
    ruta = os.path.join(carpeta, archivo)
    lam.save(ruta)
    return ruta


if __name__ == '__main__':
    if '--hornear' in sys.argv:
        print(hornear())
        sys.exit(0)
    if '--nodos' in sys.argv:
        rutas = [lamina_nodos_arma(a) for a, _n2, _l in ARMAS]
    else:
        rutas = [lamina_habilidades('lamina_armas_grandes.png')]
    for r in rutas:
        print(r)
        if '--abrir' in sys.argv:
            subprocess.Popen(['mspaint', r])

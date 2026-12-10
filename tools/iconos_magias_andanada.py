# ============================================================
#  iconos_magias_andanada.py -- LOS ICONOS DE LOS NODOS DE LA ANDANADA IGNEA (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: las BOLAS DE FUEGO que caen del cielo con su estela (los fuegos de la Brasa).
# ============================================================
import iconos_magias_brasa as B   # noqa: F401  (los fuegos 9 0 # $ y el mana & ()
import iconos_magias_luz as LZ    # (elipse; los dorados)
import iconos_magias_rocio as RO  # noqa: F401  (el agua % & ( ))

ENEMIGO_P = B.ENEMIGO_P
MAS = B.MAS
RELOJ = ["HHHH", ".00.", "..0.", ".99.", "HHHH"]


def bola(L, cx, cy, r=1.6, estela=3):
    """Una bola de fuego cayendo en diagonal: la estela arriba a la izquierda."""
    L.linea(cx - estela, cy - estela, cx - 1, cy - 1, ['$', '#', '0'])
    L.disco(cx, cy, r, '0', luz='9', sombra='#')


def suelo(L, cx, cy, rx, ry):
    LZ.elipse(L, cx, cy, rx, ry, ['$', '#', '$', '#'])


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, '0')
    L.px(0, y - 1, '0')
    L.px(11, y - 1, '0')


# ------------------------------------------------------------------ los nodos
def _lluvia_apretada(L):   # todas al mismo sitio: tres bolas juntas y un circulo pequeño
    suelo(L, 6, 10, 2.6, 1.0)
    bola(L, 5, 4, 1.2, 2)
    bola(L, 8, 5, 1.2, 2)
    bola(L, 6, 7, 1.2, 2)


def _lluvia_ancha(L):   # el cielo se abre: bolas separadas y un circulo ancho
    suelo(L, 5.5, 10, 5.4, 1.4)
    bola(L, 3, 3, 1.2, 2)
    bola(L, 9, 2, 1.2, 2)
    bola(L, 6, 6, 1.2, 2)


def _bola_gorda(L):   # la que da de lleno: una bola grande
    bola(L, 7, 7, 3.4, 4)


def _prende_mas(L):
    B._prende_mas(L)


def _secar(L):   # el empapado se queda en vapor: la gota, el vapor y la llama
    L.filas(1, 5, RO.GOTA_G)
    for x, y in ((2, 2), (4, 0), (6, 2), (3, 3)):
        L.px(x, y, 't')
    L.filas(7, 5, B.LLAMA)


def _bola_rezagada(L):   # una se lo piensa: la bola arriba y el reloj
    bola(L, 4, 4, 1.8, 3)
    L.filas(7, 6, RELOJ)


def _oracion_corta(L):   # una sola frase: el bocadillo con una raya y la bola
    L.filas(0, 1, ["eeeeeeeeee", "e00000000e", "eeeeeeeeee", "..ee......", ".ee......."])
    bola(L, 8, 8, 1.8, 2)


def _alcance_largo(L):   # apunta mas lejos: la bola con estela larga y la regla
    bola(L, 9, 6, 1.6, 7)
    regla(L, 10)


def _mas_bolas(L):   # una mas: cuatro bolas y el "+"
    for x, y in ((2, 3), (6, 2), (3, 8), (7, 7)):
        bola(L, x, y, 1.0, 2)
    L.filas(9, 0, MAS)


def _reventon(L):   # revienta mas ancho: la bola y el estallido alrededor
    L.disco(6, 6, 2.2, '0', luz='9', sombra='#')
    for x, y in ((6, 0), (6, 11), (0, 6), (11, 6), (2, 2), (10, 2), (2, 10), (10, 10)):
        L.px(x, y, '#')
    for x, y in ((6, 1), (6, 10), (1, 6), (10, 6), (3, 3), (9, 3), (3, 9), (9, 9)):
        L.px(x, y, '0')


def _suelo_en_llamas(L):   # el suelo sigue ardiendo: el circulo con llamitas
    suelo(L, 5.5, 9, 5.2, 2.0)
    for x in (2, 5, 8):
        L.filas(x, 4, B.LLAMA_C)


ANDANADA = ("bola_fuego", "Andanada ígnea", [
    ("A  Salva que aplasta", [
        ("lluvia_apretada", "Lluvia apretada", _lluvia_apretada),
        ("bola_gorda", "Bola gorda", _bola_gorda),
        ("prende_mas_a", "Prende más", _prende_mas),
        ("secar_a", "Secar", _secar),
        ("bola_rezagada", "Bola rezagada", _bola_rezagada),
        ("oracion_corta_a", "Oración corta", _oracion_corta),
        ("alcance_largo_a", "Alcance largo", _alcance_largo),
    ]),
    ("B  Salva que barre", [
        ("lluvia_ancha", "Lluvia ancha", _lluvia_ancha),
        ("mas_bolas", "Más bolas", _mas_bolas),
        ("reventon", "Reventón", _reventon),
        ("suelo_en_llamas", "Suelo en llamas", _suelo_en_llamas),
    ]),
])
REPES_ANDANADA = {"secar_b": "secar_a", "oracion_corta_b": "oracion_corta_a", "alcance_largo_b": "alcance_largo_a"}

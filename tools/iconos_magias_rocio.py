# ============================================================
#  iconos_magias_rocio.py -- LOS ICONOS DE LOS NODOS DEL ROCIO (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: la OLA de agua (cresta clara, cuerpo azul) y sus gotas.
# ============================================================
import iconos_habilidades_pixel as base

base.PAL.update({
    '%': (226, 246, 255), '&': (120, 196, 250), '(': (50, 112, 214), ')': (24, 58, 140),   # el AGUA
})

ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrR"]
ENEMIGO_C = [".r.", "rrr", "rrR"]
OLA = [
    "....%%%.....",
    "..%%&&&%%...",
    ".%&&((&&&%..",
    "%&((()((&&%.",
    "&((())))((&%",
]
GOTA = [".&.", "&%&", "&&(", ".(."]
GOTA_G = ["..&..", ".&%&.", "&%&&(", "&&&((", "&&(((", ".(((."]
COPO = ["..%..", "%.%.%", ".%%%.", "%%%%%", ".%%%.", "%.%.%", "..%.."]


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, '&')
    L.px(0, y - 1, '&')
    L.px(11, y - 1, '&')


# ------------------------------------------------------------------ los nodos
def _ola_ancha(L):   # no cabe en el camino de siempre: dos olas una encima de otra
    L.filas(0, 1, OLA)
    L.filas(0, 6, OLA)


def _barrida_helada(L):   # detras de la ola, el viento que la hiela: la ola y el copo
    L.filas(0, 6, OLA[1:])
    L.filas(6, 0, COPO)


def _empapa_mas(L):   # nadie sale seco: gotas sobre el bicho
    L.filas(3, 8, ENEMIGO_P)
    L.filas(1, 0, GOTA)
    L.filas(5, 2, GOTA)
    L.filas(9, 0, GOTA)


def _ola_larga(L):   # la ola no se cansa: la ola y la regla
    L.filas(0, 3, OLA)
    regla(L, 10)


def _marea_que_junta(L):   # al retirarse, se los lleva al mismo charco
    L.filas(0, 2, ENEMIGO_C)
    L.filas(9, 2, ENEMIGO_C)
    L.filas(2, 9, ["..&&&&&&..", ".&((((((&.", "..((((((.."])
    L.linea(3, 5, 5, 7, ['&'])
    L.linea(8, 5, 6, 7, ['&'])


def _gota_gorda(L):   # cada gota pesa como una piedra
    L.filas(3, 2, GOTA_G)
    L.px(9, 9, '&')
    L.px(2, 9, '&')
    L.linea(1, 10, 10, 10, ['(', ')'])


def _rocio_doble(L):   # llueve dos veces en el mismo sitio
    L.filas(1, 1, GOTA_G)
    L.filas(6, 5, GOTA_G)


def _chaparron(L):   # la ola cae en dos tandas: dos rachas de lluvia
    for x0 in (0, 3, 6, 9):
        L.linea(x0 + 2, 0, x0, 4, ['%', '&'])
        L.linea(x0 + 2, 6, x0, 10, ['&', '('])


def _escarcha(L):   # al que no se moja, el frio le muerde: el copo grande
    L.filas(2, 2, [
        "...%...",
        ".%.%.%.",
        "..%%%..",
        "%%%&%%%",
        "..%%%..",
        ".%.%.%.",
        "...%...",
    ])
    L.px(0, 0, '%')
    L.px(11, 11, '&')


ROCIO = ("rocio", "Rocío", [
    ("A", [
        ("ola_ancha", "Ola ancha", _ola_ancha),
        ("empapa_mas", "Empapa más", _empapa_mas),
        ("ola_larga", "Ola larga", _ola_larga),
        ("marea_que_junta", "Marea que junta", _marea_que_junta),
        ("gota_gorda_a", "Gota gorda", _gota_gorda),
        ("rocio_doble_a", "Rocío doble", _rocio_doble),
    ]),
    ("B", [
        ("barrida_helada", "Barrida helada", _barrida_helada),
        ("chaparron", "Chaparrón", _chaparron),
        ("escarcha", "Escarcha", _escarcha),
    ]),
])
REPES_ROCIO = {"gota_gorda_b": "gota_gorda_a", "rocio_doble_b": "rocio_doble_a", "rocio_doble_b5": "rocio_doble_a",
               "gota_gorda_b5": "gota_gorda_a"}

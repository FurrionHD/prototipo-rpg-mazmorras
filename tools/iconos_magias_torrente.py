# ============================================================
#  iconos_magias_torrente.py -- LOS ICONOS DE LOS NODOS DEL TORRENTE (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: la OLA GRANDE que barre y empuja (el agua del Rocio, mas alta).
# ============================================================
import iconos_magias_rocio as RO
import iconos_magias_luz as LZ

ENEMIGO_P = RO.ENEMIGO_P
ENEMIGO_C = RO.ENEMIGO_C
OLA_G = [
    "......%%%...",
    "....%%&&&%..",
    "...%&&((&&%.",
    "..%&((()(&&.",
    ".%&(())))(&.",
    "%&(()))))((&",
]
FLECHA = ["..w.", "wwww", "..w."]


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, '&')
    L.px(0, y - 1, '&')
    L.px(11, y - 1, '&')


# ------------------------------------------------------------------ los nodos
def _empuje_fuerte(L):   # arrastra: la ola, el bicho lejos y la flecha
    L.filas(0, 6, OLA_G)
    L.filas(5, 1, ENEMIGO_C)
    L.filas(8, 1, ["l..", "ll.", "lll", "ll.", "l.."])   # la flecha que lo echa


def _desbordamiento(L):   # se sale por los dos lados: la ola a todo lo ancho, alta
    L.filas(0, 0, OLA_G)
    L.filas(0, 6, OLA_G)


def _contra_la_pared(L):   # el que lleva delante se para en la pared: la pared, el bicho y el choque
    L.filas(9, 1, ["mm.", "md.", "mm.", "md.", "mm.", "md.", "mm.", "md.", "mm."])
    L.filas(4, 4, ENEMIGO_P)
    L.filas(0, 6, ["%&(", "&((", "(()"])
    L.px(8, 3, 'E')
    L.px(8, 9, 'E')


def _derriba(L):   # no hay pies que aguanten: el bicho tumbado y la ola encima
    L.filas(4, 9, ["rrrrrR", ".rrRR."])
    L.filas(0, 3, OLA_G[2:6])
    for x, y in ((6, 6), (8, 7), (10, 6)):
        L.px(x, y, 'E')


def _ola_que_te_lleva(L):   # te subes a la ola: la figura encima de la cresta
    L.filas(0, 6, OLA_G)
    L.filas(4, 0, ["..nn..", ".tttt.", "t.tt.t", "..tt..", ".t..t."])   # la figura, de pie en la cresta


def _avenida_larga(L):   # el rio no se cansa: la ola y la regla
    L.filas(0, 3, OLA_G)
    regla(L, 10)


def _charcos(L):   # el suelo encharcado: el charco y sus ondas
    L.filas(0, 6, [
        "...((((((...",
        ".((&&&&&&((.",
        "((&&%%%%&&((",
        ".((&&&&&&((.",
        "...((((((...",
    ])
    L.filas(4, 0, RO.GOTA)


def _resaca(L):   # la ola vuelve y los trae: la ola y la flecha curva hacia atras
    L.filas(0, 6, OLA_G)
    L.arco(6, 5, 4.2, 200, 340, ['w', 'l'])
    L.filas(1, 2, ["w.", "ww", "w."])


TORRENTE = ("chorro_agua", "Torrente", [
    ("A  La riada que empuja", [
        ("empuje_fuerte", "Empuje fuerte", _empuje_fuerte),
        ("contra_la_pared_a", "Contra la pared", _contra_la_pared),
        ("derriba_a", "Derriba", _derriba),
        ("ola_que_te_lleva", "Ola que te lleva", _ola_que_te_lleva),
        ("avenida_larga_a", "Avenida larga", _avenida_larga),
        ("charcos_a", "Charcos", _charcos),
    ]),
    ("B  La inundación", [
        ("desbordamiento", "Desbordamiento", _desbordamiento),
        ("resaca", "Resaca", _resaca),
    ]),
])
REPES_TORRENTE = {"charcos_b": "charcos_a", "derriba_b": "derriba_a", "avenida_larga_b": "avenida_larga_a",
                  "contra_la_pared_b": "contra_la_pared_a"}

# ============================================================
#  iconos_magias_mar_brasas.py -- LOS ICONOS DE LOS NODOS DE MAR DE BRASAS (11/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: la FRANJA DE LAVA en el suelo (los fuegos de la Brasa: 9 claro, 0 naranja, # rojo, $ oscuro).
# ============================================================
import iconos_magias_brasa as B   # noqa: F401  (los fuegos 9 0 # $)
import iconos_magias_andanada as AN

ENEMIGO_P = B.ENEMIGO_P
RELOJ = AN.RELOJ


def franja(L, y0, filas, x0=0, x1=11):
    """La franja de lava: canto rojo arriba, naranja con chispas claras dentro y oscuro abajo."""
    for y in range(y0, y0 + filas):
        for x in range(x0, x1 + 1):
            if y == y0:
                c = '#'
            elif y == y0 + filas - 1:
                c = '$'
            else:
                c = '9' if (x * 3 + y * 5) % 7 == 0 else '0'
            L.px(x, y, c)


def _flecha_v(L, x, y, abajo, c='t'):
    """Un chevron de 5 px de ancho con la punta en (x, y), hacia abajo o hacia arriba."""
    filas = ["c...c", ".c.c.", "..c.."] if abajo else ["..c..", ".c.c.", "c...c"]
    y0 = y - 2 if abajo else y
    L.filas(x - 2, y0, [f.replace('c', c) for f in filas])


# ------------------------------------------------------------------ los nodos
def _franja_estrecha(L):   # menos suelo, pero mas hondo: una franja fina apretada por arriba y por abajo
    franja(L, 5, 3)
    _flecha_v(L, 5, 3, True)
    _flecha_v(L, 5, 9, False)


def _franja_ancha(L):   # el mar se abre de lado a lado: una franja gorda que empuja hacia fuera
    franja(L, 3, 6)
    _flecha_v(L, 5, 0, False)
    _flecha_v(L, 5, 11, True)


def _geiser(L):   # al mas cercano el suelo le escupe un chorro: la franja y la columna que sube (la del juego)
    franja(L, 9, 3)
    for y in range(2, 9):
        L.px(4, y, '$')
        L.px(5, y, '0')
        L.px(6, y, '9')
        L.px(7, y, '#')
    L.filas(3, 0, [".00.", "0990", ".#$."])
    L.px(1, 2, '0')
    L.px(10, 1, '0')
    L.px(9, 3, '#')


def _prende_mas(L):
    B._prende_mas(L)


def _ceniza(L):   # el humo de la lava se mete en los ojos: el bicho encima de la lava, tapado de humo gris
    franja(L, 9, 3)
    L.filas(4, 5, ENEMIGO_P)
    L.filas(1, 0, [".tt.......", "tsst..tt..", ".tt..tsst.", "......tt.."])


def _sin_sitio(L):   # entre tanta ascua no hay hueco: el bicho en medio de la lava, encerrado por llamas a los lados
    franja(L, 7, 5)
    L.filas(4, 3, ENEMIGO_P)
    L.filas(0, 4, B.LLAMA_C)
    L.filas(9, 4, B.LLAMA_C)


def _segunda_ola(L):   # cuando parece que se calma, vuelve a romper: dos franjas y el reloj
    franja(L, 9, 3)
    franja(L, 4, 3, 0, 6)
    L.filas(8, 1, RELOJ)


def _mar_que_se_queda(L):   # la lava no se apaga: la franja con llamitas encima
    franja(L, 8, 4)
    for x in (1, 5, 9):
        L.filas(x, 5, B.LLAMA_C)


def _franja_larga(L):   # llega un buen trecho mas alla: la franja larga y la regla
    franja(L, 5, 3)
    AN.regla(L, 10)


MAR = ("mar_de_brasas", "Mar de brasas", [
    ("A  Foso de lava", [
        ("franja_estrecha", "Franja estrecha", _franja_estrecha),
        ("geiser", "Géiser", _geiser),
        ("prende_mas_a", "Prende más", _prende_mas),
        ("ceniza", "Ceniza", _ceniza),
        ("sin_sitio_a", "Sin sitio donde pisar", _sin_sitio),
        ("franja_larga_a", "Franja larga", _franja_larga),
    ]),
    ("B  Mar de lava", [
        ("franja_ancha", "Franja ancha", _franja_ancha),
        ("segunda_ola", "Segunda ola", _segunda_ola),
        ("mar_que_se_queda", "Mar que se queda", _mar_que_se_queda),
    ]),
])
REPES_MAR = {"prende_mas_b": "prende_mas_a", "sin_sitio_b": "sin_sitio_a", "franja_larga_b": "franja_larga_a"}

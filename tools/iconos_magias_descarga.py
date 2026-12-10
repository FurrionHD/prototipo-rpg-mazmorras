# ============================================================
#  iconos_magias_descarga.py -- LOS ICONOS DE LOS NODOS DE LA DESCARGA (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: el RAYO que salta de un bicho a otro (blanco azulado por dentro, amarillo por fuera).
# ============================================================
import iconos_habilidades_pixel as base

base.PAL.update({
    '[': (240, 250, 255), ']': (140, 208, 255),   # el CHISPAZO (con 'E' y 'F', el amarillo de las armas)
})

ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrR"]
ENEMIGO_C = [".r.", "rrr", "rrR"]
RAYO_V = ["..E", ".E.", "EEE", ".E.", "E.."]
MAS = [".E.", "EEE", ".E."]


def salto(L, x0, y0, x1, y1, fuerte=False):
    """Un chispazo en zigzag de (x0,y0) a (x1,y1)."""
    mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    c = ['[', ']', 'E'] if fuerte else [']', 'E']
    L.linea(x0, y0, mx, my - 1.5, c)
    L.linea(mx, my - 1.5, mx, my + 1.5, c)
    L.linea(mx, my + 1.5, x1, y1, c)


def chispas(L, x, y):
    for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        L.px(x + dx, y + dy, ']')


# ------------------------------------------------------------------ los nodos
def _ensanarse(L):   # no busca a nadie mas: un rayo grande a uno solo
    L.filas(3, 8, ENEMIGO_P)
    L.filas(3, 0, ["...EE", "..EE.", ".E[E.", "EEEE.", "..E..", ".E...", "E...."][:7])


def _cadena_viva(L):   # cada salto deja temblando: el salto y las rayitas
    L.filas(0, 8, ENEMIGO_C)
    L.filas(9, 8, ENEMIGO_C)
    salto(L, 2, 7, 9, 7)
    for x, y in ((8, 9), (12 - 1, 10), (8, 11)):
        L.px(x, y, ']')


def _sobretension(L):   # al que ya chisporrotea, mas: el bicho con chispas y el rayo encima
    L.filas(3, 7, ENEMIGO_P)
    chispas(L, 5, 9)
    L.filas(4, 0, RAYO_V)
    L.filas(9, 0, MAS)


def _electriza_facil(L):   # el primer chispazo se queda: una chispa pegada y un "+"
    L.filas(3, 7, ENEMIGO_P)
    L.filas(4, 3, ["..]", ".[.", "]..", ][:3])
    L.filas(9, 0, MAS)


def _vuelta_al_primero(L):   # la cadena vuelve a casa
    L.filas(0, 8, ENEMIGO_C)
    L.filas(9, 8, ENEMIGO_C)
    salto(L, 2, 7, 9, 7)
    L.arco(5.5, 7, 4.6, 190, 350, ['E', 'F'])
    L.px(1, 5, 'F')


def _espasmo(L):   # al cargado le hace bailar: el bicho entre rayas de temblor
    L.filas(3, 5, ENEMIGO_P)
    for y in (4, 6, 8):
        L.px(1, y, ']')
        L.px(10, y + 1, ']')
    L.px(0, 5, 'E')
    L.px(11, 6, 'E')


def _descarga_doble(L):   # el cielo repite: dos rayos
    L.filas(1, 1, RAYO_V)
    L.filas(6, 5, RAYO_V)
    L.filas(1, 6, RAYO_V[3:])


def _paraiso_del_mazon(L):   # a tiro de mazo: la maza y la chispa
    L.filas(3, 0, [".mmmm.", "mllldd", "mlmldd", "mllddd", ".mddd."])   # la cabeza de la maza, de bloque
    L.linea(5, 5, 5, 11, ['h', 'H'])
    L.filas(0, 6, ["..]", ".[.", "]..", ".[.", "..]"])
    L.filas(8, 7, ENEMIGO_C)


def _mas_saltos(L):   # mas ganas de conocer gente: tres bichos encadenados
    for x in (0, 4, 8):
        L.filas(x + 1, 9, ENEMIGO_C)
    salto(L, 2, 8, 5, 8)
    salto(L, 6, 8, 9, 8)
    L.filas(4, 0, RAYO_V)


def _centella_lejana(L):   # salta huecos: un arco largo entre dos lejanos
    L.filas(0, 9, ENEMIGO_C)
    L.filas(9, 9, ENEMIGO_C)
    L.arco(5.5, 9.5, 4.8, 190, 350, [']', 'E', ']'], paso=12)


def _cadena_creciente(L):   # cuanta mas gente, mas fuerte: tres saltos que crecen
    L.px(1, 9, 'E')
    L.filas(3, 6, ["..E", ".E.", "E.."])
    L.filas(7, 1, ["...EE", "..EE.", ".E[E.", "EEEE.", "..E..", ".E..."])


def _buscar_lo_cargado(L):   # sabe donde la esperan: la chispa va al bicho marcado
    L.filas(7, 7, ENEMIGO_P[1:])
    chispas(L, 9, 6)
    L.filas(0, 0, RAYO_V)
    L.linea(3, 4, 7, 6, [']', ']', 'E'])


def _cadena_que_no_se_apaga(L):   # los saltos llegan enteros: tres saltos igual de fuertes
    for x in (0, 4, 8):
        L.filas(x + 1, 9, ENEMIGO_C)
    salto(L, 2, 7, 5, 7, True)
    salto(L, 6, 7, 9, 7, True)
    L.px(2, 3, '[')
    L.px(9, 3, '[')


def _descarga_a_tierra(L):   # lo que sobra se va por el suelo a los de al lado
    L.filas(4, 0, RAYO_V)
    L.linea(0, 8, 11, 8, ['E', ']', '[', ']', 'E'])
    L.filas(0, 9, ENEMIGO_C)
    L.filas(9, 9, ENEMIGO_C)


DESCARGA = ("descarga", "Descarga", [
    ("A", [
        ("ensanarse", "Ensañarse", _ensanarse),
        ("sobretension", "Sobretensión", _sobretension),
        ("electriza_mas_facil", "Electriza más fácil", _electriza_facil),
        ("espasmo", "Espasmo", _espasmo),
        ("descarga_doble", "Descarga doble", _descarga_doble),
        ("paraiso_del_mazon", "Paraíso del mazón", _paraiso_del_mazon),
    ]),
    ("B", [
        ("cadena_viva", "Cadena viva", _cadena_viva),
        ("vuelta_al_primero", "Vuelta al primero", _vuelta_al_primero),
        ("mas_saltos", "Más saltos", _mas_saltos),
        ("centella_lejana", "Centella lejana", _centella_lejana),
        ("cadena_creciente", "Cadena creciente", _cadena_creciente),
        ("buscar_lo_cargado", "Buscar lo cargado", _buscar_lo_cargado),
        ("cadena_que_no_se_apaga", "Cadena que no se apaga", _cadena_que_no_se_apaga),
        ("descarga_a_tierra", "Descarga a tierra", _descarga_a_tierra),
    ]),
])
REPES_DESCARGA = {}

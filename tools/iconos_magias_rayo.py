# ============================================================
#  iconos_magias_rayo.py -- LOS ICONOS DE LOS NODOS DEL RAYO (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: la NUBE y el RAYO que cae de ella (los chispazos de la Descarga).
# ============================================================
import iconos_habilidades_pixel as base
import iconos_magias_descarga as D   # noqa: F401  (los chispazos [ ] y el amarillo E F)
import iconos_magias_luz as LZ
import iconos_magias_rocio as RO     # noqa: F401  (el agua)

ENEMIGO_P = D.ENEMIGO_P
ENEMIGO_C = D.ENEMIGO_C
MAS = D.MAS
RAYO_C = [".E", "E.", "EE", ".E", "E."]   # un rayo pequeño que cae
RELOJ = ["HHHH", ".EE.", "..E.", ".FF.", "HHHH"]


def nube(L, cx, cy, s=0.8):
    base.nube(L, cx, cy, s)


def rayo(L, x, y):
    L.filas(x, y, D.RAYO_V)


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, 'E')
    L.px(0, y - 1, 'E')
    L.px(11, y - 1, 'E')


# ------------------------------------------------------------------ los nodos
def _rayo_clavado(L):   # elige a uno y no lo suelta: nube, rayo y el bicho con la diana
    nube(L, 6, 1.5)
    rayo(L, 4, 3)
    L.filas(4, 8, ENEMIGO_P)
    L.px(2, 10, ']')
    L.px(10, 10, ']')


def _cielo_partido(L):   # se abre en dos: el rayo en Y a dos bichos
    nube(L, 6, 1.5)
    L.linea(6, 3, 6, 5, ['[', 'E'])
    L.linea(6, 5, 2, 8, ['E', ']'])
    L.linea(6, 5, 10, 8, ['E', ']'])
    L.filas(0, 9, ENEMIGO_C)
    L.filas(9, 9, ENEMIGO_C)


def _trueno(L):   # el trueno deja sordo: el rayo y las estrellas
    rayo(L, 0, 0)
    L.filas(5, 8, ENEMIGO_P)
    for x, y in ((6, 5), (8, 4), (10, 5)):
        L.px(x, y, 'E')


def _agua_conduce(L):   # por el agua corre mas: la gota y el rayo que la cruza
    L.filas(1, 3, RO.GOTA_G)
    L.linea(0, 2, 11, 9, [']', 'E', '[', 'E', ']'])
    L.filas(8, 9, ENEMIGO_C)


def _rayo_doble(L):   # el cielo repite: la nube y dos rayos
    nube(L, 6, 1.5)
    L.filas(2, 4, RAYO_C)
    L.filas(7, 5, RAYO_C)


def _alcance_largo(L):   # te escucha de lejos: el rayo y la regla
    nube(L, 8, 1.5)
    rayo(L, 6, 3)
    regla(L, 10)


def _rayo_que_espera(L):   # se queda arriba esperando: la nube cargada y el reloj
    nube(L, 5, 2)
    L.px(4, 4, 'E')
    L.px(6, 4, 'E')
    L.filas(7, 6, RELOJ)


def _electriza_mas(L):
    D._electriza_facil(L)


def _arcos_gordos(L):   # cada salto con toda su fuerza: el arco grueso entre dos
    L.filas(0, 9, ENEMIGO_C)
    L.filas(9, 9, ENEMIGO_C)
    L.arco(5.5, 9, 4.2, 200, 340, ['E', '[', 'E'])
    L.arco(5.5, 9, 3.4, 200, 340, ['F', 'E', 'F'])
    L.arco(5.5, 9, 5.0, 205, 335, [']'])


def _impacto_ancho(L):   # revienta a todo lo que tenga cerca: el rayo y el estallido ancho
    rayo(L, 4, 0)
    LZ.elipse(L, 5.5, 8.5, 5.4, 2.0, [']', 'E', '[', 'E'])


def _aire_cargado(L):   # el aire se queda cargado: el suelo con chispas
    LZ.elipse(L, 5.5, 9, 5.2, 2.0, [']', 'E', ']', 'E'])
    for x, y in ((2, 4), (5, 2), (8, 4), (4, 6), (7, 6)):
        L.px(x, y, ']')
    L.px(5, 3, '[')


def _pararrayos(L):   # sabe donde la esperan: la vara y el rayo cayendole
    L.linea(6, 3, 6, 11, ['l', 'm', 'd'])
    L.px(5, 11, 'd')
    L.px(7, 11, 'd')
    rayo(L, 3, 0)
    L.px(7, 2, '[')


RAYO = ("rayo", "Rayo", [
    ("A  El que lo recibe", [
        ("rayo_clavado", "Rayo clavado", _rayo_clavado),
        ("trueno_que_aturde", "Trueno que aturde", _trueno),
        ("el_agua_conduce_a", "El agua conduce", _agua_conduce),
        ("rayo_doble", "Rayo doble", _rayo_doble),
        ("alcance_largo", "Alcance largo", _alcance_largo),
        ("rayo_que_espera", "Rayo que espera", _rayo_que_espera),
        ("electriza_mas_a", "Electriza más", _electriza_mas),
    ]),
    ("B  La tormenta que se reparte", [
        ("cielo_partido", "Cielo partido", _cielo_partido),
        ("arcos_gordos", "Arcos gordos", _arcos_gordos),
        ("impacto_ancho", "Impacto ancho", _impacto_ancho),
        ("aire_cargado", "Aire cargado", _aire_cargado),
        ("pararrayos", "Pararrayos", _pararrayos),
    ]),
])
REPES_RAYO = {"electriza_mas_b": "electriza_mas_a", "el_agua_conduce_b": "el_agua_conduce_a"}

# ============================================================
#  iconos_magias_fauces.py -- LOS ICONOS DE LOS NODOS DE FAUCES DEL VACIO (13/12). Lo junta tools/iconos_magias_pixel.py. Las piezas
#  de la magia: la GRIETA (labio P, dentro el vacio Y con estrellas U), la CABEZA de la bestia (T, ojos U, dientes w) y el
#  ENGENDRO (la misma, pequeña). Sus colores, los del hechizo: violeta, azul y negro.
# ============================================================
import iconos_magias_brasa as B   # noqa: F401
import iconos_magias_estallido as ES   # noqa: F401
import iconos_habilidades_pixel as base

base.PAL.update({
    'P': (124, 92, 255), 'U': (200, 188, 255), 'Y': (26, 12, 54), 'T': (112, 58, 204), 'j': (70, 34, 138),
})
ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C

GRIETA = ["..P..", ".PYP.", ".PYYP", "PYUYP", "PYYYP", ".PYUP", ".PYP.", "..P.."]
SUELO = ["..PPPPPPPP..", "PPYYYUYYYYPP", "PYUYYYYYUYYP", ".PPPPPPPPPP."]
BESTIA = [".jTTTTj.", "jTUTTUTj", "jTTTTTTj", "TTwTwTwT", "Tw.w.w.T", "T......T"]
ENGENDRO = ["TTT", "UTU", "w.w"]


def _devorar(L):   # la grieta del suelo se traga lo que les protege: un escudito que baja a ella
    L.filas(0, 8, SUELO)
    L.filas(4, 0, ["wlll", "wllm", "wllm", ".lm."])
    for x in (2, 9):
        L.linea(x, 3, x, 6, ['P'])
        L.px(x - 1, 5, 'P')
        L.px(x + 1, 5, 'P')


def _arrastrar(L):   # los mordidos, hacia el centro del agujero: dos bichos y las flechas hacia dentro
    L.filas(0, 8, SUELO)
    L.filas(0, 2, ENEMIGO_C)
    L.filas(9, 2, ENEMIGO_C)
    for x, s in ((4, 1), (7, -1)):
        L.px(x, 3, 'U')
        L.px(x - s, 2, 'U')
        L.px(x - s, 4, 'U')
    L.filas(3, 4, ["..UU..", "UUUUUU", ".UUUU.", "..UU.."])   # la flecha hacia abajo


def _se_traga(L):   # lo que cae vuelve a ti: la cabeza con el bicho en la boca y la gota de mana que sube
    L.filas(0, 5, BESTIA)
    L.filas(2, 9, ENEMIGO_C)
    L.filas(8, 0, [".U.", "UPU", "PPP", "jPP", ".P."])


def _bestia_entera(L):   # sale entera y nada la frena: la cabeza grande y los dientes que parten la coraza
    L.filas(0, 0, [".jjTTTTTTjj.", "jTTTTTTTTTTj", "jTUUTTTTUUTj", "jTTTTTTTTTTj", "TTwTwTTwTwTT", "Tw.w.ww.w.wT", "T..........T"])
    L.filas(3, 8, ["mllllm", "lllmll", ".lmml.", "..mm.."])
    L.linea(6, 7, 5, 11, ['Y'])


def _rugido(L):   # el rugido: la cabeza y las ondas que salen de ella
    L.filas(0, 3, BESTIA)
    for r, c in ((5.2, 'U'), (7.4, 'P')):
        L.arco(4, 6, r, -42, 42, [c])


def _engendros(L):   # no una bestia: muchas pequeñas, cada una de su grieta
    for x, y in ((0, 0), (5, 0), (9, 1)):
        L.filas(x, y, [".P", "PY", "PY", ".P"])
    L.filas(0, 5, ENGENDRO)
    L.filas(4, 6, ENGENDRO)
    L.filas(9, 6, ENGENDRO)
    L.filas(3, 10, [".rrrr.", "rrrrrR"])


def _hambre(L):   # del que cae sale otro: el bicho tumbado, abierto, y el gusanito que salta de el
    L.filas(0, 8, ["..rrr..", ".rYYrr.", "rrYYrrR", "rrrrrrR"])
    L.linea(3, 8, 5, 4, ['T', 'j'])
    L.linea(5, 4, 8, 3, ['T'])
    L.filas(8, 3, ENGENDRO)


def _olfato(L):   # va al que tiene menos vida: el engendro y la barra casi vacia del bicho
    L.filas(0, 1, [".TTT.", "TUTUT", "TTTTT", "w.w.w"])
    L.filas(7, 7, ENEMIGO_P)
    L.filas(6, 4, ["dddddd", "rrdddd"])
    for x, y in ((6, 2), (8, 1), (10, 2)):
        L.px(x, y, 'U')


def _no_se_cierran(L):   # se quedan abiertas: la del cielo y la del suelo, con el candado abierto de los «dos turnos»
    L.filas(0, 0, GRIETA)
    L.filas(0, 8, SUELO)
    L.filas(7, 1, ["UUUU", ".UP.", ".PU.", "UUUU"])   # el reloj de arena


def _manada(L):   # donde muerde uno, muerden todos: tres engendros sobre el mismo
    L.filas(3, 7, [".rrrr.", "rrrrrr", "rrrrrR", "rrrrRR"])
    L.filas(0, 2, ENGENDRO)
    L.filas(4, 1, ENGENDRO)
    L.filas(9, 2, ENGENDRO)
    L.px(2, 6, 'U')
    L.px(5, 5, 'U')
    L.px(9, 6, 'U')


def _roe(L):   # lo que protegia de la magia, roido: el escudo violeta con la raja (como el estado Roído)
    L.filas(1, 1, ["UUUUUUUUUU", "UPPPPYPPPP", "UPPPYYPPPP", "UPPYYYYPPj", "UPYYUYYPPj", "UPPYYYPPj.", ".UPPYPPj..", ".UPPPYPj..",
                   "..UPPPj...", "...Ujj...."])


def _mas_alcance(L):   # se abre mas lejos: la grieta a lo lejos y la regla
    L.filas(6, 0, GRIETA)
    L.linea(0, 10, 11, 10, ['l'])
    for x in (0, 11):
        L.linea(x, 9, x, 11, ['l'])
    L.linea(0, 5, 5, 5, ['U'])
    for x, y in ((4, 4), (4, 6), (3, 3), (3, 7)):
        L.px(x, y, 'U')


def _circulo_mas_grande(L):   # el agujero mas grande: el del suelo y las esquinas hacia fuera
    L.filas(2, 4, ["..PPPP..", ".PYYUYP.", "PYUYYYYP", ".PPPPPP."])
    for x, y, dx, dy in ((0, 0, 1, 1), (11, 0, -1, 1), (0, 11, 1, -1), (11, 11, -1, -1)):
        L.px(x, y, 'l')
        L.px(x + dx, y, 'l')
        L.px(x, y + dy, 'l')


FAUCES = ("eclipse", "Fauces del Vacío", [
    ("A  La bestia", [
        ("devorar", "Devorar", _devorar),
        ("arrastrar_al_agujero", "Arrastrar al agujero", _arrastrar),
        ("lo_que_se_traga", "Lo que se traga", _se_traga),
        ("bestia_entera", "Bestia entera", _bestia_entera),
        ("rugido_del_vacio", "Rugido del Vacío", _rugido),
    ]),
    ("B  Los engendros", [
        ("engendros", "Engendros", _engendros),
        ("hambre", "Hambre", _hambre),
        ("olfato", "Olfato", _olfato),
        ("las_grietas_no_se_cierran", "No se cierran", _no_se_cierran),
        ("manada", "Manada", _manada),
    ]),
    ("Nv5 comunes", [
        ("vacio_que_roe_a", "Vacío que roe", _roe),
        ("mas_alcance_a", "Más alcance", _mas_alcance),
        ("circulo_mas_grande_a", "Círculo más grande", _circulo_mas_grande),
    ]),
])
REPES_FAUCES = {"vacio_que_roe_b": "vacio_que_roe_a", "mas_alcance_b": "mas_alcance_a", "circulo_mas_grande_b": "circulo_mas_grande_a"}

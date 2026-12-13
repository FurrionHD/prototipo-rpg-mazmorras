# ============================================================
#  iconos_magias_heraldo.py -- LOS ICONOS DE LOS NODOS DEL HERALDO DEL VACIO (13/12). Lo junta tools/iconos_magias_pixel.py. Las
#  piezas de la magia: la CORONA de esquirlas (borde P, dentro el vacio Y, puntas U), el que la lleva (plata) y la GRIETA.
# ============================================================
import iconos_magias_fauces as F

GRIETA, SUELO, ENEMIGO_C, ENEMIGO_P = F.GRIETA, F.SUELO, F.ENEMIGO_C, F.ENEMIGO_P
CORONA = ["....U....", "P..PUP..P", "PP.PYP.PP", "PYPPYPPYP", "PYYPYPYYP", "jTTTTTTTj"]
CORONITA = ["P.U.P", "PPYPP", "jTTTj"]
TUYO = [".ll.", ".lm.", "llmm", "llmm"]                       # uno de los tuyos, de busto


def _elegido(L):   # uno solo: el busto grande con su corona
    L.filas(2, 0, CORONA)
    L.filas(3, 6, [".llll.", ".lYYm.", ".llmm.", "lllmmm", "llllmm", "llllmm"])


def _sequito(L):   # uno abre la puerta y los demas ya estaban: el de delante con su corona y dos detras
    for x in (0, 9):
        L.filas(x, 5, ["P.P", "PUP", "TTT", "lYl", "mmm", "lmm"])
    L.filas(3, 0, ["P.PP.P", "PYUUYP", "PYPPYP", "jTTTTj", ".lYYm.", ".llmm.", ".llmm.", "lllmmm", "llllmm", "llllmm"])


def _golpes(L):   # mas golpes: tres tajos del Vacio y el «mas»
    for x in (0, 3, 6):
        L.linea(x, 11, x + 5, 3, ['P'])
        L.linea(x + 1, 11, x + 5, 4, ['Y'])
        L.px(x + 5, 2, 'U')
    L.linea(1, 1, 1, 5, ['w'])
    L.linea(0, 3, 2, 3, ['w'])
    L.px(0, 3, 'w')


def _arrancado(L):   # lo que le falta a el te protege: del bicho sale un trozo y se hace escudo tuyo
    L.filas(0, 7, [".rrrr.", "rrrrPY", "rrrPYY", "rrrrPY", "rrrrrP"])
    for x, y in ((5, 5), (6, 4), (4, 6)):
        L.px(x, y, 'U')
    L.filas(6, 0, ["UUUUUU", "UPPPPj", "UPUUPj", "UPPPPj", ".UPPj.", "..Uj.."])


def _ensanarse(L):   # siempre en el mismo sitio: el bicho y tres grietas, cada vez mas hondas
    L.filas(2, 5, ["..rrrr..", ".rrrrrr.", "rrrrrrrr", "rrrrrrrR", "rrrrrrrR", "rrrrrrRR", "........"])
    L.linea(2, 1, 4, 5, ['U'])
    L.linea(5, 0, 5, 5, ['P', 'U'])
    L.linea(9, 1, 7, 5, ['P'])
    L.filas(4, 5, [".PP.", "PYYP", "PYYP", ".PYP", "..P."])


def _escudo(L):   # el escudo del Vacio: negro con estrellas y labio violeta
    L.filas(1, 0, ["PPPPUUPPPP", "PYYYYYYYYP", "PYUYYYYYYP", "PYYYYYUYYP", "PYYYYYYYYj", "PYYUYYYYYj", ".PYYYYYYj.", ".PYYYYUYj.",
                   "..PYYYYj..", "...PYYj...", "....Pj...."])


def _despierta(L):   # la corona se cierra y algo abre los ojos
    L.filas(0, 0, ["P...P..P...P", "PP.PU..UP.PP", "PYPPYPPYPPYP", "PYYPYYYYPYYP", "jTTTTTTTTTTj"])
    L.filas(1, 5, ["YYYYYYYYYY", "YwUYYYYUwY", "YUwUYYUwUY", "YYUUYYUUYY", "YYYYYYYYYY", ".YYTTTTYY.", "..YYYYYY.."])


def _traga(L):   # se lo traga: el bicho ya medio dentro del agujero, y las esquirlas que bajan con el
    L.filas(0, 7, ["..PPPPPPPP..", "PPYYYYYYYYPP", "PYUYYYYYYUYP", "PPYYYUYYYYPP", "..PPPPPPPP.."])
    L.filas(3, 2, [".rrrr.", "rrrrrr", "rYrrYr", "rrrrrR", "rrrrRR", "rrrrRR", "YrrrRY"])
    for x, y in ((1, 1), (10, 0), (1, 5), (10, 4)):
        L.linea(x, y, x, y + 1, ['U', 'P'])


def _velocidad(L):   # la bota y la estela del Vacio
    L.filas(4, 1, [".lllm.", ".lllm.", ".lllm.", ".lllm.", ".llllm..", ".lllllll", ".mmmmmmm"])
    for y, x in ((2, 1), (5, 0), (8, 2)):
        L.linea(x, y, 4, y, ['P', 'U'])
    L.filas(1, 9, ["..PPPPPPPP", "PPYYUYYYYP", "..PPPPPPPP"])


def _crece(L):   # entre todos la abren: la grieta grande y los golpes que la empujan
    L.filas(3, 0, ["...P..", "..PYP.", ".PYYP.", "PYUYYP", "PYYYYP", "PYYUYP", "PYYYYP", ".PUYYP", ".PYYP.", "..PYP.", "..PP..", "..P..."])
    for x, s in ((0, 1), (11, -1)):
        for y in (3, 8):
            L.px(x, y, 'U')
            L.px(x + s, y, 'U')
            L.px(x, y - 1, 'P')
            L.px(x, y + 1, 'P')


def _atras(L):   # del que cae vuelve la vida a los que quedan: el bicho tumbado y la cruz que sube
    L.filas(0, 9, ["..rrrrrr....", ".rrrYYrrrR..", "rrrrrrrrRR.."])
    L.linea(5, 8, 6, 6, ['P', 'U'])
    L.linea(6, 6, 5, 5, ['P', 'U'])
    L.filas(3, 0, ["..gg..", "..gg..", "gggggg", "ggggGG", "..gG.."])
    for x, y in ((1, 5), (10, 5), (9, 7)):
        L.px(x, y, 'U')


HERALDO = ("manto_prismatico", "Heraldo del Vacío", [
    ("A  El elegido", [
        ("el_elegido", "El elegido", _elegido),
        ("mas_golpes", "Más golpes", _golpes),
        ("lo_arrancado_es_tuyo", "Lo arrancado es tuyo", _arrancado),
        ("ensanarse", "Ensañarse", _ensanarse),
    ]),
    ("B  El séquito", [
        ("el_sequito", "El séquito", _sequito),
        ("velocidad", "Velocidad", _velocidad),
        ("la_grieta_crece", "La grieta crece", _crece),
        ("nadie_se_queda_atras", "Nadie se queda atrás", _atras),
    ]),
    ("Comunes", [
        ("vacio_que_roe_a", "Vacío que roe", F._roe),
        ("escudo_del_vacio_a", "Escudo del Vacío", _escudo),
        ("heraldo_despierta_a", "El Heraldo despierta", _despierta),
        ("se_lo_traga_a", "Se lo traga", _traga),
    ]),
])
REPES_HERALDO = {"vacio_que_roe_b": "vacio_que_roe_a", "escudo_del_vacio_b": "escudo_del_vacio_a",
                 "heraldo_despierta_b": "heraldo_despierta_a", "se_lo_traga_b": "se_lo_traga_a"}

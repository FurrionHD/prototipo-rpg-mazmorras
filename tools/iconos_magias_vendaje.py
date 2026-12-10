# ============================================================
#  iconos_magias_vendaje.py -- LOS ICONOS DE LOS NODOS DEL VENDAJE DE LUZ (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: la VENDA de tela clara con su luz dorada (los dorados de la Luz: iconos_magias_luz).
# ============================================================
import iconos_habilidades_pixel as base
import iconos_magias_luz  # noqa: F401  (los dorados 5-8)

base.PAL.update({
    '{': (244, 236, 214), '}': (196, 182, 150), '|': (130, 116, 90),   # la TELA de la venda
})

ROLLO = [".{{{.", "{{}{|", "{}6}|", "{{}{|", ".}||."]
TIRA = "{{}{{}{{}{{}"
CORAZON_C = ["66.66", "65667", "76678", ".778.", "..8.."]
PUNO = [".nnnn.", "nnnnnn", "nNnNnN", "nnnnnn", ".nnnN.", "..nN.."]
GOTA = [".r.", "rpr", "rrR", ".R."]


def tira(L, x0, y, largo):
    for k in range(largo):
        L.px(x0 + k, y, TIRA[k % len(TIRA)])
        L.px(x0 + k, y + 1, '}' if k % 3 else '|')


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, '6')
    L.px(0, y - 1, '6')
    L.px(11, y - 1, '6')


# ------------------------------------------------------------------ los nodos
def _venda_gruesa(L):   # mas tela, mas luz: el rollo grande
    L.filas(1, 1, [
        "..{{{{{..",
        ".{{{}{{|.",
        "{{}}}}{||",
        "{}}666}||",
        "{}}656}||",
        "{}}666}||",
        "{{}}}}{||",
        ".{{{}{||.",
        "..}|||...",
    ])
    L.px(11, 0, '5')


def _cura_que_dura(L):   # menos de golpe y mas poco a poco: el rollo y el reloj de arena
    L.filas(0, 5, ROLLO)
    L.filas(6, 1, ["HHHHHH", ".v66v.", "..66..", "..vv..", ".v66v.", ".6666.", "HHHHHH"])


def _brazo_largo(L):   # llega mas lejos: la tira larga y la regla
    L.filas(0, 2, ROLLO)
    tira(L, 5, 4, 7)
    regla(L, 10)


def _primeros_auxilios(L):   # uno se venda mejor a si mismo: el brazo vendado
    L.filas(4, 0, [".nn.", "nnnn", "nnnN", "nnNN"])   # la mano abierta arriba y el brazo vendado
    L.filas(4, 4, ["{{{{", "}}}}", "{{{{", "}}}}", "{{{{", "nnnN", "nnNN", "nnNN"])
    L.px(9, 3, '5')
    L.px(2, 6, '5')


def _venda_que_salta(L):   # la luz que sobra salta al de al lado: la tira en arco de uno a otro
    L.filas(0, 7, CORAZON_C)
    L.filas(7, 7, CORAZON_C)
    L.arco(6, 7, 4.2, 195, 345, ['{', '}', '{', '}'])


def _luz_que_no_se_ve(L):   # los de enfrente ni se enteran: el ojo cerrado
    L.filas(1, 3, ["..........", "l........l", ".llllllll.", ".l.l..l.l."])   # el ojo CERRADO (parpado y pestañas)
    L.filas(4, 7, CORAZON_C)


def _al_limite(L):   # al que va a caer, ademas le sostiene: el corazon casi vacio en una venda
    L.filas(3, 1, [".ss.ss.", "sssssss", "ssssssS", "sssssSS", ".s778S.", "..778..", "...8..."])
    tira(L, 0, 9, 12)


def _cierra_la_herida(L):   # lo que sangra deja de sangrar: la gota y la tira cruzada
    L.filas(2, 1, [
        "...r...",
        "..rpr..",
        ".rpprr.",
        "rrrrrrR",
        "rrrrrRR",
        ".rrRRR.",
    ])
    tira(L, 0, 5, 12)


def _venda_firme(L):   # curado y con ganas de devolverla
    L.filas(0, 6, ROLLO)   # el rollo y la daga en alto: curado y a devolverla
    base.daga_v(L, 6, 0, 6, punta_abajo=False)
    L.px(11, 1, '5')


VENDAJE = ("vendaje_de_luz", "Vendaje de luz", [
    ("A", [
        ("venda_gruesa", "Venda gruesa", _venda_gruesa),
        ("brazo_largo", "Brazo largo", _brazo_largo),
        ("venda_que_salta", "Venda que salta", _venda_que_salta),
        ("luz_que_no_se_ve_a", "Luz que no se ve", _luz_que_no_se_ve),
    ]),
    ("B", [
        ("cura_que_dura", "Cura que dura", _cura_que_dura),
        ("primeros_auxilios", "Primeros auxilios", _primeros_auxilios),
        ("al_limite", "Al límite", _al_limite),
        ("cierra_la_herida", "Cierra la herida", _cierra_la_herida),
        ("venda_firme", "Venda firme", _venda_firme),
    ]),
])
REPES_VENDAJE = {"venda_que_salta_a5": "venda_que_salta", "luz_que_no_se_ve_a5": "luz_que_no_se_ve_a",
                 "luz_que_no_se_ve_b": "luz_que_no_se_ve_a", "venda_firme_b5": "venda_firme",
                 "luz_que_no_se_ve_b5": "luz_que_no_se_ve_a"}

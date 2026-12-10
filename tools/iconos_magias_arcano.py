# ============================================================
#  iconos_magias_arcano.py -- LOS ICONOS DE LOS NODOS DEL PULSO ARCANO (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: DOS ORBES violetas en helice (los del Pulso menor: colores 1-4 de iconos_magias_pixel).
# ============================================================
import math

import iconos_magias_brasa as B   # noqa: F401  (MAS, enemigos)

ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_G = ["..rr..", ".rrrr.", "rrrrrr", "rrrrrr", "rrrrrR", "rrrrRR"]   # uno grande (jefe, mutante)


def orbe(L, cx, cy, r=1.4):
    L.disco(cx, cy, r, '3', luz='2', sombra='4')
    L.px(cx - r * 0.45, cy - r * 0.45, '1')


def helice(L, x0, x1, y, amp=2.0, n=2):
    """Las estelas de 'n' orbes enroscadas de x0 a x1 alrededor de la linea y."""
    for k in range(n):
        fase = 2.0 * math.pi * k / n
        for x in range(int(x0), int(x1) + 1):
            t = (x - x0) / max(x1 - x0, 1)
            L.px(x, y + amp * math.sin(t * 2.6 * math.pi + fase), '4' if t < 0.5 else '3')


def regla(L, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, '2')
    L.px(0, y - 1, '2')
    L.px(11, y - 1, '2')


# ------------------------------------------------------------------ los nodos
def _helice_cerrada(L):   # los dos se funden en uno: una estela y un orbe grande
    L.linea(0, 6, 6, 6, ['4', '3'])
    orbe(L, 8.6, 6, 2.6)


def _helice_abierta(L):   # se separan: dos estelas en V, un orbe en cada punta
    L.linea(0, 6, 7, 2, ['4', '3'])
    L.linea(0, 6, 7, 10, ['4', '3'])
    orbe(L, 9, 2, 1.4)
    orbe(L, 9, 10, 1.4)


def _tercer_orbe(L):   # uno mas: tres estelas enroscadas y tres orbes
    for y in (2, 6, 10):
        L.linea(0, y, 6, y, ['4', '3'])
        orbe(L, 8.4, y, 1.5)


def _eco(L):   # el segundo entra por donde abrio el primero: el bicho y dos ondas detras
    L.filas(6, 5, ENEMIGO_P)
    orbe(L, 4, 7, 1.6)
    L.arco(4, 7, 3.4, 120, 240, ['2'])
    L.arco(4, 7, 5.0, 130, 230, ['3'])


def _contra_lo_grande(L):   # jefes y mutantes: el bicho grande y el orbe
    L.filas(5, 3, ENEMIGO_G)
    L.filas(6, 0, ["a.a.a", "aaaaa"])   # su marca: la corona de los grandes
    orbe(L, 2.4, 7, 1.8)


def _grieta(L):   # la defensa magica se agrieta: el bicho con la raja violeta encima
    L.disco(6, 6, 4.6, '3', luz='2', sombra='4')   # su escudo magico...
    L.filas(4, 1, ["..ii", ".ii.", "..ii", ".ii.", "ii..", ".ii.", "..ii", ".ii.", "ii.."])   # ...con la raja de arriba abajo


def _silencio(L):   # sin magias: el bocadillo tachado
    L.filas(1, 1, ["eeeeeeeee", "e.......e", "e.......e", "eeeeeeeee", "..ee.....", ".ee......"])
    L.linea(2, 1, 8, 4, ['r'])
    L.linea(2, 4, 8, 1, ['r'])
    orbe(L, 9, 9, 1.6)


def _alcance_largo(L):   # mas lejos: la helice larga y la regla
    helice(L, 0, 9, 5, 1.6, 2)
    orbe(L, 10.4, 5, 1.2)
    regla(L, 10)


def _sello_mayor(L):   # el circulo grande: el aro y sus ocho runas
    L.arco(6, 6, 5.2, 0, 360, ['4', '3'])
    orbe(L, 6, 6, 1.4)
    for k in range(8):
        a = math.radians(-90 + 45 * k)
        L.px(6 + 5.2 * math.cos(a), 6 + 5.2 * math.sin(a), 'a')


ARCANO = ("pulso_arcano", "Pulso arcano", [
    ("A  Un solo golpe", [
        ("helice_cerrada", "Hélice cerrada", _helice_cerrada),
        ("contra_lo_grande", "Contra lo grande", _contra_lo_grande),
        ("grieta_arcana_a", "Grieta arcana", _grieta),
        ("silencio_a", "Silencio", _silencio),
        ("alcance_largo_a", "Alcance largo", _alcance_largo),
        ("sello_mayor_a", "Sello mayor", _sello_mayor),
    ]),
    ("B  Dos frentes", [
        ("helice_abierta", "Hélice abierta", _helice_abierta),
        ("tercer_orbe", "Tercer orbe", _tercer_orbe),
        ("eco", "Eco", _eco),
    ]),
])
REPES_ARCANO = {"grieta_arcana_b": "grieta_arcana_a", "alcance_largo_b": "alcance_largo_a", "sello_mayor_b": "sello_mayor_a",
                "silencio_b": "silencio_a"}

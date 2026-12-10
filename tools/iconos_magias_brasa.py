# ============================================================
#  iconos_magias_brasa.py -- LOS ICONOS DE LOS NODOS DE LA BRASA (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: el CONO DE LLAMA que sale de la mano (corazon claro, borde rojo).
# ============================================================
import iconos_habilidades_pixel as base

base.PAL.update({
    '9': (255, 240, 160), '0': (255, 172, 60), '#': (228, 88, 32), '$': (138, 38, 20),   # el FUEGO
    '&': (120, 196, 250), '(': (50, 112, 214),                                            # el MANA (azul)
})

ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrR"]
ENEMIGO_C = [".r.", "rrr", "rrR"]
LLAMA = ["..0..", ".00#.", ".090#", "0990#", "#999$", ".#9$."]
LLAMA_C = [".0.", "09#", "#9$"]
MAS = [".E.", "EEE", ".E."]


def cono(L, x0, y, largo, abre):
    """El cono de llama: sale en punta de x0 y se abre 'abre' por cada lado al final."""
    for k in range(largo + 1):
        h = abre * k / max(largo, 1)
        x = x0 + k
        hi = int(round(h))
        for dy in range(-hi, hi + 1):
            d = abs(dy) / max(h, 0.5)
            c = '9' if d < 0.34 else ('0' if d < 0.7 else '#')
            if k == largo and abs(dy) == hi:
                c = '$'
            L.px(x, y + dy, c)


# ------------------------------------------------------------------ los nodos
def _cono_concentrado(L):   # menos abanico y mas soplete
    cono(L, 0, 6, 11, 1.6)


def _cono_abierto(L):   # el fuego se abre a los lados
    cono(L, 1, 6, 9, 5.2)


def _atizar(L):   # al que ya arde, mas leña
    L.filas(4, 7, ENEMIGO_P)
    L.filas(4, 1, LLAMA)
    L.filas(0, 8, ["hH..", ".hH.", "..hH"])


def _prende_mas(L):   # lo que toca arde: el bicho envuelto y un "+"
    L.filas(2, 7, ENEMIGO_P)
    L.filas(2, 2, LLAMA)
    L.filas(9, 0, MAS)


def _chispa_doble(L):   # dos llamaradas por el precio de una
    cono(L, 0, 3, 8, 2.0)
    cono(L, 3, 8, 8, 2.0)


def _cono_largo(L):   # la llama llega mas lejos: el cono y la regla
    cono(L, 0, 5, 11, 2.4)
    for x in range(0, 12, 2):
        L.px(x, 10, '0')
    L.px(0, 9, '0')
    L.px(11, 9, '0')


def _racha_por_quemados(L):   # cuanto mas arde el grupo, mas sopla: tres llamitas y la flecha arriba
    for x in (0, 4, 8):
        L.filas(x + 1 - 1, 8, LLAMA_C)
    L.filas(3, 0, ["...E...", "..EEE..", ".EEEEE.", "...E...", "...E..."])


def _chispa_de_mana(L):   # lo que arde devuelve mana: la llama y la gota azul que vuelve
    L.filas(0, 4, LLAMA)
    L.filas(8, 5, [".&.", "&&(", "&((", ".(."])
    L.arco(6.5, 4.5, 3.2, 200, 330, ['(', '&'])


BRASA = ("brasa", "Brasa", [
    ("A", [
        ("cono_concentrado", "Cono concentrado", _cono_concentrado),
        ("atizar", "Atizar", _atizar),
        ("prende_mas_a", "Prende más", _prende_mas),
        ("chispa_doble", "Chispa doble", _chispa_doble),
        ("cono_largo_a", "Cono largo", _cono_largo),
    ]),
    ("B", [
        ("cono_abierto", "Cono abierto", _cono_abierto),
        ("racha_por_quemados", "Racha por quemados", _racha_por_quemados),
        ("chispa_de_mana", "Chispa de maná", _chispa_de_mana),
    ]),
])
REPES_BRASA = {"chispa_doble_a5": "chispa_doble", "cono_largo_a5": "cono_largo_a", "prende_mas_b": "prende_mas_a",
               "cono_largo_b": "cono_largo_a", "chispa_de_mana_b5": "chispa_de_mana", "cono_largo_b5": "cono_largo_a"}

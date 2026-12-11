# ============================================================
#  iconos_magias_filos_epicos.py -- LOS ICONOS DE LOS NODOS DEL FILO RADIANTE Y DEL FILO UMBRIO (11/12). Lo junta
#  tools/iconos_magias_pixel.py. Lo comun, el dibujo de los Filos de siempre (iconos_magias_filos.comunes) con su color;
#  lo unico de cada uno, su dibujo propio.
# ============================================================
import iconos_habilidades_pixel as base
import iconos_magias_luz as LZ
from iconos_magias_filos import comunes, hoja, aro, _repes, ENEMIGO_P, ENEMIGO_C

LUZ = ('5', '6', '7')        # la luz dorada (iconos_magias_luz)
SOMBRA = ('2', '3', '4')     # el violeta (el del Pulso)
SOL = ["..6..", ".656.", "65556", ".656.", "..6.."]
LUNA = ["..33", ".3..", "3...", "3...", ".3..", "..33"]
OJOS = ["2.2"]


def _destello(L, x, y, c='5'):
    L.px(x, y, c)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        L.px(x + dx, y + dy, '6')


# ------------------------------------------------------------------ RADIANTE
def _rad():
    t = LUZ
    hondo, grupo, agarra, usos, alcance, _ = comunes(t)

    def alumbra(L):   # cada tajo cura a los de cerca: la hoja y dos corazones pequeños
        hoja(L, 0, 10, 5, t)
        L.filas(7, 6, ["rr.rr", "rprrR", "RrrrR", ".RrR.", "..R.."])   # (en rojo: en luz se confundia con la hoja)
        L.filas(8, 1, ["r.r", "rrR", ".R."])

    def vista(L):   # lo que no puede esconderse: el bicho y el sol encima
        L.filas(4, 7, ENEMIGO_P)
        L.filas(4, 0, SOL)
        for x, y in ((1, 2), (10, 2), (2, 5), (9, 5)):
            L.px(x, y, '6')

    def amanecer(L):   # el sol que sale del horizonte y cura
        L.disco(5.5, 9.0, 3.6, '6', luz='5', sombra='7')
        for x in range(12):
            L.px(x, 9, '8' if x % 3 else '7')
            L.px(x, 10, '.')
            L.px(x, 11, '.')
        for x, y in ((0, 4), (2, 2), (5, 0), (6, 0), (9, 2), (11, 4)):
            L.px(x, y, '6')
        L.filas(4, 10, ["6.6", ".7."])

    def campo(L):   # el aro y la luz que cae: sin sombra donde esconderse
        aro(L, t)
        L.filas(4, 3, SOL)
        _destello(L, 1, 6)
        _destello(L, 10, 7)

    return ("filo_radiante", "Filo radiante", [
        ("A  En tu filo", [("filo_hondo", "Filo hondo", hondo), ("agarra_mejor_a", "Agarra mejor", agarra),
                           ("mas_usos_a", "Más usos", usos), ("filo_que_alumbra", "Filo que alumbra", alumbra),
                           ("a_la_vista_a", "A la vista", vista), ("amanecer_a", "Amanecer", amanecer),
                           ("alcance_largo_a", "Alcance largo", alcance)]),
        ("B  Para todos", [("filo_para_el_grupo", "Filo para el grupo", grupo), ("campo_de_claridad", "Campo de claridad", campo)]),
    ])


# ------------------------------------------------------------------ UMBRIO
def _umb():
    t = SOMBRA
    hondo, grupo, agarra, usos, alcance, _ = comunes(t)

    def sin_avisar(L):   # el portador se pierde en la sombra: la silueta y la hoja
        L.filas(1, 3, base.SILUETA)
        L.filas(1, 9, ["kkkkkk"])
        hoja(L, 6, 9, 5, t, grueso=False)

    def oscuridad(L):   # al que no ve le entra sin que nada lo pare: el bicho con los ojos tapados y el golpe que atraviesa
        L.filas(6, 6, ENEMIGO_P)
        L.filas(6, 6, ["..k..", ".kkk."])
        hoja(L, 1, 8, 5, t, grueso=False)
        L.filas(8, 0, ["..w", ".w.", "w.."])

    def noche(L):   # la luna y los que se quedan con miedo
        L.filas(1, 0, LUNA)
        for x in (5, 9):
            L.filas(x - 1, 8, ENEMIGO_C + [])
        L.filas(5, 3, ["2.2"])
        L.filas(9, 4, ["2.2"])
        L.px(7, 1, '1')
        L.px(10, 0, '2')

    def campo(L):   # el aro oscuro y los ojos que se abren dentro
        aro(L, t)
        L.filas(2, 6, ["KKKKKKKK"])
        L.filas(3, 5, OJOS)
        L.filas(7, 7, OJOS)
        L.filas(5, 8, ["1.1"])

    return ("filo_umbrio", "Filo umbrío", [
        ("A  En tu filo", [("filo_hondo", "Filo hondo", hondo), ("agarra_mejor_a", "Agarra mejor", agarra),
                           ("mas_usos_a", "Más usos", usos), ("sin_avisar", "Sin avisar", sin_avisar),
                           ("golpe_en_la_oscuridad_a", "Golpe en la oscuridad", oscuridad),
                           ("noche_cerrada_a", "Noche cerrada", noche), ("alcance_largo_a", "Alcance largo", alcance)]),
        ("B  Para todos", [("filo_para_el_grupo", "Filo para el grupo", grupo), ("campo_de_sombras", "Campo de sombras", campo)]),
    ])


FILO_RAD = _rad()
FILO_UMB = _umb()
REPES_FILOS_EPICOS = {"filo_radiante": _repes("amanecer", "a_la_vista"),
                      "filo_umbrio": _repes("noche_cerrada", "golpe_en_la_oscuridad")}

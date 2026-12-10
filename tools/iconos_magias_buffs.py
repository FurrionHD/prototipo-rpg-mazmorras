# ============================================================
#  iconos_magias_buffs.py -- LOS ICONOS DE LOS NODOS DE FORTALEZA Y DEBILIDAD (10/12), y el del estado FUERZA ROBADA.
#  Lo junta tools/iconos_magias_pixel.py.
#  FORTALEZA: el BRAZO flexionado con su brillo dorado (los dorados de la Luz). DEBILIDAD: el HUESO que se quiebra, con su
#  aura violeta (los violetas del Pulso).
# ============================================================
import math

import iconos_habilidades_pixel as base
import iconos_magias_luz as LZ
import iconos_magias_brasa as B

MAS = B.MAS
ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C
# el brazo FLEXIONADO: el puño arriba a la izquierda, el antebrazo de pie y el biceps marcado encima del brazo tumbado
BRAZO = [".nnn......", "nnnnn.....", "nnnnN.....", ".nnn......", ".nnn.nnn..", ".nnnnnnnn.", "..nnnnnnnN", "....NNNNN."]
HUESO = ["ee....", "eee...", ".eee..", "..e.e.", "....ee", "....ee"]
RELOJ = ["HHHH", ".66.", "..6.", ".66.", "HHHH"]


def brazo(L, x, y, brillo=True):
    L.filas(x, y, BRAZO)
    if brillo:
        L.px(x + 6, y + 2, '5')
        L.px(x + 8, y + 3, '6')


def hueso(L, x, y):
    L.filas(x, y, HUESO)
    L.px(x + 3, y + 3, '4')   # la raja
    L.px(x + 6, y + 1, '2')
    L.px(x - 1, y + 5, '3')


def bocadillo(L, c):
    L.filas(0, 0, ["eeeeeeeeee", "e" + c * 8 + "e", "eeeeeeeeee", "..ee......", ".ee......."])


def aro(L, cols):
    LZ.elipse(L, 5.5, 8.5, 5.4, 2.4, cols)


# ------------------------------------------------------------------ FORTALEZA
def _f_ancho(L):
    aro(L, ['6', '7', '8', '7'])
    brazo(L, 1, 0)


def _f_fuerza(L):
    brazo(L, 0, 3, False)
    L.filas(4, 6, ["nnnn"])   # el biceps, mas gordo
    L.filas(9, 0, MAS)


def _f_dura(L):
    brazo(L, 0, 2)
    L.filas(8, 6, RELOJ)


def _f_distancia(L):   # la mandas a donde estan: el brazo y la flecha que va lejos
    brazo(L, 0, 4, False)
    L.linea(5, 3, 10, 0, ['6', '7'])
    L.filas(8, 0, ["666", ".66", "6.6"])
    LZ.elipse(L, 9.5, 9.5, 2.0, 1.0, ['6', '7'])


def _f_miedo(L):   # sin miedo: la calavera pequeña tachada
    L.filas(2, 2, [".eeeee.", "eeeeeee", "eiieiie", "eeeieee", ".eeeee."])
    L.linea(1, 1, 10, 9, ['r'])
    L.linea(10, 1, 1, 9, ['r'])


def _f_aguante(L):   # ademas de fuerza, aliento: el brazo y el rayo de energia
    brazo(L, 0, 4, False)
    L.filas(8, 0, ["..E", ".E.", "EEE", ".E.", "E.."])


def _f_oracion(L):
    bocadillo(L, '6')
    brazo(L, 2, 4, False)


def _f_campo(L):   # el aro de fuerza y las motas que suben
    aro(L, ['7', '6', '7', '8'])
    for x, y in ((2, 5), (5, 3), (8, 5), (4, 1), (7, 0)):
        L.px(x, y, '6' if y > 2 else '5')


FORTALEZA = ("fortaleza", "Fortaleza", [
    ("A  La fuerza que se llevan", [("circulo_ancho_a", "Círculo ancho", _f_ancho), ("mas_fuerza_a", "Más fuerza", _f_fuerza),
                                    ("dura_mas_a", "Dura más", _f_dura), ("a_distancia", "A distancia", _f_distancia),
                                    ("sin_miedo_a", "Sin miedo", _f_miedo), ("aguante_a", "Aguante", _f_aguante),
                                    ("oracion_corta_a", "Oración corta", _f_oracion)]),
    ("B  El campo de fuerza", [("campo_de_fuerza", "Campo de fuerza", _f_campo)]),
])
REPES_FORTALEZA = {"circulo_ancho_b": "circulo_ancho_a", "mas_fuerza_b": "mas_fuerza_a", "dura_mas_b": "dura_mas_a",
                   "sin_miedo_b": "sin_miedo_a", "aguante_b": "aguante_a", "oracion_corta_b": "oracion_corta_a"}


# ------------------------------------------------------------------ DEBILIDAD
def _d_doble(L):   # pega menos y se cubre peor: el hueso y el escudo roto
    hueso(L, 0, 1)
    L.filas(6, 5, ["mmmm.", "mlld.", "ml.dm", ".ld.."])


def _d_pega(L):   # se le queda: el bicho con el aura violeta
    L.filas(2, 6, ENEMIGO_P)
    LZ.elipse(L, 4.5, 7.0, 4.4, 3.6, ['3', '2', '3', '4'], 200, 340)
    L.filas(9, 0, MAS)


def _d_debil(L):   # mas debil: el hueso con la raja y la flecha abajo
    hueso(L, 0, 0)
    L.filas(7, 5, ["..r..", "..r..", "rrrrr", ".rrr.", "..r.."])   # la flecha hacia abajo


def _d_roba(L):   # lo que pierde, lo ganas: de el a tu brazo
    L.filas(0, 9, ENEMIGO_C)
    L.linea(2, 8, 4, 6, ['3', '2'])
    brazo(L, 2, 0, False)


def _d_quita(L):   # quita mejoras: la flecha verde rota
    L.filas(4, 0, ["..g..", ".qgg.", "g.g.G"])
    L.filas(5, 4, [".g.", ".G."])
    L.filas(3, 8, ENEMIGO_P)


def _d_dura(L):
    hueso(L, 0, 2)
    L.filas(7, 6, ["HHHH", ".22.", "..2.", ".22.", "HHHH"])


def _d_oracion(L):
    bocadillo(L, '2')
    hueso(L, 5, 5)


def _d_campo(L):   # el suelo agrietado violeta
    aro(L, ['3', '2', '3', '4'])
    L.linea(3, 8, 6, 9, ['2'])
    L.linea(6, 9, 9, 7, ['2'])
    L.linea(5, 7, 6, 9, ['1'])


def _d_reciben(L):   # reciben mas: el bicho y los golpes que le entran
    L.filas(4, 6, ENEMIGO_P)
    L.filas(0, 0, MAS)
    for x, y in ((3, 4), (9, 4), (6, 3)):
        L.px(x, y, 'E')


def _d_ancho(L):
    aro(L, ['4', '3', '2', '3'])
    hueso(L, 3, 1)


def _d_puas(L):   # golpes que cargan: las puas que salen del suelo
    aro(L, ['3', '2', '3', '4'])
    for x in (2, 5, 8):
        L.filas(x, 3, [".e.", ".e.", "eme", "mdm"])


DEBILIDAD = ("debilidad", "Debilidad", [
    ("A  La maldición", [("doble_maldicion", "Doble maldición", _d_doble), ("se_pega_mejor_a", "Se pega mejor", _d_pega),
                         ("mas_debil_a", "Más débil", _d_debil), ("lo_que_pierde_lo_ganas", "Lo que pierde, lo ganas", _d_roba),
                         ("quita_mejoras", "Quita mejoras", _d_quita), ("dura_mas_a", "Dura más", _d_dura),
                         ("oracion_corta_a", "Oración corta", _d_oracion)]),
    ("B  El campo de quebranto", [("campo_de_quebranto", "Campo de quebranto", _d_campo), ("reciben_mas", "Reciben más", _d_reciben),
                                  ("circulo_ancho", "Círculo ancho", _d_ancho), ("golpes_que_cargan", "Golpes que cargan", _d_puas)]),
])
REPES_DEBILIDAD = {"mas_debil_b": "mas_debil_a", "dura_mas_b": "dura_mas_a", "oracion_corta_b": "oracion_corta_a"}


# ------------------------------------------------------------------ EL ESTADO FUERZA ROBADA (assets/ui/estados)
def fuerza_robada(L):   # el brazo con la fuerza violeta que le llega
    brazo(L, 2, 4, False)
    L.linea(9, 0, 11, 3, ['4', '3', '2'])
    L.linea(6, 0, 8, 3, ['4', '3', '2'])

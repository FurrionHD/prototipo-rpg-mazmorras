# ============================================================
#  iconos_magias_luz.py -- LOS ICONOS DE LOS NODOS DE LA LUZ RESTAURADORA (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: el CORAZON DORADO de su libro (tools/libros_emblemas.py) y el circulo de luz en el suelo.
# ============================================================
import math

import iconos_habilidades_pixel as base

base.PAL.update({
    '5': (255, 252, 230), '6': (255, 228, 132), '7': (228, 172, 58), '8': (144, 96, 28),   # la LUZ dorada
})

CORAZON = [".66.66.", "6556667", "6566677", "7666778", ".67778.", "..778..", "...8..."]
CORAZON_C = ["66.66", "65667", "76678", ".778.", "..8.."]
ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrR"]


def elipse(L, cx, cy, rx, ry, colores, a0=0, a1=360):
    n = 72
    for k in range(n + 1):
        t = k / n
        a = math.radians(a0 + (a1 - a0) * t)
        L.px(cx + rx * math.cos(a), cy + ry * math.sin(a), colores[min(int(t * len(colores)), len(colores) - 1)])


def destello(L, x, y):
    L.px(x, y, '5')


# ------------------------------------------------------------------ los nodos
def _circulo_ancho(L):   # el circulo llega mas lejos: el aro del suelo ancho y el corazon dentro
    elipse(L, 5.5, 8.0, 5.4, 2.6, ['7', '6', '7', '8'])
    L.filas(4, 2, CORAZON_C)
    destello(L, 0, 4)
    destello(L, 11, 4)


def _luz_que_se_queda(L):   # el circulo se queda en el suelo y sube una columnita de luz
    elipse(L, 5.5, 9.0, 5.0, 2.0, ['8', '7', '6', '7'])
    L.linea(5, 1, 5, 8, ['5', '6', '6', '7'])
    L.linea(6, 2, 6, 8, ['6', '6', '7', '7'])
    destello(L, 2, 4)
    destello(L, 9, 3)


def _al_mas_herido(L):   # el reparto se va al que menos vida tiene: el corazon medio vacio recibe el rayo
    L.filas(4, 4, [".kk.kk.", "kkkkkkK", "kkkkkKK", "7666778", ".67778.", "..778..", "...8..."])
    L.linea(1, 0, 4, 3, ['5', '6'])
    L.linea(0, 1, 3, 4, ['6', '7'])
    destello(L, 10, 1)


def _oracion_corta(L):   # 3 frases -> 2: el bocadillo con dos rayas
    L.filas(0, 1, ["eeeeeeeeee", "e66666666e", "eeeeeeeeee", "e666666eee", "eeeeeeeeee", "..ee......", ".ee......."])
    L.filas(7, 7, CORAZON_C)


def _amparo(L):   # Baluarte a los que van mal: el escudo con el corazon
    L.filas(2, 1, [
        "mmmmmmmm",
        "mllllllm",
        "mll66l6m"[:8],
        "ml6556lm",
        "mll66llm",
        ".mll6lm.",
        "..mlld..",
        "...dd...",
    ])
    L.px(4, 3, '6')
    L.px(6, 3, '6')
    destello(L, 10, 0)


def _escudo_de_luz(L):   # el halo y las alas plegadas (su dibujo en el cuerpo)
    elipse(L, 5.5, 1.6, 3.4, 1.2, ['6', '7'])
    L.filas(0, 4, ["5l........l5"[:12], "55l......l55", "55ll....ll55", ".55l....l55.", "..5l....l5..", "...l....l..."])
    L.filas(4, 5, ["....", ".66.", "6556", "7667", ".77."][:5])


def _limpia(L):   # le quita un mal: la gota de veneno se deshace en luz
    L.filas(1, 3, ["..g..", ".gqg.", "gqggg", "gggGG", ".GGG."])
    for x, y in ((7, 2), (9, 4), (8, 6), (10, 7)):
        destello(L, x, y)
    L.filas(7, 7, CORAZON_C)


def _deslumbra(L):   # Ceguera a los enemigos del circulo: el fogonazo sobre el bicho
    L.filas(3, 7, ENEMIGO_P)
    L.filas(3, 0, ["..5..", "5.5.5", ".555.", "55555", ".555.", "5.5.5"])


LUZ = ("luz_restauradora", "Luz restauradora", [
    ("A  Luz que cura", [
        ("circulo_ancho", "Círculo ancho", _circulo_ancho),
        ("luz_que_se_queda", "Luz que se queda", _luz_que_se_queda),
        ("al_mas_herido", "Al más herido", _al_mas_herido),
        ("oracion_corta_q", "Oración corta", _oracion_corta),
    ]),
    ("B  Luz que ampara", [
        ("amparo", "Amparo", _amparo),
        ("escudo_de_luz", "Escudo de luz", _escudo_de_luz),
        ("limpia", "Limpia", _limpia),
        ("deslumbra_e", "Deslumbra", _deslumbra),
    ]),
])
REPES_LUZ = {"oracion_corta_h": "oracion_corta_q", "oracion_corta_5": "oracion_corta_q",
             "luz_que_se_queda_4": "luz_que_se_queda", "luz_que_se_queda_5": "luz_que_se_queda",
             "al_mas_herido_4": "al_mas_herido", "al_mas_herido_5": "al_mas_herido",
             "escudo_de_luz_4": "escudo_de_luz", "escudo_de_luz_5": "escudo_de_luz",
             "limpia_4": "limpia", "limpia_5": "limpia", "deslumbra_l": "deslumbra_e", "deslumbra_5": "deslumbra_e"}

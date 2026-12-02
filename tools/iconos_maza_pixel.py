# ============================================================
#  iconos_maza_pixel.py -- LOS ICONOS DE LA MAZA PEQUEÑA: sus 6 habilidades y los nodos de sus arboles (02/12, memoria
#  arboles-maza). Mismo estilo y piezas que los de la daga, el estoque y la espada corta
#  (tools/iconos_habilidades_pixel.py): 12 x 12, contorno oscuro que sale solo, sombra, medio, luz y brillo.
#  Los nodos repetidos en las dos ramas (_a / _b) llevan el MISMO dibujo (se hornea con los dos nombres).
#
#  Uso: python tools/iconos_maza_pixel.py [--abrir]           -> Desktop/iconos_habilidades/lamina_maza.png
#       python tools/iconos_maza_pixel.py --nodos [--abrir]   -> Desktop/iconos_habilidades/lamina_nodos_maza.png
#       python tools/iconos_maza_pixel.py --hornear           -> assets/ui/habilidades/ (SOLO tras su visto bueno)
# ============================================================
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import (Lienzo, _n, icono, rc, FLECHA, RAYO, RELOJ, PIE, SILUETA)  # noqa: E402
import iconos_estoque_pixel  # noqa: E402,F401  (sus colores de mas: c, b, u, x)
from iconos_estoque_pixel import chispa  # noqa: E402

# colores de mas (el PAL es comun: se añaden, no se pisan)
base.PAL.update({
    'j': (255, 170, 70), 'J': (176, 92, 24),       # Derribado (naranja de su barra)
    'f': (255, 110, 90), 'z': (150, 40, 40),       # Fortaleza (rojo calido)
})

ALIADO = rc(SILUETA, {'k': 'b'})
ENEMIGO = rc(SILUETA, {'k': 'r'})
ALIADO_P = ["..b..", ".bbb.", "bbbbb", "bbbbb"]          # un compañero pequeño
ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrr"]
HUESO = ["ee......", "eee.....", ".eee....", "..er....", "....re..", "....eee.", ".....eee", "......ee"]   # partido (Cojera)
TUMBADO = ["...........", ".rrrrrrr.rr", "rrrrrrrrrrr", "R.R.R.....R"]   # en plancha, patas abiertas (Derribado)


# ------------------------------------------------------------------ piezas
def maza(L, x0, y0, x1, y1, r=1.8):
    """Una maza del pomo (x0,y0) a la cabeza (x1,y1): mango de madera y cabeza de hierro con aletas."""
    L.linea(x0, y0, x1, y1, ['H', 'h', 'h'])
    L.px(x0, y0, 'a')
    L.disco(x1 + 0.5, y1 + 0.5, r, 'm', luz='l', sombra='d')
    L.px(x1, y1, 'w')


def escudo(L, x, y):
    """El escudo grande (7 x 8) de hierro con la franja dorada."""
    L.filas(x, y, ["ddddddd", "dmlalmd", "dmlalmd", "dmmammd", "dmmammd", ".dmamd.", "..dmd..", "...d..."])


def estrellas(L, pos):
    for x, y in pos:
        L.filas(x - 1, y - 1, [".E.", "EwE", ".E."])


def cargas(L, x, y, llenas, total):
    """La barra de Mareo: 'total' trozos de 2, 'llenas' en amarillo."""
    for k in range(total):
        c = 'E' if k < llenas else 'S'
        L.filas(x + k * 3, y, [c + c, ('F' if k < llenas else 'S') * 2])


def barra_atras(L, x, y):
    """Retrasar la barra del enemigo: la barra de turno y la flecha que la empuja hacia atras."""
    L.filas(x, y, ["EEEEss", "FFFFSS"])
    L.filas(x, y + 3, [".w....", "wwwww.", ".w...."])


def barra_alante(L, x, y):
    L.filas(x, y, ["EEEEss", "FFFFSS"])
    L.filas(x, y + 3, ["....w.", ".wwwww", "....w."])


def onda(L, cx, cy, r, c='l'):
    L.arco(cx, cy, r, 200, 340, [c], paso=6)


def grito(L, x, y, n=3):
    """Las ondas del grito hacia la derecha desde (x,y)."""
    for k in range(n):
        L.arco(x, y, 2 + 2 * k, -40, 40, ['w', 'l'][k % 2:k % 2 + 1] or ['l'], paso=8)


def cabeza(L, x, y):
    """La cabeza que grita (de lado, boca abierta a la derecha)."""
    L.filas(x, y, [".nnn.", "nnnnn", "nnni.", "nnn..", "nnni.", ".NNN."])


def lento(L, x, y):
    """El Lento: reloj de arena azul."""
    L.filas(x, y, rc(RELOJ, {'a': 'b', 'v': 'B'}))


def fortaleza(L, x, y):
    """La Fortaleza: el puño rojo con la flecha arriba."""
    L.filas(x, y, ["..f..", ".fff.", "fffff", "..f..", "..z.."])


def baluarte(L, x, y):
    L.filas(x, y, ["bbbbb", "bBbBb", "bBbBb", ".bBb.", "..b.."])


def marca(L, x, y, r=2.2):
    L.disco(x, y, r, 'x', luz='E', sombra='X')
    L.px(x, y, 'e')


def energia(L, x, y):
    L.filas(x, y, RAYO)


def menos(L, x, y, c='w'):
    L.filas(x, y, [c * 3])


def mas(L, x, y, c='w'):
    L.filas(x, y, ["." + c + ".", c * 3, "." + c + "."])


# ------------------------------------------------------------------ las 6 habilidades
def golpe_demoledor():
    """La maza cae de arriba sobre la cabeza del enemigo: estrellas y la onda en el suelo."""
    L = Lienzo()
    onda(L, 6.0, 12.0, 5.0, 'l')
    L.filas(4, 7, ENEMIGO_P)
    maza(L, 11, 0, 7, 4, 2.0)
    estrellas(L, [(2, 4), (10, 7)])
    return L.hecho()


def rompepiernas():
    """El barrido bajo: la maza de lado contra la pierna (la huella) y la estela."""
    L = Lienzo()
    L.filas(7, 1, PIE)
    L.linea(0, 11, 7, 11, ['s', 'l', 'w', 'w'])
    maza(L, 0, 8, 7, 8, 1.8)
    return L.hecho()


def aplastamiento():
    """Maza y escudo juntos: el escudo delante y la maza por encima."""
    L = Lienzo()
    escudo(L, 0, 3)
    maza(L, 4, 11, 9, 2, 2.0)
    return L.hecho()


def culatazo():
    """La maza del reves: el pomo dorado contra la barbilla del enemigo."""
    L = Lienzo()
    L.filas(7, 3, ENEMIGO_P)
    maza(L, 6, 6, 1, 11, 1.6)
    L.filas(5, 5, ["aa", "aA"])
    chispa(L, 7, 2)
    return L.hecho()


def grito_de_aliento():
    """La cabeza que grita y la Fortaleza que sube."""
    L = Lienzo()
    cabeza(L, 0, 4)
    grito(L, 4, 6.5, 3)
    fortaleza(L, 7, 0)
    return L.hecho()


def muro_de_aliados():
    """El escudo grande delante de dos compañeros."""
    L = Lienzo()
    L.filas(6, 0, ALIADO_P)
    L.filas(7, 6, ALIADO_P)
    escudo(L, 1, 2)
    return L.hecho()


HABILIDADES = [
    ("golpe_demoledor", "Golpe demoledor", golpe_demoledor),
    ("rompepiernas", "Rompepiernas", rompepiernas),
    ("aplastamiento", "Aplastamiento", aplastamiento),
    ("culatazo", "Culatazo", culatazo),
    ("grito_de_aliento", "Grito de aliento", grito_de_aliento),
    ("muro_de_aliados", "Muro de aliados", muro_de_aliados),
]


# ------------------------------------------------------------------ GOLPE DEMOLEDOR
def _mareo_por_cargas(L):
    estrellas(L, [(3, 2), (8, 2)])
    cargas(L, 0, 7, 2, 4)
def _onda_ancha(L):
    L.filas(4, 3, ENEMIGO_P)
    onda(L, 6.0, 12.0, 4.0, 'l')
    onda(L, 6.0, 12.0, 6.0, 'w')
def _conmocion(L):
    estrellas(L, [(2, 2), (9, 4)])
    lento(L, 3, 5)
def _retumbar(L):
    L.filas(0, 1, ENEMIGO_P)
    estrellas(L, [(8, 2)])
    barra_atras(L, 3, 7)
def _golpe_que_retumba(L):
    L.filas(0, 5, ENEMIGO_P)
    L.filas(7, 5, ENEMIGO_P)
    onda(L, 6.0, 12.0, 5.5, 'w')
    maza(L, 9, 0, 6, 3, 1.6)
def _temblor(L):
    onda(L, 3.0, 12.0, 3.0, 'l')
    onda(L, 3.0, 12.0, 5.0, 'w')
    lento(L, 6, 0)
def _contra_el_aturdido(L):
    L.filas(1, 6, ENEMIGO_P)
    estrellas(L, [(3, 4)])
    mas(L, 8, 1, 'E')
    maza(L, 11, 11, 8, 6, 1.5)
def _romper_la_coraza(L):
    L.filas(2, 2, ["dddddd", "dmmlmd", "dm.rmd", "dmrmmd", ".dmmd.", "..dd.."])
    maza(L, 11, 11, 8, 8, 1.6)
def _eco_del_mareo(L):
    L.filas(0, 7, ENEMIGO_P)
    L.filas(7, 7, ENEMIGO_P)
    estrellas(L, [(2, 4), (9, 4), (6, 1)])
def _mazazo_de_gracia(L):
    cargas(L, 0, 10, 4, 4)
    maza(L, 2, 8, 7, 3, 2.4)
    chispa(L, 10, 1)


# ------------------------------------------------------------------ ROMPEPIERNAS
def _pierna_segura(L):
    L.filas(1, 3, PIE)
    lento(L, 6, 2)
def _barrido_ancho(L):
    L.arco(6.0, 3.0, 7.0, 30, 150, ['s', 'l', 'w', 'w'], paso=5)
    L.filas(3, 0, PIE)
def _rodilla_rota(L):
    lento(L, 0, 0)
    L.filas(7, 3, PIE)
    L.filas(5, 9, ["GGGGGGG", ".G.G.G."])   # Enraizado: las raices que lo atan al suelo
def _paso_torpe(L):
    L.filas(0, 0, PIE)
    barra_atras(L, 5, 3)
def _pierna_floja(L):
    L.filas(0, 4, PIE)
    estrellas(L, [(8, 2)])
    cargas(L, 6, 8, 1, 2)
def _mantenerlos_lejos(L):
    L.filas(7, 3, ENEMIGO)
    L.filas(0, 4, ["..w....", ".ww....", "wwwwww.", ".ww....", "..w...."])
def _recarga_corta(L):
    L.filas(3, 0, RELOJ)
    menos(L, 0, 9)
    menos(L, 9, 9)
def _mazazo_barato(L):
    energia(L, 1, 3)
    menos(L, 6, 5, 'E')
    maza(L, 11, 11, 8, 8, 1.3)
def _derribado(L):
    L.filas(0, 6, TUMBADO)
    L.filas(4, 1, ["..j..", "..j..", "jjjjj", ".jjj.", "..j.."])   # la flecha al suelo
def _pierna_rota(L):
    L.filas(0, 0, HUESO)
    L.filas(8, 0, PIE)


# ------------------------------------------------------------------ APLASTAMIENTO
def _escudazo_que_marea(L):
    escudo(L, 0, 3)
    estrellas(L, [(9, 2), (10, 7)])
def _escudo_pesado(L):
    escudo(L, 0, 2)
    mas(L, 8, 1, 'E')
    chispa(L, 9, 8)
def _al_suelo_con_el(L):
    escudo(L, 0, 0)
    L.filas(1, 8, TUMBADO)
def _lo_que_rompe_lo_cobra(L):
    L.filas(0, 0, ["rrr", "rRr", ".r."])   # el Vulnerable
    maza(L, 1, 11, 7, 5, 2.0)
    mas(L, 8, 0, 'E')
def _detras_de_la_maza(L):
    escudo(L, 0, 2)
    L.filas(7, 2, ALIADO_P)
    L.filas(7, 7, ALIADO_P)
def _rebotar_el_golpe(L):
    escudo(L, 0, 2)
    L.filas(7, 1, ["....w", "...ww", "wwwww", "...ww", "....w"][::1])
    barra_atras(L, 6, 8)
def _tres_tiempos(L):
    L.disco(1.5, 4.5, 1.6, 'm', luz='l', sombra='d')
    L.filas(4, 3, ["ddd", "dad", "dad", ".d."])
    L.disco(10.5, 4.5, 1.6, 'm', luz='l', sombra='d')
    L.filas(1, 9, ["E...E...E.", "F...F...F."])
def _rematar_en_el_suelo(L):
    L.filas(0, 8, TUMBADO)
    maza(L, 10, 0, 6, 4, 1.8)
def _muro_tras_la_maza(L):
    escudo(L, 0, 2)
    L.filas(7, 0, ALIADO_P)
    L.filas(7, 4, ALIADO_P)
    L.filas(7, 8, ALIADO_P)


# ------------------------------------------------------------------ CULATAZO
def _golpe_rapido(L):
    maza(L, 6, 5, 1, 10, 1.4)
    L.filas(5, 4, ["aa", "aA"])
    barra_alante(L, 6, 0)
def _mango_que_marea(L):
    L.filas(5, 4, ["aa", "aA"])
    L.linea(5, 6, 1, 10, ['h', 'H'])
    estrellas(L, [(9, 2), (9, 8)])
def _callar(L):
    L.filas(2, 3, [".nnnnnn.", "nnnnnnnn", "nniiiinn", "nnnnnnnn", ".NNNNNN."])
    L.linea(1, 1, 10, 10, ['r', 'r', 'p'])
def _mango_y_cabeza(L):
    L.filas(0, 0, ["aa", "aA"])
    mas(L, 4, 4)
    maza(L, 6, 11, 9, 8, 1.6)
def _senalar(L):
    L.filas(1, 4, ENEMIGO_P)
    marca(L, 8.5, 3.5)
def _ahora(L):
    estrellas(L, [(2, 2)])
    L.filas(0, 7, ALIADO_P)
    barra_alante(L, 6, 5)
def _abrirle_la_guardia(L):
    L.filas(0, 7, ENEMIGO_P)
    L.linea(4, 8, 11, 1, ['d', 'm', 'l', 'w'])
    chispa(L, 6, 4)
    L.filas(0, 0, ["w....", ".w...", "..w.."])
def _callar_seguro(L):
    L.filas(2, 3, [".nnnnnn.", "nnnnnnnn", "nniiiinn", "nnnnnnnn", ".NNNNNN."])
    L.linea(1, 1, 10, 10, ['r', 'r', 'p'])
    L.linea(10, 1, 1, 10, ['r', 'r', 'p'])
def _senal_larga(L):
    marca(L, 3.5, 3.5)
    L.filas(6, 5, RELOJ)
def _mango_y_a_otro(L):
    L.filas(0, 4, ENEMIGO_P)
    L.filas(7, 4, ENEMIGO_P)
    L.arco(6.0, 4.0, 3.5, 200, 340, ['l', 'w'], paso=8)
    L.filas(2, 10, ["aa", "aA"])
def _todos_a_una(L):
    marca(L, 6.0, 4.0, 2.8)
    L.filas(0, 8, ALIADO_P)
    L.filas(7, 8, ALIADO_P)


# ------------------------------------------------------------------ GRITO DE ALIENTO
def _grito_fuerte(L):
    cabeza(L, 0, 3)
    grito(L, 4, 5.5, 4)
def _sigo_de_pie(L):
    L.filas(3, 5, ALIADO)
    L.filas(0, 0, ["..g..", "..g..", "ggggg", "..g..", "..g.."])
    fortaleza(L, 7, 0)
def _a_por_ellos(L):
    L.filas(0, 0, ALIADO_P)
    L.filas(0, 6, ALIADO_P)
    barra_alante(L, 6, 3)
def _rugido(L):
    cabeza(L, 0, 3)
    grito(L, 4, 5.5, 2)
    L.filas(8, 0, ENEMIGO_P)
    barra_atras(L, 6, 7)
def _sin_miedo(L):
    L.filas(2, 2, ["uuuuuuu", "uuuuuuu", "uiuuuiu", "uuuuuuu", "uuiiiuu", ".uuuuu."])
    L.linea(1, 1, 10, 10, ['w', 'l', 'w'])
def _aliento_de_verdad(L):
    energia(L, 1, 3)
    L.filas(6, 1, ALIADO_P)
    L.filas(6, 6, ALIADO_P)
def _lo_que_golpea_anima(L):
    estrellas(L, [(2, 2)])
    fortaleza(L, 6, 0)
    L.filas(4, 7, RELOJ[0:5])
def _aqui_estoy_yo(L):
    L.filas(3, 5, ALIADO)
    L.filas(0, 0, ENEMIGO_P)
    L.filas(7, 0, ENEMIGO_P)
    L.linea(2, 4, 4, 6, ['w'])
    L.linea(9, 4, 7, 6, ['w'])
def _grito_de_guerra(L):
    fortaleza(L, 0, 0)
    estrellas(L, [(8, 3)])
    maza(L, 1, 11, 6, 6, 1.6)
def _no_estais_solos(L):
    L.filas(3, 4, ALIADO)
    L.filas(0, 0, ["..g..", "..g..", "ggggg", "..g..", "..g.."])
    L.filas(7, 0, ["..g..", "..g..", "ggggg", "..g..", "..g.."])


# ------------------------------------------------------------------ MURO DE ALIADOS
def _castigo(L):
    L.filas(0, 6, ALIADO_P)
    L.filas(7, 6, ENEMIGO_P)
    maza(L, 11, 0, 8, 4, 1.6)
    L.filas(5, 7, ["r", "r"])
def _muro_alto(L):
    escudo(L, 0, 4)
    L.filas(8, 0, ["..w..", ".www.", "wwwww", "..w..", "..w..", "..w.."])
def _castigo_fuerte(L):
    L.filas(7, 7, ENEMIGO_P)
    maza(L, 2, 9, 8, 3, 2.3)
    mas(L, 0, 0, 'E')
def _castigo_que_marea(L):
    L.filas(4, 7, ENEMIGO_P)
    maza(L, 11, 0, 7, 4, 1.4)
    estrellas(L, [(2, 4), (10, 9)])
def _capa_del_muro(L):
    L.filas(1, 3, ALIADO_P)
    L.filas(6, 3, ALIADO_P)
    L.arco(6.0, 8.0, 5.5, 190, 350, ['c', 'C'], paso=5)
def _el_muro_no_cede(L):
    escudo(L, 5, 1)
    L.filas(0, 3, ["..w.", "wwww", "..w."])
    L.filas(2, 10, ["dddddddddd"])
def _ojo_por_ojo(L):
    L.filas(0, 0, ENEMIGO_P)
    maza(L, 11, 1, 7, 3, 1.4)
    barra_atras(L, 3, 7)
def _nadie_solo(L):
    escudo(L, 3, 2)
    L.filas(0, 0, ALIADO_P[:2])
    L.filas(0, 8, ALIADO_P)
    L.filas(9, 0, ALIADO_P[:2])
    L.filas(8, 8, ALIADO_P)
def _cerrar_la_brecha(L):
    escudo(L, 0, 2)
    L.filas(7, 3, ["..g..", "..g..", "ggggg", "..g..", "..g.."])
def _castigo_para_todos(L):
    L.filas(0, 7, ALIADO_P)
    L.filas(7, 7, ENEMIGO_P)
    L.filas(4, 7, ENEMIGO_P)
    maza(L, 1, 5, 6, 1, 1.5)
    maza(L, 11, 5, 9, 1, 1.0)
def _muro_de_hierro(L):
    escudo(L, 0, 4)
    L.filas(6, 0, rc(base.GOTA_G, base.VERDE))
    L.linea(6, 0, 11, 5, ['r'])


NODOS = [
    ("golpe_demoledor", [("mareo_por_cargas", "Mareo por cargas", _mareo_por_cargas), ("onda_ancha", "Onda ancha", _onda_ancha),
                         ("conmocion", "Conmoción", _conmocion), ("retumbar", "Retumbar", _retumbar),
                         ("golpe_que_retumba", "Golpe que retumba", _golpe_que_retumba), ("temblor", "Temblor", _temblor),
                         ("contra_el_aturdido_a", "Contra el aturdido", _contra_el_aturdido),
                         ("romper_la_coraza_a", "Romper la coraza", _romper_la_coraza),
                         ("eco_del_mareo", "Eco del mareo", _eco_del_mareo),
                         ("mazazo_de_gracia", "Mazazo de gracia", _mazazo_de_gracia)]),
    ("rompepiernas", [("pierna_segura", "Pierna segura", _pierna_segura), ("barrido_ancho", "Barrido ancho", _barrido_ancho),
                      ("rodilla_rota", "Rodilla rota", _rodilla_rota), ("paso_torpe", "Paso torpe", _paso_torpe),
                      ("pierna_floja", "Pierna floja", _pierna_floja),
                      ("mantenerlos_lejos", "Mantenerlos lejos", _mantenerlos_lejos),
                      ("recarga_corta_a", "Recarga corta", _recarga_corta), ("mazazo_barato_a", "Mazazo barato", _mazazo_barato),
                      ("derribado", "Derribado", _derribado), ("pierna_rota", "Pierna rota", _pierna_rota)]),
    ("aplastamiento", [("escudazo_que_marea", "Escudazo que marea", _escudazo_que_marea),
                       ("escudo_pesado", "Escudo pesado", _escudo_pesado),
                       ("al_suelo_con_el", "Al suelo con él", _al_suelo_con_el),
                       ("lo_que_rompe_lo_cobra", "Lo que rompe, lo cobra", _lo_que_rompe_lo_cobra),
                       ("detras_de_la_maza", "Detrás de la maza", _detras_de_la_maza),
                       ("rebotar_el_golpe", "Rebotar el golpe", _rebotar_el_golpe),
                       ("tres_tiempos_a", "Tres tiempos", _tres_tiempos), ("mazazo_barato_a", "Mazazo barato", _mazazo_barato),
                       ("rematar_en_el_suelo", "Rematar en el suelo", _rematar_en_el_suelo),
                       ("muro_tras_la_maza", "Muro tras la maza", _muro_tras_la_maza)]),
    ("culatazo", [("golpe_rapido", "Golpe rápido", _golpe_rapido), ("mango_que_marea", "Mango que marea", _mango_que_marea),
                  ("callar", "Callar", _callar), ("mango_y_cabeza", "Mango y cabeza", _mango_y_cabeza),
                  ("senalar", "Señalar", _senalar), ("ahora_culatazo", "¡Ahora!", _ahora),
                  ("abrirle_la_guardia_a", "Abrirle la guardia", _abrirle_la_guardia),
                  ("callar_seguro", "Callar seguro", _callar_seguro), ("senal_larga", "Señal larga", _senal_larga),
                  ("mango_y_a_otro", "Mango y a otro", _mango_y_a_otro), ("todos_a_una", "Todos a una", _todos_a_una)]),
    ("grito_de_aliento", [("grito_fuerte", "Grito fuerte", _grito_fuerte), ("sigo_de_pie", "Sigo de pie", _sigo_de_pie),
                          ("a_por_ellos", "¡A por ellos!", _a_por_ellos), ("rugido", "Rugido", _rugido),
                          ("sin_miedo", "Sin miedo", _sin_miedo), ("aliento_de_verdad", "Aliento de verdad", _aliento_de_verdad),
                          ("lo_que_golpea_anima_a", "Lo que golpea, anima", _lo_que_golpea_anima),
                          ("aqui_estoy_yo_a", "Aquí estoy yo", _aqui_estoy_yo),
                          ("grito_de_guerra", "Grito de guerra", _grito_de_guerra),
                          ("no_estais_solos", "No estáis solos", _no_estais_solos)]),
    ("muro_de_aliados", [("castigo_muro", "Castigo", _castigo), ("muro_alto", "Muro alto", _muro_alto),
                         ("castigo_fuerte", "Castigo fuerte", _castigo_fuerte),
                         ("castigo_que_marea", "Castigo que marea", _castigo_que_marea),
                         ("capa_del_muro", "Capa del muro", _capa_del_muro), ("el_muro_no_cede", "El muro no cede", _el_muro_no_cede),
                         ("ojo_por_ojo", "Ojo por ojo", _ojo_por_ojo), ("nadie_solo_a", "Nadie se queda solo", _nadie_solo),
                         ("cerrar_la_brecha", "Cerrar la brecha", _cerrar_la_brecha),
                         ("castigo_para_todos", "Castigo para todos", _castigo_para_todos),
                         ("muro_de_hierro", "Muro de hierro", _muro_de_hierro)]),
]


def _gemelo(clave):
    """El nodo de la otra rama con el mismo dibujo: x_a -> x_b (y al reves)."""
    if clave.endswith('_a'):
        return clave[:-2] + '_b'
    return None


def hornear():
    carpeta = os.path.join(base.RAIZ, 'assets', 'ui', 'habilidades')
    os.makedirs(carpeta, exist_ok=True)
    for clave, _nombre, fn in HABILIDADES:
        icono(fn()).save(os.path.join(carpeta, clave + '.png'))
    for hab, nodos in NODOS:
        for clave, _nombre, fn in nodos:
            im = icono(_n(fn)())
            for c in (clave, _gemelo(clave)):
                if c:
                    im.save(os.path.join(carpeta, '%s__%s.png' % (hab, c)))
    return carpeta


if __name__ == '__main__':
    base.HABILIDADES = HABILIDADES
    base.NODOS = NODOS
    if '--hornear' in sys.argv:
        print(hornear())
    else:
        r = base.lamina_nodos('lamina_nodos_maza.png') if '--nodos' in sys.argv \
            else base.lamina(HABILIDADES, 'lamina_maza.png')
        print(r)
        if '--abrir' in sys.argv:
            subprocess.Popen(['mspaint', r])

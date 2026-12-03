# ============================================================
#  iconos_tiro_pixel.py -- LOS ICONOS DEL ARCO Y LA BALLESTA (03/12, memorias arboles-arco y arboles-ballesta). Mismo estilo y
#  piezas que los de las armas grandes (iconos_armas_grandes_pixel.py): 12 x 12, en los NODOS el dibujo de su habilidad + una
#  marca pequeña de lo que hace. SELLOS: arco = la FLECHA de plumas verdes (clavadas); ballesta = el VIROTE corto de acero,
#  la CORAZA abierta y el DETONADOR.
#
#  Uso: python tools/iconos_tiro_pixel.py [--abrir]           -> Desktop/iconos_habilidades/lamina_tiro.png
#       python tools/iconos_tiro_pixel.py --nodos [--abrir]   -> .../lamina_nodos_arco.png y _ballesta.png
#       python tools/iconos_tiro_pixel.py --hornear           -> assets/ui/habilidades/ (SOLO tras su visto bueno)
# ============================================================
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_armas_grandes_pixel as ag  # noqa: E402
from iconos_armas_grandes_pixel import (base, maza, Lienzo, icono, _n, RELOJ, PIE, SILUETA, ENEMIGO_P, ENEMIGO_C, FIGURA, OJOS,  # noqa: E402
                                        ALCANCE, VUELVE, cargas, barra_atras, estrellas, menos, mas, lento, calavera, peto)

# ------------------------------------------------------------------ piezas
FLECHA = ["g.....w.", ".ghhhhww", "g.....w."]              # la del arco, hacia la derecha
FLECHA_L = ["g.......w..", ".ghhhhhhwww", "g.......w.."]
FLECHA_V = ["g.g", ".h.", ".h.", "www", ".w."]             # cayendo
VIROTE = ["aa..ww.", "hhmmmww", "aa..ww."]                 # el de la ballesta: corto, gordo y de acero
VIROTE_G = ["aa....ww...", "aahhmmlww..", "aahhmmlllww", "aahhmmdww..", "aa....dd..."]
VIROTE_C = ["a.w.", "hmww", "a.w."]
PERNO = ["aa.lmm", "hhhlmm", "hhhlmd", "aa.mdd"]           # cabeza plana: no pincha, empuja
BOMBA = ["...hE", ".ss..", "slsS.", "ssSS.", ".SS.."]
BOOM = ["E..r..E", ".EYrYE.", "rYEEEYr", ".YEwEY.", "rYEEEYr", ".EYrYE.", "E..r..E"]
ATADO = ["..r..", ".rrr.", "grrrg", ".gGg.", "g.g.g"]      # el Enraizado
GARFIO = ["..m", "..l", "..m", "m.m", "lmm"]
BALLESTA = ["..aaa..", ".d.h.d.", "d..h..d", "lllhlll", "...h...", "...H...", "...H..."]
PARED = ["sS", "SS", "Ss", "SS", "sS", "SS", "Ss", "SS", "sS", "SS", "Ss", "SS"]
FIRME = ["..l..", "..l..", ".lll.", "..l..", "l.l.l", "lllll", ".lll."]   # el ancla: quieto en el sitio
BOTA = ["cc...", "cc...", "cCc..", "ccccc", "CCCCC"]        # Presteza
CIELO = ["w.w.w.w.w.w."]
TICK = ["....q", "...g.", "g.g..", ".g..."]


PRESA = ["a...a", "aa.aa", ".aha.", ".hhh.", ".whw.", "..h.."]   # el ciervo: la presa marcada


def diana(L, cx, cy, r=4.2):
    L.disco(cx, cy, r, 'r', luz='f', sombra='R')
    L.disco(cx, cy, r - 1.3, 'w')
    L.disco(cx, cy, r - 2.7, 'r')


def arco_v(L, x=1):
    """El arco de pie, tensado, mirando a la derecha."""
    L.filas(x, 0, ["hh....", ".lHh..", ".l.Hh.", ".l..hH", ".l...h", ".l...h", ".l...h", ".l...h", ".l..hH", ".l.Hh.", ".lHh..", "hh...."])


def enem(L, x, y):
    L.filas(x, y, ENEMIGO_P)


def ench(L, x, y):
    L.filas(x, y, ENEMIGO_C)


def flecha(L, x, y):
    L.filas(x, y, FLECHA)


def virote(L, x, y):
    L.filas(x, y, VIROTE)


def empuja(L, x, y, c='w'):
    """Las rayas de 'se va para atras' (hacia la derecha)."""
    L.filas(x, y, [c + "..", "." + c + ".", c + ".."])


def est(L, x, y):
    L.filas(x - 1, y - 1, base.CHISPA)


# ------------------------------------------------------------------ las 10 habilidades
def disparo_cargado():
    L = Lienzo()
    L.filas(0, 0, ["hh....", "l.Hh..", "l...h.", ".l..hH", "..l..h", "..l..h", "..l..h", "..l..h", ".l..hH", "l...h.", "l.Hh..", "hh...."])
    L.filas(2, 5, ["EhhhhhEwww", "FHHHHHFwll"])
    L.filas(8, 3, ["w", "ww"])
    L.filas(8, 7, ["ll", "l"])
    est(L, 10, 1)
    return L.hecho()


def lluvia_flechas():
    L = Lienzo()
    for x, y in ((0, 1), (4, 0), (8, 2), (2, 6), (6, 6)):
        L.filas(x, y, FLECHA_V)
    L.filas(0, 11, ["TDTTDTTTDTTD"])
    return L.hecho()


def disparo_perforante():
    L = Lienzo()
    for x in (2, 6):
        L.filas(x, 0, [".rR", ".rR", "...", "rrR", "rrR", "rrR", "rrR", "rrR", "r.R", "r.R", "r.R"])
    L.filas(0, 4, ["g........w..", ".nnnnnnnnwww", "g........w.."])
    return L.hecho()


def flecha_clavadora():
    L = Lienzo()
    L.filas(0, 1, ["jjjh...", "JhhH...", ".hhH...", ".hhH...", ".hhhh..", ".hhhhhh", ".hhhhhhH", ".HHHHHHH"])
    L.filas(5, 0, ["...g.g", "...ggg", "....n.", "....n."])
    L.linea(9, 2, 6, 9, ['n', 'n', 'n', 'w'])
    L.filas(8, 0, ["g.g", "ggg"])
    L.filas(0, 9, ["TTTTTTwTTTTT", "DDTDDTkDDTDD", "DDDDDDDDDDDD"])
    return L.hecho()


def salto_atras():
    L = Lienzo()
    L.arco(6.5, 6.0, 5.2, -170, -15, ['w', 'l', 's', 'S'], paso=6)
    L.filas(0, 4, ["www", ".w."])
    L.filas(0, 7, ["hh...", "hh...", "hhhh.", "HHHHH"])
    L.filas(5, 6, ["g....w.", ".nnnnww", "g....w."])
    return L.hecho()


def virote_pesado():
    L = Lienzo()
    L.filas(0, 3, ["aa.....w....", "aaHhhmmww...", "aahhhmlllww.", "aahhhmllllww", "aaHhhmdddd..", "aa.....d...."])
    L.filas(1, 0, ["sss..sss"])
    L.filas(1, 11, ["SSS..SSS"])
    return L.hecho()


def virote_clavo():
    L = Lienzo()
    L.linea(1, 1, 8, 8, ['a', 'h', 'm', 'l', 'w'])
    L.linea(2, 1, 9, 8, ['a', 'H', 'd', 'm', 'w'])
    L.filas(0, 0, ["aa", "a."])
    L.filas(5, 9, ["m...m", "lm.ml", ".lll."][0:2])
    L.filas(8, 3, ["..m", ".ml", "m.."])
    L.filas(2, 8, [".m", "lm", "m."])
    L.filas(9, 8, [".r.", "rpr", "rrR", ".R."])
    L.filas(0, 11, ["DTTDTTTDT"])
    return L.hecho()


def perno_impacto():
    L = Lienzo()
    L.filas(0, 3, ["aa...lmm", "hhhhhlmm", "hhhhhlmd", "HHHHHlmd", "aa...mdd"])
    L.arco(5.0, 5.0, 4.6, -60, 60, ['l', 'w', 'l'], paso=6)
    L.filas(10, 0, ["E", "."])
    est(L, 10, 10)
    L.filas(11, 4, ["E", "w", "E"])
    return L.hecho()


def andanada():
    L = Lienzo()
    for y1 in (1, 5.5, 10):
        L.linea(1, 5.5, 10, y1, ['a', 'h', 'm', 'l'])
    L.filas(9, 0, ["www", ".lw", "..w"])
    L.filas(9, 4, ["w..", "lww", "lww", "w.."])
    L.filas(9, 9, ["..w", ".lw", "www"])
    L.filas(0, 4, ["aa", "aa", "aa", "aa"])
    return L.hecho()


def recarga_rapida():
    L = Lienzo()
    L.filas(1, 3, ["..mmamm..", "mm..h..mm", "m...h...m", ".ll.h.ll.", "...lll...", "....h....", "....H....", "....H...."])
    L.arco(5.5, 5.8, 5.6, 200, 340, ['C', 'c', 'c', 'w'], paso=5)
    L.filas(9, 2, ["..c", "ccc", ".c."])
    return L.hecho()


# ------------------------------------------------------------------ nodos comunes
def _recarga_corta(L):
    maza._recarga_corta(L)


def _barato(pieza):
    def f(L):
        maza.energia(L, 0, 0)
        menos(L, 5, 2, 'E')
        L.filas(3, 7, pieza)
    return f


def _largo(pieza):
    def f(L):
        L.filas(1, 0, ALCANCE)
        L.filas(2, 7, pieza)
    return f


# ------------------------------------------------------------------ ARCO
def _cuanto_mas_lejos(L):
    flecha(L, 0, 7)
    enem(L, 7, 3)
    L.filas(0, 2, ["s.l.w."])
    mas(L, 8, 0, 'E')
def _coraza_agujereada(L):
    peto(L, 5, 1, False)
    flecha(L, 0, 3)
    L.px(8, 4, 'k')
    L.filas(4, 9, ["r.r", ".r."])
def _pulso_quieto(L):
    L.filas(0, 4, FIRME)
    L.filas(5, 4, ["g....w.", ".ghhhww", "g....w."])
    mas(L, 8, 0, 'E')
def _punta_fina(L):
    peto(L, 3, 3, False)
    L.filas(0, 5, ["ghhhhhhhhlww"])
def _clavado_a_la_pared(L):
    L.filas(10, 0, PARED)
    L.filas(4, 4, ENEMIGO_P)
    L.filas(1, 5, ["g.......", ".hhhhhhw", "g......."])
    L.filas(4, 9, ["g.g.g", ".g.g."])
def _todos_lo_ven(L):
    L.filas(1, 5, base.OJO)
    L.filas(3, 0, ["w.w.w", ".www.", "..w.."])
def _sin_escapatoria(L):
    ag.esquiva_no(L, 6, 1)
    flecha(L, 0, 8)
def _desde_la_sombra(L):
    L.filas(0, 2, SILUETA)
    L.filas(5, 4, ["h...", ".hw.", ".hww", ".hw.", "h..."])
    L.filas(8, 0, [".yy", "y..", ".yy"])
def _no_se_para(L):
    calavera(L, 2, 0)
    L.filas(0, 8, FLECHA_L)

def _lluvia_ancha(L):
    for x in (0, 4, 8):
        L.filas(x, 0, FLECHA_V)
    L.filas(0, 7, ["..w......w..", ".wwwwwwwwww.", "..w......w.."])
def _punta_dentada(L):
    L.filas(1, 0, ["g.g", ".h.", ".h.", ".h.", "www", "lwl", "w.w", ".w."])
    L.filas(6, 4, base.GOTA_G)
def _suelo_de_flechas(L):
    for x in (0, 4, 8):
        L.filas(x, 6, ["g.g", ".h.", ".h."])
    L.filas(0, 9, ["DTTDTTTDTTTD", "DDDDDDDDDDDD"])
    L.filas(3, 0, ag.rc(["HHHHH", ".aaa.", "..a..", ".aaa.", "HHHHH"], {'a': 'b'}))
def _a_cubierto(L):
    L.filas(0, 0, FLECHA_V)
    L.filas(4, 1, FLECHA_V)
    enem(L, 1, 8)
    L.filas(7, 6, ["EEss", "FFSS", "....", ".w..", "wwww", ".w.."])
def _todas_para_ti(L):
    L.linea(0, 0, 4, 5, ['g', 'h', 'h', 'w'])
    L.linea(11, 0, 7, 5, ['g', 'h', 'h', 'w'])
    L.linea(5.5, 0, 5.5, 5, ['g', 'h', 'h', 'w'])
    enem(L, 3, 7)
def _punado(L):
    L.filas(0, 0, ["g.g.g", "h.h.h", "h.h.h", "hhhhh", ".aaa.", "hhhhh", "w.w.w"])
    menos(L, 8, 2, 'g')
    L.filas(7, 6, ["hhhh", "hHHh", "hHHh", "hHHh", ".hh."])
def _os_ven_el_bulto(L):
    L.filas(0, 0, FLECHA_V)
    L.filas(1, 7, ENEMIGO_P)
    diana(L, 8.0, 4.0, 2.6)
    mas(L, 8, 8, 'E')
def _una_flecha_mas(L):
    L.filas(1, 2, ["g.g", ".h.", ".h.", ".h.", ".h.", "www", ".w."])
    mas(L, 7, 4, 'E')
def _sigue_lloviendo(L):
    L.filas(0, 1, FLECHA_V)
    L.filas(3, 6, FLECHA_V)
    L.filas(6, 2, RELOJ)
def _erizo(L):
    L.filas(3, 5, ["..rrr..", ".rrrrr.", "rrrrrrr", "rrRRRrr", ".r...r."][0:5])
    for x0, y0, x1, y1 in ((0, 3, 4, 7), (3, 0, 5, 5), (8, 0, 7, 5), (11, 3, 9, 7)):
        L.linea(x0, y0, x1, y1, ['g', 'h', 'h'])

def _hueco_en_la_coraza(L):
    peto(L, 0, 0, False)
    L.filas(2, 2, ["kk", "kk"])
    flecha(L, 4, 8)
    mas(L, 8, 1, 'E')
def _ensartados(L):
    for x in (2, 6):
        L.filas(x, 1, [".r.", "...", "rrr", "rrr", "rrr", "rrr", "r.r", "r.r"])
    L.filas(0, 4, ["ghhhhhhhhhww"])
    L.filas(4, 10, [".g.", "g.g"])
def _vuelven_al_carcaj(L):
    L.filas(0, 3, ["g.g.g", "hhhhh", "hHHHh", "hHHHh", "hHHHh", "hHHHh", "hHHHh", ".hhh."])
    L.filas(6, 1, VUELVE)
    L.filas(6, 8, ["w..g", "whhg", "w..g"])
def _coge_fuerza(L):
    L.filas(0, 1, ["S", "S"])
    L.filas(3, 0, ["s", "s", "s", "s"])
    L.filas(6, 0, ["l", "l", "l", "l", "l", "l"])
    L.filas(9, 0, ["ww"] * 7)
    L.filas(0, 8, FLECHA_L)
def _arrancar_de_cuajo(L):
    enem(L, 0, 6)
    L.linea(4, 6, 8, 2, ['w', 'h', 'h', 'g'])
    L.filas(8, 1, ["gg", "g."][0:1])
    L.filas(6, 7, base.GOTA)
    L.filas(9, 4, ["..w", ".w.", "w.."])
    mas(L, 0, 1, 'E')

def _pie_y_brazo(L):
    L.filas(0, 1, ["hh...", "hh...", "hhhh.", "HHHHH", "g.g.g", ".G.G."])
    L.linea(7, 6, 9, 4, ['l', 'w'])
    L.filas(6, 5, ["a..", ".a.", "h.a"])
    L.filas(9, 0, [".w", "wl", "l."])
    L.filas(2, 9, FLECHA)
def _la_presa(L):
    L.filas(0, 0, ["rrr......rrr", "r..........r", "r..........r"])
    L.filas(0, 9, ["r..........r", "r..........r", "rrr......rrr"])
    L.filas(2, 2, ["a.a..a.a", "aaa..aaa", "..a..a..", ".hhhhhh.", "..wHHw..", "..hhhh..", "...hh...", "...kk..."])
def _al_que_no_se_mueve(L):
    L.filas(6, 3, ATADO)
    flecha(L, 0, 9)
    mas(L, 1, 2, 'E')
def _presa_acosada(L):
    L.filas(0, 1, PRESA)
    barra_atras(L, 6, 3)
def _a_por_ella(L):
    L.filas(0, 0, PRESA)
    flecha(L, 3, 8)
    mas(L, 7, 1, 'E')
    L.filas(7, 5, ["EEE"])
def _blanco_facil(L):
    diana(L, 7.0, 4.5, 4.0)
    L.filas(0, 4, ["ghhhhhw"])
    L.filas(0, 8, TICK)
def _caza_larga(L):
    L.filas(0, 0, PRESA)
    L.filas(6, 0, RELOJ)
    for x in (0, 4, 8):
        L.filas(x, 8, ["g.g", ".h.", ".w."])
def _la_siguiente_presa(L):
    calavera(L, 0, 0)
    L.filas(7, 6, PRESA)
    L.filas(2, 8, ["..w.", "wwww", "..w."])

def _salto_largo(L):
    L.filas(1, 0, ALCANCE)
    L.filas(1, 6, BOTA)
    L.filas(7, 7, ["l.w", "l.w", "l.w"])
def _al_que_te_persigue(L):
    L.filas(0, 3, ["h..", ".h.", ".hl", ".h.", "h.."])
    L.filas(3, 5, ["wh"])
    L.filas(4, 2, FIGURA)
    mas(L, 9, 0, 'E')
    L.filas(4, 9, ["w.w.w"])
def _patada_de_salida(L):
    L.filas(0, 2, ["hh....", "hh....", "hhh...", "hhhhh.", "HHHHH."])
    enem(L, 6, 3)
    L.filas(3, 9, ["....w..", "wwwwww.", "....w.."])
def _sin_pisar_el_suelo(L):
    L.filas(3, 1, BOTA)
    L.filas(2, 7, ["l.l.l.l"])
    L.filas(0, 10, ["TTDTTTDTTTDT", "DDDDDDDDDDDD"])
def _tomar_distancia(L):
    L.filas(0, 1, ["w.........w", "wwwwwwwwwww", "w.........w"])
    flecha(L, 0, 7)
    mas(L, 9, 7, 'E')
def _recobrar_el_aliento(L):
    maza.energia(L, 1, 2)
    mas(L, 7, 1, 'E')
    L.filas(2, 8, ["cccc..c", ".....cc", "ccccc.."])
def _cuerda_caliente(L):
    L.filas(0, 0, ["hh...", "l.hh.", "l...h", "r...h", "r...h", "Y...h", "Y...h", "r...h", "r...h", "l...h", "l.hh.", "hh..."])
    L.filas(6, 2, RELOJ)
    menos(L, 8, 10)
def _perderse_de_vista(L):
    L.filas(0, 4, SILUETA)
    L.filas(6, 6, ["tts.", ".ttss", "tsss."])
    L.filas(5, 1, ["eyye", ".ee."])
    L.linea(4, 4, 10, 0, ['r'])
def _dos_cuerdas(L):
    flecha(L, 0, 1)
    flecha(L, 3, 7)


# ------------------------------------------------------------------ BALLESTA
def _el_ultimo_paga(L):
    L.filas(0, 4, ["SsS", "sss", "sss"])
    L.filas(4, 4, ["SsS", "sss", "sss"])
    enem(L, 7, 3)
    mas(L, 8, 0, 'E')
    virote(L, 2, 8)
def _ni_la_armadura(L):
    peto(L, 3, 1, False)
    L.filas(0, 3, ["ahhmmmmmmlww", "ahhmmmmmmlww"])
def _se_los_lleva(L):
    virote(L, 0, 1)
    ench(L, 2, 6)
    ench(L, 6, 6)
    L.filas(1, 10, [".......w..", "wwwwwwwww."])
    L.filas(10, 5, ["w.", ".w", "w."])
def _pie_en_el_estribo(L):
    L.filas(0, 0, ["hh...", "hh...", "hhhh.", "HHHHH"])
    L.filas(0, 5, ["l...l", "l...l", "lllll"])
    maza.energia(L, 7, 1)
    menos(L, 8, 9, 'E')
def _plantado(L):
    L.filas(0, 4, FIRME)
    virote(L, 5, 6)
    mas(L, 8, 1, 'E')
def _todo_para_uno(L):
    enem(L, 4, 1)
    L.filas(0, 6, VIROTE_G)
def _no_hay_quien_lo_pare(L):
    ag.esquiva_no(L, 6, 1)
    virote(L, 0, 8)
def _agujero_para_todos(L):
    peto(L, 0, 0, False)
    L.filas(2, 2, ["kk", "kk"])
    L.filas(7, 2, ["rrr", "rRr", ".r."])
    for x in (0, 4, 8):
        L.filas(x, 8, [".b.", "bbb", "bbb"])
def _por_el_mismo_agujero(L):
    peto(L, 6, 2, False)
    L.filas(8, 4, ["kk", "kk"])
    L.filas(1, 2, VIROTE_C)
    L.filas(1, 6, VIROTE_C)
    mas(L, 4, 9, 'E')

def _el_detonador(L):
    L.filas(0, 6, VIROTE)
    L.filas(5, 1, BOMBA)
def _lo_deja_tieso(L):
    L.filas(6, 3, ATADO)
    virote(L, 0, 9)
    mas(L, 1, 2, 'E')
def _metralla(L):
    L.filas(0, 0, BOOM)
    peto(L, 6, 6, True)
def _mecha_corta(L):
    L.filas(0, 4, BOMBA)
    L.filas(6, 3, ["..w..", "...w.", "wwwww", "...w.", "..w.."])
def _moverse_va_a_doler(L):
    L.filas(0, 2, PIE)
    L.filas(5, 2, GARFIO)
    L.filas(8, 5, base.GOTA)
def _carga_gorda(L):
    L.filas(1, 2, ["......hE", "...hhh..", "..ssss..", ".slsssS.", ".sssssS.", ".ssssSS.", "..sSSS.."])
    mas(L, 9, 6, 'E')
def _en_cadena(L):
    calavera(L, 0, 0)
    L.filas(5, 5, BOOM)
def _de_un_tiron(L):
    L.filas(1, 1, GARFIO)
    L.filas(4, 1, ["..w...", ".wwwww", "..w..."])
    for x in (0, 4, 8):
        L.filas(x, 7, base.GOTA)

def _estampado(L):
    L.filas(10, 0, PARED)
    enem(L, 5, 4)
    L.filas(0, 5, ["lll", "...", "ww."])
    estrellas(L, [(7, 1)])
    cargas(L, 1, 10, 1, 3)
def _a_bocajarro(L):
    L.filas(0, 4, PERNO)
    enem(L, 6, 4)
    L.filas(2, 0, ["w....w", "ww..ww", "w....w"])
    mas(L, 9, 0, 'E')
def _contra_el_que_prepara(L):
    enem(L, 6, 6)
    L.filas(5, 2, ["uUuUuUu", "wwwwUUU"])
    L.linea(5, 5, 11, 0, ['r'])
    L.filas(0, 7, PERNO)
def _cabeza_de_plomo(L):
    L.filas(0, 1, PERNO)
    estrellas(L, [(9, 2)])
    cargas(L, 2, 8, 2, 3)
def _afianzar(L):
    L.filas(1, 2, FIRME)
    L.filas(7, 3, ["bbbbb", "bBbBb", "bBbBb", ".bBb.", "..b.."])
def _se_le_olvida_el_turno(L):
    L.filas(0, 1, PERNO)
    barra_atras(L, 5, 6)
def _bola_de_bolera(L):
    L.filas(0, 3, ["l.", "..", "l."])
    enem(L, 2, 3)
    est(L, 8, 2)
    ench(L, 9, 4)
    ench(L, 9, 8)
    L.filas(2, 9, ["...w.", "wwwww", "...w."])
def _reventar_la_coraza(L):
    L.filas(0, 3, ["mm.", "mlm", "mlm", ".lm", ".lm", "..d"])
    L.filas(9, 3, [".mm", "mmd", "mmd", "md.", "md.", "d.."])
    L.filas(3, 3, ["E.r.E", ".EwE.", "rwwwr", ".EwE.", "E.r.E"])
    mas(L, 5, 9, 'E')

def _abanico_abierto(L):
    for y1 in (0, 5.5, 11):
        L.linea(1, 5.5, 8 if y1 != 5.5 else 10, y1, ['a', 'h', 'm', 'w'])
    L.filas(10, 0, ["w", "w"])
    L.filas(10, 10, ["w", "w"])
def _de_cerca_peor(L):
    L.arco(0.0, 5.5, 4.0, -50, 50, ['E', 'w', 'E'], paso=5)
    L.arco(0.0, 5.5, 5.2, -50, 50, ['E', 'E', 'E'], paso=5)
    L.arco(0.0, 5.5, 9.5, -40, 40, ['S', 's', 'S'], paso=3)
    L.filas(0, 4, ["aa", "hh", "aa"])
    mas(L, 9, 0, 'E')
def _puntas_romas(L):
    for y in (0, 4, 8):
        L.filas(0, y, ["a.ll", "hhlm", "a.mm"])
    estrellas(L, [(8, 2)])
    cargas(L, 6, 8, 1, 2)
def _atras_todos(L):
    for y in (0, 4, 8):
        L.filas(0, y + 1, ["hw"])
        ench(L, 3, y)
        L.filas(7, y, ["..w.", "wwww", "..w."])
def _los_tres_al_mismo(L):
    for y in (1, 5, 9):
        L.linea(0, y, 5, 4 + (y - 1) * 0.35, ['a', 'h', 'm', 'w'])
    enem(L, 7, 4)
    mas(L, 8, 0, 'E')
def _buscar_las_juntas(L):
    peto(L, 5, 1, False)
    L.linea(8, 1, 8, 6, ['k'])
    virote(L, 0, 3)
    L.filas(7, 9, TICK[0:3])
def _cuantos_mas_mejor(L):
    ench(L, 0, 8)
    ench(L, 4, 8)
    ench(L, 8, 8)
    L.filas(0, 1, VIROTE)
    mas(L, 8, 1, 'E')
    L.filas(8, 5, ["EEE"])
def _segunda_andanada(L):
    for y in (0, 4, 8):
        L.filas(0, y, VIROTE_C)
    L.filas(6, 3, VUELVE)
def _todos_por_el_agujero(L):
    for y in (0, 6):
        L.filas(6, y, ["mm.mm", "mlkmd", "mkkmd", ".lmd.", "..d.."])
        L.filas(1, y + 1, VIROTE_C)

def _un_paso_de_margen(L):
    ag.circulo(L, 5.4)
    ag.circulo(L, 3.4)
    L.arco(6.0, 6.0, 3.4, 0, 360, ['c'], paso=5)
    L.filas(4, 4, [".nn.", "gggg", ".gg.", ".gg."])
def _recargar_corriendo(L):
    L.filas(5, 1, BOTA)
    L.filas(0, 1, ["ccc.", "....", ".cc.", "....", "ccc."])
    virote(L, 2, 8)
def _pies_en_la_tierra(L):
    L.filas(0, 3, ["hh..", "hh..", "hhh.", "hhhh", "HHHH"])
    L.filas(0, 8, ["TDTTTDTTTDTT", "DDDDDDDDDDDD"])
    L.filas(6, 1, ["bbbbb", "bBbBb", "bBbBb", ".bBb.", "..b.."])
def _echar_raices(L):
    L.filas(3, 0, ["hh...", "hh...", "hhhh.", "HHHHH"])
    L.filas(0, 4, ["TTTTTTTTTTTT"])
    L.filas(1, 5, ["..g.g.g...", ".g..g..g..", "g..gg...gg", "...g.g...."])
    L.filas(3, 9, ["g...g", "....g"])
def _gratis(L):
    maza.energia(L, 1, 3)
    L.filas(6, 3, [".ww.", "w..w", "w..w", "w..w", ".ww."])
def _sacudirse(L):
    lento(L, 0, 2)
    L.linea(0, 10, 6, 1, ['r'])
    L.filas(7, 2, ["g.g.", ".gGg", "g.g.", ".g.g"])
    L.filas(8, 7, ["w.w", ".w.", "w.w"])
def _aprovechar_el_paron(L):
    L.filas(0, 3, FIRME)
    maza.energia(L, 6, 5)
    mas(L, 7, 0, 'E')
def _nido_preparado(L):
    L.filas(2, 1, BOTA)
    L.filas(0, 7, ["h.hHh.hHh.h", "HhhhHhhhHhH", ".HhHhHhHhH."])
    mas(L, 8, 1, 'c')
def _cada_vez_mas_firme(L):
    L.filas(0, 3, FIRME)
    L.filas(6, 8, ["l"] * 2)
    L.filas(8, 5, ["l"] * 5)
    L.filas(10, 2, ["w"] * 8)
def _ya_te_tengo(L):
    L.filas(0, 4, VIROTE)
    L.filas(7, 3, FIGURA)
    L.filas(7, 0, ["E.E.E"])
    L.filas(2, 9, ["...w.", "wwwww", "...w."])
def _dedos_de_ladron(L):
    L.filas(0, 1, base.PUNO)
    L.filas(6, 6, BOTA)
    mas(L, 8, 1, 'c')
def _todos_a_una(L):
    for x in (0, 4, 8):
        L.filas(x, 1, [".b.", "bbb", "bbb"])
    L.filas(3, 6, BOTA)


ARMAS = [
    ("arco", "Arco", [("disparo_cargado", "Disparo cargado", disparo_cargado), ("lluvia_flechas", "Lluvia de flechas", lluvia_flechas),
                      ("disparo_perforante", "Disparo perforante", disparo_perforante),
                      ("flecha_clavadora", "Flecha clavadora", flecha_clavadora), ("salto_atras", "Salto atrás", salto_atras)]),
    ("ballesta", "Ballesta", [("virote_pesado", "Virote pesado", virote_pesado), ("virote_clavo", "Virote de clavo", virote_clavo),
                              ("perno_impacto", "Perno de impacto", perno_impacto), ("andanada", "Andanada", andanada),
                              ("recarga_rapida", "Recarga rápida", recarga_rapida)]),
]

NODOS_ARMA = {
    "arco": [
        ("disparo_cargado", [("Cuanto más lejos, peor", _cuanto_mas_lejos), ("Coraza agujereada", _coraza_agujereada),
                             ("Pulso quieto", _pulso_quieto), ("Punta fina", _punta_fina), ("Clavado a la pared", _clavado_a_la_pared),
                             ("Todos lo ven", _todos_lo_ven), ("Sin escapatoria", _sin_escapatoria),
                             ("Desde la sombra", _desde_la_sombra), ("No se para", _no_se_para)]),
        ("lluvia_flechas", [("Lluvia ancha", _lluvia_ancha), ("Punta dentada", _punta_dentada), ("Suelo de flechas", _suelo_de_flechas),
                            ("A cubierto", _a_cubierto), ("Todas para ti", _todas_para_ti), ("Puñado", _punado),
                            ("Os ven el bulto", _os_ven_el_bulto), ("Más lejos", _largo(FLECHA)), ("Una flecha más", _una_flecha_mas),
                            ("Sigue lloviendo", _sigue_lloviendo), ("Erizo", _erizo)]),
        ("disparo_perforante", [("Vuelo largo", _largo(FLECHA)), ("Hueco en la coraza", _hueco_en_la_coraza), ("Ensartados", _ensartados),
                                ("Vuelven al carcaj", _vuelven_al_carcaj), ("Recarga corta", _recarga_corta),
                                ("Coge fuerza", _coge_fuerza), ("Arrancar de cuajo", _arrancar_de_cuajo)]),
        ("flecha_clavadora", [("Pie y brazo", _pie_y_brazo), ("La presa", _la_presa), ("Al que no se mueve", _al_que_no_se_mueve),
                              ("Tiro largo", _largo(FLECHA)), ("Presa acosada", _presa_acosada), ("A por ella", _a_por_ella),
                              ("Recarga corta", _recarga_corta), ("Blanco fácil", _blanco_facil), ("Caza larga", _caza_larga),
                              ("La siguiente presa", _la_siguiente_presa)]),
        ("salto_atras", [("Salto largo", _salto_largo), ("Al que te persigue", _al_que_te_persigue), ("Patada de salida", _patada_de_salida),
                         ("Sin pisar el suelo", _sin_pisar_el_suelo), ("Tomar distancia", _tomar_distancia),
                         ("Salto barato", _barato(FLECHA)), ("Recobrar el aliento", _recobrar_el_aliento),
                         ("Cuerda caliente", _cuerda_caliente), ("Perderse de vista", _perderse_de_vista), ("Dos cuerdas", _dos_cuerdas)]),
    ],
    "ballesta": [
        ("virote_pesado", [("El último paga", _el_ultimo_paga), ("Ni la armadura", _ni_la_armadura),
                           ("Se los lleva por delante", _se_los_lleva), ("Pie en el estribo", _pie_en_el_estribo), ("Plantado", _plantado),
                           ("Todo para uno", _todo_para_uno), ("No hay quien lo pare", _no_hay_quien_lo_pare),
                           ("Agujero para todos", _agujero_para_todos), ("Por el mismo agujero", _por_el_mismo_agujero)]),
        ("virote_clavo", [("El detonador", _el_detonador), ("Lo deja tieso", _lo_deja_tieso), ("Metralla", _metralla),
                          ("Mecha corta", _mecha_corta), ("Moverse va a doler", _moverse_va_a_doler), ("Tiro largo", _largo(VIROTE)),
                          ("Recarga corta", _recarga_corta), ("Carga gorda", _carga_gorda), ("En cadena", _en_cadena),
                          ("De un tirón", _de_un_tiron)]),
        ("perno_impacto", [("Estampado", _estampado), ("A bocajarro", _a_bocajarro), ("Contra el que prepara", _contra_el_que_prepara),
                           ("Perno barato", _barato(PERNO)), ("Cabeza de plomo", _cabeza_de_plomo), ("Afianzar", _afianzar),
                           ("Se le olvida el turno", _se_le_olvida_el_turno), ("Bola de bolera", _bola_de_bolera),
                           ("Reventar la coraza", _reventar_la_coraza)]),
        ("andanada", [("Abanico abierto", _abanico_abierto), ("De cerca, peor", _de_cerca_peor), ("Puntas romas", _puntas_romas),
                      ("Atrás todos", _atras_todos), ("Los tres al mismo", _los_tres_al_mismo), ("Buscar las juntas", _buscar_las_juntas),
                      ("Recarga corta", _recarga_corta), ("Andanada larga", _largo(VIROTE)), ("Cuantos más, mejor", _cuantos_mas_mejor),
                      ("Segunda andanada", _segunda_andanada), ("Todos por el agujero", _todos_por_el_agujero)]),
        ("recarga_rapida", [("Un paso de margen", _un_paso_de_margen), ("Recargar corriendo", _recargar_corriendo),
                            ("Con los pies en la tierra", _pies_en_la_tierra), ("Echar raíces", _echar_raices), ("Gratis", _gratis),
                            ("Sacudirse", _sacudirse), ("Aprovechar el parón", _aprovechar_el_paron), ("Nido preparado", _nido_preparado),
                            ("Recarga corta", _recarga_corta), ("Cada vez más firme", _cada_vez_mas_firme), ("Ya te tengo", _ya_te_tengo),
                            ("Dedos de ladrón", _dedos_de_ladron), ("Todos a una", _todos_a_una)]),
    ],
}

# las laminas y el horneado son los de las armas grandes, con estas dos
ag.ARMAS, ag.NODOS_ARMA = ARMAS, NODOS_ARMA

if __name__ == '__main__':
    if '--hornear' in sys.argv:
        print(ag.hornear())
        sys.exit(0)
    rutas = [ag.lamina_nodos_arma(a) for a in NODOS_ARMA] if '--nodos' in sys.argv else [ag.lamina_habilidades('lamina_tiro.png')]
    for r in rutas:
        print(r)
        if '--abrir' in sys.argv:
            subprocess.Popen(['mspaint', r])

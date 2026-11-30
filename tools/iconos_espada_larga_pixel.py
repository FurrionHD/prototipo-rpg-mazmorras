# ============================================================
#  iconos_espada_larga_pixel.py -- LOS ICONOS DE LA ESPADA LARGA: sus 9 habilidades (con escudo mediano y a dos manos) y los
#  nodos de sus arboles (27/11, memoria arboles-espada-larga). Mismo estilo y piezas que los de la daga, el estoque y la espada
#  corta (tools/iconos_habilidades_pixel.py): 12 x 12, contorno oscuro que sale solo, sombra, medio, luz y brillo.
#
#  Uso: python tools/iconos_espada_larga_pixel.py [--abrir]           -> Desktop/iconos_habilidades/lamina_espada_larga.png
#       python tools/iconos_espada_larga_pixel.py --nodos [--abrir]   -> Desktop/iconos_habilidades/lamina_nodos_espada_larga.png
#       python tools/iconos_espada_larga_pixel.py --hornear           -> assets/ui/habilidades/ (SOLO tras su visto bueno)
# ============================================================
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import (Lienzo, _n, icono, rc, FLECHA, RELOJ, ESTRELLA, PIE, SILUETA, PUNO, RAYO)  # noqa: E402
import iconos_estoque_pixel as est  # noqa: E402  (sus colores de mas: c/C presteza, b/B guardia, u/U nervios, x/X marca)
from iconos_estoque_pixel import chispa, rayas, blanco  # noqa: E402

ESCUDO_M = ["BBBBBB", "BbccbB", "BbbbbB", "BbccbB", ".BbbB.", "..BB.."]   # el escudo MEDIANO, azul
GENTE = [".nn..nn.", ".nN..nN.", "nnnnnnnn", "nnNnnnNn"]   # dos figuritas: cabezas y hombros (los tuyos)


# ------------------------------------------------------------------ piezas
def larga(L, x0, y0, x1, y1, cruz=True):
    """Una espada LARGA de la empuñadura (x0,y0) a la punta (x1,y1): hoja larga de dos tonos, cruz ancha y puño de dos."""
    L.linea(x0, y0, x1, y1, ['m', 'l', 'l', 'l', 'w'])
    dx, dy = (1 if x1 > x0 else -1 if x1 < x0 else 0), (1 if y1 > y0 else -1 if y1 < y0 else 0)
    L.linea(x0 + dx + dy, y0 + dy - dx, x1 - 2 * dx + dy, y1 - 2 * dy - dx, ['d', 'm'])
    L.px(x0 - dx, y0 - dy, 'h')
    L.px(x0 - 2 * dx, y0 - 2 * dy, 'H')
    L.px(x0 - 3 * dx, y0 - 3 * dy, 'a')
    if cruz:
        for k in (1, 2):
            L.px(x0 + k * dy, y0 - k * dx, 'a')
            L.px(x0 - k * dy, y0 + k * dx, 'A')


def tajo(L, cx, cy, r, a0, a1, c='w'):
    L.arco(cx, cy, r, a0, a1, ['s', 'l', c], paso=6)


def escudo(L, x, y):
    L.filas(x, y, ESCUDO_M)


def enemigo(L, x, y, c='r'):
    L.filas(x, y, rc(SILUETA[:4], {'k': c}))


def gente(L, x, y, c='n'):
    L.filas(x, y, rc(GENTE, {'n': c}))


def cuernos(L, x, y):
    """Los cuernos del buey (la Guardia del buey): dos ganchos claros."""
    L.filas(x, y, ["e....e", "ee..ee", ".eeee."])


def mas(L, x, y, c='E'):
    L.filas(x, y, [".c.", "ccc", ".c."] if c == 'c' else [".E.", "EEE", ".E."])


# ------------------------------------------------------------------ las 9 habilidades
def tajo_pesado():
    """El mandoble de arriba abajo con su estela."""
    L = Lienzo()
    tajo(L, 6.0, 8.0, 5.5, 200, 330)
    larga(L, 3, 2, 9, 11)
    return L.hecho()


def tajo_desarmante():
    """El tajo al brazo: el puño enemigo suelta un arma."""
    L = Lienzo()
    L.filas(0, 1, rc(PUNO, {'n': 'u', 'N': 'U'}))
    L.linea(7, 2, 11, 6, ['d', 'm'])
    larga(L, 1, 11, 9, 6)
    return L.hecho()


def estocada_marcial():
    """La punta recta por encima del escudo, a un blanco."""
    L = Lienzo()
    blanco(L, 9.0, 5.0)
    larga(L, 1, 8, 9, 4, cruz=True)
    return L.hecho()


def guardia_rota():
    """El escudo mediano y la espada cruzada: el combo."""
    L = Lienzo()
    escudo(L, 0, 5)
    larga(L, 3, 10, 11, 1)
    chispa(L, 7, 6)
    return L.hecho()


def voto_de_guardia():
    """El escudo plantado y los tuyos detras."""
    L = Lienzo()
    gente(L, 0, 0, 'n')
    gente(L, 6, 0, 'n')
    L.filas(3, 4, ["BBBBBB", "BbccbB", "BbbbbB", "BbaabB", ".BbbB.", "..BB.."])
    return L.hecho()


def voz_de_mando():
    """La bocina dorada de la orden, con sus ondas."""
    L = Lienzo()
    L.filas(0, 4, ["..aa", ".aAa", "aaAa", ".aAa", "..aa"])
    L.filas(4, 3, ["A..", "aA.", "aaA", "aA.", "A.."][0:5])
    L.arco(6.0, 6.0, 3.5, -50, 50, ['E'], paso=10)
    L.arco(6.0, 6.0, 5.5, -50, 50, ['E'], paso=8)
    return L.hecho()


def media_espada():
    """La espada cogida por la hoja (la mano en medio), clavando."""
    L = Lienzo()
    larga(L, 1, 1, 11, 11, cruz=True)
    L.filas(5, 4, ["nn", "nN"])
    return L.hecho()


def corte_en_cruz():
    """Dos estelas en X."""
    L = Lienzo()
    L.linea(1, 1, 10, 10, ['s', 'l', 'w'])
    L.linea(10, 1, 1, 10, ['s', 'l', 'w'])
    L.filas(4, 4, ["..w.", ".www", "..w."])
    return L.hecho()


def guardia_del_buey():
    """Los cuernos del buey y la hoja arriba, junto a la cabeza."""
    L = Lienzo()
    cuernos(L, 1, 6)
    larga(L, 9, 10, 9, 0, cruz=True)
    return L.hecho()


HABILIDADES = [
    ("tajo_pesado", "Tajo pesado", tajo_pesado), ("tajo_desarmante", "Tajo desarmante", tajo_desarmante),
    ("estocada_marcial", "Estocada marcial", estocada_marcial), ("guardia_rota", "Guardia rota", guardia_rota),
    ("voto_de_guardia", "Voto de guardia", voto_de_guardia), ("voz_de_mando", "Voz de mando", voz_de_mando),
    ("media_espada", "Media espada", media_espada), ("corte_en_cruz", "Corte en cruz", corte_en_cruz),
    ("guardia_del_buey", "Guardia del buey", guardia_del_buey),
]


# ------------------------------------------------------------------ TAJO PESADO
def _golpe_y_escudo(L):
    escudo(L, 5, 0)
    larga(L, 1, 11, 5, 7, cruz=False)
    chispa(L, 9, 8)
def _todo_el_peso(L):
    larga(L, 6, 1, 6, 11)
    L.filas(0, 8, ["EE", "EE"])
    L.filas(10, 8, ["EE", "EE"])
def _ejemplo_a_seguir(L):
    gente(L, 0, 0)
    enemigo(L, 7, 6, 'x')
    L.filas(8, 2, ["x", "x", "."])
def _aplastar(L):
    enemigo(L, 3, 6, 'r')
    L.filas(2, 0, ["wwwwwwww", ".llllll.", "..mmmm.."])
def _tajo_largo(L):
    larga(L, 1, 6, 11, 6)
    L.filas(0, 9, ["s.s.s.s.s.s."])
def _hoja_ancha(L):
    larga(L, 6, 11, 6, 1, cruz=False)
    L.linea(4, 9, 4, 2, ['d', 'm'])
    L.linea(8, 9, 8, 2, ['l', 'w'])
def _golpe_que_anima(L):
    gente(L, 0, 6)
    gente(L, 6, 6)
    L.filas(4, 0, ["EE.EE", "E.E.E", ".EEE."])
def _onda_del_golpe(L):
    larga(L, 6, 0, 6, 7, cruz=False)
    L.arco(6.0, 9.0, 3.0, 180, 360, ['l'], paso=12)
    L.arco(6.0, 9.0, 5.5, 180, 360, ['s'], paso=8)
def _grito_de_victoria(L):
    L.filas(2, 0, ["a.a.a.a", "aaaaaaa", ".aaaaa."])
    gente(L, 0, 6, 'n')
    gente(L, 6, 6, 'n')
def _tajo_ascendente(L):
    larga(L, 3, 11, 9, 1)
    L.filas(8, 6, rc(FLECHA, {'w': 'c'})[0:5] if False else ["..c..", ".ccc.", "c.c.c", "..c..", "..c.."])


# ------------------------------------------------------------------ TAJO DESARMANTE
def _mano_temblorosa(L):
    L.filas(2, 3, rc(PUNO, {'n': 'u', 'N': 'U'}))
    L.filas(0, 2, ["u", ".", "u", ".", "u"])
    L.filas(10, 2, ["u", ".", "u", ".", "u"])
def _abanico_l(L):
    tajo(L, 6.0, 10.0, 5.5, 190, 350)
    larga(L, 6, 11, 6, 5, cruz=True)
def _pared(L):
    escudo(L, 3, 2)
    L.filas(0, 9, ["dddddddddddd", "mmmmmmmmmmmm"])
def _debil_largo(L):
    L.filas(0, 1, rc(PUNO, {'n': 'u', 'N': 'U'}))
    L.filas(6, 5, RELOJ)
def _brazo_largo_l(L):
    larga(L, 0, 9, 11, 2)
    L.filas(8, 9, ["sss"])
def _asegurar_corte_l(L):
    L.filas(0, 2, rc(PUNO, {'n': 'u', 'N': 'U'}))
    blanco(L, 9.0, 8.0, 2.2)
def _abrir_paso(L):
    L.filas(0, 0, rc(PUNO, {'n': 'u', 'N': 'U'}))
    gente(L, 6, 8)
    L.filas(8, 4, ["c.", "cc", "c."])
def _mano_rapida_l(L):
    L.filas(3, 2, RELOJ)
    rayas(L, 3, 9, 1, 'c')
def _desarmado(L):
    L.filas(0, 4, ["nn...", "nnnn.", "nnnnn", ".nnN."])
    larga(L, 7, 11, 11, 2, cruz=True)
    L.filas(6, 0, ["w", "w"])


# ------------------------------------------------------------------ ESTOCADA MARCIAL
def _hasta_el_fondo(L):
    blanco(L, 7.0, 6.0, 3.2)
    larga(L, 0, 6, 9, 6, cruz=False)
def _por_encima(L):
    escudo(L, 4, 5)
    larga(L, 0, 4, 11, 2, cruz=True)
def _contra_el_que_se_cubre(L):
    escudo(L, 6, 4)
    enemigo(L, 7, 0, 'r')
    larga(L, 0, 1, 6, 1, cruz=False)
def _estocada_larga(L):
    larga(L, 0, 6, 11, 6)
    L.filas(0, 9, ["s.s.s.s.s.s."])
def _ritmo_marcial(L):
    L.filas(3, 0, ESTRELLA)
    L.filas(0, 8, ["EEEE", "EEEE"])
def _combo_del_caballero(L):
    L.filas(0, 0, rc(PUNO, {'n': 'u', 'N': 'U'}))
    L.filas(5, 5, ESTRELLA)
def _leccion_marcial(L):
    larga(L, 0, 4, 6, 4, cruz=False)
    L.filas(7, 2, ["..c..", "..c..", "ccccc", ".ccc.", "..c.."])
    tajo(L, 8.0, 9.0, 3.0, 180, 340)
def _carga_conjunta(L):
    gente(L, 0, 7)
    gente(L, 6, 7)
    larga(L, 1, 5, 11, 2, cruz=True)


# ------------------------------------------------------------------ GUARDIA ROTA
def _aturdir_seguro(L):
    escudo(L, 0, 4)
    L.filas(6, 0, ["E.E.E", ".EEE.", "EEEEE", ".EEE.", "E.E.E"])
def _abrir_la_guardia(L):
    L.filas(4, 1, ["rrrr.", "rRRrr", "rR.Rr", ".rRr.", "..r.."])
    larga(L, 0, 11, 6, 5, cruz=True)
def _escudazo_fuerte(L):
    escudo(L, 3, 3)
    L.filas(0, 3, ["E", "E", "E", "E"])
    L.filas(10, 3, ["E", "E", "E", "E"])
def _doble_escudazo(L):
    escudo(L, 0, 0)
    escudo(L, 5, 5)
def _empujon(L):
    escudo(L, 0, 3)
    L.filas(6, 3, FLECHA)
def _tajo_ancho_g(L):
    tajo(L, 6.0, 10.0, 5.5, 180, 360)
    escudo(L, 3, 5)
def _golpe_de_gracia(L):
    L.filas(0, 0, ["E.E.E", ".EEE.", "EEEEE"])
    L.filas(5, 4, ESTRELLA)
def _ahora(L):
    L.filas(0, 0, ["E.E.E", ".EEE.", "EEEEE"])
    gente(L, 6, 0)
    larga(L, 1, 11, 9, 5, cruz=False)
def _senal_de_carga(L):
    L.filas(0, 0, ["E.E.E", ".EEE.", "EEEEE"])
    gente(L, 3, 8)
    mas(L, 8, 3, 'E')
def _guardia_solida(L):
    escudo(L, 3, 2)
    L.filas(1, 9, ["aaaaaaaaaa"])
    L.filas(0, 2, ["a", "a", "a", "a", "a", "a", "a"])
def _cubrir_al_lado(L):
    escudo(L, 0, 3)
    gente(L, 6, 5)
def _mano_rapida_g(L):
    L.filas(3, 2, RELOJ)
    rayas(L, 3, 9, 1, 'b')
def _coraza_rota(L):   # (30/11, elegida la B) el escudo golpea y el peto salta en trozos
    escudo(L, 0, 4)
    L.filas(6, 2, ["ddd.", "mlm.", "dmd."]); L.filas(8, 6, [".dd", "mld", "dmd"]); L.filas(5, 8, ["dm", "md"])
    L.filas(5, 0, ["E", ".", "E"])


# ------------------------------------------------------------------ MEDIA ESPADA
def _entre_las_placas(L):
    L.filas(4, 1, ["dddddd", "dmm.md", "dmm.md", "dmm.md", ".dm.d.", "..dd.."])
    larga(L, 0, 11, 7, 3, cruz=False)
def _punta_certera(L):
    L.filas(5, 0, ESTRELLA)
    larga(L, 0, 11, 5, 6, cruz=True)
def _quebrar_la_coraza(L):
    L.filas(3, 1, ["dddddd", "dmmlmd", "dm.rmd", "dmrmmd", ".dmmd.", "..dd.."])
    L.filas(9, 7, ["g", "G", "g"])
    larga(L, 0, 11, 4, 7, cruz=False)
def _contra_el_grande(L):
    L.filas(4, 0, ["..rrrr..", ".rrrrrr.", "rrrrrrrr", "rrRRRRrr", "rrrrrrrr", "rrr..rrr"])
    larga(L, 0, 11, 5, 6, cruz=False)
def _remate_m(L):
    L.filas(5, 2, ["rr....", "rrr...", "rRr...", "......"])
    L.linea(5, 9, 11, 9, ['r', 'R'])
    larga(L, 0, 11, 4, 5, cruz=True)
def _atravesar_m(L):
    enemigo(L, 3, 0, 'r')
    enemigo(L, 7, 0, 'R')
    larga(L, 0, 6, 11, 6, cruz=False)
def _mano_rapida_m(L):
    L.filas(3, 2, RELOJ)
    rayas(L, 3, 9, 1, 'c')
def _paso_adelante(L):
    L.filas(1, 5, PIE)
    L.filas(6, 4, FLECHA)


# ------------------------------------------------------------------ CORTE EN CRUZ
def _cruz_cerrada(L):
    L.linea(2, 2, 9, 9, ['l', 'w'])
    L.linea(9, 2, 2, 9, ['l', 'w'])
    L.filas(4, 4, ["rrr", "rRr", "rrr"])
def _cruz_ancha(L):
    L.linea(0, 3, 11, 8, ['s', 'l', 'w'])
    L.linea(11, 3, 0, 8, ['s', 'l', 'w'])
def _tercer_trazo(L):
    L.linea(1, 1, 10, 10, ['l', 'w'])
    L.linea(10, 1, 1, 10, ['l', 'w'])
    L.linea(6, 0, 6, 11, ['s', 'l'])
def _herida_en_cruz(L):
    L.linea(1, 1, 8, 8, ['l', 'w'])
    L.linea(8, 1, 1, 8, ['l', 'w'])
    L.filas(8, 7, [".r.", "rpr", "rrR", ".R."])
def _brazo_largo_c(L):
    L.linea(0, 0, 11, 11, ['s', 'l', 'w'])
    L.linea(11, 0, 0, 11, ['s', 'l', 'w'])
def _inercia(L):
    L.linea(1, 1, 7, 7, ['l', 'w'])
    L.linea(7, 1, 1, 7, ['l', 'w'])
    rayas(L, 11, 3, 3, 'c')
def _mano_rapida_c(L):
    L.filas(3, 2, RELOJ)
    rayas(L, 3, 9, 1, 'c')


# ------------------------------------------------------------------ GUARDIA DEL BUEY
def _buey_firme(L):
    cuernos(L, 0, 0)
    escudo(L, 5, 5)
def _buey_vigilante(L):
    cuernos(L, 3, 0)
    L.filas(1, 5, ["..kkkkk..", ".eeeeeee.", "eeeyiyeee", ".eeyyyee.", "..eeeee.."])
def _paciencia_del_buey(L):
    cuernos(L, 0, 0)
    L.filas(4, 5, RELOJ)
def _mirada_del_buey(L):
    cuernos(L, 0, 0)
    L.filas(6, 5, ["e.e", "eee", "i.i"])
    enemigo(L, 1, 7, 'k')
def _peso_del_buey(L):
    cuernos(L, 0, 0)
    L.filas(6, 6, ["EEEE", "E..E", "EEEE"])
def _hoja_que_cae(L):
    larga(L, 6, 0, 6, 7, cruz=True)
    L.filas(0, 9, ["s.s.......s.s"[0:12]])
    L.filas(1, 10, ["ll......ll"])
def _buey_doble(L):
    cuernos(L, 0, 0)
    cuernos(L, 6, 6)


# ------------------------------------------------------------------ VOTO DE GUARDIA (el Juramento)
def _juramento_a_todos(L):
    gente(L, 0, 0)
    gente(L, 6, 0)
    gente(L, 3, 4)
    L.filas(0, 8, ["BBBBBBBBBBBB", ".BbbbbbbbbB."])
def _juramento_fuerte(L):
    escudo(L, 3, 2)
    mas(L, 9, 0, 'E')
def _circulo_grande(L):
    L.arco(6.0, 6.0, 5.3, 0, 360, ['b', 'B'], paso=10)
    gente(L, 3, 5)
def _firmes(L):
    escudo(L, 0, 0)
    L.filas(6, 6, ["E.E.E", ".EEE.", "EEEEE"])
    L.linea(6, 11, 11, 6, ['r'])
def _cerrar_filas(L):
    escudo(L, 0, 3)
    escudo(L, 6, 3)
def _aguante(L):
    escudo(L, 0, 0)
    L.filas(7, 6, ["EEEE", "EEEE", "EEEE"])
def _respiro_v(L):
    gente(L, 1, 7)
    L.filas(4, 0, [".gg.", "gggg", ".gg."][0:3] if False else ["..g..", "..g..", "ggggg", "..g..", "..g.."])
def _limpiar(L):
    gente(L, 1, 7)
    L.filas(3, 0, ["t.t.t", ".ttt.", "tt.tt"])
def _piel_de_hierro(L):
    L.filas(2, 1, ["dddddddd", "dmmllmmd", "dmllllmd", "dmmllmmd", ".dmmmmd.", "..dddd.."])
    L.filas(4, 8, RELOJ[0:3])
def _voto_largo(L):
    escudo(L, 0, 0)
    L.filas(6, 5, RELOJ)


# ------------------------------------------------------------------ VOZ DE MANDO
def _a_por_ellos(L):
    L.filas(0, 4, ["..aa", ".aAa", "aaAa", ".aAa", "..aa"])
    larga(L, 5, 11, 11, 3, cruz=True)
def _liderazgo(L):
    L.filas(4, 0, ["a.a.a", "aaaaa"])
    gente(L, 0, 6)
    gente(L, 6, 6)
def _por_los_huecos(L):
    L.filas(3, 1, ["dddddd", "dmm.md", "dmm.md", "dmm.md", ".dm.d.", "..dd.."])
    L.filas(9, 3, ["E", "E", "E"])
def _arriba(L):
    gente(L, 3, 8)
    L.filas(4, 0, ["..c..", ".ccc.", "c.c.c", "..c..", "..c.."])
def _bandera(L):
    L.linea(2, 0, 2, 11, ['h', 'H'])
    L.filas(3, 0, ["aaaaaaa", "aAAAAAa", "aaaaaa.", "aaa...."])
def _voz_que_asusta(L):
    L.filas(0, 4, ["..aa", ".aAa", "aaAa", ".aAa", "..aa"])
    enemigo(L, 7, 4, 'k')
    L.filas(8, 1, ["e.e"])
def _al_mas_lento(L):
    L.filas(0, 6, ["nn", "nn", "nn"])
    L.filas(3, 5, FLECHA)
def _orden_rapida(L):
    L.filas(4, 0, ["..aa", ".aAa", "aaAa", ".aAa", "..aa"])
    rayas(L, 4, 6, 3, 'c')
def _orden_larga(L):
    L.filas(0, 0, ["..aa", ".aAa", "aaAa", ".aAa", "..aa"])
    L.filas(6, 5, RELOJ)
def _mano_rapida_v(L):
    L.filas(3, 2, RELOJ)
    rayas(L, 3, 9, 1, 'a')


NODOS = [
    ("tajo_pesado", [("golpe_y_escudo", "Golpe y escudo", _golpe_y_escudo), ("todo_el_peso", "Todo el peso", _todo_el_peso),
                     ("ejemplo_a_seguir", "Ejemplo a seguir", _ejemplo_a_seguir), ("aplastar", "Aplastar", _aplastar),
                     ("tajo_largo", "Tajo largo", _tajo_largo), ("hoja_ancha", "Hoja ancha", _hoja_ancha),
                     ("golpe_que_anima", "Golpe que anima", _golpe_que_anima), ("onda_del_golpe", "Onda del golpe", _onda_del_golpe),
                     ("grito_de_victoria", "Grito de victoria", _grito_de_victoria),
                     ("tajo_ascendente", "Tajo ascendente", _tajo_ascendente)]),
    ("tajo_desarmante", [("mano_temblorosa", "Mano temblorosa", _mano_temblorosa), ("abanico_l", "Abanico", _abanico_l),
                         ("pared", "Pared", _pared), ("debil_largo", "Débil largo", _debil_largo),
                         ("brazo_largo_l", "Brazo largo", _brazo_largo_l), ("asegurar_corte_l", "Asegurar el corte", _asegurar_corte_l),
                         ("abrir_paso", "Abrir paso", _abrir_paso), ("mano_rapida_l", "Mano rápida", _mano_rapida_l),
                         ("desarmado", "Desarmado", _desarmado)]),
    ("estocada_marcial", [("hasta_el_fondo", "Hasta el fondo", _hasta_el_fondo), ("por_encima", "Por encima del escudo", _por_encima),
                          ("contra_el_que_se_cubre", "Contra el que se cubre", _contra_el_que_se_cubre),
                          ("estocada_larga", "Estocada larga", _estocada_larga), ("ritmo_marcial", "Ritmo marcial", _ritmo_marcial),
                          ("combo_del_caballero", "Combo del caballero", _combo_del_caballero),
                          ("leccion_marcial", "Lección marcial", _leccion_marcial), ("carga_conjunta", "Carga conjunta", _carga_conjunta)]),
    ("guardia_rota", [("aturdir_seguro", "Aturdir seguro", _aturdir_seguro), ("abrir_la_guardia", "Abrir la guardia", _abrir_la_guardia),
                      ("escudazo_fuerte", "Escudazo fuerte", _escudazo_fuerte), ("doble_escudazo", "Doble escudazo", _doble_escudazo),
                      ("empujon", "Empujón", _empujon), ("tajo_ancho_g", "Tajo ancho", _tajo_ancho_g),
                      ("golpe_de_gracia", "Golpe de gracia", _golpe_de_gracia), ("ahora", "¡Ahora!", _ahora),
                      ("senal_de_carga", "Señal de carga", _senal_de_carga), ("guardia_solida", "Guardia sólida", _guardia_solida),
                      ("cubrir_al_lado", "Cubrir al de al lado", _cubrir_al_lado), ("mano_rapida_g", "Mano rápida", _mano_rapida_g), ("coraza_rota", "Coraza rota", _coraza_rota)]),
    ("media_espada", [("entre_las_placas", "Entre las placas", _entre_las_placas), ("punta_certera", "Punta certera", _punta_certera),
                      ("quebrar_la_coraza", "Quebrar la coraza", _quebrar_la_coraza),
                      ("contra_el_grande", "Contra el grande", _contra_el_grande), ("remate_m", "Remate", _remate_m),
                      ("atravesar_m", "Atravesar", _atravesar_m), ("mano_rapida_m", "Mano rápida", _mano_rapida_m),
                      ("paso_adelante", "Paso adelante", _paso_adelante)]),
    ("corte_en_cruz", [("cruz_cerrada", "Cruz cerrada", _cruz_cerrada), ("cruz_ancha", "Cruz ancha", _cruz_ancha),
                       ("tercer_trazo", "Tercer trazo", _tercer_trazo), ("herida_en_cruz", "Herida en cruz", _herida_en_cruz),
                       ("brazo_largo_c", "Brazo largo", _brazo_largo_c), ("inercia", "Inercia", _inercia),
                       ("mano_rapida_c", "Mano rápida", _mano_rapida_c)]),
    ("guardia_del_buey", [("buey_firme", "Buey firme", _buey_firme), ("buey_vigilante", "Buey vigilante", _buey_vigilante),
                          ("paciencia_del_buey", "Paciencia del buey", _paciencia_del_buey),
                          ("mirada_del_buey", "Mirada del buey", _mirada_del_buey), ("peso_del_buey", "Peso del buey", _peso_del_buey),
                          ("hoja_que_cae", "Hoja que cae", _hoja_que_cae), ("buey_doble", "Buey doble", _buey_doble)]),
    ("voto_de_guardia", [("juramento_a_todos", "Baluarte a todos", _juramento_a_todos),
                         ("juramento_fuerte", "Baluarte fuerte", _juramento_fuerte), ("circulo_grande", "Círculo grande", _circulo_grande),
                         ("firmes", "Firmes", _firmes), ("cerrar_filas", "Cerrar filas", _cerrar_filas), ("aguante", "Aguante", _aguante),
                         ("respiro_v", "Respiro", _respiro_v), ("limpiar", "Limpiar", _limpiar),
                         ("piel_de_hierro", "Piel de hierro", _piel_de_hierro), ("voto_largo", "Voto largo", _voto_largo)]),
    ("voz_de_mando", [("a_por_ellos", "¡A por ellos!", _a_por_ellos), ("liderazgo", "Liderazgo", _liderazgo),
                      ("por_los_huecos", "¡Por los huecos!", _por_los_huecos), ("arriba", "¡Arriba!", _arriba),
                      ("bandera", "Bandera", _bandera), ("voz_que_asusta", "Voz que asusta", _voz_que_asusta),
                      ("al_mas_lento", "Al más lento", _al_mas_lento), ("orden_rapida", "Orden rápida", _orden_rapida),
                      ("orden_larga", "Orden larga", _orden_larga), ("mano_rapida_v", "Mano rápida", _mano_rapida_v)]),
]


def hornear():
    carpeta = os.path.join(base.RAIZ, 'assets', 'ui', 'habilidades')
    os.makedirs(carpeta, exist_ok=True)
    for clave, _nombre, fn in HABILIDADES:
        icono(fn()).save(os.path.join(carpeta, clave + '.png'))
    for hab, nodos in NODOS:
        for clave, _nombre, fn in nodos:
            icono(_n(fn)()).save(os.path.join(carpeta, '%s__%s.png' % (hab, clave)))
    return carpeta


if __name__ == '__main__':
    base.HABILIDADES = HABILIDADES
    base.NODOS = NODOS
    if '--hornear' in sys.argv:
        print(hornear())
    else:
        r = base.lamina_nodos('lamina_nodos_espada_larga.png') if '--nodos' in sys.argv \
            else base.lamina(HABILIDADES, 'lamina_espada_larga.png')
        print(r)
        if '--abrir' in sys.argv:
            subprocess.Popen(['mspaint', r])

# ============================================================
#  iconos_escudos_pixel.py -- LOS ICONOS DE LOS ESCUDOS: sus 10 habilidades y los nodos de sus arboles (02/12, memoria
#  arboles-escudos). Mismas piezas y lenguaje que los de la maza (tools/iconos_maza_pixel.py): estrellas = Mareo,
#  reloj azul = Lento, barra con flecha = turno, azules = compañeros, rojos = enemigos, cruz verde = cura.
#  El horneado LEE los ids de cada .tres: un nodo _a/_b (o repetido en los tres Golpes de escudo) usa el dibujo de su
#  nombre sin el sufijo, y avisa si alguno se queda sin dibujo.
#
#  Uso: python tools/iconos_escudos_pixel.py [--abrir]           -> Desktop/iconos_habilidades/lamina_escudos.png
#       python tools/iconos_escudos_pixel.py --nodos [--abrir]   -> Desktop/iconos_habilidades/lamina_nodos_escudos.png
#       python tools/iconos_escudos_pixel.py --hornear           -> assets/ui/habilidades/ (SOLO tras su visto bueno)
# ============================================================
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import Lienzo, _n, icono, rc, RELOJ, PIE, SILUETA, GOTA  # noqa: E402
from iconos_estoque_pixel import chispa, rayas, estoque  # noqa: E402
from iconos_maza_pixel import (maza, escudo, estrellas, cargas, barra_atras, barra_alante, lento, fortaleza,  # noqa: E402
                               baluarte, marca, energia, menos, mas, cabeza, grito, ALIADO, ENEMIGO, ALIADO_P,
                               ENEMIGO_P, TUMBADO)

CURA = ["..g..", "..g..", "ggggg", "..g..", "..g.."]
CURA_P = [".g.", "ggg", ".g."]
ESC_N = ["dddddd", "dmlamd", "dmlamd", "dmmamd", ".dmad.", "..dd.."]          # escudo normal (6 x 6)
ESPINAS = ["w.w.w.w", "lwlwlwl"]
PARED = ["SsS", "sSs", "SsS", "sSs", "SsS", "sSs", "SsS", "sSs"]
CARNE = ["..rr.rr..", ".rpprrrr.", ".rprrrrR.", "..rrrrR..", "...rrR...", "....R...."]   # el corazon
PLACAS = ["bbbbb", "BBBBB", "bbbbb", "BBBBB", "bbbbb"]


# ------------------------------------------------------------------ piezas
def rodela(L, cx, cy, r=2.8):
    L.disco(cx, cy, r, 'm', luz='l', sombra='d')
    L.disco(cx, cy, 0.9, 'a')


def escudo_n(L, x, y):
    L.filas(x, y, ESC_N)


def cura(L, x, y, p=False):
    L.filas(x, y, CURA_P if p else CURA)


def cuerpo(L, x, y):
    """El que aguanta (piel) de frente: Guardia de carne."""
    L.filas(x, y, [".nnn.", ".nnn.", "nnnnn", "nnnnn", "nNnNn", ".N.N."])


def flecha_der(L, x, y, c='w'):
    L.filas(x, y, ["..%s." % c, "%s%s%s%s" % (c, c, c, c), "..%s." % c])


def flecha_izq(L, x, y, c='w'):
    L.filas(x, y, [".%s.." % c, "%s%s%s%s" % (c, c, c, c), ".%s.." % c])


def golpe_entra(L, x, y):
    """Lo que entra: la flecha roja hacia abajo-derecha."""
    L.linea(x, y, x + 3, y + 3, ['p', 'r'])


# ------------------------------------------------------------------ las 10 habilidades
def golpe_escudo_pequeno():
    L = Lienzo()
    L.filas(7, 6, ENEMIGO_P)
    rodela(L, 4.0, 5.0, 3.4)
    estrellas(L, [(10, 3)])
    return L.hecho()


def golpe_escudo_normal():
    L = Lienzo()
    L.filas(7, 7, ENEMIGO_P)
    escudo_n(L, 1, 2)
    estrellas(L, [(10, 4)])
    return L.hecho()


def golpe_escudo_grande():
    L = Lienzo()
    escudo(L, 0, 1)
    L.filas(8, 7, ENEMIGO_P)
    estrellas(L, [(10, 4)])
    return L.hecho()


def guardia_de_carne():
    """El cuerpo plantado, el corazon y el escudo bajado."""
    L = Lienzo()
    cuerpo(L, 0, 4)
    L.filas(3, 0, CARNE)
    escudo_n(L, 6, 6)
    return L.hecho()


def embestida():
    """El escudo por delante a la carrera, con las rayas."""
    L = Lienzo()
    rayas(L, 4, 3, 3, 's')
    escudo(L, 4, 2)
    chispa(L, 11, 5)
    return L.hecho()


def postura_rodela():
    """La rodela alta y los pies que se mueven."""
    L = Lienzo()
    rodela(L, 6.0, 4.0, 3.6)
    L.filas(0, 8, ["w.....", ".w....", "..w..."])
    L.filas(7, 8, ["...w..", "....w.", ".....w"])
    return L.hecho()


def cobertura():
    """El escudo adelantado y dos compañeros detras."""
    L = Lienzo()
    escudo(L, 5, 1)
    L.filas(0, 1, ALIADO_P)
    L.filas(0, 7, ALIADO_P)
    return L.hecho()


def escolta():
    """Un compañero y tu detras, pegado."""
    L = Lienzo()
    L.filas(6, 2, ALIADO)
    escudo_n(L, 0, 4)
    rayas(L, 6, 0, 1, 'w')
    return L.hecho()


def provocacion():
    """El escudo golpeado (chispas) y el grito."""
    L = Lienzo()
    escudo(L, 0, 2)
    grito(L, 7, 5.5, 3)
    chispa(L, 7, 1)
    return L.hecho()


def muro_guardian():
    """Las placas de la coraza delante de un compañero."""
    L = Lienzo()
    L.filas(6, 0, ALIADO)
    L.filas(0, 3, ["ddddddd", "dbbbbbd", "dBBBBBd", "dbbbbbd", "dBBBBBd", ".dbbbd.", "..dBd..", "...d..."][:8])
    return L.hecho()


HABILIDADES = [
    ("golpe_escudo_pequeno", "Golpe de escudo (pequeño)", golpe_escudo_pequeno),
    ("golpe_escudo_normal", "Golpe de escudo (normal)", golpe_escudo_normal),
    ("golpe_escudo_grande", "Golpe de escudo (grande)", golpe_escudo_grande),
    ("guardia_de_carne", "Guardia de carne", guardia_de_carne),
    ("embestida", "Embestida", embestida),
    ("postura_rodela", "Postura de rodela", postura_rodela),
    ("cobertura", "Cobertura", cobertura),
    ("escolta", "Escolta", escolta),
    ("provocacion", "Provocación", provocacion),
    ("muro_guardian", "Muro", muro_guardian),
]


# ------------------------------------------------------------------ GOLPE DE ESCUDO (los tres)
def _aturdir_seguro(L):
    escudo_n(L, 0, 5)
    estrellas(L, [(3, 1), (8, 1), (9, 6)])
def _golpe_umbo(L):
    rodela(L, 3.5, 6.0, 3.2)
    L.filas(7, 3, ENEMIGO_P)
    lento(L, 9, 5)
def _escudazo_fuerte(L):
    escudo_n(L, 0, 3)
    mas(L, 8, 1, 'E')
    chispa(L, 9, 8)
def _empujon(L):
    escudo_n(L, 0, 3)
    L.filas(7, 1, ENEMIGO_P)
    flecha_der(L, 7, 7)
def _golpe_doble(L):
    rodela(L, 3.0, 3.5, 2.6)
    rodela(L, 8.5, 8.0, 2.6)
    L.arco(6.0, 6.0, 4.5, 300, 380, ['l', 'w'], paso=8)
def _paso_atras(L):
    escudo_n(L, 5, 1)
    flecha_izq(L, 0, 8)
    L.filas(5, 9, rc(PIE[:3], {}))
def _golpe_en_la_sien(L):
    L.filas(2, 6, ENEMIGO_P)
    estrellas(L, [(2, 2), (6, 2)])
    mas(L, 9, 1, 'E')
def _ahora_e(L):
    estrellas(L, [(2, 2)])
    L.filas(0, 7, ALIADO_P)
    L.filas(6, 7, ALIADO_P)
    L.filas(6, 1, ["..w..", "wwwww", "..w.."])
def _guardia_solida(L):
    escudo_n(L, 3, 3)
    L.filas(0, 0, ["w.........w", "w.........w"])
    L.filas(1, 10, ["dddddddddd"])
def _abrir_la_guardia(L):
    L.filas(4, 3, ["rrr", "rRr", ".r."])   # el Vulnerable
    escudo_n(L, 0, 6)
    chispa(L, 9, 2)
def _guardia_recupera(L):
    escudo_n(L, 0, 2)
    energia(L, 8, 4)
def _guardia_larga(L):
    escudo_n(L, 0, 1)
    L.filas(7, 5, RELOJ)


# ------------------------------------------------------------------ GUARDIA DE CARNE
def _carne_que_cierra(L):
    L.filas(0, 3, CARNE)
    cura(L, 7, 0)
def _devolver(L):
    cuerpo(L, 0, 5)
    L.filas(7, 0, ENEMIGO_P)
    L.linea(4, 5, 8, 2, ['w', 'l'])
def _lo_que_queda(L):
    L.filas(1, 2, CARNE)
    L.filas(4, 8, ["bbbbbbb", "BBBBBBB"])
def _carne_de_guardia(L):
    L.filas(0, 0, CARNE)
    escudo_n(L, 5, 5)
def _sangre_por_sangre(L):
    L.filas(0, 4, rc(GOTA, {}))
    L.filas(4, 0, ["..f..", ".fff.", "fffff", "..f..", "..z.."])
    L.filas(7, 6, rc(GOTA, {}))
def _furia_contenida(L):
    L.filas(1, 3, CARNE)
    chispa(L, 1, 1)
    chispa(L, 10, 1)
    chispa(L, 10, 9)
def _plantado_en_carne(L):
    cuerpo(L, 3, 2)
    L.filas(0, 9, ["dddddddddddd", "SSSSSSSSSSSS"])
def _ven_a_por_mi(L):
    cuerpo(L, 3, 5)
    L.filas(0, 0, ENEMIGO_P)
    L.filas(7, 0, ENEMIGO_P)
def _aguante_largo(L):
    L.filas(0, 0, CARNE)
    L.filas(6, 5, RELOJ)
def _carne_viva(L):
    L.filas(0, 4, CARNE)
    cura(L, 9, 0, True)
    cura(L, 9, 5, True)


# ------------------------------------------------------------------ EMBESTIDA
def _arrollar(L):
    escudo_n(L, 0, 1)
    L.filas(1, 8, TUMBADO)
def _contra_la_pared(L):
    L.filas(9, 2, PARED)
    L.filas(4, 3, ENEMIGO_P)
    flecha_der(L, 0, 7)
def _atropello(L):
    escudo_n(L, 0, 3)
    L.filas(7, 0, ENEMIGO_P)
    L.filas(7, 7, ENEMIGO_P)
def _sin_pie_firme(L):
    L.filas(0, 7, TUMBADO)
    L.filas(6, 0, RELOJ[:6])
def _empuje_largo(L):
    L.filas(0, 4, ENEMIGO_P)
    L.filas(5, 5, ["....w.", "wwwwww", "....w."])
    L.filas(5, 4, [".w....", "w.....", ".w...."][:0])
def _choque_en_cadena(L):
    L.filas(0, 7, ENEMIGO_P)
    L.filas(6, 4, ENEMIGO_P)
    L.filas(7, 0, ["w...", "ww..", "www."][::-1])
    chispa(L, 5, 6)
def _ganar_la_iniciativa(L):
    L.filas(0, 8, TUMBADO)
    barra_alante(L, 5, 1)
def _hombro_de_hierro(L):
    escudo(L, 0, 2)
    mas(L, 8, 1, 'E')
    rayas(L, 11, 8, 2, 's')
def _aplastado(L):
    L.filas(9, 2, PARED)
    L.filas(6, 3, ["r", "r", "r", "r"])
    escudo_n(L, 0, 3)
def _carrerilla(L):
    rayas(L, 4, 2, 4, 'w')
    escudo_n(L, 5, 3)
def _llegar_cubierto(L):
    escudo(L, 3, 2)
    rayas(L, 3, 4, 3, 'b')


# ------------------------------------------------------------------ POSTURA DE RODELA
def _escudazo_duro(L):
    rodela(L, 3.5, 6.0, 3.2)
    mas(L, 8, 1, 'E')
    chispa(L, 9, 8)
def _pies_de_duelista(L):
    L.filas(0, 4, PIE)
    L.filas(6, 1, PIE)
    rayas(L, 11, 9, 1, 's')
def _contra_que_aturde(L):
    rodela(L, 3.5, 7.0, 3.2)
    estrellas(L, [(8, 2), (10, 7)])
def _desequilibrar(L):
    rodela(L, 3.0, 6.0, 2.8)
    barra_atras(L, 6, 2)
def _contra_con_el_arma(L):
    rodela(L, 3.0, 8.0, 2.8)
    estoque(L, 3, 4, 11, 0, cazoleta=True)
def _aliento(L):
    rodela(L, 3.5, 6.0, 3.0)
    energia(L, 8, 3)
def _bailar(L):
    L.filas(0, 0, ["w....", ".w...", "..w..", ".w...", "w...."])
    barra_alante(L, 5, 6)
def _fuera_de_alcance(L):
    L.filas(0, 2, ENEMIGO_P)
    L.filas(7, 6, ALIADO_P)
    L.arco(6.0, 6.0, 3.0, 200, 340, ['l', 'w'], paso=8)
def _leer_el_golpe(L):
    L.filas(1, 1, base.OJO)
    L.filas(4, 7, ["rrr", "rRr", ".r."])
def _capa_de_rodela(L):
    rodela(L, 6.0, 6.0, 3.0)
    L.arco(6.0, 6.0, 5.2, 180, 360, ['c', 'C'], paso=5)
def _postura_larga(L):
    rodela(L, 3.5, 3.5, 3.0)
    L.filas(6, 5, RELOJ)
def _postura_barata(L):
    rodela(L, 3.5, 3.5, 3.0)
    energia(L, 7, 6)
    menos(L, 2, 9, 'E')


# ------------------------------------------------------------------ COBERTURA
def _cargas_de_cobertura(L):
    escudo_n(L, 0, 0)
    cargas(L, 0, 8, 3, 4)
def _circulo_grande(L):
    L.arco(6.0, 6.0, 5.2, 0, 360, ['b'], paso=6)
    escudo_n(L, 3, 3)
def _mas_cargas(L):
    cargas(L, 0, 2, 4, 4)
    mas(L, 4, 7, 'E')
def _carga_que_anima(L):
    cargas(L, 0, 1, 2, 2)
    energia(L, 7, 0)
    L.filas(1, 7, ALIADO_P)
def _juntos_aguantamos(L):
    L.filas(0, 6, ALIADO_P)
    L.filas(4, 6, ALIADO_P[:2])
    L.filas(7, 6, ALIADO_P)
    baluarte(L, 4, 0)
def _baluarte_fuerte(L):
    baluarte(L, 0, 3)
    mas(L, 7, 1, 'E')
    L.filas(7, 6, ["..w..", ".www.", "wwwww"])
def _ultima_carga(L):
    cargas(L, 0, 9, 1, 4)
    cura(L, 3, 1)
def _limpiar(L):
    escudo_n(L, 0, 3)
    L.filas(8, 0, rc(GOTA, base.VERDE))
    L.linea(7, 6, 11, 10, ['w'])
    L.filas(8, 5, ["w", "w"])
def _detras_de_mi(L):
    escudo(L, 0, 2)
    L.filas(7, 3, ALIADO_P)
    flecha_izq(L, 8, 9)
def _filas_cerradas(L):
    escudo_n(L, 0, 0)
    L.filas(6, 6, ESC_N)


# ------------------------------------------------------------------ ESCOLTA
def _recibir_por_el(L):
    L.filas(7, 5, ALIADO_P)
    escudo_n(L, 0, 4)
    golpe_entra(L, 0, 0)
    L.linea(4, 0, 7, 3, ['p', 'r'])
def _entrada_fuerte(L):
    L.filas(0, 4, ALIADO_P)
    mas(L, 7, 0, 'E')
    estoque(L, 5, 11, 11, 5, cazoleta=False)
def _guardia_compartida(L):
    escudo_n(L, 0, 3)
    L.filas(7, 0, ALIADO_P)
    L.filas(7, 6, ["bbbbb", "BBBBB"])
def _lo_que_encajo(L):
    escudo_n(L, 0, 4)
    golpe_entra(L, 0, 0)
    energia(L, 8, 2)
def _mas_entradas(L):
    L.filas(0, 2, ALIADO_P)
    L.filas(6, 2, ALIADO_P)
    mas(L, 4, 8, 'E')
def _rematar_juntos(L):
    L.filas(4, 7, ENEMIGO_P)
    L.linea(0, 0, 5, 5, ['m', 'l', 'w'])
    L.linea(11, 0, 7, 5, ['m', 'l', 'w'])
def _cuerpo_a_tierra(L):
    L.filas(0, 8, rc(TUMBADO, {'r': 'b', 'R': 'B'}))
    L.filas(5, 1, ALIADO_P)
    golpe_entra(L, 0, 0)
def _los_dos_a_una(L):
    marca(L, 6.0, 3.0)
    L.filas(0, 8, ALIADO_P)
    L.filas(7, 8, ALIADO_P)
def _doble_entrada(L):
    estoque(L, 0, 6, 8, 0, cazoleta=False)
    estoque(L, 3, 11, 11, 5, cazoleta=False)
def _escolta_larga(L):
    L.filas(7, 1, ALIADO_P)
    L.filas(0, 7, ALIADO_P)
    L.filas(0, 4, ["w.w.w.w"])
    flecha_der(L, 7, 3)
def _juramento_de_escolta(L):
    L.filas(3, 3, ALIADO_P)
    L.arco(5.5, 5.0, 5.2, 0, 360, ['a', 'A'], paso=6)


# ------------------------------------------------------------------ PROVOCACION
def _castigo_p(L):
    escudo_n(L, 0, 5)
    L.filas(7, 6, ENEMIGO_P)
    maza(L, 11, 0, 8, 3, 1.4)
def _duelo(L):
    L.filas(0, 6, ALIADO_P)
    L.filas(7, 6, ENEMIGO_P)
    L.linea(1, 4, 10, 4, ['x'])
    L.filas(5, 0, ["x", "x", "x"])
def _ira_en_el_escudo(L):
    escudo_n(L, 0, 3)
    L.filas(7, 0, ["..f..", ".fff.", "fffff", "..f..", "..z.."])
    chispa(L, 9, 9)
def _rugido_grande(L):
    cabeza(L, 0, 3)
    grito(L, 4, 5.5, 4)
def _entre_tu_y_yo(L):
    L.filas(0, 3, ENEMIGO_P)
    L.linea(4, 6, 9, 1, ['m', 'l', 'w'])
    mas(L, 8, 7, 'E')
    L.filas(0, 8, ["xxxxx"])
def _mirada_de_reto(L):
    L.filas(1, 1, base.OJO)
    menos(L, 2, 8, 'r')
    L.filas(7, 7, ["rrrr"])
def _espinas(L):
    escudo_n(L, 3, 4)
    L.filas(2, 1, ESPINAS)
def _que_vengan_todos(L):
    L.filas(4, 6, ALIADO_P)
    L.filas(0, 0, ENEMIGO_P)
    L.filas(7, 0, ENEMIGO_P)
    L.filas(0, 7, ENEMIGO_P[:2])
def _duelo_largo(L):
    L.filas(0, 0, ALIADO_P)
    L.filas(7, 0, ENEMIGO_P)
    L.filas(3, 5, RELOJ)
def _guardia_de_reto(L):
    escudo(L, 0, 2)
    L.filas(8, 2, ENEMIGO_P[:2])
    L.filas(8, 7, ENEMIGO_P[:2])
def _sin_escapatoria(L):
    L.filas(0, 0, ENEMIGO_P)
    barra_atras(L, 4, 6)
    L.filas(7, 0, ["xxxxx"])


# ------------------------------------------------------------------ MURO
def _coraza_de_muro(L):
    L.filas(0, 2, PLACAS)
    L.filas(6, 2, PLACAS)
def _dos_protegidos(L):
    escudo(L, 0, 2)
    L.filas(7, 1, ALIADO_P)
    L.filas(7, 7, ALIADO_P)
def _coraza_gruesa(L):
    L.filas(0, 3, PLACAS + ["bbbbb"])
    mas(L, 7, 4, 'E')
def _rehacer_la_coraza(L):
    L.filas(0, 4, PLACAS)
    L.arco(8.5, 5.5, 2.8, 180, 450, ['w', 'l'], paso=10)
def _relevo(L):
    escudo_n(L, 0, 0)
    L.filas(6, 6, ALIADO_P)
    flecha_der(L, 0, 8)
def _coraza_con_pinchos(L):
    L.filas(2, 4, PLACAS)
    L.filas(1, 1, ESPINAS[::-1] if False else ["w.w.w.w", "lwlwlwl"])
    L.filas(8, 8, ["rr", "rr"])
def _inamovible(L):
    escudo(L, 2, 0)
    L.filas(0, 9, ["dddddddddddd", "SSSSSSSSSSSS"])
def _escudo_alto(L):
    escudo(L, 0, 3)
    L.filas(8, 0, ["..w..", ".www.", "wwwww", "..w..", "..w.."])
def _mano_rapida_m(L):
    L.filas(2, 0, RELOJ)
    rayas(L, 5, 8, 2, 'w')
    escudo_n(L, 6, 6)
def _el_muro_no_cae(L):
    escudo(L, 0, 1)
    L.filas(8, 6, ALIADO_P)
    L.filas(7, 1, ["..g..", "ggggg", "..g.."][:0])
    cura(L, 8, 0, True)


# el dibujo de cada nodo por su id (sin _a/_b). Los tres Golpes de escudo comparten los suyos.
DIBUJOS = {
    'aturdir_seguro_e': ("Aturdir seguro", _aturdir_seguro), 'golpe_umbo': ("Golpe del umbo", _golpe_umbo),
    'escudazo_fuerte_e': ("Escudazo fuerte", _escudazo_fuerte), 'escudazo_fuerte_p': ("Escudazo fuerte", _escudazo_fuerte),
    'empujon_e': ("Empujón", _empujon), 'golpe_doble': ("Golpe doble", _golpe_doble), 'paso_atras': ("Paso atrás", _paso_atras),
    'golpe_en_la_sien': ("Golpe en la sien", _golpe_en_la_sien), 'ahora_e': ("¡Ahora!", _ahora_e),
    'guardia_solida_p': ("Guardia sólida", _guardia_solida), 'guardia_solida_e': ("Guardia sólida", _guardia_solida),
    'abrir_la_guardia_e': ("Abrir la guardia", _abrir_la_guardia),
    'guardia_recupera_5': ("Guardia que recupera", _guardia_recupera),
    'guardia_recupera_e': ("Guardia que recupera", _guardia_recupera),
    'guardia_larga_e': ("Guardia larga", _guardia_larga),
    # guardia de carne
    'carne_que_cierra': ("Carne que cierra", _carne_que_cierra), 'devolver': ("Devolver", _devolver),
    'lo_que_queda': ("Lo que queda", _lo_que_queda), 'carne_de_guardia': ("Carne de guardia", _carne_de_guardia),
    'sangre_por_sangre': ("Sangre por sangre", _sangre_por_sangre), 'furia_contenida': ("Furia contenida", _furia_contenida),
    'plantado_en_carne': ("Plantado en carne", _plantado_en_carne), 'ven_a_por_mi': ("Ven a por mí", _ven_a_por_mi),
    'aguante_largo': ("Aguante largo", _aguante_largo), 'carne_viva': ("Carne viva", _carne_viva),
    # embestida
    'arrollar': ("Arrollar", _arrollar), 'contra_la_pared': ("Contra la pared", _contra_la_pared),
    'atropello': ("Atropello", _atropello), 'sin_pie_firme': ("Sin pie firme", _sin_pie_firme),
    'empuje_largo': ("Empuje largo", _empuje_largo), 'choque_en_cadena': ("Choque en cadena", _choque_en_cadena),
    'ganar_la_iniciativa': ("Ganar la iniciativa", _ganar_la_iniciativa),
    'hombro_de_hierro': ("Hombro de hierro", _hombro_de_hierro), 'aplastado': ("Aplastado", _aplastado),
    'carrerilla': ("Carrerilla", _carrerilla), 'llegar_cubierto_e': ("Llegar cubierto", _llegar_cubierto),
    # postura de rodela
    'escudazo_duro': ("Escudazo duro", _escudazo_duro), 'pies_de_duelista': ("Pies de duelista", _pies_de_duelista),
    'contra_que_aturde': ("Contra que aturde", _contra_que_aturde), 'desequilibrar': ("Desequilibrar", _desequilibrar),
    'contra_con_el_arma': ("Contra con el arma", _contra_con_el_arma), 'aliento': ("Aliento", _aliento),
    'bailar': ("Bailar", _bailar), 'fuera_de_alcance': ("Fuera de alcance", _fuera_de_alcance),
    'leer_el_golpe': ("Leer el golpe", _leer_el_golpe), 'capa_de_rodela': ("Capa de rodela", _capa_de_rodela),
    'postura_larga': ("Postura larga", _postura_larga), 'postura_barata': ("Postura barata", _postura_barata),
    # cobertura
    'cargas_de_cobertura': ("Cargas de cobertura", _cargas_de_cobertura), 'circulo_grande_c': ("Círculo grande", _circulo_grande),
    'mas_cargas': ("Más cargas", _mas_cargas), 'carga_que_anima': ("Carga que anima", _carga_que_anima),
    'juntos_aguantamos': ("Juntos aguantamos", _juntos_aguantamos), 'baluarte_fuerte_c': ("Baluarte fuerte", _baluarte_fuerte),
    'ultima_carga': ("Última carga", _ultima_carga), 'limpiar': ("Limpiar", _limpiar),
    'detras_de_mi_5': ("Detrás de mí", _detras_de_mi), 'filas_cerradas': ("Filas cerradas", _filas_cerradas),
    # escolta
    'recibir_por_el': ("Recibir por él", _recibir_por_el), 'entrada_fuerte': ("Entrada fuerte", _entrada_fuerte),
    'guardia_compartida': ("Guardia compartida", _guardia_compartida), 'lo_que_encajo': ("Lo que encajo, me anima", _lo_que_encajo),
    'mas_entradas': ("Más entradas", _mas_entradas), 'rematar_juntos': ("Rematar juntos", _rematar_juntos),
    'cuerpo_a_tierra': ("Cuerpo a tierra", _cuerpo_a_tierra), 'los_dos_a_una': ("Los dos a una", _los_dos_a_una),
    'doble_entrada': ("Doble entrada", _doble_entrada), 'escolta_larga': ("Escolta larga", _escolta_larga),
    'juramento_de_escolta': ("Juramento de escolta", _juramento_de_escolta),
    # provocacion
    'castigo_p': ("Castigo", _castigo_p), 'duelo': ("Duelo", _duelo), 'ira_en_el_escudo': ("Ira en el escudo", _ira_en_el_escudo),
    'rugido_grande': ("Rugido grande", _rugido_grande), 'entre_tu_y_yo': ("Entre tú y yo", _entre_tu_y_yo),
    'mirada_de_reto': ("Mirada de reto", _mirada_de_reto), 'espinas': ("Espinas", _espinas),
    'que_vengan_todos': ("Que vengan todos", _que_vengan_todos), 'duelo_largo': ("Duelo largo", _duelo_largo),
    'guardia_de_reto': ("Guardia de reto", _guardia_de_reto), 'sin_escapatoria': ("Sin escapatoria", _sin_escapatoria),
    # muro
    'coraza_de_muro': ("Coraza de muro", _coraza_de_muro), 'dos_protegidos': ("Dos protegidos", _dos_protegidos),
    'coraza_gruesa': ("Coraza gruesa", _coraza_gruesa), 'rehacer_la_coraza': ("Rehacer la coraza", _rehacer_la_coraza),
    'relevo': ("Relevo", _relevo), 'coraza_con_pinchos': ("Coraza con pinchos", _coraza_con_pinchos),
    'inamovible': ("Inamovible", _inamovible), 'escudo_alto_4': ("Escudo alto", _escudo_alto),
    'mano_rapida_m': ("Mano rápida", _mano_rapida_m), 'el_muro_no_cae': ("El muro no cae", _el_muro_no_cae),
}
# los _b cuyo _a lleva otro sufijo (escudazo_fuerte_e / _b...): el mismo dibujo
for _k, _v in (('escudazo_fuerte', 'escudazo_fuerte_e'), ('empujon', 'empujon_e'), ('detras_de_mi', 'detras_de_mi_5'),
               ('escudo_alto', 'escudo_alto_4')):
    DIBUJOS[_k] = DIBUJOS[_v]


def _ids(hab):
    """Los ids de los nodos de una habilidad, leidos de su .tres (sin las lineas de potencia)."""
    with open(os.path.join(base.RAIZ, 'resources', 'abilities', hab + '.tres'), encoding='utf-8') as f:
        t = f.read()
    return [i for i in re.findall(r'id = &"(\w+)"\nnombre', t) if not i.startswith('linea_')]


def _clave(i):
    return re.sub(r'_[ab]$', '', i)


def nodos_de(hab):
    """[(id, nombre, dibujo)] de una habilidad, sin repetir los _b (salen igual que su _a)."""
    fuera = []
    for i in _ids(hab):
        if i.endswith('_b') and (i[:-2] + '_a') in _ids(hab):
            continue
        k = _clave(i)
        if k in DIBUJOS:
            if DIBUJOS[k][1] not in [f[2] for f in fuera]:   # el mismo nodo en las dos ramas: una vez en la lamina
                fuera.append((i, DIBUJOS[k][0], DIBUJOS[k][1]))
        else:
            print('SIN DIBUJO:', hab, i)
    return fuera


def hornear():
    carpeta = os.path.join(base.RAIZ, 'assets', 'ui', 'habilidades')
    os.makedirs(carpeta, exist_ok=True)
    n = 0
    for clave, _nombre, fn in HABILIDADES:
        icono(fn()).save(os.path.join(carpeta, clave + '.png'))
        n += 1
        for i in _ids(clave):
            k = _clave(i)
            if k not in DIBUJOS:
                print('SIN DIBUJO:', clave, i)
                continue
            icono(_n(DIBUJOS[k][1])()).save(os.path.join(carpeta, '%s__%s.png' % (clave, i)))
            n += 1
    return '%s (%d iconos)' % (carpeta, n)


if __name__ == '__main__':
    base.HABILIDADES = HABILIDADES
    # en la lamina, los tres Golpes de escudo juntos en una fila (comparten nodos) y las demas una por fila
    golpes = []
    for h in ('golpe_escudo_pequeno', 'golpe_escudo_normal', 'golpe_escudo_grande'):
        for i, nom, fn in nodos_de(h):
            if fn not in [g[2] for g in golpes]:
                golpes.append((i, nom, fn))
    base.NODOS = [('golpe_escudo_grande', golpes)] + [(h, nodos_de(h)) for h, _n2, _f in HABILIDADES[3:]]
    if '--hornear' in sys.argv:
        print(hornear())
    else:
        r = base.lamina_nodos('lamina_nodos_escudos.png') if '--nodos' in sys.argv \
            else base.lamina(HABILIDADES, 'lamina_escudos.png')
        print(r)
        if '--abrir' in sys.argv:
            subprocess.Popen(['mspaint', r])

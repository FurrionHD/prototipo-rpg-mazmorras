# ============================================================
#  iconos_magias_filos.py -- LOS ICONOS DE LOS NODOS DE LOS TRES FILOS (10/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza: una HOJA de espada en diagonal con su elemento encima (fuego, rayo o agua). Lo comun, el mismo dibujo con el
#  color de cada uno; lo unico de cada Filo, su dibujo propio.
# ============================================================
import iconos_habilidades_pixel as base
import iconos_magias_brasa as B
import iconos_magias_descarga as D
import iconos_magias_rocio as RO
import iconos_magias_luz as LZ

ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C
MAS = B.MAS
# los tres tonos de cada elemento (claro, medio, oscuro)
TONOS = {"fuego": ('9', '0', '#'), "rayo": ('[', ']', 'E'), "agua": ('%', '&', '(')}
RELOJ = ["HHHH", ".aa.", "..a.", ".aa.", "HHHH"]


def hoja(L, x0, y0, largo, t, grueso=True):
    """Una hoja en diagonal (de abajo-izquierda a arriba-derecha): el acero y su elemento por el filo de arriba."""
    claro, medio, oscuro = t
    for k in range(largo):
        x, y = x0 + k, y0 - k
        L.px(x, y, 'l' if k < largo - 1 else 'w')
        L.px(x + 1, y, claro if k % 2 == 0 else medio)
        if grueso:
            L.px(x, y - 1, medio if k % 2 == 0 else oscuro)
    L.filas(x0 - 2, y0 + 1, ["aA.", ".hH", "..h"])


def regla(L, c, y=11):
    for x in range(0, 12, 2):
        L.px(x, y, c)
    L.px(0, y - 1, c)
    L.px(11, y - 1, c)


def aro(L, t):
    LZ.elipse(L, 5.5, 8.5, 5.4, 2.4, [t[0], t[1], t[2], t[1]])


# ------------------------------------------------------------------ lo comun (con el color de cada Filo)
def comunes(t):
    def hondo(L):   # entra hasta el hueso: la hoja gruesa y el elemento envolviendola
        hoja(L, 2, 9, 8, t)
        for k in range(8):
            L.px(1 + k, 9 - k, t[2])
        L.px(10, 0, t[0])

    def grupo(L):   # para todos: tres hojas pequeñas
        for x0, y0 in ((1, 6), (5, 9), (8, 5)):
            hoja(L, x0, y0, 4, t, grueso=False)

    def agarra(L):   # se le queda: el bicho con la marca de su elemento
        L.filas(5, 7, ENEMIGO_P)
        hoja(L, 1, 6, 5, t, grueso=False)
        L.filas(8, 2, ["." + t[0] + ".", t[0] + t[1] + t[0], "." + t[2] + "."])   # la marca de su elemento

    def usos(L):   # mas usos: la hoja y las rayitas de la cuenta
        hoja(L, 1, 9, 6, t)
        for x in (7, 9, 11):
            L.linea(x, 7, x, 10, ['l'])   # las rayitas de la cuenta, separadas
        L.filas(9, 1, MAS)

    def alcance(L):   # llega lejos: la hoja y la regla
        hoja(L, 1, 7, 8, t, grueso=False)
        regla(L, t[1], 10)

    def campo_base(L):   # el aro del campo en el suelo
        aro(L, t)

    return hondo, grupo, agarra, usos, alcance, campo_base


# ------------------------------------------------------------------ ARDIENTE
def _ard():
    t = TONOS["fuego"]
    hondo, grupo, agarra, usos, alcance, _ = comunes(t)

    def sangre(L):   # arde mas pero te quema: la hoja y la gota de sangre
        hoja(L, 1, 9, 7, t)
        L.filas(8, 6, base.GOTA)

    def ascuas(L):   # la quemadura salta al de al lado: dos bichos y la llama que salta
        L.filas(0, 9, ENEMIGO_C)
        L.filas(9, 9, ENEMIGO_C)
        L.filas(1, 5, B.LLAMA_C)
        L.arco(6, 7, 4.0, 200, 330, ['0', '#'])
        L.filas(8, 5, B.LLAMA_C)

    def pira(L):   # al acabarse, todo lo quemado revienta: dos bichos en llamas grandes
        for x in (0, 6):
            L.filas(x, 8, ["." + "r" * 4, "rrrrR"])
            L.filas(x, 2, B.LLAMA)

    def campo(L):
        aro(L, t)
        for x in (2, 5, 8):
            L.filas(x, 4, B.LLAMA_C)

    return ("filo_ardiente", "Filo ardiente", [
        ("A  En tu filo", [("filo_hondo", "Filo hondo", hondo), ("agarra_mejor_a", "Agarra mejor", agarra),
                           ("mas_usos_a", "Más usos", usos), ("sangre_que_arde", "Sangre que arde", sangre),
                           ("ascuas_que_saltan_a", "Ascuas que saltan", ascuas), ("pira_final_a", "Pira final", pira),
                           ("alcance_largo_a", "Alcance largo", alcance)]),
        ("B  Para todos", [("filo_para_el_grupo", "Filo para el grupo", grupo), ("campo_de_brasas", "Campo de brasas", campo)]),
    ])


# ------------------------------------------------------------------ FULGURANTE
def _ful():
    t = TONOS["rayo"]
    hondo, grupo, agarra, usos, alcance, _ = comunes(t)

    def pies(L):   # pies de rayo: la huella y el rayo
        L.filas(1, 4, ["..nn..", ".nnnn.", ".nnnN.", "..nNN.", "..NN.."][:5])
        L.filas(7, 1, D.RAYO_V)
        L.px(0, 10, ']')
        L.px(2, 11, ']')

    def chispa(L):   # la chispa salta a otro
        hoja(L, 1, 9, 5, t, grueso=False)
        L.filas(8, 8, ENEMIGO_C)
        D.salto(L, 6, 4, 9, 8)

    def descarga(L):   # al acabarse, la cadena de cuerpo en cuerpo
        for x in (0, 4, 8):
            L.filas(x + 1, 9, ENEMIGO_C)
        D.salto(L, 2, 8, 5, 8, True)
        D.salto(L, 6, 8, 9, 8, True)
        L.filas(4, 0, D.RAYO_V)

    def campo(L):   # el aro, el rayo y las marcas de carga
        aro(L, t)
        L.filas(4, 1, D.RAYO_V)
        for x in (1, 3, 8, 10):
            L.px(x, 2, 'E' if x < 5 else 'd')

    return ("filo_fulgurante", "Filo fulgurante", [
        ("A  En tu filo", [("filo_hondo", "Filo hondo", hondo), ("agarra_mejor_a", "Agarra mejor", agarra),
                           ("mas_usos_a", "Más usos", usos), ("pies_de_rayo", "Pies de rayo", pies),
                           ("chispa_que_salta_a", "Chispa que salta", chispa), ("descarga_final_a", "Descarga final", descarga),
                           ("alcance_largo_a", "Alcance largo", alcance)]),
        ("B  Para todos", [("filo_para_el_grupo", "Filo para el grupo", grupo), ("campo_de_tormenta", "Campo de tormenta", campo)]),
    ])


# ------------------------------------------------------------------ TORRENTE
def _tor():
    t = TONOS["agua"]
    hondo, grupo, agarra, usos, alcance, _ = comunes(t)

    def cura(L):   # el agua vuelve a ti: la hoja y el corazon
        hoja(L, 1, 9, 6, t)
        L.filas(7, 6, LZ.CORAZON_C)

    def corriente(L):   # cada golpe empuja: la hoja, la ola pequeña y el bicho apartado
        hoja(L, 0, 9, 5, t, grueso=False)
        L.filas(5, 6, ["..%%", ".%&&", "%&(("])
        L.filas(9, 3, ENEMIGO_C)
        L.filas(9, 8, ["w..", "ww.", "w.."])

    def escudo(L):   # el escudo de agua
        L.filas(2, 1, ["&&&&&&&&", "&%%%%%%&", "&%&&&&%&", "&%&((&%&", ".&%&&%&.", "..&%%&..", "...&&..."])

    def ultimo(L):   # el ultimo tajo lleva el rio: la hoja y la gran salpicadura
        hoja(L, 0, 10, 5, t, grueso=False)
        L.filas(5, 1, RO.GOTA_G)
        L.px(11, 0, '%')
        L.px(4, 0, '&')

    def campo(L):
        aro(L, t)
        L.filas(3, 5, ["..&&&&..", ".&((((&.", "..&&&&.."])

    return ("filo_torrente", "Filo de torrente", [
        ("A  En tu filo", [("filo_hondo", "Filo hondo", hondo), ("agarra_mejor_a", "Agarra mejor", agarra),
                           ("mas_usos_a", "Más usos", usos), ("filo_que_cura", "Filo que cura", cura),
                           ("corriente_a", "Corriente", corriente), ("ultimo_golpe_a", "Último golpe", ultimo),
                           ("alcance_largo_a", "Alcance largo", alcance)]),
        ("B  Para todos", [("filo_para_el_grupo", "Filo para el grupo", grupo), ("escudo_de_agua", "Escudo de agua", escudo),
                           ("campo_de_charcos", "Campo de charcos", campo)]),
    ])


FILO_ARD = _ard()
FILO_FUL = _ful()
FILO_TOR = _tor()


def _repes(final, elem):
    return {"agarra_mejor_b": "agarra_mejor_a", "mas_usos_b": "mas_usos_a", "alcance_largo_b": "alcance_largo_a",
            final + "_b": final + "_a", elem + "_b": elem + "_a"}


REPES_FILOS = {"filo_ardiente": _repes("pira_final", "ascuas_que_saltan"),
               "filo_fulgurante": _repes("descarga_final", "chispa_que_salta"),
               "filo_torrente": _repes("ultimo_golpe", "corriente")}

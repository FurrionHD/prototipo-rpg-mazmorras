# ============================================================
#  iconos_magias_mantos.py -- LOS ICONOS DE LOS NODOS DE LOS TRES MANTOS (11/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza: un MANTO con capucha (el cuerpo cubierto de su elemento: fuego, rayo o agua). Lo comun, el mismo dibujo con
#  el color de cada uno (los tonos de los Filos); lo propio de cada Manto, su dibujo.
# ============================================================
import iconos_magias_brasa as B
import iconos_magias_luz as LZ
from iconos_magias_filos import TONOS, ENEMIGO_P, ENEMIGO_C, MAS

MANTO = ["..mmm..", ".mcccm.", ".cssscm", "mcsssmx", "mccmmcx", "mcccmcx", "xmmxmmx"]
MANTO_C = [".mmm.", "mcssm", "mcssm", "mccmx", "xmxmx"]


def manto(L, x, y, t, chico=False):
    """El manto con capucha: c = claro, m = medio, x = oscuro (el borde)."""
    claro, medio, oscuro = t
    for j, fila in enumerate(MANTO_C if chico else MANTO):
        for i, ch in enumerate(fila):
            if ch != '.':
                L.px(x + i, y + j, {'c': claro, 'm': medio, 'x': oscuro, 's': 'S'}[ch])


def comunes(t):
    claro, medio, oscuro = t

    def hondo(L):   # el elemento se mete bajo la piel: el manto grande y el elemento alrededor
        manto(L, 2, 3, t)
        L.arco(5, 6.5, 5.3, 200, 340, [claro, medio])
        L.arco(5, 6.5, 5.3, 20, 160, [medio, claro])
        for x, y in ((1, 2), (10, 3), (0, 8), (11, 9)):
            L.px(x, y, claro)

    def grupo(L):   # para todos: tres mantos pequeños
        manto(L, 0, 6, t, True)
        manto(L, 7, 6, t, True)
        manto(L, 3, 1, t, True)

    def agarra(L):   # se le queda: el bicho con la marca de su elemento
        manto(L, 0, 4, t, True)
        L.filas(6, 7, ENEMIGO_P)
        L.filas(8, 2, ["." + claro + ".", claro + medio + claro, "." + oscuro + "."])

    def usos(L):   # mas golpes: el manto, las rayitas de la cuenta y el "+"
        manto(L, 0, 4, t)
        for x in (8, 10):
            L.linea(x, 7, x, 10, ['l'])
        L.filas(9, 1, MAS)

    def contragolpe(L):   # al que te toca, le toca a el: el bicho, el manto y el golpe que vuelve
        L.filas(0, 7, ENEMIGO_P)
        manto(L, 7, 4, t, True)
        L.linea(6, 4, 2, 4, [medio, claro])
        L.filas(1, 3, [claro + ".", claro + claro, claro + "."])

    def aura(L):   # estar a su lado ya hace daño: el manto con su aro y el bicho dentro
        LZ.elipse(L, 5.5, 6, 5.4, 5, [claro, medio, oscuro, medio])
        manto(L, 2, 3, t, True)
        L.filas(7, 6, ENEMIGO_C)

    def escudo(L):   # el escudo de su elemento
        L.filas(2, 1, [r.replace('m', medio).replace('c', claro).replace('x', oscuro)
                       for r in ["mmmmmmmm", "mccccccm", "mcmmmmcm", "mcmxxmcm", ".mcmmcm.", "..mccm..", "...mm..."]])

    def estalla(L):   # al acabarse, revienta alrededor: el manto en medio y los rayos hacia fuera
        manto(L, 3, 4, t, True)
        for x0, y0, x1, y1 in ((5, 2, 5, 0), (1, 6, 0, 6), (9, 6, 11, 6), (2, 2, 0, 0), (8, 2, 10, 0), (2, 10, 0, 11), (8, 10, 10, 11)):
            L.linea(x0, y0, x1, y1, [claro, medio])

    def velocidad(L):   # tambien en las piernas: el manto y las rayas de velocidad
        manto(L, 4, 3, t)
        for y, x0 in ((4, 0), (6, 1), (8, 0)):
            L.linea(x0, y, x0 + 2, y, [medio, claro])

    def piel(L):   # lo tuyo ya no te hace nada: el manto con el borde claro y su elemento que rebota
        manto(L, 2, 4, (claro, claro, claro))
        manto(L, 3, 5, t, True)
        L.filas(9, 0, ["." + medio + ".", medio + claro + medio, "." + oscuro + "."])
        L.linea(8, 3, 10, 5, ['l'])

    return {"manto_hondo": ("Manto hondo", hondo), "manto_para_el_grupo": ("Manto para el grupo", grupo),
            "agarra_mejor_a": ("Agarra mejor", agarra), "mas_usos_a": ("Más usos", usos),
            "contragolpe": ("Contragolpe", contragolpe), "aura": ("Aura", aura),
            "escudo_del_elemento_a": ("Escudo del elemento", escudo), "estalla_al_acabarse_a": ("Estalla al acabarse", estalla),
            "velocidad": ("Velocidad", velocidad), "piel_del_elemento": ("Piel del elemento", piel)}


def _un_manto(clave, nombre, tono, propio_id, propio_nombre, propio):
    t = TONOS[tono]
    c = comunes(t)
    a = ["manto_hondo", "agarra_mejor_a", "mas_usos_a", "contragolpe", "aura", "escudo_del_elemento_a", "estalla_al_acabarse_a"]
    b = ["manto_para_el_grupo", "velocidad", "piel_del_elemento"]
    return (clave, nombre, [
        ("A  Manto hondo", [(k, c[k][0], c[k][1]) for k in a]),
        ("B  Para el grupo", [(k, c[k][0], c[k][1]) for k in b] + [(propio_id, propio_nombre, propio)]),
    ])


def _hoguera(L):   # el fuego que te echan te aviva: el manto, la llama encima y la flecha arriba
    manto(L, 0, 5, TONOS["fuego"])
    L.filas(7, 3, B.LLAMA)
    L.filas(9, 0, [".9.", "999", ".9."])


def _chispa(L):   # cada golpe suelta una chispa que busca a otro: el manto, dos bichos y la chispa entre ellos
    manto(L, 0, 0, TONOS["rayo"], True)
    L.filas(1, 8, ENEMIGO_C)
    L.filas(8, 8, ENEMIGO_C)
    L.filas(4, 7, ["[.[]", ".[]."])
    L.linea(5, 5, 8, 3, ['[', ']'])


def _resaca(L):   # cada golpe empuja: el manto, la ola y el bicho apartado
    manto(L, 0, 5, TONOS["agua"], True)
    L.filas(5, 7, ["..%%", ".%&&", "%&(("])
    L.filas(9, 8, ENEMIGO_C)
    L.filas(10, 3, ["w.", "ww", "w."])


MANTO_BRA = _un_manto("manto_brasas", "Manto de brasas", "fuego", "la_hoguera_no_arde", "La hoguera no arde", _hoguera)
MANTO_CEN = _un_manto("manto_centellas", "Manto de centellas", "rayo", "salto_de_chispa", "Salto de chispa", _chispa)
MANTO_MAR = _un_manto("manto_marea", "Manto de marea", "agua", "resaca", "Resaca", _resaca)
_REP = {"agarra_mejor_b": "agarra_mejor_a", "escudo_del_elemento_b": "escudo_del_elemento_a",
        "estalla_al_acabarse_b": "estalla_al_acabarse_a"}
REPES_MANTOS = {"manto_brasas": _REP, "manto_centellas": _REP, "manto_marea": _REP}


# ---- MANTO AUREO (12/12): el mismo esqueleto con el oro de la luz; propios: Faro, Renace y Mediodia; el escudo de luz es
# el de la Luz restauradora (el halo y las alas: su dibujo en el cuerpo).
_ORO = ('6', '7', '8')


def _faro(L):   # los enemigos vienen a el: el manto en medio con su brillo y dos bichos con flechas hacia el
    manto(L, 3, 1, _ORO, True)
    LZ.destello(L, 10, 0)
    L.filas(0, 8, ENEMIGO_C)
    L.filas(7, 8, ENEMIGO_C)
    L.linea(2, 7, 3, 6, ['l'])
    L.linea(9, 7, 8, 6, ['l'])


def _renace(L):   # se levanta: el halo y las alas, el manto en medio y la flecha que sube
    LZ.elipse(L, 5.5, 1.2, 3.0, 1.0, ['6', '7'])
    L.filas(0, 3, ["5l........l5", "55l......l55", ".5l......l5.", "..l......l.."])
    manto(L, 3, 3, _ORO, True)
    L.filas(9, 6, [".5.", "555", ".6.", ".6."])


def _mediodia(L):   # al acabarse, un destello de luz alrededor: el manto y la corona de rayos
    manto(L, 3, 4, _ORO, True)
    for x0, y0, x1, y1 in ((5, 2, 5, 0), (1, 6, 0, 6), (9, 6, 11, 6), (2, 2, 0, 0), (8, 2, 10, 0), (2, 10, 0, 11), (8, 10, 10, 11)):
        L.linea(x0, y0, x1, y1, ['5', '6'])
    LZ.destello(L, 10, 9)


def _manto_aureo():
    c = comunes(_ORO)
    a = [("manto_hondo", "Manto hondo", c["manto_hondo"][1]), ("agarra_mejor_a", "Agarra mejor", c["agarra_mejor_a"][1]),
         ("mas_usos", "Más usos", c["mas_usos_a"][1]), ("contragolpe", "Contragolpe", c["contragolpe"][1]),
         ("faro", "Faro", _faro)]
    b = [("manto_para_el_grupo", "Manto para el grupo", c["manto_para_el_grupo"][1]), ("velocidad", "Velocidad", c["velocidad"][1]),
         ("piel_de_luz", "Piel de luz", c["piel_del_elemento"][1]), ("aura", "Aura", c["aura"][1])]
    f = [("escudo_de_luz_a", "Escudo de luz", LZ._escudo_de_luz), ("renace_a", "Renace", _renace),
         ("mediodia_a", "Mediodía", _mediodia)]
    return ("manto_aureo", "Manto áureo", [("A  Manto hondo", a), ("B  Para el grupo", b), ("Nv5 comunes", f)])


MANTO_AUR = _manto_aureo()
REPES_MANTOS["manto_aureo"] = {"agarra_mejor_b": "agarra_mejor_a", "escudo_de_luz_b": "escudo_de_luz_a",
                               "renace_b": "renace_a", "mediodia_b": "mediodia_a"}


# ---- MANTO UMBRIO (13/12): el mismo esqueleto en la noche (violeta y negro); propios: Terror, Acecho, Escudo de sombra
# (alas de murcielago y cuernos de sombra: su dibujo en el cuerpo), Pacto y Medianoche.
_NOCHE = ('3', 'k', 'K')


def _terror(L):   # al que le toca, le toca a el... y le da miedo: el bicho temblando, el golpe que vuelve y el manto
    L.filas(0, 7, ENEMIGO_P)
    for x, y in ((0, 5), (2, 4), (4, 5)):   # el temblor del miedo encima del bicho
        L.px(x, y, '2')
    manto(L, 7, 4, _NOCHE, True)
    L.linea(6, 4, 3, 2, ['3', '2'])
    L.filas(2, 1, ["2.", "22"])


def _acecho(L):   # le pierden de vista: el manto a medias (se funde con la sombra) y el bicho mirando a otro lado con el "?"
    for j, fila in enumerate(MANTO):
        for i, ch in enumerate(fila):
            if ch != '.' and (i + j) % 2 == 0:
                L.px(1 + i, 3 + j, '3' if ch == 'c' else 'k')
    L.filas(8, 8, ENEMIGO_C)
    L.filas(9, 2, [".22", "..2", ".2.", "...", ".2."])


def _escudo_de_sombra(L):   # alas de murcielago abiertas, de sombra, y los cuernos sobre la capucha
    L.filas(0, 3, ["3..........3", "43........34", "443......344", "4443....3444", "44443..34444", "4.4.4..4.4.4"])
    manto(L, 3, 4, _NOCHE, True)
    L.filas(3, 1, ["2...2", ".2.2."])


def _pacto(L):   # si cae, no cae: el corazon de sombra con sus zarcillos y el «1» de la vida que le queda
    L.filas(2, 3, [".33.33.", "3223223", "3222223", ".32223.", "..323..", "...3..."])
    for x0, y0, x1, y1 in ((1, 4, 0, 2), (9, 4, 11, 2), (5, 9, 4, 11), (6, 9, 7, 11)):
        L.linea(x0, y0, x1, y1, ['k'])
    L.filas(9, 0, [".1", "11", ".1", ".1"])


def _medianoche(L):   # al acabarse, estalla en oscuridad: el manto y los rayos negros con su borde violeta alrededor
    manto(L, 3, 4, _NOCHE, True)
    for x0, y0, x1, y1 in ((5, 2, 5, 0), (1, 6, 0, 6), (9, 6, 11, 6), (2, 2, 0, 0), (8, 2, 10, 0), (2, 10, 0, 11), (8, 10, 10, 11)):
        L.linea(x0, y0, x1, y1, ['2', 'K'])


def _manto_umbrio():
    c = comunes(_NOCHE)
    a = [("manto_hondo", "Manto hondo", c["manto_hondo"][1]), ("agarra_mejor_a", "Agarra mejor", c["agarra_mejor_a"][1]),
         ("mas_usos", "Más usos", c["mas_usos_a"][1]), ("terror", "Terror", _terror), ("acecho", "Acecho", _acecho)]
    b = [("manto_para_el_grupo", "Manto para el grupo", c["manto_para_el_grupo"][1]), ("velocidad", "Velocidad", c["velocidad"][1]),
         ("piel_de_sombra", "Piel de sombra", c["piel_del_elemento"][1]), ("aura", "Aura", c["aura"][1])]
    f = [("escudo_de_sombra_a", "Escudo de sombra", _escudo_de_sombra), ("pacto_a", "Pacto", _pacto),
         ("medianoche_a", "Medianoche", _medianoche)]
    return ("manto_umbrio", "Manto umbrío", [("A  Manto hondo", a), ("B  Para el grupo", b), ("Nv5 comunes", f)])


MANTO_UMB = _manto_umbrio()
REPES_MANTOS["manto_umbrio"] = {"agarra_mejor_b": "agarra_mejor_a", "escudo_de_sombra_b": "escudo_de_sombra_a",
                                "pacto_b": "pacto_a", "medianoche_b": "medianoche_a"}

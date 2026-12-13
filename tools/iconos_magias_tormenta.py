# ============================================================
#  iconos_magias_tormenta.py -- LOS ICONOS DE LOS NODOS DE LA TORMENTA (13/12). Lo junta tools/iconos_magias_pixel.py.
#  La pieza de la magia: el NUBARRON oscuro (W luz, Q medio, I sombra: los tonos de su nube en la pelea), el RAYO amarillo
#  de la Descarga (E F [ ]) y el AGUA del Rocio (% & ( )).
# ============================================================
import iconos_habilidades_pixel as base
import iconos_magias_descarga as D   # noqa: F401  (los chispazos [ ] y el amarillo E F)
import iconos_magias_luz as LZ
import iconos_magias_rocio as RO     # noqa: F401  (el agua)
import iconos_magias_rayo as RY

base.PAL.update({'W': (168, 174, 214), 'Q': (92, 96, 148), 'I': (48, 50, 88)})
ENEMIGO_P = D.ENEMIGO_P
ENEMIGO_C = D.ENEMIGO_C
RAYO_C = RY.RAYO_C


def nubarron(L, cx, cy, s=1.0):
    """La nube de la Tormenta: oscura, con la luz arriba."""
    L.disco(cx - 2.4 * s, cy + 0.6 * s, 2.2 * s, 'Q', luz='W', sombra='I')
    L.disco(cx + 0.4 * s, cy - 0.4 * s, 2.7 * s, 'Q', luz='W', sombra='I')
    L.disco(cx + 2.8 * s, cy + 0.9 * s, 2.0 * s, 'Q', luz='W', sombra='I')


def gotas(L, sitios):
    for x, y in sitios:
        L.px(x, y, '&')
        L.px(x, y + 1, '(')


# ------------------------------------------------------------------ los nodos
def _ojo_de_la_tormenta(L):   # todo el cielo en el mismo sitio: tres rayos de la nube que se juntan sobre uno
    nubarron(L, 6, 1.5)
    L.linea(2, 4, 5, 8, ['E', 'F'])
    L.linea(10, 4, 7, 8, ['E', 'F'])
    RY.rayo(L, 4, 4)
    L.px(6, 9, '[')
    L.filas(4, 9, ENEMIGO_P[1:])


def _tormenta_perfecta(L):   # primero el agua, luego el viento, y entonces el resto: la tromba que baja, la gota y el rayo
    nubarron(L, 6, 1.5)
    for y, (x0, x1) in zip(range(4, 11), ((3, 9), (4, 8), (4, 8), (5, 7), (5, 7), (5, 6), (6, 6))):
        L.linea(x0, y, x1, y, [']', 'l'] if y % 2 else ['l', 'm'])
    L.filas(0, 6, RO.GOTA)
    RY.rayo(L, 9, 6)
    L.filas(3, 10, ["r.....r", "rR...rR"])


def _supercelula(L):   # no se va, cambia de sitio: la nube que se mueve con su flecha y su lluvia
    nubarron(L, 7, 2.5)
    gotas(L, ((5, 6), (8, 7), (10, 6)))
    L.linea(0, 10, 4, 10, [']'])
    L.px(3, 9, ']')
    L.px(3, 11, ']')
    L.filas(7, 9, ENEMIGO_C)


def _mas_truenos(L):   # menos agua y mas cielo roto: la nube con tres rayos y una gota sola
    nubarron(L, 6, 1.5)
    L.filas(1, 5, RAYO_C)
    RY.rayo(L, 4, 5)
    L.filas(9, 5, RAYO_C)
    gotas(L, ((7, 10),))


def _diluvio(L):   # gotas mas pequeñas pero muchas mas: la nube y la lluvia espesa
    nubarron(L, 6, 1.5)
    gotas(L, ((1, 5), (4, 6), (7, 5), (10, 6), (2, 8), (5, 9), (8, 8), (11, 9), (3, 11), (6, 11), (9, 11)))


def _el_agua_no_se_va(L):   # lo empapado sigue empapado: el bicho con su gota y el candado
    L.filas(0, 7, ENEMIGO_P)
    L.filas(1, 2, RO.GOTA)
    L.filas(7, 3, [".mm.", "m..m", "aaaa", "aAaa", "aaaa"])


def _trueno_que_aturde(L):   # con el agua calada, el trueno se queda dentro: el rayo sobre el bicho mojado y las estrellas
    nubarron(L, 4, 1.5, 0.8)
    RY.rayo(L, 2, 3)
    L.filas(3, 8, ENEMIGO_P)
    gotas(L, ((2, 6), (8, 6)))
    for x, y in ((9, 3), (11, 5), (10, 8)):
        L.px(x, y, 'E')
    L.px(10, 4, 'F')


def _rayo_mayor(L):   # el cielo se guarda el ultimo y sabe para quien es: el rayo gordo sobre el bicho con la diana
    nubarron(L, 6, 1.5)
    L.filas(4, 3, ["..EE", ".EE.", "EEEE", ".EE.", "EE..", "E..."])
    L.linea(5, 3, 3, 8, ['['])
    L.filas(3, 9, ENEMIGO_P[:3])
    L.px(1, 10, ']')
    L.px(9, 10, ']')


def _mas_alcance(L):   # la nube obedece desde mas lejos: el nubarron a lo lejos y la regla
    nubarron(L, 7, 2)
    L.filas(6, 4, RAYO_C)
    RY.regla(L, 10)


def _cielo_entero(L):   # desde donde mires hay nube: la nube grande sobre el circulo ancho
    LZ.elipse(L, 5.5, 9.0, 5.4, 2.2, ['&', '(', '&', ']'])
    nubarron(L, 6, 3, 1.25)
    gotas(L, ((2, 7), (6, 7), (10, 7)))


TORMENTA = ("tormenta", "Tormenta", [
    ("A  Ojo de la tormenta", [
        ("ojo_de_la_tormenta", "Ojo de la tormenta", _ojo_de_la_tormenta),
        ("mas_truenos_a", "Más truenos", _mas_truenos),
        ("diluvio", "Diluvio", _diluvio),
        ("el_agua_no_se_va_a", "El agua no se va", _el_agua_no_se_va),
        ("trueno_que_aturde_a", "Trueno que aturde", _trueno_que_aturde),
    ]),
    ("B  Tormenta perfecta / Supercélula", [
        ("tormenta_perfecta", "Tormenta perfecta", _tormenta_perfecta),
        ("supercelula", "Supercélula", _supercelula),
        ("cielo_entero", "Cielo entero", _cielo_entero),
    ]),
    ("Nv5 comunes", [
        ("rayo_mayor_a", "Rayo mayor", _rayo_mayor),
        ("mas_alcance_a", "Más alcance", _mas_alcance),
    ]),
])
REPES_TORMENTA = {"mas_truenos_b": "mas_truenos_a", "el_agua_no_se_va_b": "el_agua_no_se_va_a",
                  "trueno_que_aturde_b": "trueno_que_aturde_a", "rayo_mayor_b": "rayo_mayor_a", "mas_alcance_b": "mas_alcance_a"}

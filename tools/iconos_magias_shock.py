# ============================================================
#  iconos_magias_shock.py -- LOS ICONOS DE LOS NODOS DEL SHOCK TERMICO FULMINANTE (13/12). Lo junta
#  tools/iconos_magias_pixel.py. La pieza de la magia: la LLAMA (los fuegos de la Brasa: 9 0 # $) y la GOTA de agua
#  (% & () que chocan; el CRISTAL con la paleta del Escarabajo de cristal (B brillo, C luz, D medio, O sombra, K borde) y la
#  OBSIDIANA (K negro, X violeta).
# ============================================================
import iconos_magias_brasa as B   # noqa: F401  (los fuegos 9 0 # $)
import iconos_magias_estallido as ES   # noqa: F401  (M L J: el hielo; X violeta)
import iconos_habilidades_pixel as base

base.PAL.update({
    'B': (250, 250, 255), 'C': (214, 212, 232), 'D': (170, 166, 196), 'O': (120, 112, 148),   # el CRISTAL del escarabajo
})
ENEMIGO_P = B.ENEMIGO_P
ENEMIGO_C = B.ENEMIGO_C
MAS = B.MAS

LLAMA = ["..9..", ".909.", "90#09", "9###9", ".9#9."]
GOTA = ["..%..", ".%%%.", "%%&%%", "%&(&%", ".%%%."]
CRISTAL = ["...B...", "..BCD..", ".BCCDO.", ".CCCDO.", ".CCCDO.", ".CCCDO.", "..CDO..", "KKKKKKK"]


def shock(L, x, y):
    """La llama y la gota chocando, con el chispazo entre las dos."""
    L.filas(x, y, LLAMA)
    L.filas(x + 5, y + 1, GOTA)
    for dx, dy in ((4, 0), (5, -1), (4, 5)):
        L.px(x + dx, y + dy, 'B')


def _centro_al_rojo(L):   # mas pequeño y el borde pega casi como el centro: el circulo pequeño al rojo y las esquinas que aprietan
    L.disco(6, 6, 2.6, '0', luz='9', sombra='#')
    L.px(6, 6, '9')
    for x, y, dx, dy in ((1, 1, 1, 1), (10, 1, -1, 1), (1, 10, 1, -1), (10, 10, -1, -1)):
        L.px(x, y, '0')
        L.px(x + dx, y, '9')
        L.px(x, y + dy, '9')


def _siempre_prende(L):   # la Quemadura casi seguro: la llama grande y la flecha hacia arriba
    L.filas(0, 4, ["...9...", "..909..", ".90#09.", "90###09", "9##$##9", ".9###9.", "..999.."])
    L.filas(8, 0, ["..0..", ".000.", "00000", "..0..", "..0..", "..0.."])   # la flecha hacia arriba


def _shock_mas_fuerte(L):   # el salto es mayor: la llama y la gota chocando con un chispazo grande
    shock(L, 0, 4)
    L.filas(4, 0, ["B.B", ".B.", "B.B"])
    L.linea(5, 3, 4, 1, ['B'])


def _vidrio_roto(L):   # el que sufre el shock se parte: el bicho con la grieta de vidrio encima
    L.filas(2, 6, ENEMIGO_P)
    L.linea(3, 5, 5, 8, ['B'])
    L.linea(5, 8, 4, 10, ['B'])
    L.linea(5, 8, 7, 9, ['B'])
    shock(L, 6, 0)


def _escarcha(L):   # el agua se hiela sobre la piel caliente: el bicho y el copo de hielo
    L.filas(0, 7, ENEMIGO_P)
    L.filas(6, 1, ["..M..", "M.L.M", ".LML.", "M.L.M", "..M.."])
    L.filas(9, 7, [".J.", "JLJ", ".J."])


def _cristal(L):   # se queda dentro de un cristal como los del escarabajo
    L.filas(2, 3, ENEMIGO_C)
    L.filas(2, 1, CRISTAL)
    L.filas(3, 5, ENEMIGO_C)


def _mas_alcance(L):   # llega mas lejos: el choque a lo lejos y la regla
    shock(L, 2, 0)
    L.linea(0, 9, 11, 9, ['l'])
    for x in (0, 11):
        L.linea(x, 8, x, 10, ['l'])


def _circulo_mas_grande(L):   # el circulo mas grande: el aro y las esquinas hacia fuera
    L.arco(6, 6, 4.2, 0, 360, ['0', '%'])
    L.px(6, 6, '9')
    for x, y, dx, dy in ((0, 0, 1, 1), (11, 0, -1, 1), (0, 11, 1, -1), (11, 11, -1, -1)):
        L.px(x, y, 'l')
        L.px(x + dx, y + dy, 'l')


def _tercer_golpe(L):   # tras el fuego y el agua, el vidrio se rompe: tres tajos, de fuego, de agua y de hielo
    L.linea(0, 3, 4, 0, ['9', '0'])
    L.linea(3, 7, 8, 3, ['%', '&'])
    L.linea(6, 11, 11, 6, ['M', 'L'])
    for dx, dy in ((9, 9), (11, 10), (10, 11)):
        L.px(dx, dy, 'B')


def _vapor(L):   # donde cae, nadie ve nada: las bocanadas de vapor que suben y el bicho tapado
    L.filas(1, 7, ENEMIGO_P)
    L.filas(0, 0, ["...ll.......", "..lBBl..ll..", ".lBBBBllBBl.", "lBBlBBBBBBBl", ".llllllllll.", "............",
                   "..l....l....", ".lBl..lBl..."])


def _obsidiana_que_corta(L):   # el suelo hecho cristal negro, que corta: las lajas con su cara violeta y su filo, y la gota roja
    L.filas(0, 3, ["..B.........", "..KX....B...", ".KKX...KX...", ".KKX..KKX.B.", "KKKXB.KKXKX.", "KKKXX.KKXKXB",
                   "KKKKKKKKKKKK"])
    L.filas(9, 0, [".r", "rr", "rR"])


SHOCK = ("shock_termico", "Shock térmico fulminante", [
    ("A  Centro al rojo", [
        ("centro_al_rojo", "Centro al rojo", _centro_al_rojo),
        ("siempre_prende_a", "Siempre prende", _siempre_prende),
        ("shock_mas_fuerte", "Shock más fuerte", _shock_mas_fuerte),
        ("vidrio_roto_a", "Vidrio roto", _vidrio_roto),
        ("escarcha", "Escarcha", _escarcha),
    ]),
    ("B  Tercer golpe", [
        ("tercer_golpe", "Tercer golpe", _tercer_golpe),
        ("vapor", "Vapor", _vapor),
        ("obsidiana_que_corta", "Obsidiana que corta", _obsidiana_que_corta),
    ]),
    ("Nv5 comunes", [
        ("cristal_a", "Cristal", _cristal),
        ("mas_alcance_a", "Más alcance", _mas_alcance),
        ("circulo_mas_grande_a", "Círculo más grande", _circulo_mas_grande),
    ]),
])
REPES_SHOCK = {"siempre_prende_b": "siempre_prende_a", "vidrio_roto_b": "vidrio_roto_a", "cristal_b": "cristal_a",
               "mas_alcance_b": "mas_alcance_a", "circulo_mas_grande_b": "circulo_mas_grande_a"}

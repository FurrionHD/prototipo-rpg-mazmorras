# ============================================================
#  iconos_estados_vacio.py -- EL ICONO DEL ELEMENTO VACIO (13/12, el jefe: "un nuevo tipo de daño, ni luz ni oscuridad").
#  Una raja en el aire, como la brecha del hechizo: labios violeta, dentro el vacio con una estrella, y dos grietitas.
#  Lo engancha tools/iconos_estados_pixel.py (ICONOS y EMOJI); "🕳" es el que escribe Elementos.ICONO.
# ============================================================
VIOLETA = (0.48, 0.32, 1.0)   # = Elementos.COLOR[VACIO]

ICONOS = [
    ("vacio", "Vacio", VIOLETA, (
        ".....oo.....",
        ".....olo....",
        "....olao....",
        "...olaaol...",
        "..mlaaaalm..",
        "..olawaaao..",
        "..olaaawlo..",
        "..mlaaaalm..",
        "...olaaol...",
        "....oalo....",
        "....olo.....",
        ".....oo.....",
    ), {'a': (12, 6, 26), 'w': (200, 210, 255)}),
    # (13/12) ROIDO (Vacío que roe, Fauces del Vacío; el jefe eligio la C): un escudo violeta roto por el Vacio, con la raja y
    # su estrella en medio. Baja la Defensa magica.
    ("roido", "Roido", VIOLETA, (
        "oooooooooooo",
        "olllllllllo.",
        "olmmmmoammo.",
        "olmmmoaammo.",
        "olmmoaaaamo.",
        "olmoaawaamo.",
        "olmmoaaamdo.",
        ".olmmoamdo..",
        ".olmmmomdo..",
        "..olmmmdo...",
        "...olmdo....",
        "....ooo.....",
    ), {'a': (12, 6, 26), 'w': (200, 210, 255)}),
]

EMOJI = {"🕳": "vacio", "🧿": "roido"}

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
]

EMOJI = {"🕳": "vacio"}

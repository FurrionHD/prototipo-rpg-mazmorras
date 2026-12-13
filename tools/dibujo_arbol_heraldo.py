# EL ARBOL PROPUESTO DEL HERALDO DEL VACIO (13/12; antes Manto prismatico; memoria arboles-magia-manto-vacio):
#   python tools/dibujo_arbol.py heraldo_vacio
def _e(n, texto, x, porque, *mas):
    return (n, texto + "  ESCALA ×" + x + " (" + porque + ").") + mas


PROPUESTAS = {
    "heraldo_vacio": {
        "raiz": ("Heraldo del Vacío (mítica)", "A TODOS los tuyos alrededor de ti (2,5 casillas): cada golpe suma un 35 % del Ataque "
                 "como Daño de Vacío, durante 20 golpes, y abre Herida del Vacío. 24 de maná, 4 frases."),
        "A": {"titulo": "A  UN SOLO HERALDO", "color": (150, 110, 240),
              "nv2": _e("El elegido", "Solo a UNO: 3 frases en vez de 4 y el Daño de Vacío sube de un 35 % a un 50 % del Ataque y dura 30 GOLPES en "
                        "vez de 20. ×1,2 para siempre (pilla a menos).", "0,5", "ya lleva ×1,2"),
              "nv3": [_e("Vacío que roe", "Cada golpe: un 25 % de probabilidad base de dejar Roído (−20 % a la Defensa mágica, 3 turnos).",
                         "0,5", "baja la Def. mágica"),
                      _e("Más golpes (nueva)", "El manto dura 40 golpes en vez de 30.", "0,25", "como en los otros mantos")],
              "nv4": [_e("Lo arrancado es tuyo", "Lo que le hieres te lo pones de escudo, en porcentaje: si le quitas un 3 % de SU vida "
                         "máxima, ganas un escudo del 3 % de la TUYA. Como mucho, el 30 %.", "0,375", "aguante de más"),
                      _e("Ensañarse (nueva)", "Cada golpe seguido al MISMO enemigo le hiere un 20 % más que el anterior, hasta el doble "
                         "de herida. Si cambias de enemigo, empieza de cero.", "0,375", "hiere más, no pega más")],
              "nv5": None},
        "B": {"titulo": "B  EL SÉQUITO (todo el grupo)", "color": (80, 120, 230),
              "nv2": _e("El séquito (nueva)", "Llega más lejos (2,5 → 4 casillas) y dura 24 golpes en vez de 20.", "0,5",
                        "es para todos"),
              "nv3": [_e("Vacío que roe", "El mismo, para todos: un 15 % de probabilidad base por golpe de dejar Roído.",
                         "0,5", "baja la Def. mágica"),
                      _e("Velocidad", "La velocidad que da el manto sube de un 10 % a un 20 %.", "0,375", "el grupo entero más turnos")],
              "nv4": [_e("La grieta crece", "Cada 8 golpes del grupo con el manto se abre una grieta y un gusano muerde al enemigo más herido: "
                         "un 100 % de TU Ataque mágico, de Vacío.", "0,25", "daño de más"),
                      _e("Nadie se queda atrás", "Cuando muere un enemigo herido, el del grupo que esté peor se cura, en porcentaje, lo que ese "
                         "llevaba de herida (como mucho, un 20 % de su vida máxima).", "0,375", "cura, no daño")]},
        "nv5": [("Escudo del Vacío", "Cada uno con el manto empieza con un escudo del 40 % de su vida máxima. Al que lo golpea se "
                 "le abre herida por lo que el escudo le ha parado.", "comun"),
                ("El Heraldo despierta", "Cada ataque con el manto pone una esquirla en tu CORONA. Con 6 se completa y despiertas: tus 2 "
                 "SIGUIENTES ATAQUES hacen el doble de Daño de Vacío y hieren el doble. Luego la corona se rompe y vuelta a empezar.", "comun"),
                ("Se lo traga", "Si tras un golpe con el manto al enemigo le queda menos vida que la herida que lleva (como mucho, un 20 % de "
                 "su vida máxima), el Vacío se lo lleva. Jefes y mutantes no mueren.", "comun")],
    },
}

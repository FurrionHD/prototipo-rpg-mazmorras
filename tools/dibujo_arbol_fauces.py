# EL ARBOL PROPUESTO DE FAUCES DEL VACIO (13/12; memoria arboles-magia-eclipse). Lo junta dibujo_arbol.py en sus PROPUESTAS:
#   python tools/dibujo_arbol.py fauces_vacio
# Las marcadas «(nueva)» son mias para llenar el nivel: el jefe dice si se quedan.
PROPUESTAS = {
    "fauces_vacio": {
        "raiz": ("Fauces del Vacío (legendaria, VACÍO)", "Se abre una grieta en el cielo que crece con cada frase; al lanzar, "
                 "unas manos la abren y cae la bestia: UN mordisco de VACÍO a todos los de dentro (nadie lo resiste) y se "
                 "hunde en el suelo roto. Círculo de 4,4 casillas de radio donde apunte (hasta 7). 22 de maná, 4 frases."),
        "A": {"titulo": "A  LA BESTIA (el gusano grande)", "color": (150, 110, 240),
              "nv2": ("Devorar", "Al abrirse, la GRIETA DEL SUELO se traga hasta 2 estados buenos de cada uno de dentro; luego "
                                 "muerde la bestia: +15 % de daño a ese por cada uno que le ha tragado."),
              "nv3": [("Arrastrar al agujero", "Los mordidos van hacia el centro (tirón) y el mordisco les suma 2 cargas a su "
                                                "barra de Derribado."),
                      ("Lo que se traga, alimenta (nueva)", "Cada enemigo que muere por el mordisco te devuelve el 10 % del maná gastado en "
                                                                       "lanzarlo (como mucho, el 40 %).")],
              "nv4": [("Bestia entera", "El mordisco ignora el 30 % de la Defensa mágica y el 20 % de su daño es DAÑO "
                                        "VERDADERO (número aparte, en arcoíris)."),
                      ("Rugido del Vacío (nueva)", "Cada mordido: un 50 % de probabilidad base de sumarle 3 cargas "
                                                   "a su barra de Miedo (a uno normal, el Miedo de golpe).")],
              "nv5": None},
        "B": {"titulo": "B  LOS ENGENDROS (muchas grietas pequeñas)", "color": (80, 120, 230),
              "nv2": ("Engendros", "En vez de la bestia, 5 grietas pequeñas y 7 mordiscos desde todos lados, repartidos. Cada "
                                   "uno vale 1/7 del golpe por cada enemigo dentro (hasta 7): entre todos pegan lo mismo. "
                                   "Uno solo dentro se lleva los 7. ×1,2 para siempre (pilla a menos)."),
              "nv3": [("Hambre", "El que muere dentro suelta un gusanito que muerde a otro de dentro (un mordisco de "
                                 "engendro). En cadena."),
                      ("Olfato (nueva)", "Los mordiscos van primero a los que tienen menos vida.")],
              "nv4": [("Las grietas no se cierran", "Las grietas del cielo y el suelo roto se quedan 2 turnos: al que "
                                                   "empiece su turno dentro le salta un gusano (30 % del Ataque mágico, de Vacío)."),
                      ("Manada (nueva)", "Cada mordisco al que ya han mordido en este lanzamiento: +10 % por cada mordisco "
                                                   "de antes (como mucho, +30 %).")]},
        "nv5": [("Vacío que roe (nueva)", "Cada mordido: un 50 % de probabilidad base de dejarle el ESTADO "
                                          "NUEVO (−20 % a la Defensa mágica, 3 turnos).", "comun"),
                ("Más alcance", "Lo puede lanzar más lejos: 7 → 9 casillas.", "comun"),
                ("Círculo más grande", "Radio del círculo: +0,5 casillas.", "comun")],
    },
}

# LO QUE SE LLEVA DEL ESCALADO cada nodo (memoria presupuesto-variado-por-nodo): 1 = el aumento de daño entero de su nivel;
# cuanto mas fuerte el nodo por si solo, menos. Se escribe al final de su caja.
ESCALA = {
    "Devorar": ("0,375", "quita lo bueno y pega más"),
    "Engendros": ("0,5", "ya lleva ×1,2 y llega a todos lados"),
    "Arrastrar al agujero": ("0,25", "control fuerte: los junta y los tumba"),
    "Lo que se traga, alimenta (nueva)": ("0,625", "maná, no daño"),
    "Hambre": ("0,375", "daño de más en cadena"),
    "Olfato (nueva)": ("0,875", "cambia poco"),
    "Bestia entera": ("0,25", "mucho daño: defensa y verdadero"),
    "Rugido del Vacío (nueva)": ("0,25", "control fuerte: Miedo de golpe"),
    "Las grietas no se cierran": ("0,125", "daño 2 turnos más: muy fuerte"),
    "Manada (nueva)": ("0,375", "hasta +30 %"),
    "Vacío que roe (nueva)": ("0,5", "baja la Def. mágica a todos"),
    "Más alcance": ("0,875", "cambia poco"),
    "Círculo más grande": ("0,625", "pilla a más"),
}


def _con_escala(n):
    if n is None or n[0] not in ESCALA:
        return n
    x, porque = ESCALA[n[0]]
    return (n[0], n[1] + "  ESCALA ×" + x + " (" + porque + ").") + tuple(n[2:])


_P = PROPUESTAS["fauces_vacio"]
for _r in ("A", "B"):
    _P[_r]["nv2"] = _con_escala(_P[_r]["nv2"])
    for _nv in ("nv3", "nv4"):
        _P[_r][_nv] = [_con_escala(n) for n in _P[_r][_nv]]
_P["nv5"] = [_con_escala(n) for n in _P["nv5"]]

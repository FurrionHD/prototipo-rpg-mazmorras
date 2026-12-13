# ------------------------------------------------------------------ FAUCES DEL VACIO (legendaria; memoria arboles-magia-eclipse, 13/12)
# El jefe con el dibujo de tools/dibujo_arbol.py fauces_vacio: "si asi esta bien programalo". Lo ejecuta arboles_habilidades_3.py
# con los ayudantes de arboles_magias.py (_arbol_magia, N). A LA BESTIA (el gusano grande) | B LOS ENGENDROS (muchas grietas
# pequeñas). Nv5 comun: Vacío que roe | Mas alcance | Circulo mas grande. Lo nuevo lo hace scripts/ui/magia/nodos_fauces.gd
# (campos en campos_fauces.gd); Las grietas no se cierran, el suelo de siempre (suelo_magia.gd). El ultimo numero de cada
# nodo es lo que se lleva del escalado de su nivel (memoria presupuesto-variado-por-nodo).
def _fin_fauces(s):
    return [N("vacio_que_roe_" + s, "Vacío que roe", "Lo que toca el Vacío ya no protege igual.", {"roe_prob": ("set", 0.50)}, 0.5),
            N("mas_alcance_" + s, "Más alcance", "La grieta se abre más lejos.", {"forma_rango": ("set", 283.0)}, 0.875),
            N("circulo_mas_grande_" + s, "Círculo más grande", "El agujero se hace más grande.", {"forma_radio": ("add", 17.5)}, 0.625)]


ARBOLES["eclipse"] = _arbol_magia(
    [N("devorar", "Devorar", "Lo primero que entra por la grieta es lo que les protegía.", {"devorar": ("set", 2)}, 0.375),
     [N("arrastrar_al_agujero", "Arrastrar al agujero", "Lo que muerde, se lo lleva hacia abajo.", {"arrastra_derribo": ("set", 2)}, 0.25),
      N("lo_que_se_traga", "Lo que se traga, alimenta", "Lo que cae en el agujero no se pierde: vuelve a ti.",
        {"traga_mana": ("set", 0.10)}, 0.625)],
     [N("bestia_entera", "Bestia entera", "Sale entera, y no hay armadura que la frene.",
        {"bestia_ignora": ("set", 0.30), "bestia_verdadero": ("set", 0.20)}, 0.25),
      N("rugido_del_vacio", "Rugido del Vacío", "Antes del mordisco se oye. Y con oírlo basta.", {"rugido_cargas": ("set", 3)}, 0.25)],
     _fin_fauces("a")],
    [N("engendros", "Engendros", "No una bestia: muchas pequeñas, y por todos lados.",
       {"engendros": ("set", 7), "dano_base": ("mult", 1.2)}, 0.5),   # x1,2 PARA SIEMPRE (uno solo dentro se los lleva todos)
     [N("hambre", "Hambre", "Lo que muere ahí dentro no se queda quieto.", {"hambre": ("set", True)}, 0.375),
      N("olfato", "Olfato", "Huelen la sangre antes que nadie.", {"olfato": ("set", True)}, 0.875)],
     [N("las_grietas_no_se_cierran", "Las grietas no se cierran", "Se quedan abiertas, y algo sigue mirando desde dentro.",
        {"suelo_turnos": ("set", 2), "suelo_dano": ("set", 0.30)}, 0.125),
      N("manada", "Manada", "Donde muerde uno, muerden todos.", {"manada": ("set", 0.10)}, 0.375)],
     _fin_fauces("b")])
MAGIAS.add("eclipse")

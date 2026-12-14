# ------------------------------------------------------------------ HERALDO DEL VACIO (mitica, 13/12; memoria arboles-magia-manto-vacio)
# El jefe con el dibujo de tools/dibujo_arbol.py heraldo_vacio: "si dale ... empieza con el heraldo entero". Su ficha sigue siendo
# manto_prismatico.tres (lo que ya aprendieron los jugadores). Lo ejecuta arboles_habilidades_3.py con los ayudantes de
# arboles_magias.py (_arbol_magia, N). A UN SOLO HERALDO | B EL SEQUITO. Nv5 comun: Escudo del Vacío | El Heraldo despierta |
# Se lo traga. Lo nuevo lo hace scripts/ui/magia/nodos_heraldo.gd (campos en campos_heraldo.gd). El ultimo numero de cada
# nodo es lo que se lleva del escalado de su nivel (memoria presupuesto-variado-por-nodo).
def _fin_heraldo(s):
    return [N("escudo_del_vacio_" + s, "Escudo del Vacío", "Lo que se para ahí, se lo queda el Vacío.",
              {"heraldo_escudo": ("set", 0.40)}, 0.375),
            N("heraldo_despierta_" + s, "El Heraldo despierta", "La corona se cierra, y algo abre los ojos.",
              {"heraldo_esquirlas": ("set", 6)}, 0.25),
            N("se_lo_traga_" + s, "Se lo traga", "A partir de cierto punto, ya es más agujero que enemigo.",
              {"heraldo_traga": ("set", 0.20)}, 0.375)]


ARBOLES["manto_prismatico"] = _arbol_magia(
    # x1,2 PARA SIEMPRE (la rama de uno solo, memoria rama-a-uno-multiplicador): 0,41667 x 1,2 = el 50 % que se ve.
    [N("el_elegido", "El elegido", "Solo uno, pero entero.",
       {"imbue_pct": ("set", 0.41667), "filo_mult": ("set", 1.2), "imbue_usos": ("set", 30),
        "forma": ("set", 0), "suelo_mapa": ("set", -1), "forma_radio": ("set", 10.0), "forma_apunte": ("set", 3), "forma_rango": ("set", 150.0),
        "frases": ("set", ["No tiene rostro, ni nombre, ni prisa", "Le abro la puerta, y entra en mí",
                           "Que mire este mundo con mis ojos, y que corone a uno solo"])}, 0.5),
     [N("vacio_que_roe_a", "Vacío que roe", "Lo que toca el Vacío ya no protege igual.", {"imbue_prob": ("set", 0.25)}, 0.5),
      N("mas_golpes", "Más golpes", "Tiene prisa por entrar, no por irse.", {"imbue_usos": ("set", 40)}, 0.25)],
     [N("lo_arrancado_es_tuyo", "Lo arrancado es tuyo", "Lo que le falta a él, te sobra a ti.",
        {"heraldo_arranca": ("set", 0.30)}, 0.375),
      N("ensanarse", "Ensañarse", "Cada vez más hondo, y siempre en el mismo sitio.", {"heraldo_ensana": ("set", 0.20)}, 0.375)],
     _fin_heraldo("a")],
    [N("el_sequito", "El séquito", "Uno abre la puerta. Los demás ya estaban esperando.",
       {"forma_radio": ("set", 128.0), "imbue_usos": ("set", 24)}, 0.5),
     [N("vacio_que_roe_b", "Vacío que roe", "Lo que toca el Vacío ya no protege igual.", {"imbue_prob": ("set", 0.15)}, 0.5),
      N("velocidad", "Velocidad", "El suelo se aparta para dejarles pasar.", {"imbue_spd_mult": ("set", 1.2)}, 0.375)],
     [N("la_grieta_crece", "La grieta crece", "Entre todos la van abriendo, hasta que algo asoma.",
        {"heraldo_grieta": ("set", 8)}, 0.25),
      N("nadie_se_queda_atras", "Nadie se queda atrás", "Lo que se le quitó al que cae, vuelve a los que quedan.",
        {"heraldo_atras": ("set", 0.20)}, 0.375)],
     _fin_heraldo("b")])
MAGIAS.add("manto_prismatico")

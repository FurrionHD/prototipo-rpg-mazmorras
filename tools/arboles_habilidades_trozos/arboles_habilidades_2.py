# TROZO 2 de arboles_habilidades.py (03/12): lo ejecuta arboles_habilidades.py en SU espacio de nombres (no se importa solo).
# MEDIA ESPADA (a dos manos): linea 70 solo al primero, 260 %, ignora 35 % def, 58 EN, enfr 5. Sin nivel 5.
ARBOLES["media_espada"] = [
    ("entre_las_placas", 2, [], ["punta_certera"], "Entre las placas",
     "La punta busca la juntura.",
     {"penetracion_extra": ("set", 0.6), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("punta_certera", 2, [], ["entre_las_placas"], "Punta certera",
     "Sabes dónde clavarla.",
     {"crit_extra": ("add", 0.25), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("quebrar_la_coraza", 3, ["entre_las_placas"], ["contra_el_grande"], "Quebrar la coraza",
     "Lo que atraviesa, lo deja agrietado.",
     {"estado_golpe": ("set", CORROSION), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 3),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("contra_el_grande", 3, ["entre_las_placas"], ["quebrar_la_coraza"], "Contra el grande",
     "Cuanto más grande, más fácil de encontrar.",
     {"extra_contra_grandes": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("remate_m", 3, ["punta_certera"], ["atravesar_m"], "Remate",
     "Al que ya cae, la última.",
     {"bonus_vida_baja": ("set", 0.4), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("atravesar_m", 3, ["punta_certera"], ["remate_m"], "Atravesar",
     "Sale por la espalda del primero y aún llega al de detrás.",
     {"atraviesa_uno": ("set", 0.5), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_m", 4, ["quebrar_la_coraza", "contra_el_grande"], [], "Mano rápida",
     "La sacas y ya la tienes otra vez arriba.",
     {"cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    ("paso_adelante", 4, ["remate_m", "atravesar_m"], [], "Paso adelante",
     "Un paso al clavarla, todo el cuerpo detrás.",
     {"acercarse": ("add", 40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]

# CORTE EN CRUZ (a dos manos): cono 110 x 80 a todos, 2 tajos de 105 %, el 2o x1,3 al que ya le entro el 1o, 56 EN, enfr 5.
ARBOLES["corte_en_cruz"] = [
    ("cruz_cerrada", 2, [], ["cruz_ancha"], "Cruz cerrada",
     "El segundo tajo entra justo por el primero.",
     {"tras_acierto_mult": ("set", 1.6), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("cruz_ancha", 2, [], ["cruz_cerrada"], "Cruz ancha",
     "Los brazos de la cruz, más abiertos.",
     {"forma_apertura": ("set", 160.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("tercer_trazo", 3, ["cruz_cerrada"], ["herida_en_cruz"], "Tercer trazo",
     "Con uno solo delante, la cruz lleva un trazo más.",
     {"golpes_si_uno": ("set", 1), "dano_mult": ("mult", 0.9), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("herida_en_cruz", 3, ["cruz_cerrada"], ["tercer_trazo"], "Herida en cruz",
     "Donde se cruzan los dos tajos, la herida no cierra.",
     {"estado_golpe": ("set", SANGRADO), "estado_golpe_prob": ("set", 0.5), "estado_golpe_turnos": ("set", 3),
      "estado_golpe_tras_acierto": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("brazo_largo_c", 3, ["cruz_ancha"], [], "Brazo largo",
     "Un palmo más de hoja en cada brazo de la cruz.",
     {"forma_radio": ("set", 105.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("inercia", 4, ["tercer_trazo", "herida_en_cruz", "brazo_largo_c"], [], "Inercia",
     "La hoja no se para: sigue hacia lo siguiente.",
     {"inercia": ("set", 0.05), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_c", 5, ["inercia"], [], "Mano rápida",
     "La cruz vuelve antes a dibujarse.",
     {"cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
]

# GUARDIA DEL BUEY (a dos manos): postura, no pega; tu siguiente habilidad sale en su forma del buey; te pegan +20 % mientras la
# tienes; 30 EN, enfr 3. Lo de sus nodos va DENTRO de su estado (GUARDIA_BUEY, extras; ver AbilityData.extras_de_estado).
ARBOLES["guardia_del_buey"] = [
    ("buey_firme", 2, [], ["buey_vigilante"], "Buey firme",
     "La hoja arriba, y el cuerpo también cubierto.",
     {"buey_firme": ("set", True), "potencia_coste": (P, 1.0)}),
    ("buey_vigilante", 2, [], ["buey_firme"], "Buey vigilante",
     "Desde arriba se ve venir todo.",
     {"buey_esquiva": ("set", 0.15), "potencia_coste": (P, 1.0)}),
    ("paciencia_del_buey", 3, ["buey_firme"], ["mirada_del_buey"], "Paciencia del buey",
     "Cada golpe que aguantas, lo devuelves.",
     {"buey_paciencia": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("mirada_del_buey", 3, ["buey_vigilante"], ["paciencia_del_buey"], "Mirada del buey",
     "Te ven levantar la hoja y se lo piensan.",
     {"buey_mirada": ("set", 0.3), "potencia_coste": (P, 1.0)}),
    ("peso_del_buey", 4, ["paciencia_del_buey", "mirada_del_buey"], ["hoja_que_cae"], "Peso del buey",
     "Lo que cae de arriba cae solo.",
     {"buey_coste": ("set", 0.3), "potencia_coste": (P, 1.0)}),
    ("hoja_que_cae", 4, ["paciencia_del_buey", "mirada_del_buey"], ["peso_del_buey"], "Hoja que cae",
     "El golpe desde arriba salpica a los de al lado.",
     {"buey_salpica": ("set", 0.15), "potencia_coste": (P, 1.0)}),
    ("buey_doble", 5, ["peso_del_buey", "hoja_que_cae"], [], "Buey doble",
     "Bajas la hoja... y la vuelves a subir.",
     {"buey_usos": ("set", 2), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
]

# VOTO DE GUARDIA (solo escudo mediano): circulo 99 en ti, JURAMENTO a ti (la defensa del Baluarte) y los tuyos del circulo en
# defensa; 42 EN, enfr 4. Lo de sus nodos va DENTRO del Juramento.
ARBOLES["voto_de_guardia"] = [
    ("juramento_a_todos", 2, [], ["juramento_fuerte"], "Baluarte a todos",
     "No juras solo: juran contigo.",
     {"juramento_a_todos": ("set", True), "potencia_coste": (P, 1.0)}),
    ("juramento_fuerte", 2, [], ["juramento_a_todos"], "Baluarte fuerte",
     "Plantado, y más entero que nunca.",
     {"juramento_def": ("set", 1.40), "potencia_coste": (P, 1.0)}),
    ("circulo_grande", 3, ["juramento_a_todos"], ["firmes"], "Círculo grande",
     "Tu voz llega más lejos.",
     {"forma_radio": ("set", 150.0), "potencia_coste": (P, 1.0)}),
    ("firmes", 3, ["juramento_a_todos"], ["circulo_grande"], "Firmes",
     "Ni un golpe en la cabeza les hace soltar el escudo.",
     {"juramento_firmes": ("set", True), "potencia_coste": (P, 1.0)}),
    ("cerrar_filas", 3, ["juramento_fuerte"], ["aguante"], "Cerrar filas",
     "Cuantos más a tu lado, más duro.",
     {"juramento_filas": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("aguante", 3, ["juramento_fuerte"], ["cerrar_filas"], "Aguante",
     "Cada golpe que te llevas te recuerda por qué estás aquí.",
     {"juramento_aguante": ("set", 0.03), "potencia_coste": (P, 1.0)}),
    ("respiro_v", 4, ["circulo_grande", "firmes"], ["limpiar"], "Respiro",
     "Un momento para recomponerse.",
     {"juramento_cura": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("limpiar", 4, ["circulo_grande", "firmes"], ["respiro_v"], "Limpiar",
     "Te sacudes lo que te habían echado encima.",
     {"juramento_limpia": ("set", 1), "potencia_coste": (P, 1.0)}),
    ("piel_de_hierro", 4, ["cerrar_filas", "aguante"], [], "Piel de hierro",
     "Lo que te ponen, se te quita antes.",
     {"juramento_piel": ("set", True), "potencia_coste": (P, 1.0)}),
    ("voto_largo", 5, ["respiro_v", "limpiar", "piel_de_hierro"], [], "Voto largo",
     "Lo que se jura, se cumple hasta el final.",
     {"efectos_turnos_extra": ("set", 2), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
]

# VOZ DE MANDO (solo escudo mediano): da a todo el grupo el buff VOZ DE MANDO (la velocidad de la Presteza y lo de sus nodos
# dentro), 66 EN, enfr 6.
ARBOLES["voz_de_mando"] = [
    ("a_por_ellos", 2, [], ["liderazgo"], "¡A por ellos!",
     "La orden y el golpe, todo en uno.",
     {"voz_ataque": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("liderazgo", 2, [], ["a_por_ellos"], "Liderazgo",
     "Cuantos más te siguen, más fuerte pegas.",
     {"voz_liderazgo": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("por_los_huecos", 3, ["a_por_ellos"], ["arriba"], "¡Por los huecos!",
     "Les señalas dónde no llega su armadura.",
     {"voz_penetra": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("arriba", 3, ["a_por_ellos"], ["por_los_huecos"], "¡Arriba!",
     "Una voz y se te pasa el mareo.",
     {"voz_limpia": ("set", True), "potencia_coste": (P, 1.0)}),
    ("bandera", 3, ["liderazgo"], ["voz_que_asusta"], "Bandera",
     "Los que están a tu lado pelean como tú.",
     {"voz_bandera": ("set", True), "potencia_coste": (P, 1.0)}),
    ("voz_que_asusta", 3, ["liderazgo"], ["bandera"], "Voz que asusta",
     "La orden la oyen también ellos.",
     {"voz_miedo": ("set", 0.3), "potencia_coste": (P, 1.0)}),
    ("al_mas_lento", 4, ["por_los_huecos", "arriba"], [], "Al más lento",
     "El que se queda atrás, el primero en moverse.",
     {"voz_al_lento": ("set", 0.25), "potencia_coste": (P, 1.0)}),
    ("orden_rapida", 4, ["bandera", "voz_que_asusta"], [], "Orden rápida",
     "Lo dices y ya estás en marcha.",
     {"orden_rapida": ("set", 0.5), "potencia_coste": (P, 1.0)}),
    ("orden_larga", 5, ["al_mas_lento", "orden_rapida"], ["mano_rapida_v"], "Orden larga",
     "Una orden que se recuerda.",
     {"efectos_turnos_extra": ("set", 1), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_v", 5, ["al_mas_lento", "orden_rapida"], ["orden_larga"], "Mano rápida",
     "La siguiente orden ya la tienes en la boca.",
     {"cooldown": ("add", -1), "potencia_coste": (P, 1.0)}),
]


# ============================================================
# LOS ESCUDOS (30/11, cerrados con el jefe; memoria arboles-escudos). Lo de bloqueo va como CAPA de su tamaño
# (guardia_capa_tamano x ShieldData.CAPA_NODO: 10/15/20 %).
# ============================================================
ENRAIZADO = 31

# GOLPE DE ESCUDO (inicial de los 3; pequeño 105 % a uno, normal cono 90 125 %, grande cono 120 145 %; aturde 18/25/35 %, te
# deja en guardia). Ramas: A ATURDIR | B GUARDIA (en el PEQUEÑO, B = el UMBO). Uno por tamaño (t = 0/1/2).
def golpe_escudo(t):
    b2 = "golpe_umbo" if t == 0 else "guardia_solida_e"
    out = [
        ("aturdir_seguro_e", 2, [], [b2], "Aturdir seguro",
         "El borde del escudo, a la sien.",
         # (fija la probabilidad final: la base de su tamaño, 18/25/35 %, +20 puntos)
         {"efectos_prob_de": ("add", {ATURDIDO_L: round([0.18, 0.25, 0.35][t] + 0.20, 2)}), "potencia": (P, 0.25),
          "potencia_coste": (P, 1.0)}),
    ]
    if t == 0:
        out.append(("golpe_umbo", 2, [], ["aturdir_seguro_e"], "Golpe del umbo",
                    "El centro de la rodela, al pecho: se le corta el paso.",
                    {"retrasa_golpe": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}))
    else:
        out.append(("guardia_solida_e", 2, [], ["aturdir_seguro_e"], "Guardia sólida",
                    "El escudo no baja después del golpe.",
                    {"guardia_capa_tamano": ("set", 1.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}))
    # Nv3 A
    out += [
        ("escudazo_fuerte_e", 3, ["aturdir_seguro_e"], ["empujon_e"], "Escudazo fuerte",
         "Todo el brazo detrás del escudo.",
         {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
        ("empujon_e", 3, ["aturdir_seguro_e"], ["escudazo_fuerte_e"], "Empujón",
         "Lo que golpea el escudo, se aparta.",
         {"tiron": ("set", -40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ]
    a3 = ["escudazo_fuerte_e", "empujon_e"]
    # Nv3 B
    if t == 0:
        out += [
            ("golpe_doble", 3, ["golpe_umbo"], ["paso_atras"], "Golpe doble",
             "La rodela pesa poco: va y vuelve antes de que se entere.",
             {"golpes_min": ("add", 1), "golpes_max": ("add", 1), "mults_golpe": ("set", [0.6, 0.6]),
              "efectos_por_golpe": ("set", True), "efectos_prob_mult": ("set", 0.5),
              "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
            ("paso_atras", 3, ["golpe_umbo"], ["golpe_doble"], "Paso atrás",
             "Golpe y fuera: que venga él.",
             {"se_aparta": ("set", 30.0), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
        ]
        b3 = ["golpe_doble", "paso_atras"]
    else:
        out += [
            ("escudazo_fuerte_b", 3, ["guardia_solida_e"], ["guardia_larga_e"], "Escudazo fuerte",
             "Todo el brazo detrás del escudo.",
             {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
            ("guardia_larga_e", 3, ["guardia_solida_e"], ["escudazo_fuerte_b"], "Guardia larga",
             "Te quedas tras el escudo un poco más.",
             {"guardia_turnos_extra": ("set", 1), "cooldown": ("add", 1), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
        ]
        b3 = ["escudazo_fuerte_b", "guardia_larga_e"]
    # Nv4 A
    out += [
        ("golpe_en_la_sien", 4, a3, ["ahora_e"], "Golpe en la sien",
         "Al que ya ve estrellas, otra.",
         {"extra_si_estado": ("set", ATURDIDO_L), "extra_si_estado_mult": ("set", 0.30), "potencia": (P, 0.375),
          "potencia_coste": (P, 1.0)}),
        ("ahora_e", 4, a3, ["golpe_en_la_sien"], "¡Ahora!",
         "Mientras no se entera, que le peguen todos.",
         {"aliados_extra_si_estado": ("set", 0.15), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ]
    a4 = ["golpe_en_la_sien", "ahora_e"]
    # Nv4 B
    if t == 0:
        out += [
            ("guardia_solida_p", 4, b3, ["escudazo_fuerte_p"], "Guardia sólida",
             "La rodela no se aparta del cuerpo.",
             {"guardia_capa_tamano": ("set", 1.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
            ("escudazo_fuerte_p", 4, b3, ["guardia_solida_p"], "Escudazo fuerte",
             "Todo el brazo detrás de la rodela.",
             {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
        ]
        b4 = ["guardia_solida_p", "escudazo_fuerte_p"]
        b4_sin_recupera = b4
    else:
        out += [
            ("guardia_recupera_e", 4, b3, ["empujon_b"], "Guardia que recupera",
             "Cada golpe que paras te da un respiro.",
             {"guardia_recupera": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
            ("empujon_b", 4, b3, ["guardia_recupera_e"], "Empujón",
             "Lo que golpea el escudo, se aparta.",
             {"tiron": ("set", -40.0), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ]
        b4 = ["guardia_recupera_e", "empujon_b"]
        b4_sin_recupera = ["empujon_b"]
    # Nv5 (junta). La Guardia que recupera del 5 no cuelga de la del 4 (no se coge dos veces).
    out += [
        ("abrir_la_guardia_e", 5, a4 + b4, ["guardia_recupera_5"], "Abrir la guardia",
         "Lo que tapaba, ya no lo tapa.",
         {"estado_golpe": ("set", VULNERABLE), "estado_golpe_prob": ("set", 0.4), "estado_golpe_turnos": ("set", 2),
          "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("guardia_recupera_5", 5, a4 + b4_sin_recupera, ["abrir_la_guardia_e"], "Guardia que recupera",
         "Cada golpe que paras te da un respiro.",
         {"guardia_recupera": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ]
    return out


ARBOLES["golpe_escudo_pequeno"] = golpe_escudo(0)
ARBOLES["golpe_escudo_normal"] = golpe_escudo(1)
ARBOLES["golpe_escudo_grande"] = golpe_escudo(2)

# EMBESTIDA (los 3 escudos): te lanzas en linea 79 px, SOLO al primero 160 % contundente, aturde 30 %, empuja 18 px y te deja
# en guardia; 54 EN, enfr 4. Ramas: A RETRASAR LA BARRA | B CONTRA LA PARED.
ARBOLES["embestida"] = [
    ("arrollar", 2, [], ["contra_la_pared"], "Arrollar",
     "Le pasas por encima: tarda en volver a ponerse.",
     {"retrasa_golpe": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("contra_la_pared", 2, [], ["arrollar"], "Contra la pared",
     "Si detrás hay piedra, la piedra también pega.",
     {"pared_aturde": ("set", 0.95), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("atropello", 3, ["arrollar"], ["sin_pie_firme"], "Atropello",
     "No te paras en el primero.",
     {"atraviesa": ("set", True), "forma_solo_primero": ("set", False), "area_secundario": ("set", 0.6),
      "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("sin_pie_firme", 3, ["arrollar"], ["atropello"], "Sin pie firme",
     "Cae mal y le cuesta levantarse.",
     {"estado_golpe": ("set", ENRAIZADO), "estado_golpe_prob": ("set", 0.35), "estado_golpe_turnos": ("set", 1),
      "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("empuje_largo", 3, ["contra_la_pared"], ["choque_en_cadena"], "Empuje largo",
     "Hasta que algo lo pare.",
     {"tiron": ("set", -50.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("choque_en_cadena", 3, ["contra_la_pared"], ["empuje_largo"], "Choque en cadena",
     "Uno contra otro, como bolos.",
     {"choque_cadena": ("set", 0.5), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("ganar_la_iniciativa", 4, ["atropello", "sin_pie_firme"], ["hombro_de_hierro_a"], "Ganar la iniciativa",
     "Mientras él se levanta, tú ya estás encima.",
     {"avanza_si_retrasa": ("set", 0.15), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("hombro_de_hierro_a", 4, ["atropello", "sin_pie_firme"], ["ganar_la_iniciativa"], "Hombro de hierro",
     "Todo el peso detrás del escudo.",
     {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
    ("aplastado", 4, ["empuje_largo", "choque_en_cadena"], ["hombro_de_hierro_b"], "Aplastado",
     "Entre el escudo y la pared no queda sitio.",
     {"aplastado": ("set", 0.30), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("hombro_de_hierro_b", 4, ["empuje_largo", "choque_en_cadena"], ["aplastado"], "Hombro de hierro",
     "Todo el peso detrás del escudo.",
     {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
    ("carrerilla", 5, ["ganar_la_iniciativa", "hombro_de_hierro_a", "aplastado", "hombro_de_hierro_b"], ["llegar_cubierto_e"],
     "Carrerilla", "Tomas impulso desde más lejos.",
     {"forma_radio": ("set", 110.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("llegar_cubierto_e", 5, ["ganar_la_iniciativa", "hombro_de_hierro_a", "aplastado", "hombro_de_hierro_b"], ["carrerilla"],
     "Llegar cubierto", "Entras con el escudo por delante y así te quedas.",
     {"guardia_capa_tamano": ("set", 1.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]


# GUARDIA DE CARNE (los 3 escudos): tu, 3 turnos, VIDA x2 y DAÑO RECIBIDO x2; 52 EN, enfr 6. Ramas: A AGUANTE | B CASTIGO.
# Lo de los nodos va DENTRO del estado (AbilityData.extras_de_estado, carne_*). No pega: sin presupuesto de daño.
ARBOLES["guardia_de_carne"] = [
    ("carne_que_cierra", 2, [], ["devolver"], "Carne que cierra",
     "Cada golpe que entra, la carne lo cierra.",
     {"carne_cierra": ("set", 0.03), "potencia_coste": (P, 1.0)}),
    ("devolver", 2, [], ["carne_que_cierra"], "Devolver",
     "Lo que te dan, lo devuelves.",
     {"carne_devuelve": ("set", 0.20), "potencia_coste": (P, 1.0)}),
    ("lo_que_queda", 3, ["carne_que_cierra"], ["carne_de_guardia"], "Lo que queda",
     "No todo lo que aguantaste se va.",
     {"carne_queda": ("set", 0.25), "potencia_coste": (P, 1.0)}),
    ("carne_de_guardia", 3, ["carne_que_cierra"], ["lo_que_queda"], "Carne de guardia",
     "Carne y escudo, todo a la vez.",
     {"carne_capa": ("set", True), "potencia_coste": (P, 1.0)}),
    ("sangre_por_sangre", 3, ["devolver"], ["furia_contenida"], "Sangre por sangre",
     "Cada golpe que te llevas, te enciende más.",
     {"carne_sangre": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("furia_contenida", 3, ["devolver"], ["sangre_por_sangre"], "Furia contenida",
     "Lo aguantas todo... y luego lo sueltas de golpe.",
     {"carne_furia": ("set", 0.08), "potencia_coste": (P, 1.0)}),
    ("plantado_en_carne_a", 4, ["lo_que_queda", "carne_de_guardia"], ["ven_a_por_mi_a"], "Plantado en carne",
     "No hay quien te mueva.",
     {"carne_plantado": ("set", True), "potencia_coste": (P, 1.0)}),
    ("ven_a_por_mi_a", 4, ["lo_que_queda", "carne_de_guardia"], ["plantado_en_carne_a"], "Ven a por mí",
     "Que vengan todos: hay carne de sobra.",
     {"carne_aggro": ("set", 2.0), "potencia_coste": (P, 1.0)}),
    ("ven_a_por_mi_b", 4, ["sangre_por_sangre", "furia_contenida"], ["plantado_en_carne_b"], "Ven a por mí",
     "Que vengan todos: hay carne de sobra.",
     {"carne_aggro": ("set", 2.0), "potencia_coste": (P, 1.0)}),
    ("plantado_en_carne_b", 4, ["sangre_por_sangre", "furia_contenida"], ["ven_a_por_mi_b"], "Plantado en carne",
     "No hay quien te mueva.",
     {"carne_plantado": ("set", True), "potencia_coste": (P, 1.0)}),
    ("aguante_largo", 5, ["plantado_en_carne_a", "ven_a_por_mi_a", "ven_a_por_mi_b", "plantado_en_carne_b"], ["carne_viva"],
     "Aguante largo", "Aguantas más de lo que nadie esperaba.",
     {"efectos_turnos_extra": ("set", 2), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
    ("carne_viva", 5, ["plantado_en_carne_a", "ven_a_por_mi_a", "ven_a_por_mi_b", "plantado_en_carne_b"], ["aguante_largo"],
     "Carne viva", "La herida se cierra sola, turno a turno.",
     {"carne_viva": ("set", 0.02), "potencia_coste": (P, 1.0)}),
]


# POSTURA DE RODELA (solo el pequeño): guardia hasta tu proxima accion, capa de esquiva 14 % y el escudo alto; todo lo que
# falla contra ti (esquives o pares) lo devuelves de un escudazo al 75 %; 42 EN, sin recarga. No pega: su "daño" es el de
# la CONTRA (contra_mult). A CONTRA FUERTE | B ESQUIVA.
# (11/12, el jefe: "en guardia ... pega parte de tu basico asi que deberia ser con el 1 % solo"; "si que suban solo el 1 % como
# las demas") LA CONTRA ES PARTE DE TU BASICO, que ya crece solo: NO sube x1,4 por nivel (llegaba a 116 veces el basico). Los
# nodos la dejan en un valor fijo, un poco mas en cada nivel del arbol; y +1 % por nivel (buff_por_nivel).
def contra_postura(nv, parte):
    return round(0.75 * (1.0 + 0.25 * (nv - 2) + 0.4 * parte), 4)

NV3_POSTURA_A = ["contra_que_aturde", "desequilibrar", "contra_con_el_arma"]
NV3_POSTURA_B = ["aliento", "bailar", "fuera_de_alcance"]
ARBOLES["postura_rodela"] = [
    ("escudazo_duro", 2, [], ["pies_de_duelista"], "Escudazo duro",
     "Lo que devuelves, lo devuelves con todo.",
     {"contra_mult": ("set", contra_postura(2, 1.0)), "potencia_coste": (P, 1.0)}),
    ("pies_de_duelista", 2, [], ["escudazo_duro"], "Pies de duelista",
     "La rodela se mueve, y tú con ella.",
     {"evasion_bonus": ("set", 0.24), "contra_mult": ("set", contra_postura(2, 0.5)), "potencia_coste": (P, 1.0)}),
    ("contra_que_aturde", 3, ["escudazo_duro"], [x for x in NV3_POSTURA_A if x != "contra_que_aturde"], "Contra que aturde",
     "El borde de la rodela, a la sien.",
     {"guardia_contra_aturde": ("set", 0.20), "contra_mult": ("set", contra_postura(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("desequilibrar", 3, ["escudazo_duro"], [x for x in NV3_POSTURA_A if x != "desequilibrar"], "Desequilibrar",
     "Cada respuesta le saca del sitio.",
     {"guardia_contra_retrasa": ("set", 0.10), "contra_mult": ("set", contra_postura(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("contra_con_el_arma", 3, ["escudazo_duro"], [x for x in NV3_POSTURA_A if x != "contra_con_el_arma"], "Contra con el arma",
     "La rodela para; la otra mano responde.",
     {"contra_con_escudo": ("set", False), "contra_mult": ("set", contra_postura(3, 0.0)), "potencia_coste": (P, 1.0)}),
    ("aliento", 3, ["pies_de_duelista"], [x for x in NV3_POSTURA_B if x != "aliento"], "Aliento",
     "Cada golpe que no llega es aire que te queda.",
     {"guardia_respiro": ("set", 0.06), "contra_mult": ("set", contra_postura(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("bailar", 3, ["pies_de_duelista"], [x for x in NV3_POSTURA_B if x != "bailar"], "Bailar",
     "Cada paso que esquivas te acerca a tu turno.",
     {"guardia_baila": ("set", 0.10), "contra_mult": ("set", contra_postura(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("fuera_de_alcance", 3, ["pies_de_duelista"], [x for x in NV3_POSTURA_B if x != "fuera_de_alcance"], "Fuera de alcance",
     "Esquivas y ya no estás donde estabas.",
     {"guardia_aparta": ("set", 20.0), "contra_mult": ("set", contra_postura(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("leer_el_golpe_a", 4, NV3_POSTURA_A, ["capa_de_rodela_a"], "Leer el golpe",
     "Ya has visto cómo pega: la próxima va al hueco.",
     {"guardia_lee": ("set", 0.20), "contra_mult": ("set", contra_postura(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("capa_de_rodela_a", 4, NV3_POSTURA_A, ["leer_el_golpe_a"], "Capa de rodela",
     "La rodela también para, aunque sea poco.",
     {"guardia_capa_tamano": ("set", 1.0), "contra_mult": ("set", contra_postura(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("leer_el_golpe_b", 4, NV3_POSTURA_B, ["capa_de_rodela_b"], "Leer el golpe",
     "Ya has visto cómo pega: la próxima va al hueco.",
     {"guardia_lee": ("set", 0.20), "contra_mult": ("set", contra_postura(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("capa_de_rodela_b", 4, NV3_POSTURA_B, ["leer_el_golpe_b"], "Capa de rodela",
     "La rodela también para, aunque sea poco.",
     {"guardia_capa_tamano": ("set", 1.0), "contra_mult": ("set", contra_postura(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("postura_larga", 5, ["leer_el_golpe_a", "capa_de_rodela_a", "leer_el_golpe_b", "capa_de_rodela_b"], ["postura_barata"],
     "Postura larga", "La guardia no baja aunque pase el turno.",
     {"postura_larga": ("set", 1), "contra_mult": ("set", contra_postura(5, 0.25)), "potencia_coste": (P, 1.0)}),
    ("postura_barata", 5, ["leer_el_golpe_a", "capa_de_rodela_a", "leer_el_golpe_b", "capa_de_rodela_b"], ["postura_larga"],
     "Postura barata", "Si nadie se atreve, no has gastado nada.",
     {"postura_barata": ("set", 0.5), "contra_mult": ("set", contra_postura(5, 0.5)), "potencia_coste": (P, 1.0)}),
]


# COBERTURA (solo el normal): AL ABRIGO (la defensa del Baluarte, +25 %, 3 t) a los tuyos de un circulo de 79 a tu
# alrededor; 62 EN, enfr 6. No pega. Ramas: A CARGAS QUE ABSORBEN | B MAS GENTE. Lo de los nodos, dentro del estado.
ARBOLES["cobertura"] = [
    ("cargas_de_cobertura", 2, [], ["circulo_grande_c"], "Cargas de cobertura",
     "No paras sus golpes, pero los partes.",
     {"abrigo_cargas": ("set", 2), "potencia_coste": (P, 1.0)}),
    ("circulo_grande_c", 2, [], ["cargas_de_cobertura"], "Círculo grande",
     "Adelantas más el escudo: caben más detrás.",
     {"forma_radio": ("set", 120.0), "potencia_coste": (P, 1.0)}),
    ("mas_cargas", 3, ["cargas_de_cobertura"], ["carga_que_anima"], "Más cargas",
     "El escudo aguanta un golpe más por cada uno.",
     {"abrigo_cargas": ("set", 3), "potencia_coste": (P, 1.0)}),
    ("carga_que_anima", 3, ["cargas_de_cobertura"], ["mas_cargas"], "Carga que anima",
     "Cada golpe que paras por ellos, les da aire.",
     {"abrigo_anima": ("set", 0.03), "potencia_coste": (P, 1.0)}),
    ("juntos_aguantamos", 3, ["circulo_grande_c"], ["baluarte_fuerte_c"], "Juntos aguantamos",
     "Cuantos más detrás del escudo, más firme.",
     {"abrigo_juntos": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("baluarte_fuerte_c", 3, ["circulo_grande_c"], ["juntos_aguantamos"], "Baluarte fuerte",
     "Plantado, y más entero que nunca.",
     {"abrigo_def": ("set", 1.35), "potencia_coste": (P, 1.0)}),
    ("ultima_carga", 4, ["mas_cargas", "carga_que_anima"], ["limpiar_a"], "Última carga",
     "Cuando el escudo ya no da más, al menos cura.",
     {"abrigo_ultima": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("limpiar_a", 4, ["mas_cargas", "carga_que_anima"], ["ultima_carga"], "Limpiar",
     "Detrás del escudo, te sacudes lo que te echaron encima.",
     {"abrigo_limpia": ("set", 1), "potencia_coste": (P, 1.0)}),
    ("limpiar_b", 4, ["juntos_aguantamos", "baluarte_fuerte_c"], ["detras_de_mi_b"], "Limpiar",
     "Detrás del escudo, te sacudes lo que te echaron encima.",
     {"abrigo_limpia": ("set", 1), "potencia_coste": (P, 1.0)}),
    ("detras_de_mi_b", 4, ["juntos_aguantamos", "baluarte_fuerte_c"], ["limpiar_b"], "Detrás de mí",
     "Tú delante; ellos, detrás.",
     {"abrigo_detras": ("set", 1.5), "potencia_coste": (P, 1.0)}),
    # (la del 5 no cuelga de la del 4: no se coge dos veces)
    ("detras_de_mi_5", 5, ["ultima_carga", "limpiar_a", "limpiar_b"], ["filas_cerradas"], "Detrás de mí",
     "Tú delante; ellos, detrás.",
     {"abrigo_detras": ("set", 1.5), "potencia_coste": (P, 1.0)}),
    ("filas_cerradas", 5, ["ultima_carga", "limpiar_a", "limpiar_b", "detras_de_mi_b"], ["detras_de_mi_5"], "Filas cerradas",
     "Cuando bajas el escudo, ellos ya tienen el suyo arriba.",
     {"abrigo_filas": ("set", True), "potencia_coste": (P, 1.0)}),
]


# ESCOLTA (solo el normal): te pegas a un aliado (150 px) y entras detras de cada ataque suyo al 75 %, 5 veces; 58 EN,
# enfr 6. Su "daño" es el de las entradas (esc_pct): parte de tu basico, +1 % por nivel (11/12).
# Ramas: A REPARTIR EL DAÑO | B MAS GOLPES. Lo de los nodos, dentro del estado ESCOLTA.
def entrada(nv, parte):   # (11/12) parte de tu basico, como la contra de la Postura: sin x1,4 por nivel
    return round(0.75 * (1.0 + 0.25 * (nv - 2) + 0.4 * parte), 4)


ARBOLES["escolta"] = [
    ("recibir_por_el", 2, [], ["entrada_fuerte"], "Recibir por él",
     "Lo que le iba a él, una parte te la llevas tú.",
     {"esc_recibe": ("set", 0.30), "esc_pct": ("set", entrada(2, 0.5)), "potencia_coste": (P, 1.0)}),
    ("entrada_fuerte", 2, [], ["recibir_por_el"], "Entrada fuerte",
     "Detrás de él, y con todo.",
     {"esc_pct": ("set", entrada(2, 1.0)), "potencia_coste": (P, 1.0)}),
    ("guardia_compartida", 3, ["recibir_por_el"], ["lo_que_encajo"], "Guardia compartida",
     "Tu escudo le tapa a él también, aunque sea a medias.",
     {"esc_guardia": ("set", True), "esc_pct": ("set", entrada(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("lo_que_encajo", 3, ["recibir_por_el"], ["guardia_compartida"], "Lo que encajo, me anima",
     "Cada golpe que te llevas por él te da aire.",
     {"esc_anima": ("set", 0.02), "esc_pct": ("set", entrada(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("mas_entradas", 3, ["entrada_fuerte"], ["rematar_juntos"], "Más entradas",
     "Más huecos que aprovechar.",
     {"esc_usos": ("set", 7), "esc_pct": ("set", entrada(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("rematar_juntos", 3, ["entrada_fuerte"], ["mas_entradas"], "Rematar juntos",
     "Si él lo deja tocado, tú lo rematas.",
     {"esc_remate": ("set", 0.30), "esc_pct": ("set", entrada(3, 0.5)), "potencia_coste": (P, 1.0)}),
    ("cuerpo_a_tierra", 4, ["guardia_compartida", "lo_que_encajo"], ["los_dos_a_una_a"], "Cuerpo a tierra",
     "Cuando él ya no aguanta, te tiras delante.",
     {"esc_tierra": ("set", True), "esc_pct": ("set", entrada(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("los_dos_a_una_a", 4, ["guardia_compartida", "lo_que_encajo"], ["cuerpo_a_tierra"], "Los dos a una",
     "Al que tocáis, lo tocáis los dos.",
     {"esc_dos": ("set", 0.10), "esc_pct": ("set", entrada(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("doble_entrada", 4, ["mas_entradas", "rematar_juntos"], ["los_dos_a_una_b"], "Doble entrada",
     "Detrás de lo fuerte, dos veces.",
     {"esc_doble": ("set", True), "esc_pct": ("set", entrada(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("los_dos_a_una_b", 4, ["mas_entradas", "rematar_juntos"], ["doble_entrada"], "Los dos a una",
     "Al que tocáis, lo tocáis los dos.",
     {"esc_dos": ("set", 0.10), "esc_pct": ("set", entrada(4, 0.5)), "potencia_coste": (P, 1.0)}),
    ("escolta_larga", 5, ["cuerpo_a_tierra", "los_dos_a_una_a", "doble_entrada", "los_dos_a_una_b"], ["juramento_de_escolta"],
     "Escolta larga", "Le sigues aunque se aleje.",
     {"forma_rango": ("set", 220.0), "esc_pct": ("set", entrada(5, 0.5)), "potencia_coste": (P, 1.0)}),
    ("juramento_de_escolta", 5, ["cuerpo_a_tierra", "los_dos_a_una_a", "doble_entrada", "los_dos_a_una_b"], ["escolta_larga"],
     "Juramento de escolta", "Juraste que no le pasaría nada.",
     {"esc_jura": ("set", True), "esc_pct": ("set", entrada(5, 0.5)), "potencia_coste": (P, 1.0)}),
]


# MURO (solo el grande): te plantas delante de un aliado (150 px) 3 turnos; lo que iba para el viene para ti, en guardia; si
# te aturden no vale; 66 EN, enfr 7. No pega. Ramas: A CORAZA POR CARGAS | B MURO DOBLE.
ARBOLES["muro_guardian"] = [
    ("coraza_de_muro", 2, [], ["dos_protegidos"], "Coraza de muro",
     "Placa sobre placa, delante de los tuyos.",
     {"muro_coraza_cargas": ("set", 3), "muro_coraza_v": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("dos_protegidos", 2, [], ["coraza_de_muro"], "Dos protegidos",
     "Detrás de un escudo grande caben dos.",
     {"muro_dos": ("set", True), "potencia_coste": (P, 1.0)}),
    ("coraza_gruesa", 3, ["coraza_de_muro"], ["rehacer_la_coraza"], "Coraza gruesa",
     "Placas más gordas.",
     {"muro_coraza_v": ("set", 0.15), "potencia_coste": (P, 1.0)}),
    ("rehacer_la_coraza", 3, ["coraza_de_muro"], ["coraza_gruesa"], "Rehacer la coraza",
     "Entre golpe y golpe, recolocas las placas.",
     {"muro_rehace": ("set", True), "potencia_coste": (P, 1.0)}),
    ("relevo", 3, ["dos_protegidos"], ["escudo_alto_b"], "Relevo",
     "Cuando bajas el escudo, ellos ya están listos.",
     {"muro_relevo": ("set", True), "potencia_coste": (P, 1.0)}),
    ("escudo_alto_b", 3, ["dos_protegidos"], ["relevo"], "Escudo alto",
     "Mientras cubres, el escudo no baja.",
     {"guardia_capa_tamano": ("set", 1.0), "potencia_coste": (P, 1.0)}),
    ("coraza_con_pinchos", 4, ["coraza_gruesa", "rehacer_la_coraza"], ["inamovible_a"], "Coraza con pinchos",
     "Quien arranca una placa, se pincha.",
     {"muro_pinchos": ("set", 0.15), "potencia_coste": (P, 1.0)}),
    ("inamovible_a", 4, ["coraza_gruesa", "rehacer_la_coraza"], ["coraza_con_pinchos"], "Inamovible",
     "No hay quien mueva un muro.",
     {"muro_inamovible": ("set", True), "potencia_coste": (P, 1.0)}),
    ("inamovible_b", 4, ["relevo", "escudo_alto_b"], ["escudo_alto_4"], "Inamovible",
     "No hay quien mueva un muro.",
     {"muro_inamovible": ("set", True), "potencia_coste": (P, 1.0)}),
    # (no cuelga del Escudo alto del 3: no se coge dos veces)
    ("escudo_alto_4", 4, ["relevo"], ["inamovible_b"], "Escudo alto",
     "Mientras cubres, el escudo no baja.",
     {"guardia_capa_tamano": ("set", 1.0), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_m", 5, ["coraza_con_pinchos", "inamovible_a", "inamovible_b", "escudo_alto_4"], ["el_muro_no_cae"],
     "Mano rápida", "Antes de que te des cuenta, ya estás delante otra vez.",
     {"cooldown": ("add", -1), "potencia_coste": (P, 1.0)}),
    ("el_muro_no_cae", 5, ["coraza_con_pinchos", "inamovible_a", "inamovible_b", "escudo_alto_4"], ["mano_rapida_m"],
     "El muro no cae", "Mientras haya alguien detrás, no te vas a caer.",
     {"muro_no_cae": ("set", True), "potencia_coste": (P, 1.0)}),
]


# PROVOCACION (solo el grande): circulo de 150 a tu alrededor, los de dentro van a por ti 3 turnos (si te alcanzan) y quedas
# en guardia; 40 EN, enfr 3. No pega. Ramas: A CASTIGO | B DUELO (a uno solo, con el estado RETADO).
ARBOLES["provocacion"] = [
    ("castigo_p", 2, [], ["duelo"], "Castigo",
     "Quien te busca, te encuentra.",
     {"prov_castigo": ("set", 0.30), "potencia_coste": (P, 1.0)}),
    ("duelo", 2, [], ["castigo_p"], "Duelo",
     "Uno. Tú y yo.",
     {"duelo": ("set", True), "provoca_turnos": ("set", 2), "potencia_coste": (P, 1.0)}),
    ("ira_en_el_escudo_a", 3, ["castigo_p"], ["rugido_grande"], "Ira en el escudo",
     "Cada golpe que paras, te enciende.",
     {"prov_ira": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("rugido_grande", 3, ["castigo_p"], ["ira_en_el_escudo_a"], "Rugido grande",
     "Te oyen desde más lejos.",
     {"forma_radio": ("set", 220.0), "potencia_coste": (P, 1.0)}),
    ("entre_tu_y_yo", 3, ["duelo"], ["mirada_de_reto"], "Entre tú y yo",
     "Al que retas, le das más fuerte.",
     {"duelo_entre": ("set", 0.20), "potencia_coste": (P, 1.0)}),
    ("mirada_de_reto", 3, ["duelo"], ["entre_tu_y_yo"], "Mirada de reto",
     "Te mira y ya no pega igual.",
     {"duelo_mirada": ("set", 0.15), "potencia_coste": (P, 1.0)}),
    ("espinas", 4, ["ira_en_el_escudo_a", "rugido_grande"], ["que_vengan_todos"], "Espinas",
     "Pegarte cuesta caro.",
     {"prov_espinas": ("set", 0.20), "potencia_coste": (P, 1.0)}),
    ("que_vengan_todos", 4, ["ira_en_el_escudo_a", "rugido_grande"], ["espinas"], "Que vengan todos",
     "Y vienen.",
     {"prov_peso": ("set", 6.0), "potencia_coste": (P, 1.0)}),
    ("duelo_largo", 4, ["entre_tu_y_yo", "mirada_de_reto"], ["ira_en_el_escudo_b"], "Duelo largo",
     "El duelo no acaba hasta que acaba.",
     {"provoca_turnos": ("set", 3), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
    ("ira_en_el_escudo_b", 4, ["entre_tu_y_yo", "mirada_de_reto"], ["duelo_largo"], "Ira en el escudo",
     "Cada golpe que paras, te enciende.",
     {"prov_ira": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("guardia_de_reto", 5, ["espinas", "que_vengan_todos", "duelo_largo", "ira_en_el_escudo_b"], ["sin_escapatoria"],
     "Guardia de reto", "Les llamas y les esperas tras el escudo.",
     {"guardia_capa_tamano": ("set", 1.0), "potencia_coste": (P, 1.0)}),
    ("sin_escapatoria", 5, ["espinas", "que_vengan_todos", "duelo_largo", "ira_en_el_escudo_b"], ["guardia_de_reto"],
     "Sin escapatoria", "Quien viene a por ti, se queda atrás.",
     {"prov_escapa": ("set", 0.10), "potencia_coste": (P, 1.0)}),
]


# ============================================================
#  LA MAZA PEQUEÑA (01/12, cerrados con el jefe; memoria arboles-maza). Numeros: los de las ideas; 'potencia' = la parte del
#  +40 % de daño de su nivel que se lleva el nodo. Recarga corta x0,25 y -1 de espera; Mazazo barato x0,5 y energia al 0,125
#  del +40 % (1,05 / 1,4 = un 25 % menos que el nominal).
# ============================================================
M_LENTO, M_VULNERABLE, M_ATURDIDO, M_MARCA, M_SILENCIO = 3, 5, 7, 15, 18


def _recarga(sufijo, nv, padres, excl):
    return ("recarga_corta" + sufijo, nv, padres, excl, "Recarga corta", "La maza vuelve antes al hombro.",
            {"cooldown": ("add", -1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)})


def _barato(sufijo, nv, padres, excl):
    return ("mazazo_barato" + sufijo, nv, padres, excl, "Mazazo barato", "Menos vuelo, el mismo hierro.",
            {"potencia": (P, 0.625), "potencia_coste": (P, 0.125)})


# GOLPE DEMOLEDOR: circulo pequeño (35), el del centro entero y 2 de alrededor al 50 %, aturde 15 % por golpe SOLO al del
# centro (base, el jefe); x1,4, 42 EN, enfr 4. Ramas: A MAREO | B AREA.
_A3 = ["conmocion", "retumbar"]
_B3 = ["golpe_que_retumba", "temblor"]
_N4 = ["contra_el_aturdido_a", "romper_la_coraza_a", "romper_la_coraza_b", "contra_el_aturdido_b"]
ARBOLES["golpe_demoledor"] = [
    ("mareo_por_cargas", 2, [], ["onda_ancha"], "Mareo por cargas",
     "Lo que no tumba hoy, lo tumba al siguiente.",
     {"mareo_por_golpe": ("set", 1), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("onda_ancha", 2, [], ["mareo_por_cargas"], "Onda ancha",
     "El suelo también se lleva su parte.",
     {"forma_radio": ("set", 55.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("conmocion", 3, ["mareo_por_cargas"], ["retumbar"], "Conmoción",
     "Se despierta, pero el mundo sigue dando vueltas.",
     {"conmocion": ("set", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("retumbar", 3, ["mareo_por_cargas"], ["conmocion"], "Retumbar",
     "Cuando uno cae, los de al lado lo notan.",
     {"retumbar": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("golpe_que_retumba", 3, ["onda_ancha"], ["temblor"], "Golpe que retumba",
     "La onda no se queda en el centro.",
     {"area_secundario": ("set", 0.75), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("temblor", 3, ["onda_ancha"], ["golpe_que_retumba"], "Temblor",
     "A los de alrededor les fallan las piernas.",
     {"lento_secundarios": ("set", 0.35), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("contra_el_aturdido_a", 4, _A3, ["romper_la_coraza_a"], "Contra el aturdido",
     "Al que ya está grogui, se le remata.",
     {"extra_si_control": ("set", 0.30), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("romper_la_coraza_a", 4, _A3, ["contra_el_aturdido_a"], "Romper la coraza",
     "La maza abre lo que la espada no puede.",
     {"rompe_def": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("romper_la_coraza_b", 4, _B3, ["contra_el_aturdido_b"], "Romper la coraza",
     "La maza abre lo que la espada no puede.",
     {"rompe_def": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("contra_el_aturdido_b", 4, _B3, ["romper_la_coraza_b"], "Contra el aturdido",
     "Al que ya está grogui, se le remata.",
     {"extra_si_control": ("set", 0.30), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("eco_del_mareo", 5, _N4, ["mazazo_de_gracia"], "Eco del mareo",
     "El golpe resuena en todas las cabezas de alrededor.",
     {"mareo_secundarios": ("set", 1), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("mazazo_de_gracia", 5, _N4, ["eco_del_mareo"], "Mazazo de gracia",
     "El que cae, cae con todo el peso de la maza.",
     {"gracia": ("set", 0.50), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
]

# ROMPEPIERNAS: cono (64 px, 100°) entero a todos x1,8, Lento 35 %; 44 EN, enfr 4. Ramas: A EL LENTO QUE PESA | B BARRIDO
# QUE MAREA. Nv5, lo suyo: Derribado y Pierna rota.
_A3 = ["rodilla_rota", "paso_torpe"]
_B3 = ["pierna_floja", "mantenerlos_lejos"]
_N4 = ["recarga_corta_a", "mazazo_barato_a", "mazazo_barato_b", "recarga_corta_b"]
ARBOLES["rompepiernas"] = [
    ("pierna_segura", 2, [], ["barrido_ancho"], "Pierna segura",
     "Donde pone el ojo, pone la maza.",
     {"efectos_prob_de": ("add", {M_LENTO: 0.55}), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("barrido_ancho", 2, [], ["pierna_segura"], "Barrido ancho",
     "Un barrido bajo que no deja a nadie de pie.",
     {"forma_apertura": ("set", 140.0), "forma_radio": ("set", 80.0), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("rodilla_rota", 3, ["pierna_segura"], ["paso_torpe"], "Rodilla rota",
     "La que ya cojeaba, ahora no aguanta.",
     {"enraiza_si_ya_lento": ("set", 1.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("paso_torpe", 3, ["pierna_segura"], ["rodilla_rota"], "Paso torpe",
     "Con la pierna así, todo le cuesta el doble.",
     {"retrasa_si_lento": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("pierna_floja", 3, ["barrido_ancho"], ["mantenerlos_lejos"], "Pierna floja",
     "Si las piernas fallan, la cabeza las sigue.",
     {"mareo_si_lento": ("set", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("mantenerlos_lejos", 3, ["barrido_ancho"], ["pierna_floja"], "Mantenerlos lejos",
     "El barrido también aparta.",
     {"tiron": ("set", -15.0), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
    _recarga("_a", 4, _A3, ["mazazo_barato_a"]),
    _barato("_a", 4, _A3, ["recarga_corta_a"]),
    _barato("_b", 4, _B3, ["recarga_corta_b"]),
    _recarga("_b", 4, _B3, ["mazazo_barato_b"]),
    ("derribado", 5, _N4, ["pierna_rota"], "Derribado",
     "Al que ya iba cojo, al suelo.",
     {"derriba_si_ya_lento": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("pierna_rota", 5, _N4, ["derribado"], "Pierna rota",
     "Lo que rompes, roto se queda.",
     {"cojera": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
]

# APLASTAMIENTO (maza + escudo): mazazo y escudazo (con tu defensa) x1,33, al final aturde 35 % y Vulnerable 40 %, te deja
# cubierto 1 turno; 62 EN, enfr 5. Ramas: A EL CERROJO | B EL TANQUE CUBIERTO. ESCUDO PESADO: todo el daño del nivel al
# escudazo (sin potencia: el escudazo x1,8 = el +40 % de los dos golpes, entero en el).
_A3 = ["al_suelo_con_el", "lo_que_rompe_lo_cobra"]
_B3 = ["detras_de_la_maza", "rebotar_el_golpe"]
_N4 = ["tres_tiempos_a", "mazazo_barato_a", "mazazo_barato_b", "tres_tiempos_b"]
_TRES = {"golpes_min": ("set", 3), "golpes_max": ("set", 3), "escudo_solo_golpe": ("set", 1),
         "mults_golpe": ("set", [1.0, 1.0, 0.6]), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}
ARBOLES["aplastamiento"] = [
    ("escudazo_que_marea", 2, [], ["escudo_pesado"], "Escudazo que marea",
     "El escudo no corta: atonta.",
     {"mareo_escudazo": ("set", 2), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("escudo_pesado", 2, [], ["escudazo_que_marea"], "Escudo pesado",
     "Todo el peso detrás del escudo.",
     {"escudazo_mult": ("set", 1.8), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    ("al_suelo_con_el", 3, ["escudazo_que_marea"], ["lo_que_rompe_lo_cobra"], "Al suelo con él",
     "Al que ya no se tiene en pie, el escudo lo tumba.",
     {"derriba_escudazo": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("lo_que_rompe_lo_cobra", 3, ["escudazo_que_marea"], ["al_suelo_con_el"], "Lo que rompe, lo cobra",
     "Por la grieta que abrió, entra la maza.",
     {"extra_si_estado": ("set", M_VULNERABLE), "extra_si_estado_mult": ("set", 0.25), "potencia": (P, 0.5),
      "potencia_coste": (P, 1.0)}),
    ("detras_de_la_maza", 3, ["escudo_pesado"], ["rebotar_el_golpe"], "Detrás de la maza",
     "Mientras aguantas, los de tu lado también.",
     {"capa_pegados": ("set", 0.15), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("rebotar_el_golpe", 3, ["escudo_pesado"], ["detras_de_la_maza"], "Rebotar el golpe",
     "Lo que choca contra el escudo, vuelve.",
     {"rebota_cubierto": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("tres_tiempos_a", 4, _A3, ["mazazo_barato_a"], "Tres tiempos",
     "Maza, escudo y otra vez maza.", dict(_TRES)),
    _barato("_a", 4, _A3, ["tres_tiempos_a"]),
    _barato("_b", 4, _B3, ["tres_tiempos_b"]),
    ("tres_tiempos_b", 4, _B3, ["mazazo_barato_b"], "Tres tiempos",
     "Maza, escudo y otra vez maza.", dict(_TRES)),
    ("rematar_en_el_suelo", 5, _N4, ["muro_tras_la_maza"], "Rematar en el suelo",
     "En el suelo no hay guardia que valga.",
     {"extra_si_derribado": ("set", 0.30), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("muro_tras_la_maza", 5, _N4, ["rematar_en_el_suelo"], "Muro tras la maza",
     "Detrás de ti cabe todo el grupo.",
     {"capa_pegados": ("set", 0.25), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]

# CULATAZO: con el mango, solo al primero, x1,0 contundente, aturde 25 %; 44 EN, enfr 4. Ramas: A EL GOLPE QUE CALLA | B
# ABRIR HUECO AL GRUPO. Callar seguro cuelga solo de Callar y Señal larga solo de Señalar (son de su estado).
ARBOLES["culatazo"] = [
    ("golpe_rapido", 2, [], ["mango_que_marea"], "Golpe rápido",
     "Corto y seco: el brazo ni se cansa.",
     {"avanza_tras_usar": ("set", 0.25), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("mango_que_marea", 2, [], ["golpe_rapido"], "Mango que marea",
     "Donde se piensa, deja eco.",
     {"mareo_por_golpe": ("set", 1), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("callar", 3, ["golpe_rapido"], ["mango_y_cabeza"], "Callar",
     "Con la mandíbula así, no hay conjuro que salga.",
     {"estado_golpe": ("set", M_SILENCIO), "estado_golpe_prob": ("set", 0.35), "estado_golpe_turnos": ("set", 1),
      "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("mango_y_cabeza", 3, ["golpe_rapido"], ["callar"], "Mango y cabeza",
     "Primero el mango; luego, lo que va al final del mango.",
     {"golpes_min": ("set", 2), "golpes_max": ("set", 2), "golpes_dual_min": ("set", 4), "golpes_dual_max": ("set", 4),
      "mults_golpe": ("set", [1.0, 0.6, 1.0, 0.6]), "potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
    ("senalar", 3, ["mango_que_marea"], ["ahora_culatazo"], "Señalar",
     "Le dejas una marca que todos ven.",
     {"estado_golpe": ("set", M_MARCA), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 2),
      "estado_golpe_mult": ("set", 1.15), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("ahora_culatazo", 3, ["mango_que_marea"], ["senalar"], "¡Ahora!",
     "Lo paras tú; lo aprovechan ellos.",
     {"barra_al_rezagado": ("set", 0.15), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("abrirle_la_guardia_a", 4, ["callar", "mango_y_cabeza"], ["callar_seguro"], "Abrirle la guardia",
     "Le apartas el arma: el siguiente golpe entra limpio.",
     {"abre_guardia": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("callar_seguro", 4, ["callar"], ["abrirle_la_guardia_a"], "Callar seguro",
     "Esta vez no falla.",
     {"estado_golpe_prob": ("set", 0.60), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("abrirle_la_guardia_b", 4, ["senalar", "ahora_culatazo"], ["senal_larga"], "Abrirle la guardia",
     "Le apartas el arma: el siguiente golpe entra limpio.",
     {"abre_guardia": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("senal_larga", 4, ["senalar"], ["abrirle_la_guardia_b"], "Señal larga",
     "La marca tarda en borrarse.",
     {"estado_golpe_turnos": ("set", 3), "cooldown": ("add", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("mango_y_a_otro", 5, ["abrirle_la_guardia_a", "callar_seguro", "abrirle_la_guardia_b", "senal_larga"], ["todos_a_una"],
     "Mango y a otro", "Uno al suelo; el mango ya busca al siguiente.",
     {"recarga_si_aturde": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("todos_a_una", 5, ["abrirle_la_guardia_a", "callar_seguro", "abrirle_la_guardia_b", "senal_larga"], ["mango_y_a_otro"],
     "Todos a una", "Lo señalado se hiere mejor.",
     {"marca_crit": ("set", 0.10), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
]

# GRITO DE ALIENTO (apoyo): Fortaleza +15 % de ataque 3 t al grupo en 150 px; 66 EN, enfr 6. No pega: sin presupuesto de
# daño. Ramas: A EMPUJAR A PEGAR | B SEGUIR EN PIE. Lo de la Fortaleza va dentro del estado (extras_de_estado).
_N4 = ["lo_que_golpea_anima_a", "aqui_estoy_yo_a", "aqui_estoy_yo_b", "lo_que_golpea_anima_b"]
ARBOLES["grito_de_aliento"] = [
    ("grito_fuerte", 2, [], ["sigo_de_pie"], "Grito fuerte", "Que se oiga hasta al fondo.",
     {"efectos_mult_de": ("add", {6: 1.25}), "potencia_coste": (P, 1.0)}),
    ("sigo_de_pie", 2, [], ["grito_fuerte"], "Sigo de pie", "Si él aguanta, tú también.",
     {"grito_cura": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("a_por_ellos", 3, ["grito_fuerte"], ["rugido"], "¡A por ellos!", "Nadie se queda esperando.",
     {"grito_barra": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("rugido", 3, ["grito_fuerte"], ["a_por_ellos"], "Rugido", "El grito también asusta al otro lado.",
     {"grito_rugido": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("sin_miedo", 3, ["sigo_de_pie"], ["aliento_de_verdad"], "Sin miedo", "Con él delante, el miedo no entra.",
     {"grito_sin_miedo": ("set", True), "potencia_coste": (P, 1.0)}),
    ("aliento_de_verdad", 3, ["sigo_de_pie"], ["sin_miedo"], "Aliento de verdad", "Un respiro hondo para todos.",
     {"grito_energia": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("lo_que_golpea_anima_a", 4, ["a_por_ellos", "rugido"], ["aqui_estoy_yo_a"], "Lo que golpea, anima",
     "Cada uno que tumbas, más ganas.", {"grito_anima": ("set", True), "potencia_coste": (P, 1.0)}),
    ("aqui_estoy_yo_a", 4, ["a_por_ellos", "rugido"], ["lo_que_golpea_anima_a"], "Aquí estoy yo",
     "El grito también va para ellos: venid a por mí.", {"grito_aggro": ("set", 2.0), "potencia_coste": (P, 1.0)}),
    ("aqui_estoy_yo_b", 4, ["sin_miedo", "aliento_de_verdad"], ["lo_que_golpea_anima_b"], "Aquí estoy yo",
     "El grito también va para ellos: venid a por mí.", {"grito_aggro": ("set", 2.0), "potencia_coste": (P, 1.0)}),
    ("lo_que_golpea_anima_b", 4, ["sin_miedo", "aliento_de_verdad"], ["aqui_estoy_yo_b"], "Lo que golpea, anima",
     "Cada uno que tumbas, más ganas.", {"grito_anima": ("set", True), "potencia_coste": (P, 1.0)}),
    ("grito_de_guerra", 5, _N4, ["no_estais_solos"], "Grito de guerra", "Con el grito en los oídos, se pega más fuerte.",
     {"grito_guerra": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("no_estais_solos", 5, _N4, ["grito_de_guerra"], "No estáis solos", "Al que peor va, más le llega.",
     {"grito_no_solos": ("set", True), "potencia_coste": (P, 1.0)}),
]

# MURO DE ALIADOS (apoyo): Baluarte +25 % de defensa 3 t al grupo en 120 px y los junta 25 px; 66 EN, enfr 6. No pega.
# Ramas: A EL CASTIGO | B EL MURO MAS DURO. Todo va dentro del Baluarte (extras_de_estado).
ARBOLES["muro_de_aliados"] = [
    ("castigo_muro", 2, [], ["muro_alto"], "Castigo", "Quien toca a uno de los tuyos, te toca a ti.",
     {"muro_castigo": ("set", 0.40), "potencia_coste": (P, 1.0)}),
    ("muro_alto", 2, [], ["castigo_muro"], "Muro alto", "Un palmo más de hierro.",
     {"efectos_mult_de": ("add", {14: 1.35}), "potencia_coste": (P, 1.0)}),
    ("castigo_fuerte", 3, ["castigo_muro"], ["castigo_que_marea"], "Castigo fuerte", "Y te toca fuerte.",
     {"muro_castigo": ("set", 0.60), "potencia_coste": (P, 1.0)}),
    ("castigo_que_marea", 3, ["castigo_muro"], ["castigo_fuerte"], "Castigo que marea", "El castigo deja eco.",
     {"muro_castigo_mareo": ("set", 1), "potencia_coste": (P, 1.0)}),
    ("capa_del_muro", 3, ["muro_alto"], ["el_muro_no_cede"], "Capa del muro", "Hombro con hombro, el golpe resbala.",
     {"muro_capa": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("el_muro_no_cede", 3, ["muro_alto"], ["capa_del_muro"], "El muro no cede", "Nadie da un paso atrás.",
     {"muro_no_cede": ("set", True), "potencia_coste": (P, 1.0)}),
    ("ojo_por_ojo", 4, ["castigo_fuerte", "castigo_que_marea"], ["nadie_solo_a"], "Ojo por ojo",
     "Además del golpe, le quitas el tiempo.", {"muro_ojo": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("nadie_solo_a", 4, ["castigo_fuerte", "castigo_que_marea"], ["ojo_por_ojo"], "Nadie se queda solo",
     "Hasta el último de la fila.",
     {"forma_radio": ("set", 170.0), "junta_aliados": ("set", 40.0), "potencia_coste": (P, 1.0)}),
    ("cerrar_la_brecha", 4, ["capa_del_muro", "el_muro_no_cede"], ["nadie_solo_b"], "Cerrar la brecha",
     "Si uno flaquea, el muro lo sostiene.", {"muro_brecha": ("set", 0.10), "potencia_coste": (P, 1.0)}),
    ("nadie_solo_b", 4, ["capa_del_muro", "el_muro_no_cede"], ["cerrar_la_brecha"], "Nadie se queda solo",
     "Hasta el último de la fila.",
     {"forma_radio": ("set", 170.0), "junta_aliados": ("set", 40.0), "potencia_coste": (P, 1.0)}),
    ("castigo_para_todos", 5, ["ojo_por_ojo", "nadie_solo_a", "cerrar_la_brecha", "nadie_solo_b"], ["muro_de_hierro"],
     "Castigo para todos", "Tú también eres parte del muro.",
     {"muro_castigo": ("max", 0.40), "muro_castigo_todos": ("set", True), "potencia_coste": (P, 1.0)}),
    ("muro_de_hierro", 5, ["ojo_por_ojo", "nadie_solo_a", "cerrar_la_brecha", "nadie_solo_b"], ["castigo_para_todos"],
     "Muro de hierro", "Ni el veneno pasa.", {"muro_hierro": ("set", 0.20), "potencia_coste": (P, 1.0)}),
]



# ============================================================
#  LAS TRES ARMAS GRANDES (02/12, cerradas con el jefe: ideas, arboles y numeros; memorias arboles-martillo, arboles-hacha,
#  arboles-mandoble). 'parte' = lo que se lleva el nodo del +40 % de daño de su nivel (presupuesto variado). Lo barato, la
#  energia a 0,125 del +40 % (un 25 % menos que el nominal); Precio de sangre a -0,05 (un 30 % menos).
#  Lo que hacen los campos nuevos: scripts/ui/combat_armas_grandes.gd.
# ============================================================
G_SANGRADO, G_LENTO, G_DEBIL, G_VULNERABLE, G_FORTALEZA, G_CORROSION, G_MIEDO = 1, 3, 4, 5, 6, 17, 19


def N(nid, nombre, sabor, cambios, parte, coste=1.0, padres=None):
    """Un nodo de los arboles de las armas grandes, sin nivel ni padres (los pone _arbol5). 'parte' None = no pega."""
    c = dict(cambios)
    if parte is not None:
        c["potencia"] = (P, parte)
    c["potencia_coste"] = (P, coste)
    return {"id": nid, "nombre": nombre, "sabor": sabor, "cambios": c, "padres": padres}


def _arbol5(nv2, nv3a, nv3b, nv4a, nv4b, nv5):
    """Nv2: A | B. Nv3: dos de cada rama (cuelgan de su Nv2). Nv4: los de cada rama (cuelgan de los Nv3 de su rama, o de los
    que digan: 'la otra del Nv3'). Nv5: dos que cuelgan de todos los Nv4, o {"a": [..], "b": [..]} uno por rama."""
    out = []

    def poner(nodos, nivel, padres):
        ids = [n["id"] for n in nodos]
        for n in nodos:
            out.append((n["id"], nivel, n["padres"] if n["padres"] is not None else padres,
                        [x for x in ids if x != n["id"]], n["nombre"], n["sabor"], n["cambios"]))
        return ids
    a2, b2 = nv2
    poner([a2, b2], 2, [])
    ia3 = poner(nv3a, 3, [a2["id"]])
    ib3 = poner(nv3b, 3, [b2["id"]])
    ia4 = poner(nv4a, 4, ia3)
    ib4 = poner(nv4b, 4, ib3)
    if isinstance(nv5, dict):
        poner(nv5["a"], 5, ia4)
        poner(nv5["b"], 5, ib4)
    else:
        poner(nv5, 5, ia4 + ib4)
    return out


def _otra(nodo_a, nodo_b, suf):
    """'LA OTRA DEL NV3': en el Nv4, el que no cogiste en el Nv3 (el de nodo_a cuelga de nodo_b, y al reves)."""
    x = dict(nodo_a, id=nodo_a["id"].rsplit("_", 1)[0] + "_" + suf + "4", padres=[nodo_b["id"]])
    y = dict(nodo_b, id=nodo_b["id"].rsplit("_", 1)[0] + "_" + suf + "4", padres=[nodo_a["id"]])
    return [x, y]


def _recarga_g(suf, sabor="El brazo vuelve antes."):
    return N("recarga_corta_" + suf, "Recarga corta", sabor, {"cooldown": ("add", -1)}, 0.25)


def _barato_g(suf, nombre="Golpe barato", parte=0.625, sabor="Menos vuelo, el mismo peso."):
    return N(nombre.lower().replace(" ", "_") + "_" + suf, nombre, sabor, {}, parte, 0.125)


# ------------------------------------------------------------------ EL MARTILLO: romper y aplastar en area
# GOLPE SISMICO: circulo 65, nucleo 17 entero y alrededor 50 % con caida; aturde 15 %; 60 EN, enfr 4.
def _mareo_onda(s):
    return N("mareo_en_la_onda_" + s, "Mareo en la onda", "Nadie se queda con la cabeza en su sitio.",
             {"mareo_por_golpe": ("set", 1), "mareo_secundarios": ("set", 1)}, 0.5)


def _sin_perder(s):
    return N("sin_perder_fuerza_" + s, "Sin perder fuerza", "La onda llega casi entera hasta el borde.",
             {"area_secundario": ("set", 0.75)}, 0.375)

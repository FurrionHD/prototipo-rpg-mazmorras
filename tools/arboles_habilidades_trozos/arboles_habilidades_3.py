# TROZO 3 de arboles_habilidades.py (03/12): lo ejecuta arboles_habilidades.py en SU espacio de nombres (no se importa solo).
ARBOLES["golpe_sismico"] = _arbol5(
    [N("onda_ancha", "Onda ancha", "El suelo se rompe más lejos.", {"forma_radio": ("set", 85.0)}, 0.375),
     N("epicentro", "Epicentro", "Donde cae, cae con todo.", {"forma_nucleo": ("set", 30.0)}, 0.5)],
    [N("suelo_traicionero", "Suelo traicionero", "Con el suelo roto bajo los pies, nadie se aparta.",
       {"sin_esquiva_hasta_turno": ("set", True)}, 0.625), _sin_perder("a")],
    [N("onda_que_agrieta", "Onda que agrieta", "La onda también abre las corazas.",
       {"rompe_def_todos": ("set", 0.10), "rompe_def_todos_turnos": ("set", 2)}, 0.625), _mareo_onda("b")],
    [_mareo_onda("a"), _barato_g("a")],
    [_sin_perder("b"), _barato_g("b")],
    [N("replica", "Réplica", "El suelo no ha dicho su última palabra.", {"replica": ("set", 0.30)}, 0.375),
     N("todos_al_suelo", "Todos al suelo", "Al que pilla en el centro, lo tumba.", {"derriba_principal": ("set", True)}, 0.125)])


# ONDA EXPANSIVA: cono 139 / 60°, 3 tramos -25 %; aturde 12 %, Lento 45 %; 52 EN, enfr 4 (antes 3). Sin tope de enemigos.
def _tramo(s):
    return N("tramo_extra_" + s, "Tramo extra", "Lo que tienes pegado se lleva la peor parte.", {"tramo_cerca": ("set", 1.25)}, 0.5)


def _ancha(s):
    return N("mas_ancha_" + s, "Más ancha", "La onda se abre a los lados.", {"forma_apertura": ("set", 90.0)}, 0.5)


def _estrecho(s):
    return N("cono_estrecho_" + s, "Cono estrecho", "Toda la onda, en menos sitio.",
             {"forma_apertura": ("set", 45.0), "dano_mult": ("mult", 1.25)}, 0.375)


ARBOLES["onda_expansiva"] = _arbol5(
    [N("empujon", "Empujón", "La onda los echa atrás.", {"tiron": ("set", -30.0)}, 0.75),
     N("lento_seguro", "Lento seguro", "Nadie sale de ahí con las piernas enteras.",
       {"efectos_prob_de": ("add", {G_LENTO: 0.70})}, 0.625)],
    [N("barra_atras", "Barra atrás", "El golpe les quita el paso.", {"retrasa_tocados": ("set", 0.15)}, 0.375), _tramo("a")],
    [_tramo("b"), N("fuerza_que_no_baja", "Fuerza que no baja", "Llega lejos sin perder peso.",
                    {"forma_tramo_baja": ("set", 0.15)}, 0.5)],
    [_ancha("a"), _estrecho("a")],
    [_ancha("b"), _estrecho("b")],
    {"a": [N("contra_la_pared", "Contra la pared", "Lo que no rompe la onda, lo rompe la pared.",
             {"pared_extra": ("set", 0.25), "pared_mareo": ("set", 1)}, 0.625), _recarga_g("a")],
     "b": [N("derribar_al_lento", "Derribar al lento", "Al que ya iba torpe, la onda lo tumba.",
             {"derriba_si_ya_lento": ("set", True)}, 0.25), _recarga_g("b")]})


# ROMPECORAZAS: a uno, contundente x1,5, Corrosion 85 % (defensa de la armadura x0,75) 3 t; 56 EN, enfr 4.
def _sin_coraza(s):
    return N("sin_coraza_que_valga_" + s, "Sin coraza que valga", "El golpe entra por donde la coraza no llega.",
             {"penetracion_extra": ("add", 0.25)}, 0.5)


def _rotura(s):
    return N("rotura_segura_" + s, "Rotura segura", "Ninguna coraza aguanta ese golpe.",
             {"efectos_prob_de": ("add", {G_CORROSION: 1.0})}, 0.875)


def _rompe_marea(s):
    return N("rompe_y_marea_" + s, "Rompe y marea", "Lo que suena dentro de la coraza, suena en la cabeza.",
             {"mareo_por_golpe": ("set", 1)}, 0.75)


_r3a, _r3b = [_sin_coraza("a"), _rotura("a")], [_sin_coraza("b"), _rotura("b")]
ARBOLES["rompecorazas"] = _arbol5(
    [N("hecha_anicos", "Hecha añicos", "De la coraza no queda ni la forma.",
       {"efectos_mult_de": ("add", {G_CORROSION: 0.60})}, 0.375),
     N("abrir_para_todos", "Abrir para todos", "Las esquirlas también alcanzan a los de al lado.",
       {"estados_a_pegados": ("set", 0.5)}, 0.5)],
    _r3a, _r3b,
    [_rompe_marea("a")] + _otra(_r3a[0], _r3a[1], "a"),
    [_rompe_marea("b")] + _otra(_r3b[0], _r3b[1], "b"),
    [N("lo_roto_roto_se_queda", "Lo roto, roto se queda", "Por donde ya ha entrado, se entra mejor.",
       {"extra_si_estado": ("set", G_CORROSION), "extra_si_estado_mult": ("set", 0.30)}, 0.25),
     N("contra_el_acorazado", "Contra el acorazado", "Cuanto más hierro lleva, más le duele.",
       {"contra_acorazado": ("set", 0.8)}, 0.5)])

# MARTILLO DE GUERRA: carga 1 turno; circulo 45, nucleo 18, alrededor 25 %; x3,2, aturde 40 %; 76 EN, enfr 5.
ARBOLES["martillo_de_guerra"] = _arbol5(
    [N("aguante_de_hierro", "Aguante de hierro", "Mientras lo alzas, lo demás rebota.", {"carga_aguante": ("set", 0.30)}, 0.75),
     N("crater", "Cráter", "Donde cae, se hunde el suelo.",
       {"forma_radio": ("set", 65.0), "area_secundario": ("set", 0.5)}, 0.375)],
    [N("imparable", "Imparable", "Cuesta mucho pararte con eso en alto.", {"carga_imparable": ("set", True)}, 0.75),
     N("rabia_contenida", "Rabia contenida", "Cada golpe que te llevan, va dentro del martillo.",
       {"carga_rabia": ("set", 0.05)}, 0.5)],
    [N("aplastar", "Aplastar", "Al del centro, al suelo.", {"derriba_principal": ("set", True)}, 0.25),
     N("onda_de_choque", "Onda de choque", "El impacto les quita el paso a todos.", {"retrasa_tocados": ("set", 0.15)}, 0.375)],
    [_recarga_g("a", "El martillo vuelve antes al hombro."), _barato_g("a", parte=0.5)],
    [_recarga_g("b", "El martillo vuelve antes al hombro."), _barato_g("b", parte=0.5)],
    [N("sin_aviso", "Sin aviso", "Lo alzas y ya está cayendo.", {"sin_aviso": ("set", True)}, 0.25),
     N("contra_el_caido", "Contra el caído", "Al que ya está en el suelo, el martillo lo hunde.",
       {"extra_si_caido": ("set", 0.40)}, 0.375)])


# TEMBLOR: circulo SOBRE TI 109, x0,9 (alrededor 70 %), Lento 75 % 3 t; 58 EN, enfr 4.
def _t_mareo(s):
    return N("mareo_del_suelo_" + s, "Mareo del suelo", "Cuando el suelo se mueve, la cabeza también.",
             {"mareo_por_golpe": ("set", 1), "mareo_secundarios": ("set", 1)}, 0.5)


def _t_ancho(s):
    return N("temblor_ancho_" + s, "Temblor ancho", "Tiembla hasta donde alcanza la vista.", {"forma_radio": ("set", 140.0)}, 0.5)


_t3b = [_t_mareo("b"), _t_ancho("b")]
ARBOLES["temblor"] = _arbol5(
    [N("segunda_onda", "Segunda onda", "Tras el temblor, otro más.", {"segunda_onda": ("set", 0.5)}, 0.25),
     N("barra_atras", "Barra atrás", "Con el suelo así, nadie avanza.", {"retrasa_tocados": ("set", 0.10)}, 0.5)],
    [N("temblor_que_sigue", "Temblor que sigue", "El suelo tarda en calmarse.",
       {"temblor_sigue_turnos": ("set", 2), "temblor_sigue": ("set", 0.20)}, 0.375),
     N("replica_a", "Réplica", "El suelo no ha dicho su última palabra.", {"replica": ("set", 0.30)}, 0.375)],
    _t3b,
    [_t_ancho("a"), _t_mareo("a")],
    _otra(_t3b[0], _t3b[1], "b") + [N("segunda_onda_b", "Segunda onda", "Tras el temblor, otro más.",
                                      {"segunda_onda": ("set", 0.5)}, 0.25)],
    [N("grietas_que_atrapan", "Grietas que atrapan", "Al que ya no sabe dónde pisar, el suelo se lo traga.",
       {"enraiza_si_ya_lento": ("set", 1.0)}, 0.375),
     N("sin_pie_firme", "Sin pie firme", "Al que ya iba torpe, el suelo lo tira.", {"derribo_si_lento": ("set", 1)}, 0.625)])


# ------------------------------------------------------------------ EL HACHA: perder y recuperar vida (suelo del 30 %)
def _rabia_g(s, x=0.20, parte=0.5):
    return N("rabia_" + s, "Rabia", "Cuanta más sangre pierdes, más fuerte cae el hacha.", {"rabia": ("set", x)}, parte)


# HENDEDURA: linea 89 x 22, 2 tramos -40 %, Vulnerable 45 % (x0,7); x1,65; 54 EN, enfr 4 (antes 3). Sin tope de enemigos.
def _h_larga(s):
    return N("hendedura_larga_" + s, "Hendedura larga", "El tajo no acaba donde acaba el brazo.",
             {"forma_radio": ("set", 120.0)}, 0.625)


def _h_partir(s):
    return N("partir_en_dos_" + s, "Partir en dos", "Al de detrás también le llega entero.",
             {"forma_tramo_baja": ("set", 0.10)}, 0.375)


_h3b = [_h_partir("b"), _h_larga("b")]
ARBOLES["hendedura"] = _arbol5(
    [N("herida_abierta", "Herida abierta", "Lo que abre, abierto se queda.",
       {"efectos_prob_de": ("add", {G_VULNERABLE: 0.70})}, 0.625),
     N("beber_la_herida", "Beber la herida", "Lo que le quitas, te lo quedas.", {"robo_vida": ("set", 0.10)}, 0.75)],
    [N("de_par_en_par", "De par en par", "Ya no hay guardia que tapar.",
       {"efectos_mult_de": ("add", {G_VULNERABLE: 0.55})}, 0.5), _h_larga("a")],
    _h3b,
    [_h_partir("a"), _recarga_g("a", "El hacha vuelve antes.")],
    _otra(_h3b[0], _h3b[1], "b") + [_recarga_g("b", "El hacha vuelve antes.")],
    [N("sacrificio", "Sacrificio", "Primero te abres tú; luego, a él.",
       {"sacrificio": ("add", 0.20), "dano_mult": ("mult", 1.30)}, 0.5),
     N("sangre_en_los_ojos", "Sangre en los ojos", "Cuanta menos vida, más rabia.", {"rabia": ("set", 0.20)}, 0.5)])


# HACHAZO BRUTAL: arco 160° x 69, x2,45, solo daño; 73 EN, enfr 4. El remate.
def _festin(s):
    return N("festin_" + s, "Festín", "El que cae te devuelve lo que te costó.", {"cura_al_matar": ("set", 0.05)}, 0.75)


def _arco(s):
    return N("arco_completo_" + s, "Arco completo", "El hachazo barre todo lo que tienes delante.",
             {"forma_apertura": ("set", 220.0)}, 0.5)


def _brazo(s):
    return N("brazo_largo_" + s, "Brazo largo", "El hacha llega más lejos.", {"forma_radio": ("set", 90.0)}, 0.625)


ARBOLES["hachazo_brutal"] = _arbol5(
    [N("sobre_lo_abierto", "Sobre lo abierto", "Donde ya hay herida, el hacha entra sola.",
       {"extra_si_estado": ("set", G_VULNERABLE), "extra_si_estado_mult": ("set", 0.30)}, 0.375),
     N("precio_de_sangre", "Precio de sangre", "Lo que no pagas con aliento, lo pagas con sangre.",
       {"sacrificio": ("add", 0.10)}, 0.75, -0.05)],
    [_festin("a"), N("no_se_frena", "No se frena", "Uno menos y el brazo sigue.", {"energia_al_matar": ("set", 0.25)}, 0.75)],
    [_rabia_g("b", 0.25, 0.375), _arco("b")],
    [_arco("a"), _brazo("a")],
    [_brazo("b"), _festin("b")],
    [N("ejecucion", "Ejecución", "Al que ya no se tiene en pie, no se le deja.", {"ejecucion": ("set", 0.15)}, 0.25),
     N("todo_o_nada", "Todo o nada", "Pones la vida en el golpe.",
       {"sacrificio": ("add", 0.15), "dano_mult": ("mult", 1.25)}, 0.375)])


# SED DE SANGRE (no pega: sin presupuesto de daño): Fortaleza +25 % 3 t a ti; Miedo 50 % en cono 109 / 70°; 50 EN, enfr 4.
def _sed_cura(s):
    return N("sed_que_cura_" + s, "Sed que cura", "Con la sed, cada golpe te devuelve algo.", {"sed_cura": ("set", 0.05)}, None)


def _ojos(s):
    return N("ojos_inyectados_" + s, "Ojos inyectados", "Ves los huecos antes de que se abran.",
             {"sed_critico": ("set", 0.15)}, None)


def _vean(s):
    return N("que_lo_vean_todos_" + s, "Que lo vean todos", "La mirada llega a toda la sala.",
             {"forma_radio": ("set", 150.0), "forma_apertura": ("set", 120.0)}, None)


def _debilita(s):
    return N("el_miedo_debilita_" + s, "El miedo debilita", "Al que tiembla, le pesan los brazos.",
             {"al_entrar_estado": ("set", G_MIEDO), "al_entrar_pone": ("set", G_DEBIL), "al_entrar_turnos": ("set", 2)}, None)


def _sed_barata(s):
    return N("sed_barata_" + s, "Sed barata", "La sed sale sola.", {}, None, 0.125)


_s3a, _s3b = [_sed_cura("a"), _ojos("a")], [_vean("b"), _debilita("b")]
ARBOLES["sed_de_sangre"] = _arbol5(
    [N("sangre_por_fuerza", "Sangre por fuerza", "Te abres una herida y la rabia sube.",
       {"sacrificio": ("add", 0.10), "efectos_mult_de": ("add", {G_FORTALEZA: 1.40})}, None),
     N("mirada_de_verdad", "Mirada de verdad", "Nadie aguanta esa mirada.", {"efectos_prob_de": ("add", {G_MIEDO: 0.75})}, None)],
    _s3a, _s3b,
    _otra(_s3a[0], _s3a[1], "a") + [_sed_barata("a")],
    _otra(_s3b[0], _s3b[1], "b") + [_sed_barata("b")],
    [N("cuanto_peor_mas_fuerte", "Cuanto peor, más fuerte", "Cuanto más herido, más fuerza te da la sed.",
       {"sed_peor": ("set", 0.15)}, None),
     N("alimentarse_del_miedo", "Alimentarse del miedo", "El miedo de los demás te sienta bien.",
       {"al_entrar_estado": ("set", G_MIEDO), "al_entrar_cura": ("set", 0.03)}, None)])


# CARNICERIA: 3 golpes x0,7 en cono 120° / 64, Sangrado 25 % por golpe; 63 EN, enfr 4.
def _ultimo(s):
    return N("ultimo_tajo_" + s, "Último tajo", "El último se lleva todo lo que te queda.", {"ultimo_golpe_mult": ("set", 1.5)}, 0.25)


_c3b = [N("sangre_que_alimenta_b", "Sangre que alimenta", "Cada herida que abres te cierra una a ti.",
          {"al_entrar_estado": ("set", G_SANGRADO), "al_entrar_cura": ("set", 0.02)}, 0.75), _ultimo("b")]
ARBOLES["carniceria"] = _arbol5(
    [N("carniceria_ancha", "Carnicería ancha", "Los tajos se abren a los lados.", {"forma_apertura": ("set", 180.0)}, 0.375),
     N("sangrado_seguro", "Sangrado seguro", "Ningún tajo sale limpio.", {"efectos_prob_de": ("add", {G_SANGRADO: 0.45})}, 0.5)],
    [N("cuantos_mas_mejor", "Cuantos más, mejor", "Con tanta carne alrededor, el hacha no para.",
       {"extra_por_enemigo": ("set", 0.05)}, 0.375),
     N("todos_abren", "Todos abren", "Cada tajo deja la guardia a medias.",
       {"estado_golpe": ("set", G_VULNERABLE), "estado_golpe_prob": ("set", 0.15), "estado_golpe_turnos": ("set", 2)}, 0.625)],
    _c3b,
    [_ultimo("a"), _rabia_g("a")],
    _otra(_c3b[0], _c3b[1], "b") + [_rabia_g("b")],
    [N("un_golpe_mas", "Un golpe más", "Al brazo le queda uno más.",
       {"golpes_min": ("add", 1), "golpes_max": ("add", 1)}, 0.125),
     N("frenesi", "Frenesí", "Cada tajo te cuesta sangre y te da más.",
       {"frenesi": ("set", 0.03), "dano_mult": ("mult", 1.15)}, 0.375)])


# DESGARRO: cono 149 / 55°, x1,1, Herida profunda 85 % (curas a la mitad) 3 t y Sangrado 50 %, tiron 100; 50 EN, enfr 4.
def _tiron(s):
    return N("tiron_largo_" + s, "Tirón largo", "El hacha engancha desde más lejos.", {"forma_radio": ("set", 190.0)}, 0.625)


def _ancho_d(s):
    return N("desgarro_ancho_" + s, "Desgarro ancho", "El gancho barre más a los lados.", {"forma_apertura": ("set", 80.0)}, 0.5)


_d3a = [_tiron("a"), _ancho_d("a")]
ARBOLES["desgarro"] = _arbol5(
    [N("contra_el_que_se_cura", "Contra el que se cura", "Al que acaba de curarse, se le reabre.",
       {"extra_si_curado": ("set", 0.40)}, 0.625),
     N("sangrado_profundo", "Sangrado profundo", "El gancho no sale sin sangre.",
       {"efectos_prob_de": ("add", {G_SANGRADO: 0.80})}, 0.5)],
    _d3a,
    [N("arrancar_la_vida", "Arrancar la vida", "Lo que le arrancas, te lo quedas.", {"robo_vida": ("set", 0.10)}, 0.75),
     _ancho_d("b")],
    [_rabia_g("a")] + _otra(_d3a[0], _d3a[1], "a"),
    [_rabia_g("b"), _tiron("b")],
    [N("cura_que_duele", "Cura que duele", "Ni curarse le sirve: le duele.", {"herida_cura_duele": ("set", 0.20)}, 0.75),
     N("lo_que_pierde_lo_ganas", "Lo que pierde, lo ganas", "Cada gota que pierde, te la bebes tú.",
       {"sangre_cura": ("set", 0.02)}, 0.625)])


# ------------------------------------------------------------------ EL MANDOBLE: barridos y rachas (el IMPULSO)
# TAJO DEVASTADOR: linea 139 x 28, 3 tramos -25 %, x2,35, Vulnerable 40 % (x0,7); 72 EN, enfr 4.
def _tajo_largo(s):
    return N("tajo_largo_" + s, "Tajo largo", "La hoja llega hasta el fondo.", {"forma_radio": ("set", 180.0)}, 0.625)


def _hoja(s):
    return N("hoja_ancha_" + s, "Hoja ancha", "El tajo barre más de lado a lado.", {"forma_ancho": ("set", 40.0)}, 0.5)


def _sin_perder_m(s):
    return N("sin_perder_fuerza_" + s, "Sin perder fuerza", "El último de la fila la nota casi igual.",
             {"forma_tramo_baja": ("set", 0.15)}, 0.375)


_v3b = [_hoja("b"), _tajo_largo("b")]
ARBOLES["tajo_devastador"] = _arbol5(
    [N("comprometido", "Comprometido", "Todo en el tajo: si falla, lo pagas.",
       {"dano_mult": ("mult", 1.30), "fallo_cuesta_barra": ("set", 0.25)}, 0.375),
     N("cargar_el_impulso", "Cargar el impulso", "Un buen tajo te lanza al siguiente.", {"impulso_si_acierta": ("set", 1)}, 0.5)],
    [N("para_el_que_venga", "Para el que venga", "Lo deja abierto para todos.",
       {"efectos_mult_de": ("add", {G_VULNERABLE: 0.55})}, 0.5), _tajo_largo("a")],
    _v3b,
    [_hoja("a"), _sin_perder_m("a")],
    _otra(_v3b[0], _v3b[1], "b") + [_sin_perder_m("b")],
    [N("descargar_el_impulso", "Descargar el impulso", "Todo lo que llevabas, en un tajo.",
       {"descarga_impulso": ("set", 0.10)}, 0.375),
     N("corte_que_sigue", "Corte que sigue", "Si el primero cae, la hoja no se para.", {"corte_sigue": ("set", True)}, 0.5)])


# MOLINETE: giro sobre ti 69, 2 golpes x0,85, Sangrado 28 %; cada enemigo de mas x0,75; 56 EN, enfr 4 (antes 3). Sin tope.
def _remolino(s):
    return N("remolino_" + s, "Remolino", "Rodeado, giras con más ganas.", {"impulso_si_alcanza": ("set", True)}, 0.625)


ARBOLES["molinete"] = _arbol5(
    [N("molinete_ancho", "Molinete ancho", "La hoja gira más lejos.", {"forma_radio": ("set", 95.0)}, 0.375),
     N("abrir_heridas", "Abrir heridas", "Cada vuelta deja sangre.", {"efectos_prob_de": ("add", {G_SANGRADO: 0.45})}, 0.5)],
    [N("fuerza_que_no_se_reparte", "Fuerza que no se reparte", "Cuantos más, casi la misma fuerza a cada uno.",
       {"area_falloff": ("set", 0.90)}, 0.375), _remolino("a")],
    [N("acierto_para_la_siguiente", "Acierto para la siguiente", "Al girar ves dónde irá el siguiente golpe.",
       {"acierto_siguiente": ("set", 0.20)}, 0.75), _remolino("b")],
    [_barato_g("a", "Molinete barato", 0.625, "Giras con menos esfuerzo."), _recarga_g("a", "El giro vuelve antes.")],
    [_barato_g("b", "Molinete barato", 0.625, "Giras con menos esfuerzo."), _recarga_g("b", "El giro vuelve antes.")],
    [N("un_giro_mas", "Un giro más", "Una vuelta más antes de parar.",
       {"golpes_min": ("add", 1), "golpes_max": ("add", 1)}, 0.125),
     N("giro_que_no_para", "Giro que no para", "Lanzado, el giro no se frena.", {"extra_con_impulso": ("set", 0.25)}, 0.375)])


# GRITO DE GUERRA: cono 159 / 100°, 3 tramos, x0,3, Miedo 55 %; 64 EN, enfr 5. Sin tope.
def _grito_largo(s):
    return N("grito_largo_" + s, "Grito largo", "Se oye hasta el fondo.", {"forma_radio": ("set", 200.0)}, 0.625)


_gr3a = [N("se_les_va_el_turno_a", "Se les va el turno", "Del susto, se les va el paso.", {"retrasa_tocados": ("set", 0.15)}, 0.375),
         _grito_largo("a")]
ARBOLES["grito_de_guerra"] = _arbol5(
    [N("grito_que_hiela", "Grito que hiela", "Se les hiela la sangre.", {"efectos_prob_de": ("add", {G_MIEDO: 0.80})}, 0.5),
     N("grito_que_llena", "Grito que llena", "Gritar también lanza.", {"impulso_suma": ("set", 2)}, 0.5)],
    _gr3a,
    [N("sangre_caliente", "Sangre caliente", "El grito te calienta a ti también.",
       {"estado_propio": ("set", G_FORTALEZA), "estado_propio_turnos": ("set", 2), "estado_propio_mult": ("set", 1.15)}, 0.5),
     N("que_os_oigan", "Que os oigan", "Los tuyos lo oyen y se lanzan.", {"barra_aliados_cerca": ("set", 0.10)}, 0.375)],
    [_recarga_g("a", "La voz vuelve antes.")] + _otra(_gr3a[0], _gr3a[1], "a"),
    [_grito_largo("b"), _recarga_g("b", "La voz vuelve antes.")],
    [N("rugido_de_racha", "Rugido de racha", "En plena racha, el grito no falla.", {"racha_estado_seguro": ("set", True)}, 0.5),
     N("pierden_la_guardia", "Pierden la guardia", "Asustados, se olvidan de cubrirse.",
       {"al_entrar_estado": ("set", G_MIEDO), "al_entrar_pone": ("set", G_VULNERABLE), "al_entrar_turnos": ("set", 2)}, 0.5)])


# TAJO DEL VERDUGO: carga 1 turno; linea 169 de ancha a fina (60 -> 4), x3,6, Sangrado 60 %; 76 EN, enfr 5. El remate.
def _descargar_h(s):
    return N("descargar_en_la_hoja_" + s, "Descargar en la hoja", "Todo el impulso cae con la hoja.",
             {"descarga_impulso": ("set", 0.15)}, 0.375)


_vd3a = [N("no_hay_escapatoria_a", "No hay escapatoria", "Cuando baja, no hay dónde meterse.", {"infalible": ("set", True)}, 0.5),
         _descargar_h("a")]
_vd3b = [N("lo_ven_venir_b", "Lo ven venir", "Al verla en alto, se les encoge el paso.", {"carga_retrasa": ("set", 0.10)}, 0.5),
         _descargar_h("b")]
ARBOLES["tajo_del_verdugo"] = _arbol5(
    [N("sentencia", "Sentencia", "Al que ya está cerca del final, se le acaba.", {"sentencia": ("set", 0.50)}, 0.25),
     N("firme_en_la_carga", "Firme en la carga", "Con la hoja en alto, nada te mueve.",
       {"carga_aguante": ("set", 0.20), "carga_firme": ("set", True)}, 0.75)],
    _vd3a, _vd3b,
    [_recarga_g("a", "La hoja vuelve antes a lo alto.")] + _otra(_vd3a[0], _vd3a[1], "a"),
    [_recarga_g("b", "La hoja vuelve antes a lo alto.")] + _otra(_vd3b[0], _vd3b[1], "b"),
    [N("sin_esperar", "Sin esperar", "Lanzado, la hoja ya está arriba.", {"racha_sin_cargar": ("set", True)}, 0.25),
     N("cabeza_fuera", "Cabeza fuera", "Que lo vean los demás.", {"miedo_al_matar": ("set", 0.50)}, 0.625)])


# SEGAR: 2 barridos bajos en cono 140° / 74, x0,8, Sangrado 25 %; cada enemigo de mas x0,75; 60 EN, enfr 3. Sin tope.
def _racha(s):
    return N("racha_de_siega_" + s, "Racha de siega", "Con tanto que segar, la racha sube.",
             {"impulso_si_alcanza": ("set", True)}, 0.625)


def _s_fuerza(s):
    return N("fuerza_que_no_se_reparte_" + s, "Fuerza que no se reparte", "Cuantos más, casi la misma fuerza a cada uno.",
             {"area_falloff": ("set", 0.90)}, 0.375)


_sg3a = [N("cosecha_ancha_a", "Cosecha ancha", "El barrido se abre a los lados.", {"forma_apertura": ("set", 200.0)}, 0.375),
         _racha("a")]
_sg3b = [N("herida_que_no_cierra_b", "Herida que no cierra", "Los cortes a ras de suelo sangran más.",
           {"efectos_mag_de": ("add", {G_SANGRADO: 1.5})}, 0.375),
         N("siega_que_sigue_b", "Siega que sigue", "Donde ya hay sangre, la hoja entra mejor.",
           {"extra_por_sangrando": ("set", 0.05)}, 0.375)]
ARBOLES["segar"] = _arbol5(
    [N("segar_las_piernas", "Segar las piernas", "A ras de suelo, a las piernas.",
       {"estado_golpe": ("set", G_LENTO), "estado_golpe_prob": ("set", 0.35), "estado_golpe_turnos": ("set", 2)}, 0.5),
     N("desangrar", "Desangrar", "Cada barrido deja sangre.", {"efectos_prob_de": ("add", {G_SANGRADO: 0.45})}, 0.5)],
    _sg3a, _sg3b,
    [_s_fuerza("a")] + _otra(_sg3a[0], _sg3a[1], "a"),
    [_s_fuerza("b")] + _otra(_sg3b[0], _sg3b[1], "b"),
    [N("caer_segado", "Caer segado", "Al que ya cojeaba, al suelo.", {"derribo_si_lento": ("set", 1)}, 0.5),
     N("tercer_barrido", "Tercer barrido", "Uno más, por si quedaba alguien de pie.",
       {"golpes_min": ("add", 1), "golpes_max": ("add", 1)}, 0.125)])


def _valor(v) -> str:
    if isinstance(v, list):
        return "[" + ", ".join(_valor(x) for x in v) + "]"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return repr(round(v, 6))
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (_valor(k), _valor(x)) for k, x in v.items()) + "}"
    return '"%s"' % v


def _cambios(c: dict) -> str:
    return "{" + ", ".join('"%s": ["%s", %s]' % (k, op, _valor(v)) for k, (op, v) in c.items()) + "}"


def _nombres(xs) -> str:
    return "Array[StringName]([%s])" % ", ".join('&"%s"' % x for x in xs)


def _sub(clave: str, n) -> tuple:
    nid, nivel, padres, excluye, nombre, sabor, cambios = n
    # (27/11) LA RAMA DE LA MANO ("escudo" / "libre"), si la trae: va en su campo del nodo, no en los cambios.
    cambios = dict(cambios)
    rama = cambios.pop("_rama", "")
    sid = "NM_%s_%s" % (clave[:3], nid)
    txt = "\n".join([
        '[sub_resource type="Resource" id="%s"]' % sid,
        'script = ExtResource("nodo_mejora")',
        'id = &"%s"' % nid,
        'nombre = "%s"' % nombre,
        'descripcion = "%s"' % sabor,
        "padres = " + _nombres(padres),
        "excluye = " + _nombres(excluye),
        "nivel_min = %d" % nivel,
        "dominio = %d" % (DOMINIO_POR_NIVEL * (nivel - 1)),
        "oro = %d" % ORO_POR_NIVEL.get(nivel, 0),
        "cambios = " + _cambios(cambios),
    ] + (['rama = "%s"' % rama] if rama else []))
    return sid, txt


def escribir(clave: str) -> None:
    ruta = RAIZ / "resources" / ("spells" if clave in globals().get("MAGIAS", ()) else "abilities") / (clave + ".tres")
    t = ruta.read_text(encoding="utf-8")
    # Fuera los nodos viejos (cada bloque [sub_resource ... id="NM_..."] hasta el siguiente '[').
    t = re.sub(r'\[sub_resource type="Resource" id="NM_[^"]*"\]\n(?:[^\[\n].*\n|\n)*', "", t)
    # Fuera la linea del arbol y los comentarios ';' justo encima.
    t = re.sub(r"(?m)^(?:;[^\n]*\n)*arbol = \[[^\n]*\]\n", "", t)
    if 'id="nodo_mejora"' not in t:
        # detras de la ULTIMA referencia externa (una ficha sin sub-recursos no tiene donde engancharla si no)
        ultima = list(re.finditer(r"\[ext_resource [^\n]*\]\n", t))[-1]
        t = t[:ultima.end()] + '[ext_resource type="Script" path="res://scripts/items/nodo_mejora.gd" id="nodo_mejora"]\n' \
            + t[ultima.end():]
    subs = [_sub(clave, n) for n in ARBOLES[clave] + linea_fija(ARBOLES[clave], clave)]
    bloque = "".join(s[1] + "\n\n" for s in subs)
    i = t.index("[resource]")
    t = t[:i] + bloque + t[i:]
    linea = ("; EL ARBOL (24/11, cerrado con el jefe): lo escribe tools/arboles_habilidades.py, no tocarlo a mano.\n"
             "arbol = [" + ", ".join('SubResource("%s")' % s[0] for s in subs) + "]\n")
    t = t.rstrip("\n") + "\n" + linea
    t = re.sub(r"\n{3,}", "\n\n", t)
    with open(ruta, "w", encoding="utf-8", newline="\n") as f:
        f.write(t)
    print("%s: %d nodos" % (ruta.relative_to(RAIZ), len(subs)))


# CADA ARMA NUEVA EN SU ARCHIVO (03/12): se ejecuta aqui dentro, con los ayudantes de arriba.
for _extra in ("arboles_tiro.py", "arboles_magias.py", "arboles_magias_fauces.py", "arboles_magias_heraldo.py"):   # (13/12) Fauces, aparte
    _ruta = os.path.join(os.path.dirname(os.path.abspath(__file__)), _extra)
    exec(compile(open(_ruta, encoding="utf-8").read(), _ruta, "exec"))

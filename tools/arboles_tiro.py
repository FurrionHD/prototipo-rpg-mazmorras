# ============================================================
#  EL ARCO Y LA BALLESTA (03/12, cerrados con el jefe; memorias arboles-arco y arboles-ballesta). Lo que hacen los campos nuevos
#  va en scripts/ui/combat_tiro.gd. Lo carga arboles_habilidades.py (usa sus ayudantes: N, _arbol5, _otra...). La Recarga corta, en UNA sola rama de cada arbol.
# ============================================================
G_ENRAIZADO, G_PRESTEZA, G_SIGILO = 31, 13, 20


def _sin_escapatoria(s, nombre="Sin escapatoria", sabor="Para cuando se aparta, ya ha llegado."):
    return N(nombre.lower().replace(" ", "_") + "_" + s, nombre, sabor, {"infalible": ("set", True)}, 0.75)


def _largo(nid, nombre, sabor, px, parte):
    return lambda s: N(nid + "_" + s, nombre, sabor, {"forma_radio": ("set", px)}, parte)


# DISPARO CARGADO: linea 240, al primero, x4,5, critico +30 %, ignora 40 %; carga 1 turno; 55 EN, enfr 4.
def _punta_fina(s):
    return N("punta_fina_" + s, "Punta fina", "Entra por donde las demás rebotan.", {"penetracion_extra": ("set", 0.60)}, 0.375)


ARBOLES["disparo_cargado"] = _arbol5(
    [N("cuanto_mas_lejos", "Cuanto más lejos, peor", "La flecha aún venía cogiendo carrera.", {"extra_lejos": ("set", 0.30)}, 0.375),
     N("coraza_agujereada", "Coraza agujereada", "El agujero se queda, y los demás lo ven.", {"rompe_def": ("set", 0.20)}, 0.5)],
    [N("pulso_quieto_a", "Pulso quieto", "Si nadie te empuja el codo, no se falla.", {"carga_pulso": ("set", 0.25)}, 0.5), _punta_fina("a")],
    [N("clavado_a_la_pared_b", "Clavado a la pared", "Lo cuelga como un cuadro. Feo, pero recto.",
       {"tiron": ("set", -50.0), "pared_enraiza": ("set", 1)}, 0.625),
     N("todos_lo_ven_b", "Todos lo ven", "Media pelea mirando adónde apuntas.", {"senala": ("set", 0.15)}, 0.625)],
    [_sin_escapatoria("a")] + _otra(N("pulso_quieto_a", "Pulso quieto", "Si nadie te empuja el codo, no se falla.",
                                      {"carga_pulso": ("set", 0.25)}, 0.5), _punta_fina("a"), "a"),
    [_punta_fina("b"), _sin_escapatoria("b")],
    {"a": [N("desde_la_sombra", "Desde la sombra", "Nadie te vio tensar. Nadie te vio, en general.",
             {"sigilo_sin_cargar": ("set", True)}, 0.25)],
     "b": [N("no_se_para", "No se para", "El primero cayó y la flecha no se enteró.", {"sigue_si_mata": ("set", True)}, 0.375)]})


# LLUVIA DE FLECHAS: circulo 40 hasta 160 px, 3 flechas x0,4 a cada uno; 45 EN, enfr 3.
def _lluvia_ancha(s):
    return N("lluvia_ancha_" + s, "Lluvia ancha", "Que nadie diga que no les tocó.", {"forma_radio": ("set", 58.0)}, 0.5)


ARBOLES["lluvia_flechas"] = _arbol5(
    [_lluvia_ancha("a"),
     N("punta_dentada", "Punta dentada", "Sacarla duele más que recibirla.",
       {"estado_golpe": ("set", G_SANGRADO), "estado_golpe_prob": ("set", 0.20), "estado_golpe_turnos": ("set", -1)}, 0.375)],
    [N("suelo_de_flechas", "Suelo de flechas", "Anda, anda. Con cuidado.", {"zona_frena_turnos": ("set", 2)}, 0.625),
     N("a_cubierto", "A cubierto", "Nadie ataca mientras se tapa la cabeza.", {"retrasa_tocados": ("set", 0.10)}, 0.5)],
    [N("todas_para_ti", "Todas para ti", "Estabas solo. Mala suerte.",
       {"golpes_si_uno": ("set", 2), "golpes_si_uno_mult": ("set", 0.5)}, 0.25),
     N("punado", "Puñado", "Las buenas se cuentan. Las otras se tiran a puñados.", {"municion_por_uso": ("set", 1)}, 0.875)],
    [N("os_ven_el_bulto", "Os ven el bulto", "Agachados se os ve todo lo demás.", {"vista_critico": ("set", 0.10)}, 0.625),
     N("mas_lejos", "Más lejos", "La nube llega adonde ellos se creían a salvo.", {"forma_rango": ("set", 210.0)}, 0.75)],
    [N("una_flecha_mas", "Una flecha más", "Siempre queda una en el carcaj.", {"golpes_min": ("add", 1), "golpes_max": ("add", 1)}, 0.125),
     _lluvia_ancha("b")],
    {"a": [N("sigue_lloviendo", "Sigue lloviendo", "Escampa cuando tú digas.", {"lluvia_turnos": ("set", 2)}, 0.25)],
     "b": [N("erizo", "Erizo", "Ya casi no queda sitio donde clavarlas.", {"extra_por_clavada": ("set", 0.05)}, 0.375)]})


# DISPARO PERFORANTE: linea 220 x 10 a todos, 4 tramos (-12 % cada uno), x1,4, ignora 20 %; 40 EN, enfr 4 (antes 3).
_vuelo_largo = _largo("vuelo_largo", "Vuelo largo", "Todavía le quedaba camino.", 280.0, 0.625)


def _hueco(s):
    return N("hueco_en_la_coraza_" + s, "Hueco en la coraza", "Cada flecha señala por dónde entra la siguiente.",
             {"pen_por_clavada": ("set", 0.08)}, 0.375)


def _ensartados(s):
    return N("ensartados_" + s, "Ensartados", "El segundo se lleva lo suyo y lo del primero.",
             {"bonus_tras_primero": ("set", 0.10), "bonus_tras_tope": ("set", 0.30)}, 0.5)


_vuelven = N("vuelven_al_carcaj_b", "Vuelven al carcaj", "Las flechas no crecen en los árboles. Bueno, sí.",
             {"arranca_energia": ("set", 0.02)}, 0.625)
ARBOLES["disparo_perforante"] = _arbol5(
    [_vuelo_largo("a"), _hueco("b")],
    [_ensartados("a"), _hueco("a")],
    [_vuelven, _vuelo_largo("b")],
    [_recarga_g("a", "La mano ya está en el carcaj.")] + _otra(_ensartados("a"), _hueco("a"), "a"),
    [_ensartados("b")] + _otra(_vuelven, _vuelo_largo("b"), "b"),
    {"a": [N("coge_fuerza", "Coge fuerza", "Cuantos más atraviesa, con más ganas sale.", {"forma_tramo_baja": ("set", -0.12)}, 0.25)],
     "b": [N("arrancar_de_cuajo", "Arrancar de cuajo", "Entran de una en una. Salen todas a la vez.",
             {"arranca_extra": ("set", 0.12)}, 0.25)]})


# FLECHA CLAVADORA: linea 180, al primero, x1, Enraizado 2 turnos seguro; 35 EN, enfr 4.
def _tiro_largo(px):
    return _largo("tiro_largo", "Tiro largo", "Desde allí tampoco se escapa.", px, 0.75)


_no_se_mueve = N("al_que_no_se_mueve_a", "Al que no se mueve", "Las dianas no corren.", {"extra_si_parado": ("set", 0.30)}, 0.375)
_acosada = N("presa_acosada_b", "Presa acosada", "No le dejas ni pensar.", {"presa_barra": ("set", 0.05)}, 0.5)
_a_por_ella = N("a_por_ella_b", "A por ella", "Ya no son flechas de aviso.", {"presa_pct": ("set", 0.75)}, 0.25)
ARBOLES["flecha_clavadora"] = _arbol5(
    [N("pie_y_brazo", "Pie y brazo", "Cojo y manco, de una sentada.",
       {"al_entrar_estado": ("set", G_ENRAIZADO), "al_entrar_pone": ("set", G_DEBIL), "al_entrar_turnos": ("set", 2)}, 0.625),
     N("la_presa", "La presa", "Tú a lo tuyo, que yo no lo pierdo de vista.", {"presa_flechas": ("set", 4), "presa_pct": ("set", 0.50)}, 0.375)],
    [_no_se_mueve, _tiro_largo(230.0)("a")],
    [_acosada, _a_por_ella],
    [_recarga_g("a", "La siguiente ya está en la cuerda.")] + _otra(_no_se_mueve, _tiro_largo(230.0)("a"), "a"),
    [_tiro_largo(230.0)("b")] + _otra(_acosada, _a_por_ella, "b"),
    {"a": [N("blanco_facil", "Blanco fácil", "Clavado al suelo se apunta mucho mejor.", {"clav_facil": ("set", 0.15)}, 0.5)],
     "b": [N("caza_larga", "Caza larga", "No hay prisa. Ya se cansará.", {"presa_flechas": ("set", 7), "cooldown": ("add", 1)}, 0.375),
           N("la_siguiente_presa", "La siguiente presa", "Uno menos. ¿Quién va ahora?", {"presa_salta": ("set", True)}, 0.625)]})


# SALTO ATRAS: salta hasta 60 px y dispara al mas cercano a tiro, x0,9; 30 EN, enfr 3.
_patada = N("patada_de_salida_a", "Patada de salida", "Para coger impulso, su pecho.", {"patada": ("set", 40.0)}, 0.625)
_sin_pisar = N("sin_pisar_el_suelo_a", "Sin pisar el suelo", "Tocar el suelo es de lentos.",
               {"capa_esquiva": ("set", 0.20), "capa_esquiva_turnos": ("set", 1)}, 0.625)
_distancia = N("tomar_distancia_b", "Tomar distancia", "Desde lejos todo se ve más claro. Y se dispara mejor.", {"extra_por_huida": ("set", 0.20)}, 0.5)
ARBOLES["salto_atras"] = _arbol5(
    [N("salto_largo", "Salto largo", "Un paso atrás. Bueno, cinco.", {"forma_rango": ("set", 100.0)}, 0.75),
     N("al_que_te_persigue", "Al que te persigue", "Venía tan contento.", {"extra_si_pegado": ("set", 0.30)}, 0.375)],
    [_patada, _sin_pisar],
    [_distancia, _barato_g("b", "Salto barato", 0.5, "Con medio salto sobra.")],
    [N("recobrar_el_aliento", "Recobrar el aliento", "Sin nadie delante se respira mejor.", {"energia_sin_golpe": ("set", 0.10)}, 0.75),
     _barato_g("a", "Salto barato", 0.5, "Con medio salto sobra.")],
    [N("cuerda_caliente", "Cuerda caliente", "Ya que está la mano en la cuerda...", {"reduce_cooldowns": ("set", 1)}, 0.25)]
    + _otra(_distancia, _barato_g("b", "Salto barato", 0.5, "Con medio salto sobra."), "b"),
    {"a": [N("perderse_de_vista", "Perderse de vista", "Estaba ahí. Juraría que estaba ahí.",
             {"estado_propio": ("set", G_SIGILO), "estado_propio_turnos": ("set", 2)}, 0.375)],
     "b": [N("dos_cuerdas", "Dos cuerdas", "Una para cada uno. O las dos para el mismo.",
             {"golpes_min": ("set", 2), "golpes_max": ("set", 2), "forma_reparte": ("set", True), "dano_mult": ("mult", 0.65),
              "paso_dos": ("set", True), "municion_por_uso": ("set", 2)}, 0.25)]})


# ------------------------------------------------------------------ LA BALLESTA: el detonador, plantado y abrir la coraza
# VIROTE PESADO: linea 260 x 16 a todos, x2, ignora 30 %; 60 EN, enfr 4.
def _estribo(s):
    return N("pie_en_el_estribo_" + s, "Pie en el estribo", "Plantado se tensa con la mitad de quejas.", {"coste_quieto": ("set", 0.30)}, 0.5)


_se_los_lleva = N("se_los_lleva_a", "Se los lleva por delante", "Como una puerta en un día de viento.", {"tiron": ("set", -25.0)}, 0.625)
_plantado = N("plantado_b", "Plantado", "Los pies quietos y el pulso también.", {"extra_si_quieto": ("set", 0.25)}, 0.375)
_para_uno = N("todo_para_uno_b", "Todo para uno", "Sin repartir, cunde más.", {"extra_si_uno": ("set", 0.30)}, 0.375)
ARBOLES["virote_pesado"] = _arbol5(
    [N("el_ultimo_paga", "El último paga", "Alguien tenía que parar el virote.", {"extra_ultimo": ("set", 0.40)}, 0.5),
     N("ni_la_armadura", "Ni la armadura", "El herrero va a tener que dar explicaciones.", {"penetracion_extra": ("set", 0.55)}, 0.375)],
    [_se_los_lleva, _estribo("a")],
    [_plantado, _para_uno],
    [_sin_escapatoria("a", "No hay quien lo pare", "Apartarse era una idea. Tarde, pero una idea.")] + _otra(_se_los_lleva, _estribo("a"), "a"),
    [_estribo("b")] + _otra(_plantado, _para_uno, "b"),
    {"a": [N("agujero_para_todos", "Agujero para todos", "Deja la puerta abierta al salir.", {"abre_coraza": ("set", 1)}, 0.5)],
     "b": [N("por_el_mismo_agujero", "Por el mismo agujero", "Para qué hacer otro.", {"extra_por_coraza": ("set", 0.10)}, 0.375)]})


# VIROTE DE CLAVO: linea 200, al primero, x1,3, Enraizado 2 turnos y Sangrado seguros; 45 EN, enfr 4.
_metralla = N("metralla_a", "Metralla", "Algo siempre encuentra la junta.", {"deto_coraza": ("set", True)}, 0.625)
_mecha = N("mecha_corta_a", "Mecha corta", "No da tiempo ni a maldecir.", {"deto_empuje": ("set", 70.0)}, 0.75)
_garfio = N("moverse_va_a_doler_b", "Moverse va a doler", "Estaba escrito en la caja.", {"clav_garfio": ("set", 0.25)}, 0.5)
ARBOLES["virote_clavo"] = _arbol5(
    [N("el_detonador", "El detonador", "Lo que sisea no es una serpiente.", {"deto_dano": ("set", 0.60)}, 0.25),
     N("lo_deja_tieso", "Lo deja tieso", "Quieto parado, que no he terminado.", {"clav_tieso": ("set", 0.15)}, 0.5)],
    [_metralla, _mecha],
    [_garfio, _tiro_largo(250.0)("b")],
    [_tiro_largo(250.0)("a")] + _otra(_metralla, _mecha, "a"),
    [_recarga_g("b", "El siguiente clavo ya está puesto.")] + _otra(_garfio, _tiro_largo(250.0)("b"), "b"),
    {"a": [N("carga_gorda", "Carga gorda", "Igual te has pasado con la pólvora.", {"deto_dano": ("set", 0.90), "deto_radio": ("set", 55.0)}, 0.125),
           N("en_cadena", "En cadena", "Uno tras otro, como fichas.", {"deto_cadena": ("set", 0.50)}, 0.5)],
     "b": [N("de_un_tiron", "De un tirón", "Cuanto más rápido, menos duele. Dicen.", {"clav_tiron": ("set", True)}, 0.5)]})


# PERNO DE IMPACTO: linea 220, al primero, x1,6, empuja 70 px; 50 EN, enfr 4.
def _perno_barato(s):
    return _barato_g(s, "Perno barato", 0.5, "Un trozo de hierro romo tampoco es gran cosa.")


_prepara = N("contra_el_que_prepara_a", "Contra el que prepara", "Justo cuando ya le salía.", {"extra_si_prepara": ("set", 0.40)}, 0.625)
_plomo = N("cabeza_de_plomo_b", "Cabeza de plomo", "Con los pies firmes, retumba más.", {"mareo_quieto": ("set", 2)}, 0.5)
_afianzar = N("afianzar_b", "Afianzar", "De aquí no me mueve nadie.", {"afianza": ("set", True)}, 0.75)
ARBOLES["perno_impacto"] = _arbol5(
    [N("estampado", "Estampado", "La pared hace el resto.", {"pared_extra": ("set", 0.30), "pared_mareo": ("set", 1)}, 0.5),
     N("a_bocajarro", "A bocajarro", "Tan cerca que no hace falta apuntar.", {"extra_cerca": ("set", 0.40)}, 0.25)],
    [_prepara, _perno_barato("a")],
    [_plomo, _afianzar],
    [N("se_le_olvida_el_turno", "Se le olvida el turno", "¿Por dónde iba?", {"retrasa_tocados": ("set", 0.20)}, 0.5)]
    + _otra(_prepara, _perno_barato("a"), "a"),
    [_perno_barato("b")] + _otra(_plomo, _afianzar, "b"),
    {"a": [N("bola_de_bolera", "Bola de bolera", "Con suerte, pleno.", {"bola_bolera": ("set", 0.30)}, 0.375)],
     "b": [N("reventar_la_coraza", "Reventar la coraza", "Los agujeros, de dentro afuera.", {"revienta_coraza": ("set", 0.15)}, 0.375)]})


# ANDANADA: cono 220 / 35 grados, x1 a cada uno de los de dentro; 50 EN, enfr 4 (antes 3 y solo a los tres primeros).
_romas = N("puntas_romas_a", "Puntas romas", "No matan. Despeinan por dentro.", {"mareo_por_golpe": ("set", 1), "mareo_secundarios": ("set", 1)}, 0.5)
_atras = N("atras_todos_a", "Atrás todos", "Un poco de espacio, por favor.", {"tiron": ("set", -25.0)}, 0.625)
_al_mismo = N("los_tres_al_mismo_b", "Los tres al mismo", "No había nadie más a quien darle.",
              {"golpes_si_uno": ("set", 2), "golpes_si_uno_mult": ("set", 0.30)}, 0.25)
_juntas = N("buscar_las_juntas_b", "Buscar las juntas", "Toda coraza tiene una costura.", {"penetracion_extra": ("add", 0.20)}, 0.5)
ARBOLES["andanada"] = _arbol5(
    [N("abanico_abierto", "Abanico abierto", "Aquí hay para todos.", {"forma_apertura": ("set", 60.0)}, 0.375),
     N("de_cerca_peor", "De cerca, peor", "La primera fila siempre se moja.", {"extra_mitad": ("set", 0.30)}, 0.375)],
    [_romas, _atras],
    [_al_mismo, _juntas],
    [_recarga_g("a", "Tres muescas, tres virotes, otra vez.")] + _otra(_romas, _atras, "a"),
    [_largo("andanada_larga", "Andanada larga", "Los de atrás también cuentan.", 270.0, 0.625)("b")] + _otra(_al_mismo, _juntas, "b"),
    {"a": [N("cuantos_mas_mejor", "Cuantos más, mejor", "Más bultos, menos puntería.", {"extra_por_enemigo": ("set", 0.05)}, 0.25)],
     "b": [N("segunda_andanada", "Segunda andanada", "¿Pensabais que era la última?", {"repite_quieto": ("set", 0.35)}, 0.25),
           N("todos_por_el_agujero", "Todos por el agujero", "Tres virotes, tres agujeros, pasen y vean.", {"abre_coraza": ("set", 1)}, 0.5)]})


# RECARGA RAPIDA: Presteza +25 % 3 turnos; 20 EN, enfr 5. No pega: sus nodos tampoco (como el Grito de guerra).
_pies = N("pies_en_la_tierra_a", "Con los pies en la tierra", "Lo firme aguanta más.", {"nido_pies": ("set", 0.15)}, None)
_raices = N("echar_raices_a", "Echar raíces", "Ya puede venir el que quiera a empujar.", {"nido_raices": ("set", True)}, None)
_gratis = N("gratis_b", "Gratis", "Las manos van solas.", {"coste_energia": ("set", 0.0), "coste_energia_dual": ("set", 0.0)}, None)
_sacudirse = N("sacudirse_b", "Sacudirse", "Lo que tengas pegado a las botas, fuera.", {"quita_lentos": ("set", True)}, None)
ARBOLES["recarga_rapida"] = _arbol5(
    [N("un_paso_de_margen", "Un paso de margen", "Quieto, lo que se dice quieto...", {"nido_margen": ("set", 30.0)}, None),
     N("recargar_corriendo", "Recargar corriendo", "Las piernas no saben nada de la cuerda.",
       {"forma": ("set", 1), "forma_apunte": ("set", 3), "forma_rango": ("set", 50.0), "forma_radio": ("set", 10.0), "paso": ("set", True)}, None)],
    [_pies, _raices],
    [_gratis, _sacudirse],
    [N("aprovechar_el_paron", "Aprovechar el parón", "Ya que no te mueves, descansa.", {"energia_quieto": ("set", 0.15)}, None),
     N("nido_preparado", "Nido preparado", "Todo a mano y la espalda cubierta.", {"nido_turnos": ("set", 1)}, None)],
    [N("recarga_corta_b", "Recarga corta", "Recargar la recarga. Suena raro y funciona.", {"cooldown": ("add", -1)}, None)]
    + _otra(_gratis, _sacudirse, "b"),
    {"a": [N("cada_vez_mas_firme", "Cada vez más firme", "El tercero ya sale solo.", {"nido_firme": ("set", 0.08)}, None),
           N("ya_te_tengo", "Ya te tengo", "Acércate, acércate.", {"nido_tengo": ("set", 0.50)}, None)],
     "b": [N("dedos_de_ladron", "Dedos de ladrón", "Nadie pregunta dónde aprendiste.", {"efectos_mult_de": ("set", {G_PRESTEZA: 1.40})}, None),
           N("todos_a_una", "Todos a una", "La prisa se contagia.", {"presteza_aliados": ("set", 2)}, None)]})

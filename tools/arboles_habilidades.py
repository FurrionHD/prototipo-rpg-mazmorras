# ============================================================
#  arboles_habilidades.py
#  ESCRIBE LOS ARBOLES DE MEJORAS de las habilidades en sus fichas (.tres), a partir de la tabla de abajo (24/11, los
#  arboles que se cierran con el jefe arma a arma; memoria empezar-habilidades-24-11).
#
#      python tools/arboles_habilidades.py            # todas las de la tabla
#      python tools/arboles_habilidades.py rafaga     # solo esa
#
#  Cada nodo: id, nivel, padres, excluye, nombre, sabor y cambios. Los numeros NO van en el sabor: la ficha del nodo los
#  saca de los datos (antes -> despues). El dinero del presupuesto va con ("presupuesto", parte): parte = lo que se lleva
#  ese nodo del +40 % de su nivel (0,75 = 30 de 40). Ver Mejoras.presupuesto.
#
#  Lo que pide cada nodo sale de su NIVEL: dominio 300 por nivel por encima del 1 (tramos de 25 por piso) y el oro de
#  ORO_POR_NIVEL (ver ahi).
#
#  Escribe con saltos de linea LF (memoria python-escribe-crlf) y deja el resto de la ficha como estaba: solo quita los
#  sub-recursos NM_* viejos y la linea 'arbol = [...]' (con su comentario de encima) y pone los nuevos.
# ============================================================
import os
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DOMINIO_POR_NIVEL = 300
# EL ORO DE LOS NODOS (24/11, el jefe: "el primero tiene que ser mas caro, y mas teniendo en cuenta lo que cuesta comprarlas
# de base"): LA MISMA TABLA PARA TODAS, 10.000 el nivel 2 y x4 por nivel (el oro que se saca sube del orden de x5 cada 12
# pisos: cristales ~5 veces mas caros de T1 a T2 y mas bichos). Referencia: la zona 7-12 da unos 25-35k (~5k por piso) y
# comprar una habilidad cuesta 1.200-4.000; el paso del nivel 2 del basico, 1.000.
# DEL NIVEL 3 PARA ARRIBA, PROVISIONAL (el jefe): se mira bien al poner en los enemigos los cristales de esos pisos.
ORO_POR_NIVEL = {2: 10000, 3: 40000, 4: 160000, 5: 640000}
# los de la LINEA del 6 al 16: x1,6 por nivel desde el 5 (los pisos 61+ aun no tienen economia: se revisara con ella)
for _nv in range(6, 17):
    ORO_POR_NIVEL[_nv] = int(round(ORO_POR_NIVEL[_nv - 1] * 1.6, -3))

# LA LINEA FIJA DEL NIVEL 6 AL 16 (24/11, el jefe: "al principio desarrollas la build y luego le mejoras el daño"): tras
# el arbol, un nodo por nivel en linea recta, cada uno el +40 % de daño y de coste de su nivel (todo el presupuesto). El
# primero cuelga de los del nivel 5 (de cualquiera). En pantalla son ROMBOS (los que empiezan por "linea_").
NIVEL_LINEA = (6, 16)


# Lo que la linea suma ADEMAS en alguna habilidad (25/11, En guardia: no pega, su linea sube la capa de esquiva).
EXTRA_LINEA = {}


def linea_fija(nodos, clave=""):
    # del nivel 5 (o, si el arbol acaba antes, del ultimo nivel que tenga: Media espada, 27/11)
    tope = max(n[1] for n in nodos)
    padres = [n[0] for n in nodos if n[1] == tope]
    out = []
    for nv in range(NIVEL_LINEA[0], NIVEL_LINEA[1] + 1):
        cambios = {"potencia": (P, 1.0), "potencia_coste": (P, 1.0)}
        if clave in EXTRA_LINEA:
            cambios.update(EXTRA_LINEA[clave](nv))
        out.append(("linea_%d" % nv, nv, padres if nv == NIVEL_LINEA[0] else ["linea_%d" % (nv - 1)], [],
                    "Nivel %d" % nv, "La misma técnica, cada vez más afinada.", cambios))
    return out

P = "presupuesto"
SANGRADO = 1
CEGUERA = 33
VULNERABLE = 5   # el "Expuesto" de los textos
DESJARRETADO = 82    # (26/11) el estado con nombre propio de Corte de tendones (antes Lento + Herida profunda)
NERVIO_TOCADO = 83   # (26/11) el de Punzada al nervio (antes Debil + Lento)
PIES_LIGEROS = 85   # (26/11) la prisa con nombre propio de Paso ligero (antes la Presteza)
A_CONTRATIEMPO = 87   # (26/11) la de Cambio de ritmo (Nv5)
NV3_DESAP = ["humo_espeso", "humo_todos", "salir_sombras", "escabullirse"]

ARBOLES = {
    "rafaga": [
        # Nv2: muchos enemigos o uno solo. Los tajos de mas por enemigo van +-25 % en DAÑO por enemigo de mas (no en
        # tajos: el de hoja fina vale el doble), asi que van x(1,25/0,75) y x(0,75/1,5); mas tajos sube el tope a 12.
        # HOJA FINA DESTACA A UNO (el jefe, "cada una con su identidad"): su tajo vale x1,8 (x1,5 de la forma y +20 % que
        # paga perdiendo area) y su nivel 2 se lleva lo mismo que mas tajos: a un enemigo +20 % en todos los niveles.
        # CON DOS DAGAS (el jefe: "y en dual?"): la 2a mano pega lo que le queda tras los de la principal; para guardar la
        # misma relacion que con una, mas tajos 7 golpes con la 2a al 53 % y hoja fina 4 con la 2a al 40 %.
        ("mas_tajos", 2, [], ["hoja_fina"], "Más tajos",
         "El brazo no para: caen más tajos, aunque ninguno entra hondo.",
         {"golpes_min": ("add", 1), "golpes_max": ("add", 1), "golpes_dual_min": ("add", 2), "golpes_dual_max": ("add", 2),
          "dual_golpe_mult": ("set", 1.6 / 3.0), "golpes_extra_por_enemigo": ("mult", 1.25 / 0.75),
          "golpes_extra_por_enemigo_dual": ("set", 3.0), "golpes_extra_max": ("set", 12),
          "dano_mult": ("mult", 0.75), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        ("hoja_fina", 2, [], ["mas_tajos"], "Hoja fina",
         "Menos tajos, pero cada uno entra hasta el hueso.",
         {"golpes_min": ("add", -1), "golpes_max": ("add", -1), "golpes_dual_min": ("add", -1), "golpes_dual_max": ("add", -1),
          "dual_golpe_mult": ("set", 0.4), "golpes_extra_por_enemigo": ("set", 0.5),
          "golpes_extra_por_enemigo_dual": ("set", 1.0),
          "dano_mult": ("mult", 1.8), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        # Nv3, lado de los muchos tajos
        ("remolino", 3, ["mas_tajos"], ["brazo_largo"], "Remolino",
         "Giras sobre ti mismo y la hoja pasa por todo lo que te rodea.",
         {"forma_apertura": ("set", 360.0), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("brazo_largo", 3, ["mas_tajos"], ["remolino"], "Brazo largo",
         "Estiras el brazo y alcanzas a los que se creían a salvo detrás.",
         {"forma_radio": ("add", 20.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        # Nv3, lado de la hoja fina
        ("mil_cortes", 3, ["hoja_fina"], ["entrar_bailando"], "Mil cortes",
         "Cortes que no matan, pero que no dejan de sangrar.",
         {"efectos_prob_mult": ("set", 0.38 / 0.22), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("entrar_bailando", 3, ["hoja_fina"], ["mil_cortes"], "Entrar bailando",
         "No esperas a que se acerquen: entras tú.",
         {"acercarse": ("add", 60.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        # Nv4, cada uno en su lado
        ("persiguen", 4, ["remolino", "brazo_largo"], [], "Tajos que persiguen",
         "Cuando uno cae, la hoja ya va hacia el siguiente, y con más ganas.",
         {"bonus_por_baja": ("set", 0.15), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        ("remate", 4, ["mil_cortes", "entrar_bailando"], ["reabrir"], "Remate",
         "El último tajo busca la herida que abrieron los primeros.",
         {"remate_estado": ("set", SANGRADO), "remate_mult": ("set", 1.5), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        # (30/11, el jefe: "el Remate puede ser dos ramas, una para el que juega DoT y otra para el que no") REABRIR: el ultimo
        # tajo AVIVA veneno y Sangrado (Combatant.avivar_dots) a cada uno que pille, sin el x1,5.
        ("reabrir", 4, ["mil_cortes", "entrar_bailando"], ["remate"], "Reabrir",
         "El último tajo no busca la herida: la despierta.",
         {"remate_aviva": ("set", True), "aviva_mult": ("set", 1.4), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        # Nv5: se llega desde cualquiera de los dos lados. (24/11, muñecos: frenesi iba siempre detras de la ligera -la
        # energia frena, no el enfriamiento-: se lleva 30 de 40 en vez de 15; remate x2 se pasaba con 2 tajos: x1,5)
        ("frenesi", 5, ["persiguen", "remate", "reabrir"], ["ligera"], "Frenesí",
         "Acabas una ráfaga y el brazo ya pide la siguiente.",
         {"cooldown": ("add", -1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        ("ligera", 5, ["persiguen", "remate", "reabrir"], ["frenesi"], "Ráfaga ligera",
         "Menos fuerza en cada tajo y menos aliento en cada ráfaga.",
         {"potencia": (P, 0.625), "potencia_coste": (P, 0.375)}),
    ],
    # PUÑALADA CERTERA (24/11): base 240 %, un tajo (dos con dos dagas), sangrado 55 % y 2a herida si critea 30 %.
    "punalada": [
        # Nv2: critico o sangre
        ("punto_debil", 2, [], ["herida_abierta"], "Punto débil",
         "Sabes dónde mirar antes de clavar.",
         {"crit_extra": ("add", 0.2), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("herida_abierta", 2, [], ["punto_debil"], "Herida abierta",
         "La hoja no sale limpia: sale arrastrando.",
         {"efectos_prob_mult": ("set", 1.651), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        # Nv3, lado del critico
        ("hasta_el_mango", 3, ["punto_debil"], ["por_la_espalda"], "Hasta el mango",
         "Cuando entra bien, no te paras a medias.",
         {"crit_dano_mult": ("set", 1.3), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("por_la_espalda", 3, ["punto_debil"], ["hasta_el_mango"], "Por la espalda",
         "Donde no mira, no se defiende.",
         {"extra_espalda": ("add", 0.3), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        # Nv3, lado de la sangre (Arteria -> Desangrar, el combo del jefe)
        ("arteria", 3, ["herida_abierta"], ["mano_segura"], "Arteria",
         "Buscas la vena gorda, la que no para.",
         {"efectos_cargas_extra": ("set", 1), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("mano_segura", 3, ["herida_abierta"], ["arteria"], "Mano segura",
         "Ni rápida ni bonita: segura.",
         {"infalible": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        # Nv4: desde cualquiera de los cuatro del nivel 3
        ("asesinato", 4, ["hasta_el_mango", "por_la_espalda"], ["desangrar"], "Asesinato",
         "A los que ya se tambalean no les das tiempo a levantarse.",
         {"bonus_vida_baja": ("set", 0.4), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        ("desangrar", 4, ["arteria", "mano_segura"], ["asesinato"], "Desangrar",
         "Hurgas en lo que ya estaba abierto, y todo lo que lleva dentro vuelve a escocer.",
         # (30/11, el jefe) ya NO gasta el sangrado: AVIVA todos sus DoT (Combatant.avivar_dots); a cambio la Puñalada pega
         # x0,75 (la rama de DoT; la de Asesinato, el golpe gordo). Tras la tanda (DoT corto: -25 % contra el jefe) el jefe NO
         # quiso subir el golpe sino lo avivado: x1,4 SOLO al avivar con la habilidad (los ticks no, que ya hay runas de sangrado).
         # Con eso seguia -23 % contra el jefe (pesaba el x0,75): el golpe a x0,9 (tanda avivar2_daga).
         {"aviva_dots": ("set", True), "aviva_mult": ("set", 1.4), "dano_mult": ("mult", 0.9), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        # Nv5: desde cualquiera de los dos del nivel 4
        ("ejecucion", 5, ["asesinato"], ["golpe_y_fuera"], "Ejecución",
         "Uno menos, y la mano ya está lista para el siguiente.",
         {"recarga_al_matar": ("set", True), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("golpe_y_fuera", 5, ["desangrar"], ["ejecucion"], "Golpe y fuera",
         "Clavas, sueltas y ya no estás.",
         {"se_aparta": ("add", 40.0), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
    ],
    # DESAPARECER (24/11): base una puñalada del 60 % a cada enemigo a 64 px, Sigilo 3 turnos, 34 EN, enfriamiento 5.
    "desaparecer": [
        # Nv2: mas nube o puñalada a fondo (su contrario)
        ("nube_grande", 2, [], ["a_fondo"], "Nube más grande",
         "Más humo, más sitio donde perderte.",
         {"forma_radio": ("add", 21.0), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("a_fondo", 2, [], ["nube_grande"], "Puñalada a fondo",
         "Menos gente alrededor, pero a cada uno se la clavas entera.",
         {"forma_radio": ("add", -16.0), "potencia": (P, 1.5), "potencia_coste": (P, 1.0)}),
        # Nv3, lado de la nube
        ("humo_espeso", 3, ["nube_grande"], ["humo_todos"], "Humo espeso",
         "El humo no se va: se queda pegado al suelo y a los ojos.",
         {"nube_turnos": ("set", 2), "nube_estado": ("set", CEGUERA), "nube_prob": ("set", 0.7),
          "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
        ("humo_todos", 3, ["nube_grande"], ["humo_espeso"], "Humo para todos",
         "Nadie dijo que la nube fuera solo tuya.",
         {"oculta_aliados_turnos": ("set", 2), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
        # Nv3, lado de la puñalada
        ("salir_sombras", 3, ["a_fondo"], ["escabullirse"], "Salir de las sombras",
         "Lo primero que ven es la hoja.",
         {"sigilo_golpe": ("set", 0.3), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("escabullirse", 3, ["a_fondo"], ["salir_sombras"], "Escabullirse",
         "Cuando el humo se aclara, ya no estás donde te dejaron.",
         {"se_mueve": ("add", 60.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        # Nv4: desde cualquiera de los cuatro
        ("desvio", 4, ["humo_espeso", "humo_todos"], ["pies_niebla"], "Desvío",
         "Te buscaban a ti. Ya no se acuerdan de por qué.",
         {"desvia_amenaza": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("pies_niebla", 4, ["salir_sombras", "escabullirse"], ["desvio"], "Pies en la niebla",
         "Entre el humo, cada paso cae donde no miran.",
         {"sigilo_esquiva": ("set", 0.15), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        # Nv5: desde cualquiera de los dos
        ("sombra_larga", 5, ["desvio"], ["recarga"], "Sombra larga",
         "Te cuesta más salir que entrar.",
         {"efectos_turnos_extra": ("set", 1), "cooldown": ("add", 1), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("recarga", 5, ["pies_niebla"], ["sombra_larga"], "Recarga en las sombras",
         "Mientras nadie te ve, recuperas el aliento.",
         {"sigilo_energia": ("set", 0.08), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ],
    # OPORTUNISTA (24/11): el SALTO (70 %, +30 % de critico) es lo que sube su arbol; los SEGUIMIENTOS son un basico al
    # 75 % FIJO (el jefe: escalan con el basico), salvo Entrar a fondo. 5 entradas a 150 px, 44 EN (dual 60), enfr. 6.
    "oportunista": [
        ("mas_huecos", 2, [], ["entrar_fondo"], "Más huecos",
         "Cada vez ves más sitios por donde colarte.",
         {"oport_usos": ("set", 8), "cooldown": ("add", 1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        ("entrar_fondo", 2, [], ["mas_huecos"], "Entrar a fondo",
         "Entras menos veces, pero cuando entras no vuelves con las manos vacías.",
         {"oport_usos": ("set", 4), "oport_seguimiento": ("set", 1.0), "potencia": (P, 1.0), "potencia_coste": (P, 1.0)}),
        ("ojo_halcon", 3, ["mas_huecos"], ["critico_cadena"], "Ojo de halcón",
         "Ves el hueco desde más lejos.",
         {"oport_alcance": ("set", 200.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
        ("critico_cadena", 3, ["mas_huecos"], ["ojo_halcon"], "Crítico en cadena",
         "Un buen golpe te abre el siguiente hueco.",
         {"oport_cadena": ("set", 3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
        ("llegar_matando", 3, ["entrar_fondo"], ["desequilibrar"], "Llegar matando",
         "El primer golpe es el que más duele.",
         {"potencia": (P, 1.25), "potencia_coste": (P, 1.0)}),
        ("desequilibrar", 3, ["entrar_fondo"], ["llegar_matando"], "Desequilibrar",
         "Caes encima y le dejas sin pies.",
         {"estado_golpe": ("set", VULNERABLE), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 1),
          "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("sin_rastro", 4, ["llegar_matando", "desequilibrar"], ["aprovechado"],
         "Sin dejar rastro", "Entras, cortas y te vuelves sombra.",
         {"oport_oculto": ("set", 1), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("aprovechado", 4, ["ojo_halcon", "critico_cadena"], ["sin_rastro"],
         "Aprovechado", "Lo que otros abren, tú lo cobras.",
         {"oport_energia": ("set", 0.04), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("salto_largo", 5, ["aprovechado"], ["entrar_dos"], "Salto largo",
         "Ninguna espalda queda demasiado lejos.",
         {"forma_rango": ("add", 50.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
        ("entrar_dos", 5, ["sin_rastro"], ["salto_largo"], "Entrar los dos",
         "Las dos hojas entran por el mismo hueco.",
         {"oport_dual_entero": ("set", True), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ],
    # FILO EMPONZOÑADO (24/11): no pega; su "daño" es la FUERZA DEL VENENO (imbue_fuerza, donde va la potencia). Impregna 5
    # ataques, prob. base 70 % (con Destreza), el tipo y las dosis por el tier del arma, 36 EN, enfriamiento 5.
    "filo_emponzonado": [
        ("agarra_mejor", 2, [], ["mas_usos"], "Agarra mejor",
         "Lo dejas secar un momento más y ya no se va con el primer golpe.",
         {"imbue_prob": ("set", 0.85), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        ("mas_usos", 2, [], ["agarra_mejor"], "Más usos",
         "Más frasco en el filo, para más golpes.",
         {"imbue_usos": ("set", 8), "cooldown": ("add", 1), "potencia": (P, 0.125), "potencia_coste": (P, 1.0)}),
        ("dosis_cargadas", 3, ["agarra_mejor"], ["veneno_fuerte"], "Dosis cargadas",
         "Cada corte deja más veneno dentro.",
         {"imbue_peldano": ("set", 1), "potencia": (P, 0.125), "potencia_coste": (P, 1.0)}),
        ("veneno_fuerte", 3, ["agarra_mejor"], ["dosis_cargadas"], "Veneno fuerte",
         "Un frasco más turbio que el anterior.",
         # (30/11, tanda veneno_tramos2) se llevaba TODO el presupuesto: la mitad, como los demas
         {"potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("compartir", 3, ["mas_usos"], ["mano_rapida"], "Compartir el frasco",
         "Sobra veneno: que lo pruebe también el de al lado.",
         {"imbue_comparte_usos": ("set", 3), "potencia": (P, 0.125), "potencia_coste": (P, 1.0)}),
        ("mano_rapida", 3, ["mas_usos"], ["compartir"], "Mano rápida",
         "Destapas, untas y tapas sin mirar.",
         {"cooldown": ("add", -1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        ("acido", 4, ["compartir", "mano_rapida"], ["ponzona_sangre"], "Ácido",
         "No solo envenena: también se come la armadura.",
         {"imbue_acido": ("set", 0.04), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        ("ponzona_sangre", 4, ["dosis_cargadas", "veneno_fuerte"], ["acido"], "Ponzoña y sangre",
         "Por una herida abierta, el veneno corre más deprisa.",
         {"imbue_con_sangre": ("set", 0.15), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        ("toxina", 5, ["ponzona_sangre"], ["senal", "veneno_vivo"], "Toxina que revienta",
         "Cuando ya no cabe más veneno, sale todo de golpe.",
         {"imbue_revienta": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
        ("senal", 5, ["acido"], ["toxina", "veneno_vivo"], "Señal del veneno",
         "Sabes quién va a caer, y eso te da aire.",
         {"imbue_senal": ("set", 0.05), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
        # (30/11, el jefe) VENENO VIVO: cada golpe a un envenenado le AVIVA el veneno (una vez por turno tuyo a cada uno).
        ("veneno_vivo", 5, ["acido"], ["toxina", "senal"], "Veneno vivo",
         "Cada corte despierta el veneno que ya llevaba dentro.",
         {"imbue_aviva": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ],
}

# (26/11, el jefe) LO QUE ALARGA PAGA: los nodos que alargan un estado/postura llevan +1 de espera (Sombra larga, Herida que
# se abre, Marca larga, Llegar cubierto, Guardia que no cae), y Mas usos / Mas huecos suben a 8 con +1 de espera.
# ============================================================
#  EL ESTOQUE (25/11)
# ============================================================
CORROSION = 17   # -25 % de la defensa plana de la armadura, 3 turnos (StatusEffects)
NV3_ESTOCADA = ["corazon", "empunadura", "lanza_larga", "ensartar"]
NV4_ESTOCADA = ["herida_se_abre", "desequilibrio", "grieta"]

# ESTOCADA PENETRANTE (25/11, cerrado con el jefe): de serie una linea fina (8 x 99 px) que pega ENTERA, una vez, a todos los
# que toca (ya atraviesa: el jefe la deja asi), 180 %, ignora un 20 % mas de defensa, 30 % de Vulnerable por golpe; 46 EN.
# Las 12 ideas que marco: en los niveles 4 y 5 se elige una de TRES.
ARBOLES["estocada_penetrante"] = [
    # Nv2: a uno (armadura) o a varios (linea ancha)
    ("sin_armadura", 2, [], ["atravesar"], "Sin armadura",
     "Por debajo de la placa siempre hay un hueco.",
     {"penetracion_extra": ("add", 0.25), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("atravesar", 2, [], ["sin_armadura"], "Atravesar",
     "La punta no se para en el primero.",
     {"forma_ancho": ("add", 16.0), "golpes_extra_por_enemigo": ("set", 1.0), "golpes_extra_max": ("set", 6),
      "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    # Nv3, lado de la armadura: el critico
    ("corazon", 3, ["sin_armadura"], ["empunadura"], "Corazón",
     "Apuntas a lo que late.",
     {"crit_extra": ("add", 0.25), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("empunadura", 3, ["sin_armadura"], ["corazon"], "Hasta la empuñadura",
     "Cuando entra, entra entera.",
     {"crit_dano_mult": ("set", 1.3), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    # Nv3, lado de la linea
    ("lanza_larga", 3, ["atravesar"], ["ensartar"], "Lanza larga",
     "El brazo estirado llega donde no te esperan.",
     {"forma_radio": ("add", 40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("ensartar", 3, ["atravesar"], ["lanza_larga"], "Ensartar",
     "Uno detrás de otro, como cuentas en un hilo.",
     {"bonus_tras_primero": ("set", 0.15), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    # Nv4: desde cualquiera de los cuatro, una de TRES
    ("herida_se_abre", 4, ["empunadura", "ensartar"], ["desequilibrio", "grieta"], "Herida que se abre",
     "El agujero no se cierra solo.",
     {"efectos_prob_mult": ("set", 2.0), "efectos_turnos_enemigo": ("set", 2), "cooldown": ("add", 1), 
      "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("desequilibrio", 4, ["corazon", "empunadura"], ["herida_se_abre", "grieta"], "Desequilibrio",
     "Cuando entra bien, el otro tarda en recomponerse.",
     {"retrasa_si_critico": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("grieta", 4, ["lanza_larga", "ensartar"], ["herida_se_abre", "desequilibrio"], "Grieta",
     "Donde entra la punta, la coraza ya no cierra igual.",
     {"estado_golpe": ("set", CORROSION), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 3),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    # Nv5: desde cualquiera de los tres, una de TRES
    ("estocada_doble", 5, ["desequilibrio"], ["a_fondo", "remate"], "Estocada doble",
     "Sacas y vuelves a entrar antes de que se den cuenta.",
     {"golpes_min": ("add", 1), "golpes_max": ("add", 1), "golpe_siguiente_mult": ("set", 0.5),
      "dano_mult": ("mult", 1.0 / 1.5), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("a_fondo", 5, ["grieta", "herida_se_abre"], ["estocada_doble", "remate"], "A fondo",
     "Todo el cuerpo detrás de la punta.",
     {"acercarse": ("add", 50.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("remate", 5, ["desequilibrio", "herida_se_abre"], ["estocada_doble", "a_fondo"], "Remate",
     "Al que ya cae, la última, y bien puesta.",
     {"bonus_vida_baja": ("set", 0.4), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
]

GUARDIA_LEIDA = 77   # (25/11) -5 % de esquiva por carga, hasta 3, 2 turnos (StatusEffects)

# FINTAS (25/11, cerrado con el jefe): de serie cono 60 grados x 69 px, golpes REPARTIDOS uno a cada uno, 2 + 0,7 por enemigo
# de mas, 120 %, sin estados, 44 EN. ACOSO destaca a uno (+20 %: 3 golpes a 0,93 de forma); ABANICO, a varios.
NV3_FINTAS = ["buscar_hueco", "ultima_estocada", "mas_fintas", "brazo_largo_f", "ninguno_se_libra"]
ARBOLES["fintas"] = [
    ("acoso", 2, [], ["abanico"], "Acoso",
     "Si solo hay uno, no le dejas respirar.",
     {"golpes_si_uno": ("set", 1), "dano_mult": ("mult", 0.93), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("abanico", 2, [], ["acoso"], "Abanico",
     "La punta va y viene, y de lado también se entra.",
     {"forma_apertura": ("add", 50.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("buscar_hueco", 3, ["acoso"], ["ultima_estocada"], "Buscar el hueco",
     "Cada finta te enseña un poco más por dónde entrar.",
     {"golpe_creciente": ("set", 0.1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("ultima_estocada", 3, ["acoso"], ["buscar_hueco"], "Última estocada",
     "Todo lo de antes era para esta.",
     {"ultimo_golpe_mult": ("set", 1.5), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("mas_fintas", 3, ["abanico"], ["brazo_largo_f", "ninguno_se_libra"], "Más fintas",
     "Cuantos más hay delante, más rápido va la mano.",
     {"golpes_extra_por_enemigo": ("set", 1.0), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("brazo_largo_f", 3, ["abanico"], ["mas_fintas", "ninguno_se_libra"], "Brazo largo",
     "Un palmo más de acero es un palmo más de ventaja.",
     {"forma_radio": ("add", 26.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("ninguno_se_libra", 3, ["abanico"], ["mas_fintas", "brazo_largo_f"], "Ninguno se libra",
     "A cada uno, por lo menos, su recuerdo.",
     {"golpe_a_cada_uno": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("finta_enganosa", 4, ["buscar_hueco", "ultima_estocada"], ["leer_guardia"], "Finta engañosa",
     "Mira la punta, y la punta no está donde mira.",
     {"estado_golpe": ("set", VULNERABLE), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 1),
      "estado_golpe_solo_principal": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("leer_guardia", 4, ["mas_fintas", "brazo_largo_f", "ninguno_se_libra"], ["finta_enganosa"], "Leer la guardia",
     "Cada finta te enseña cómo se cubre.",
     {"estado_golpe": ("set", GUARDIA_LEIDA), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 2),
      "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("ritmo_f", 5, ["leer_guardia"], ["respiracion"], "Ritmo",
     "El brazo ya no espera a que se lo pidas.",
     {"cooldown": ("add", -1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("respiracion", 5, ["finta_enganosa"], ["ritmo_f"], "Respiración",
     "Cuando entra limpia, el aire vuelve solo.",
     {"energia_por_critico": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]

# DANZA DE ACERO (25/11, cerrado con el jefe): de serie avance por una linea 119 x 20 px, 3 estocadas del 65 % + 0,7 por
# enemigo de mas, repartidas EN ORDEN al pasar, Presteza 2 t, 46 EN. CUARTO TIEMPO destaca a uno (+20 %: 4 estocadas a
# 1,051 de forma); DANZA ANCHA, a varios.
NV3_DANZA = ["compas", "remate_baile", "danza_larga", "baile_alimenta"]
ARBOLES["danza_de_acero"] = [
    ("cuarto_tiempo", 2, [], ["danza_ancha"], "Cuarto tiempo",
     "Donde la danza acababa, tú sigues.",
     {"golpes_si_uno": ("set", 1), "dano_mult": ("mult", 1.051),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("danza_ancha", 2, [], ["cuarto_tiempo"], "Danza ancha",
     "Los brazos abiertos, la punta en todas partes.",
     {"forma_ancho": ("add", 16.0), "golpes_extra_por_enemigo": ("set", 1.0), "golpes_extra_max": ("set", 6),
      "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("compas", 3, ["cuarto_tiempo"], ["remate_baile"], "Compás",
     "Cada tiempo, un poco más deprisa y un poco más hondo.",
     {"golpe_creciente": ("set", 0.1), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("remate_baile", 3, ["cuarto_tiempo"], ["compas"], "Remate del baile",
     "Toda danza tiene un final, y este duele.",
     {"ultimo_golpe_mult": ("set", 1.5), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("danza_larga", 3, ["danza_ancha"], ["baile_alimenta"], "Danza larga",
     "La música dura más que ellos.",
     {"forma_radio": ("add", 41.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("baile_alimenta", 3, ["danza_ancha"], ["danza_larga"], "Baile que alimenta",
     "Cada pareja nueva te devuelve el aliento.",
     {"energia_por_enemigo": ("set", 0.03), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("herida_cruz", 4, ["compas", "remate_baile"], ["sin_guardia"], "Herida en cruz",
     "Al último le dejas la marca de todo el baile.",
     {"estado_al_ultimo": ("set", VULNERABLE), "estado_al_ultimo_turnos": ("set", 2),
      "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("sin_guardia", 4, ["danza_larga", "baile_alimenta"], ["herida_cruz"], "Sin guardia",
     "Bailando entre ellos, no hay escudo que se quede quieto.",
     {"quita_guardia": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("ritmo_d", 5, ["sin_guardia"], ["bailar_esquivando"], "Ritmo",
     "El cuerpo ya se sabe los pasos.",
     {"cooldown": ("add", -1), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("bailar_esquivando", 5, ["herida_cruz"], ["ritmo_d"], "Bailar esquivando",
     "Acabas el baile sin dejar dónde golpearte.",
     {"capa_esquiva": ("set", 0.2), "capa_esquiva_turnos": ("set", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]


# EN GUARDIA (25/11, cerrado con el jefe): postura, no pega (la contra es TU BASICO, que ya sube con su arbol). Lo que sube
# cada nivel es su CAPA DE ESQUIVA (evasion_bonus; Combatant.capas_esquiva): 20 % de serie, +2 por nivel hasta el 5
# (28 %) y +1 por nivel en la linea (39 % en el 16). De serie la barra al 50 % y la habilidad quita tu velocidad de mas.
# 9 nodos (el jefe: "vale con 9"): el nivel 5, uno solo.
def capa_guardia(nv):
    return round(0.20 + 0.02 * (min(nv, 5) - 1) + 0.01 * max(0, nv - 5), 4)


EXTRA_LINEA["en_guardia"] = lambda nv: {"evasion_bonus": ("set", capa_guardia(nv))}
NV3_GUARDIA = ["ojos_espalda", "reto", "riposte_perfecto", "salir_al_paso"]
ARBOLES["en_guardia"] = [
    ("guardia_alta", 2, [], ["guardia_paciente"], "Guardia alta",
     "La punta arriba y el cuerpo detrás: poco que tocar.",
     {"evasion_bonus": ("set", capa_guardia(2)), "guardia_capa_extra": ("set", 0.08), "potencia_coste": (P, 1.0)}),
    ("guardia_paciente", 2, [], ["guardia_alta"], "Guardia paciente",
     "No tienes prisa. Que vengan ellos.",
     {"evasion_bonus": ("set", capa_guardia(2)), "guardia_spd_mult": ("set", 0.35), "potencia_coste": (P, 1.0)}),
    ("ojos_espalda", 3, ["guardia_alta"], ["reto"], "Ojos en la espalda",
     "No hace falta verlo venir para saber que viene.",
     {"evasion_bonus": ("set", capa_guardia(3)), "guardia_todos_lados": ("set", True), "potencia_coste": (P, 1.0)}),
    ("reto", 3, ["guardia_alta"], ["ojos_espalda"], "Reto",
     "La punta les señala, y no saben decir que no.",
     {"evasion_bonus": ("set", capa_guardia(3)), "guardia_reto": ("set", True), "potencia_coste": (P, 1.0)}),
    ("riposte_perfecto", 3, ["guardia_paciente"], ["salir_al_paso"], "Riposte perfecto",
     "Al que falla, se le contesta bien.",
     {"evasion_bonus": ("set", capa_guardia(3)), "guardia_contra_critico": ("set", True), "potencia_coste": (P, 1.0)}),
    ("salir_al_paso", 3, ["guardia_paciente"], ["riposte_perfecto"], "Salir al paso",
     "Si no llega a ti, vas tú a él. Solo un paso.",
     {"evasion_bonus": ("set", capa_guardia(3)), "guardia_paso": ("set", 40.0), "potencia_coste": (P, 1.0)}),
    ("respiro", 4, ["ojos_espalda", "reto"], ["paciencia_g"], "Respiro",
     "Cada golpe que no llega es aire que te queda.",
     {"evasion_bonus": ("set", capa_guardia(4)), "guardia_respiro": ("set", 0.05), "potencia_coste": (P, 1.0)}),
    ("paciencia_g", 4, ["riposte_perfecto", "salir_al_paso"], ["respiro"], "Paciencia",
     "Cada golpe que esquivas te enseña dónde devolverlo.",
     {"evasion_bonus": ("set", capa_guardia(4)), "guardia_paciencia": ("set", True), "potencia_coste": (P, 1.0)}),
    ("guardia_no_cae", 5, ["respiro", "paciencia_g"], [], "Guardia que no cae",
     "Bajas la punta, pero el cuerpo todavía no se ha enterado.",
     {"evasion_bonus": ("set", capa_guardia(5)), "guardia_no_cae": ("set", True), "cooldown": ("add", 1), "potencia_coste": (P, 1.0)}),
]


# PASO LIGERO (25/11, cerrado con el jefe): de serie paso de 60 px a donde apuntas (atraviesa cuerpos), estocada del 70 % a
# UNO (antes o despues del paso, ver plan_paso), Presteza 3 t, 34 EN, enfr 4. Lo que sube por nivel, la estocada.
PRESTEZA = 13
NV3_PASO = ["ida_vuelta", "esquiva_paso", "pasar_cortando", "encadenar"]
ARBOLES["paso_ligero"] = [
    ("paso_largo", 2, [], ["al_costado"], "Paso largo",
     "Dos pasos donde otros dan uno.",
     {"forma_rango": ("add", 40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("al_costado", 2, [], ["paso_largo"], "Al costado",
     "Nadie se cubre de lado.",
     {"extra_costado": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("ida_vuelta", 3, ["paso_largo"], ["esquiva_paso"], "Ida y vuelta",
     "Entras, pinchas y ya no estás.",
     {"vuelve": ("set", True), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("esquiva_paso", 3, ["paso_largo"], ["ida_vuelta"], "Esquiva en el paso",
     "El cuerpo sigue moviéndose aunque los pies paren.",
     {"capa_esquiva": ("set", 0.2), "capa_esquiva_turnos": ("set", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("pasar_cortando", 3, ["al_costado"], ["encadenar"], "Pasar cortando",
     "El que se cruza en el camino también se lleva lo suyo.",
     {"corte_al_pasar": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("encadenar", 3, ["al_costado"], ["pasar_cortando"], "Encadenar",
     "El paso no acaba: empieza lo siguiente.",
     {"descuento_siguiente": ("set", 0.2), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("presteza_mayor", 4, ["pasar_cortando", "encadenar"], ["paso_despista"], "Presteza mayor",
     "Los pies ya no esperan a la cabeza.",
     {"efectos_mult_de": ("add", {PIES_LIGEROS: 1.4}), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("paso_despista", 4, ["ida_vuelta", "esquiva_paso"], ["presteza_mayor"], "Paso que despista",
     "Cuando te buscan, ya no estás donde mirabas.",
     {"amenaza_tras_usar": ("set", 0.5), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("recobrar_aliento", 5, ["presteza_mayor"], ["paso_guardia"], "Recobrar aliento",
     "Si no hay a quien pinchar, al menos respiras.",
     {"energia_sin_golpe": ("set", 0.1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("paso_guardia", 5, ["paso_despista"], ["recobrar_aliento"], "Paso de guardia",
     "Acabas el paso con la punta arriba.",
     {"guardia_si_no_golpea": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
]

# PUNZADA AL NERVIO (25/11, cerrado con el jefe): de serie linea 79 px SOLO AL PRIMERO, 1 golpe del 90 % y, si acierta, dos
# tiradas: Debil 80 % (ataque x0,80, 3 t) y Lento 60 % (barra x0,75, 3 t). 42 EN, enfr 4. TEMBLOR: -10 puntos de critico
# (el jefe); CADENA NERVIOSA: el salto, al 50 % de daño y de probabilidad (el jefe).
LENTO = 3
DEBIL = 4
MARCA = 15
NV3_PUNZADA = ["temblor", "pulso_firme", "clavado"]
NV4_PUNZADA = ["cadena_nerviosa", "atravesar_p", "larga_p"]
ARBOLES["punzada_al_nervio"] = [
    ("nervio_brazo", 2, [], ["nervio_pierna"], "Nervio del brazo",
     "Un pinchazo en el hombro y el brazo ya no responde igual.",
     {"estado_stat_mult": ("add", {"atk_mult": 0.65}), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("nervio_pierna", 2, [], ["nervio_brazo"], "Nervio de la pierna",
     "Detrás de la rodilla, donde la pierna se olvida de andar.",
     {"estado_stat_mult": ("add", {"spd_mult": 0.60}), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("temblor", 3, ["nervio_brazo"], ["pulso_firme", "clavado"], "Temblor",
     "La mano tiembla, y la que tiembla no acierta donde duele.",
     {"debil_quita_critico": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("pulso_firme", 3, ["nervio_brazo", "nervio_pierna"], ["temblor", "clavado"], "Pulso firme",
     "Si sabes dónde está el nervio, no fallas el nervio.",
     {"efectos_prob_de": ("add", {NERVIO_TOCADO: 1.0}), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("clavado", 3, ["nervio_pierna"], ["temblor", "pulso_firme"], "Clavado",
     "La pierna que no anda tampoco se aparta.",
     {"enraiza_si_lento": ("set", 0.30), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("cadena_nerviosa", 4, ["temblor", "pulso_firme"], ["atravesar_p", "larga_p"], "Cadena nerviosa",
     "El calambre no sabe dónde acaba un cuerpo y empieza otro.",
     {"salto_cadena": ("set", 0.5), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("atravesar_p", 4, ["pulso_firme", "clavado"], ["cadena_nerviosa", "larga_p"], "Atravesar",
     "El que está detrás también tiene nervios.",
     {"forma_solo_primero": ("set", False), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("larga_p", 4, ["clavado"], ["cadena_nerviosa", "atravesar_p"], "Línea larga",
     "Más lejos, igual de fino.",
     {"forma_radio": ("add", 36.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("sobre_lo_tocado", 5, ["atravesar_p", "larga_p"], ["mano_segura", "lena_al_caido", "calambre"], "Sobre lo tocado",
     "Donde ya duele, duele más.",
     {"extra_si_tocado": ("set", 0.30), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("mano_segura", 5, ["cadena_nerviosa"], ["sobre_lo_tocado", "lena_al_caido", "calambre"], "Mano segura",
     "No se aparta a tiempo quien no sabe que va hacia él.",
     {"infalible": ("set", True), "potencia": (P, 0.275), "potencia_coste": (P, 1.0)}),
    ("lena_al_caido", 5, ["cadena_nerviosa", "atravesar_p"], ["sobre_lo_tocado", "mano_segura", "calambre"], "Leña al caído",
     "Mientras se recupera, que le peguen todos.",
     {"estado_golpe": ("set", MARCA), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 1),
      "estado_golpe_mult": ("set", 1.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    # (30/11, el jefe) CALAMBRE: la Reverberacion de HSR. El Nervio tocado de esta Punzada: el siguiente golpe que encaje (de
    # quien sea) tira a Aturdirlo 1 turno (base 80 %); si entra, el Nervio tocado se gasta. Desde cualquiera del Nv4. SIN +1 de
    # espera (el jefe: "a cambio del estun pierdes el Lento y lo otro durante el combate, se compensa").
    ("calambre", 5, ["cadena_nerviosa", "atravesar_p", "larga_p"], ["sobre_lo_tocado", "mano_segura", "lena_al_caido"],
     "Calambre", "El siguiente golpe le recorre el nervio entero.",
     {"nervio_calambre": ("set", 0.8), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
]


# AVANCE CUBIERTO (26/11, cerrado con el jefe; estoque + RODELA): de serie carga en linea de 110 px hasta el PRIMERO,
# rodelazo 90 % (golpe 0, con tu Defensa, aturde 20 %) y estocada 200 % (golpe 1, con tu arma, +20 % de defensa ignorada),
# en guardia 1 turno, 58 EN, enfr 5. Arriba la ESTOCADA (llegar y pinchar), abajo el ESCUDO (controlar).
ATURDIDO = 7
NV3_AVANCE = ["peso_carrera", "abrir_guardia", "arrollar", "retar"]
ARBOLES["avance_cubierto"] = [
    ("carrera_larga", 2, [], ["rodelazo_aturde"], "Carrera larga",
     "Lo que se aleja también se alcanza.",
     {"forma_radio": ("add", 40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("rodelazo_aturde", 2, [], ["carrera_larga"], "Rodelazo que aturde",
     "El canto de la rodela, justo en la sien.",
     {"efectos_prob_de": ("add", {ATURDIDO: 0.45}), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("peso_carrera", 3, ["carrera_larga"], ["abrir_guardia"], "Peso de la carrera",
     "Todo lo que corres llega en la punta.",
     {"carga_peso_max": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("abrir_guardia", 3, ["carrera_larga"], ["peso_carrera"], "Abrirle la guardia",
     "La rodela le aparta el arma; la punta entra sola.",
     {"escudo_abre_critico": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("arrollar", 3, ["rodelazo_aturde"], ["retar"], "Arrollar",
     "Lo que se pone delante de la rodela, se aparta.",
     {"forma_escudo_largo": ("set", 40.0), "tiron": ("set", -18.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("retar", 3, ["rodelazo_aturde"], ["arrollar"], "Reto",
     "Después de eso, solo tiene ojos para ti.",
     {"reto_turnos": ("set", 2), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    # Nv4: desde cualquiera de los cuatro, una de dos. ESTOCADA DOBLE: una estocada mas al 50 % (100 % del Ataque) y todo
    # x290/390 para que no suba el daño (como la de la Estocada penetrante: mas golpes, mismo daño).
    ("doble_estocada", 4, ["peso_carrera", "abrir_guardia"], ["escudo_devuelve"], "Estocada doble",
     "Sacas y vuelves a entrar antes de que se den cuenta.",
     {"golpes_min": ("add", 1), "golpes_max": ("add", 1), "mults_golpe": ("add", [1.0]),
      "dano_mult": ("mult", 290.0 / 390.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("escudo_devuelve", 4, ["arrollar", "retar"], ["doble_estocada"], "Escudo que devuelve",
     "Llegas con la rodela arriba y con ganas de contestar.",
     {"escudo_contra_extra": ("set", 0.35), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("llegar_cubierto", 5, ["doble_estocada", "escudo_devuelve"], [], "Llegar cubierto",
     "Entras, pinchas, y la rodela no baja.",
     {"guardia_turnos_extra": ("set", 1), "cooldown": ("add", 1), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
]


# ======================================================================== LA ESPADA CORTA (26/11, cerrada con el jefe)
NV3_QUEBR = ["romper_guardia", "quebrar_armadura", "hueco_abierto", "abrir_a_todos", "exponer_mas"]
NV4_QUEBR = ["desequilibrio_q", "aprovechar_hueco", "mano_rapida_q"]
# TAJO QUEBRANTADOR: de serie cono 100 x 69, 200 %, Vulnerable 35 % por golpe, 48 EN, enfr 5. Arriba rematar a UNO, abajo
# abrir al GRUPO.
ARBOLES["tajo_quebrantador"] = [
    ("tajo_a_fondo", 2, [], ["barrido_ancho"], "Tajo a fondo",
     "Menos ancho, más hondo.",
     {"forma_apertura": ("set", 60.0), "forma_radio": ("add", 30.0), "dano_mult": ("mult", 1.1),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("barrido_ancho", 2, [], ["tajo_a_fondo"], "Barrido ancho",
     "El tajo abre a todos los que tiene delante.",
     {"forma_apertura": ("set", 150.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("romper_guardia", 3, ["tajo_a_fondo"], ["quebrar_armadura", "hueco_abierto"], "Romper la guardia",
     "Lo que ya está abierto, se termina de abrir.",
     {"extra_si_estado": ("set", VULNERABLE), "extra_si_estado_mult": ("set", 0.4),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("quebrar_armadura", 3, ["tajo_a_fondo"], ["romper_guardia", "hueco_abierto"], "Quebrar armadura",
     "El filo no rodea la placa: la parte.",
     {"penetracion_extra": ("add", 0.25), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("hueco_abierto", 3, ["tajo_a_fondo"], ["romper_guardia", "quebrar_armadura"], "Hueco abierto",
     "Por donde ya ha entrado una vez, entra mejor.",
     {"crit_si_estado": ("set", VULNERABLE), "crit_si_estado_extra": ("set", 0.25),
      "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("abrir_a_todos", 3, ["barrido_ancho"], ["exponer_mas"], "Abrir a todos",
     "Ninguno de los que alcanza se queda con la guardia entera.",
     {"efectos_prob_mult": ("set", 2.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("exponer_mas", 3, ["barrido_ancho"], ["abrir_a_todos"], "Exponer más",
     "La herida que deja es más ancha que la que hace.",
     {"efectos_mult_de": ("add", {VULNERABLE: 0.70}), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("desequilibrio_q", 4, ["romper_guardia", "hueco_abierto"], ["aprovechar_hueco", "mano_rapida_q"], "Desequilibrio",
     "Cuando entra bien, el otro tarda en recomponerse.",
     {"retrasa_si_critico": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("aprovechar_hueco", 4, ["abrir_a_todos", "exponer_mas"], ["desequilibrio_q", "mano_rapida_q"], "Aprovechar el hueco",
     "Cada guardia que abres te da aire.",
     {"energia_por_estado": ("set", 0.05), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_q", 4, ["quebrar_armadura", "abrir_a_todos"], ["desequilibrio_q", "aprovechar_hueco"], "Mano rápida",
     "El tajo vuelve antes a la mano.",
     {"cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    ("desarmar_guardia", 5, NV4_QUEBR, [], "Desarmar la guardia",
     "Lo que tenía levantado para pararte, ya no lo tiene.",
     {"quita_guardia": ("set", True), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]

# (26/11, tras la tanda munecos_espada) AJUSTES: Tercer tajo x0,9 sin presupuesto, Filo que sangra 0,25, Mas tajos 0,125, Brazo
# largo 0,25, Tajo a fondo x1,1, Mano rapida sin presupuesto (recargar antes ya es daño), Sobre lo marcado +30 %.
# DOBLE TAJO: de serie cono 130 x 69, 2 tajos de 120 % a TODOS los del cono + 0,7 por enemigo de mas, 46 EN, enfr 4.
NV3_DOBLE = ["remate_combo", "filo_fino", "abanico_d", "brazo_largo_d"]
ARBOLES["doble_tajo"] = [
    ("tercer_tajo", 2, [], ["mas_tajos"], "Tercer tajo",
     "Con uno solo delante, sobra tiempo para otro.",
     {"golpes_si_uno": ("set", 1), "dano_mult": ("mult", 0.9), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    ("mas_tajos", 2, [], ["tercer_tajo"], "Más tajos",
     "Cuantos más hay delante, más tajos caben.",
     {"golpes_extra_por_enemigo": ("set", 0.7), "potencia": (P, 0.125), "potencia_coste": (P, 1.0)}),
    ("remate_combo", 3, ["tercer_tajo"], ["filo_fino"], "Remate del combo",
     "El último tajo se lleva todo el peso, y si tumba, sigue.",
     {"ultimo_golpe_mult": ("set", 1.5), "golpe_si_mata_ultimo": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("filo_fino", 3, ["tercer_tajo"], ["remate_combo"], "Filo fino",
     "No es más fuerte: es más exacto.",
     {"crit_extra": ("add", 0.2), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("abanico_d", 3, ["mas_tajos"], ["brazo_largo_d"], "Abanico",
     "Los tajos se abren hasta los costados.",
     {"forma_apertura": ("set", 180.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("brazo_largo_d", 3, ["mas_tajos"], ["abanico_d"], "Brazo largo",
     "Un paso más de filo.",
     {"forma_radio": ("set", 95.0), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("filo_sangra", 4, ["remate_combo", "filo_fino"], ["furia_filo"], "Filo que sangra",
     "Los tajos no cierran detrás de sí.",
     {"estado_golpe": ("set", SANGRADO), "estado_golpe_prob": ("set", 0.25), "estado_golpe_turnos": ("set", 3),
      "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("furia_filo", 4, ["abanico_d", "brazo_largo_d"], ["filo_sangra"], "Furia de filo",
     "Cuantos más tiene delante, más rápido va el filo.",
     {"furia_por_enemigo": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("respiracion_d", 5, ["filo_sangra", "furia_filo"], [], "Respiración",
     "Un tajo limpio es un respiro.",
     {"energia_por_critico": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
]

# CAMBIO DE RITMO: de serie linea 79 x 14 que cruzas (avance), 75 %, -1 espera a las demas, 30 EN, enfr 4. De UTILIDAD.
ARBOLES["cambio_de_ritmo"] = [
    ("acelerar", 2, [], ["encadenar_r"], "Acelerar",
     "Rompes el compás y todo llega antes.",
     {"reduce_cooldowns": ("set", 2), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("encadenar_r", 2, [], ["acelerar"], "Encadenar",
     "El cambio de ritmo es el principio de lo siguiente.",
     {"descuento_siguiente": ("set", 0.2), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("carrera_larga_r", 3, ["encadenar_r"], ["ancho_r"], "Carrera larga",
     "Más camino entre un compás y el otro.",
     {"forma_radio": ("set", 120.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("ancho_r", 3, ["acelerar"], ["carrera_larga_r"], "Ancho",
     "El tajo al pasar barre más que la línea.",
     {"forma_ancho": ("set", 28.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("por_la_espalda_r", 4, ["ancho_r"], ["esquivar_cruzar"], "Por la espalda",
     "Al que cruzas lo pillas por donde no mira.",
     {"extra_costado": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("esquivar_cruzar", 4, ["carrera_larga_r"], ["por_la_espalda_r"], "Esquivar al cruzar",
     "Para cuando te buscan, ya no estás donde estabas.",
     {"capa_esquiva": ("set", 0.2), "capa_esquiva_turnos": ("set", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("presteza_r", 5, ["por_la_espalda_r", "esquivar_cruzar"], [], "Presteza",
     "Acabas el compás con los pies todavía ligeros.",
     {"estado_propio": ("set", A_CONTRATIEMPO), "estado_propio_turnos": ("set", 2), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
]

# SEÑALAR EL HUECO: de serie a UNO, 2 cortes de 80 %, Marca 85 % 3 t, 42 EN, enfr 5. Arriba Marca mas FUERTE (y pegarle tu),
# abajo mas LARGA (y que el grupo vaya a por el).
HUECO_SENALADO = 81   # (26/11) el estado con nombre propio de Señalar el hueco (antes, la Marca generica)
NV3_SENALAR = ["sobre_marcado", "ojo_duelista", "a_por_el", "orden_ataque"]
ARBOLES["senalar_el_hueco"] = [
    ("marca_honda", 2, [], ["marca_larga"], "Marca honda",
     "No señala un hueco: señala EL hueco.",
     {"efectos_mult_de": ("add", {HUECO_SENALADO: 1.40}), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("marca_larga", 2, [], ["marca_honda"], "Marca larga",
     "Una marca así no se borra en un momento.",
     {"efectos_turnos_enemigo": ("set", 2), "cooldown": ("add", 1), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("sobre_marcado", 3, ["marca_honda"], ["ojo_duelista"], "Sobre lo marcado",
     "Al que ya está señalado, se le corta sin dudar.",
     {"extra_si_estado": ("set", HUECO_SENALADO), "extra_si_estado_mult": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("ojo_duelista", 3, ["marca_honda"], ["sobre_marcado"], "Ojo de duelista",
     "Ya sabes por dónde entra: ahora entra mejor.",
     {"marca_ojo_critico": ("set", 0.15), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("a_por_el", 3, ["marca_larga"], ["orden_ataque"], "A por él",
     "Cuando todos saben dónde, todos van.",
     {"marca_energia_aliados": ("set", 0.03), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("orden_ataque", 3, ["marca_larga"], ["a_por_el"], "Orden de ataque",
     "El señalado no tiene dónde esconderse.",
     {"marca_orden": ("set", True), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
    ("sin_fallo", 4, ["ojo_duelista", "orden_ataque"], ["paso_al_hueco"], "Sin fallo",
     "El hueco está ahí; no hay forma de no acertarle.",
     {"infalible": ("set", True), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("paso_al_hueco", 4, ["sobre_marcado", "a_por_el"], ["sin_fallo"], "Paso al hueco",
     "Un paso hacia lo que has visto.",
     {"acercarse": ("add", 40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("caza", 5, ["paso_al_hueco"], ["mano_rapida_s", "detonador"], "Caza",
     "Cae el señalado y ya buscas al siguiente.",
     {"recarga_si_cae_marcado": ("set", True), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_s", 5, ["sin_fallo"], ["caza", "detonador"], "Mano rápida",
     "El dedo que señala no se queda quieto.",
     {"cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    # (30/11, el jefe) DETONADOR (el Detonated/Prey de HSR): cada ataque que recibe el señalado, de quien sea (tu incluido),
    # le mete ademas un % de TU ataque con su defensa, una vez por turno de cada atacante (CombatPantalla._detonar_hueco).
    ("detonador", 5, ["sin_fallo", "paso_al_hueco"], ["caza", "mano_rapida_s"], "Detonador",
     "Lo que señalas ya no es un hueco: es una mecha.",
     {"marca_detona": ("set", 0.3), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
]

# CORTE DE TENDONES: de serie cono 150 x 69, 85 %, Lento 80 % + Herida profunda 70 % 3 t, 42 EN, enfr 4. Arriba la FORMA (y
# dejarlos cojos), abajo el DAÑO sobre los cojos.
NV3_TENDON = ["asegurar_corte", "sin_curarse", "al_que_cojea", "desangrar_t"]
ARBOLES["corte_de_tendones"] = [
    ("barrido_bajo", 2, [], ["brazo_largo_t"], "Barrido bajo",
     "Un tajo a ras de suelo, casi en redondo.",
     {"forma_apertura": ("set", 220.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("brazo_largo_t", 2, [], ["barrido_bajo"], "Brazo largo",
     "Un paso más de filo.",
     {"forma_radio": ("set", 95.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("asegurar_corte", 3, ["barrido_bajo"], ["sin_curarse"], "Asegurar el corte",
     "Donde va el filo, el tendón no se escapa.",
     {"efectos_prob_mult": ("set", 1.5), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("sin_curarse", 3, ["barrido_bajo"], ["asegurar_corte"], "Sin poder curarse",
     "Lo que le cierra la herida, se la abre.",
     {"herida_cura_duele": ("set", 0.5), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("al_que_cojea", 3, ["brazo_largo_t"], ["desangrar_t"], "Al que cojea",
     "El que no se puede apartar, se lo come entero.",
     {"extra_si_estado": ("set", DESJARRETADO), "extra_si_estado_mult": ("set", 0.3), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("desangrar_t", 3, ["brazo_largo_t"], ["al_que_cojea"], "Desangrar",
     "Bajo la rodilla hay mucha sangre.",
     {"estado_golpe": ("set", SANGRADO), "estado_golpe_prob": ("set", 0.5), "estado_golpe_turnos": ("set", 3),
      "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("arrodillar", 4, ["asegurar_corte", "sin_curarse"], ["presa_facil", "retroceso_t"], "Arrodillar",
     "Al que ya cojeaba, la pierna se le dobla.",
     {"retrasa_si_estado": ("set", DESJARRETADO), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("presa_facil", 4, ["asegurar_corte", "al_que_cojea"], ["arrodillar", "retroceso_t"], "Presa fácil",
     "El que cojea es el primero al que va todo el mundo.",
     {"presa_facil": ("set", 0.05), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("retroceso_t", 4, ["sin_curarse", "desangrar_t"], ["arrodillar", "presa_facil"], "Retroceso",
     "Cortas y te apartas: que te sigan, si pueden.",
     {"se_aparta": ("add", 40.0), "potencia": (P, 0.875), "potencia_coste": (P, 1.0)}),
    ("clavarlo", 5, ["arrodillar", "presa_facil", "retroceso_t"], [], "Clavarlo",
     "Lo que no puede andar, se queda donde está.",
     {"enraiza_si_lento": ("set", 0.5), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
]


# ======================================================================== LA ESPADA LARGA (27/11, cerrada con el jefe)
# Con escudo MEDIANO es el CABALLERO que protege y manda (Guardia rota, Voto de guardia, Voz de mando); a DOS MANOS (la otra mano
# vacia, WeaponData.agarre_*) el ESPADACHIN (Media espada, Guardia del buey, Corte en cruz). Las 3 compartidas parten su arbol en
# dos RAMAS DE LA MANO ("_rama": escudo / libre, NodoMejora.rama): cada rama solo funciona con su forma de llevar la espada.
ATURDIDO_L = 7
MIEDO = 19
E, L = "escudo", "libre"

# TAJO PESADO: de serie linea 84 x 20 a todos, 275 %, 73 EN, enfr 5.
ARBOLES["tajo_pesado"] = [
    ("golpe_y_escudo", 2, [], ["todo_el_peso"], "Golpe y escudo",
     "Tras el tajo, el canto del escudo.",
     {"_rama": E, "golpes_min": ("add", 1), "golpes_max": ("add", 1), "mults_golpe": ("set", [1.0, 0.5]),
      "escudo_desde_golpe": ("set", 1), "forma_escudo_largo": ("set", 40.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("todo_el_peso", 2, [], ["golpe_y_escudo"], "Todo el peso",
     "Lo que te sobra de aliento, va en la hoja.",
     {"_rama": L, "todo_el_peso": ("set", 0.5), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("ejemplo_a_seguir", 3, ["golpe_y_escudo"], ["aplastar"], "Ejemplo a seguir",
     "Donde golpea el caballero, golpean todos.",
     {"_rama": E, "estado_golpe": ("set", MARCA), "estado_golpe_prob": ("set", 1.0), "estado_golpe_turnos": ("set", 1),
      "estado_golpe_mult": ("set", 1.15), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("aplastar", 3, ["golpe_y_escudo"], ["ejemplo_a_seguir"], "Aplastar",
     "No corta la guardia: la hunde.",
     {"_rama": E, "estado_golpe": ("set", VULNERABLE), "estado_golpe_prob": ("set", 0.35), "estado_golpe_turnos": ("set", 3),
      "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("tajo_largo", 3, ["todo_el_peso"], ["hoja_ancha"], "Tajo largo",
     "Las dos manos alargan el brazo.",
     {"_rama": L, "forma_radio": ("add", 36.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("hoja_ancha", 3, ["todo_el_peso"], ["tajo_largo"], "Hoja ancha",
     "La hoja cae de plano y no deja hueco a los lados.",
     {"_rama": L, "forma_ancho": ("set", 40.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("golpe_que_anima", 4, ["ejemplo_a_seguir", "aplastar"], [], "Golpe que anima",
     "Cuando cae uno, los tuyos respiran.",
     {"_rama": E, "energia_aliados_al_matar": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("onda_del_golpe", 4, ["tajo_largo", "hoja_ancha"], [], "Onda del golpe",
     "El suelo tiembla también a los lados del tajo.",
     {"_rama": L, "salpica_frac": ("set", 0.3), "salpica_radio": ("set", 30.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("grito_de_victoria", 5, ["golpe_que_anima"], [], "Grito de victoria",
     "Uno menos, y todos lo celebran con la hoja.",
     {"_rama": E, "grito_victoria": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("tajo_ascendente", 5, ["onda_del_golpe"], [], "Tajo ascendente",
     "De abajo arriba: lo levanta del suelo.",
     {"_rama": L, "retrasa_golpe": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
]

# TAJO DESARMANTE: de serie cono 90 x 74 a todos, 200 %, Debil 45 % 3 t, 48 EN, enfr 5. Arriba, DESARMADO para las dos ramas.
ARBOLES["tajo_desarmante"] = [
    ("mano_temblorosa", 2, [], ["abanico_l"], "Mano temblorosa",
     "El brazo que tiembla no apunta.",
     {"_rama": E, "mano_temblorosa": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("abanico_l", 2, [], ["mano_temblorosa"], "Abanico",
     "Con las dos manos, el tajo se abre más.",
     {"_rama": L, "forma_apertura": ("set", 140.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("pared", 3, ["mano_temblorosa"], ["debil_largo"], "Pared",
     "Brazos sin fuerza contra un escudo levantado.",
     {"_rama": E, "pared_bloqueo": ("set", 0.05), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("debil_largo", 3, ["mano_temblorosa"], ["pared"], "Débil largo",
     "El brazo tarda en volver.",
     {"_rama": E, "efectos_turnos_enemigo": ("set", 2), "cooldown": ("add", 1), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("brazo_largo_l", 3, ["abanico_l"], ["asegurar_corte_l"], "Brazo largo",
     "Un palmo más de hoja.",
     {"_rama": L, "forma_radio": ("set", 100.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("asegurar_corte_l", 3, ["abanico_l"], ["brazo_largo_l"], "Asegurar el corte",
     "Va al brazo, y al brazo llega.",
     {"_rama": L, "efectos_prob_mult": ("set", 0.75 / 0.45), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("abrir_paso", 4, ["pared", "debil_largo"], [], "Abrir paso",
     "Sin brazo que pare, los tuyos entran.",
     {"_rama": E, "abre_paso": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_l", 4, ["brazo_largo_l", "asegurar_corte_l"], [], "Mano rápida",
     "El tajo vuelve antes a la mano.",
     {"_rama": L, "cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    ("desarmado", 5, ["abrir_paso", "mano_rapida_l"], [], "Desarmado",
     "Al que ya no podía con el arma, se la quitas.",
     {"desarma": ("set", True), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
]

# ESTOCADA MARCIAL: de serie linea 94 x 10 a todos, 190 %, Vulnerable 45 % (x0,70) 3 t, 52 EN, enfr 4.
ARBOLES["estocada_marcial"] = [
    ("hasta_el_fondo", 2, [], ["por_encima"], "Hasta el fondo",
     "La punta no se queda en la piel.",
     {"_rama": E, "efectos_mult_de": ("add", {VULNERABLE: 0.60}), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("por_encima", 2, [], ["hasta_el_fondo"], "Por encima del escudo",
     "Por arriba no hay escudo que valga.",
     {"_rama": L, "penetracion_extra": ("add", 0.25), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("contra_el_que_se_cubre", 3, ["hasta_el_fondo"], [], "Contra el que se cubre",
     "Al que se esconde tras su escudo, se le busca por encima.",
     {"_rama": E, "extra_si_defiende": ("set", 0.3), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("estocada_larga", 3, ["por_encima"], ["ritmo_marcial"], "Estocada larga",
     "Con las dos manos, la punta llega más lejos.",
     {"_rama": L, "forma_radio": ("set", 130.0), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("ritmo_marcial", 3, ["por_encima"], ["estocada_larga"], "Ritmo marcial",
     "Una estocada limpia es aire en los pulmones.",
     {"_rama": L, "energia_por_critico": ("set", 0.10), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("combo_del_caballero", 4, ["contra_el_que_se_cubre"], [], "Combo del caballero",
     "Primero le quitas la fuerza; luego, la punta.",
     {"_rama": E, "crit_si_estado": ("set", 93), "crit_si_estado_extra": ("set", 0.25), "potencia": (P, 0.5),
      "potencia_coste": (P, 1.0)}),
    ("leccion_marcial", 4, ["estocada_larga", "ritmo_marcial"], [], "Lección marcial",
     "La estocada abre; el tajo pesado cierra.",
     {"_rama": L, "leccion_marcial": ("set", 0.25), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("carga_conjunta", 5, ["combo_del_caballero"], [], "Carga conjunta",
     "Una orden, una estocada, y todos detrás.",
     {"_rama": E, "carga_conjunta": ("set", True), "cooldown": ("add", 1), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
]

# GUARDIA ROTA (solo escudo mediano): tajo 210 % en cono 100 x 74 + escudazo 95 % (con tu defensa) que aturde 30 %, en guardia.
ARBOLES["guardia_rota"] = [
    ("aturdir_seguro", 2, [], ["abrir_la_guardia"], "Aturdir seguro",
     "El escudo va a la sien, no al hombro.",
     {"efectos_prob_de": ("add", {ATURDIDO_L: 0.55}), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
    ("abrir_la_guardia", 2, [], ["aturdir_seguro"], "Abrir la guardia",
     "El tajo aparta lo que tenía delante.",
     {"estado_golpe": ("set", VULNERABLE), "estado_golpe_prob": ("set", 0.5), "estado_golpe_turnos": ("set", 2),
      "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("escudazo_fuerte", 3, ["aturdir_seguro"], ["doble_escudazo", "empujon"], "Escudazo fuerte",
     "Todo el brazo detrás del escudo.",
     {"mults_golpe": ("set", [2.1, 1.4]), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("doble_escudazo", 3, ["aturdir_seguro"], ["escudazo_fuerte", "empujon"], "Doble escudazo",
     "Y otra vez, por si no se enteró.",
     {"golpes_min": ("add", 1), "golpes_max": ("add", 1), "mults_golpe": ("add", [0.6]), "potencia": (P, 0.375),
      "potencia_coste": (P, 1.0)}),
    ("empujon", 3, ["aturdir_seguro"], ["escudazo_fuerte", "doble_escudazo"], "Empujón",
     "Lo que golpea el escudo, se aparta.",
     {"tiron": ("set", -40.0), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("tajo_ancho_g", 3, ["abrir_la_guardia"], ["golpe_de_gracia"], "Tajo ancho",
     "El tajo abre a todos los de delante.",
     {"forma_apertura": ("set", 150.0), "potencia": (P, 0.375), "potencia_coste": (P, 1.0)}),
    ("golpe_de_gracia", 3, ["abrir_la_guardia"], ["tajo_ancho_g"], "Golpe de gracia",
     "Al que no se tiene en pie, se le busca el hueco.",
     {"crit_si_estado": ("set", ATURDIDO_L), "crit_si_estado_extra": ("set", 0.25), "potencia": (P, 0.375),
      "potencia_coste": (P, 1.0)}),
    ("ahora", 4, ["escudazo_fuerte", "doble_escudazo", "empujon"], ["senal_de_carga"], "¡Ahora!",
     "Mientras no se entera, que le peguen todos.",
     {"aliados_extra_si_estado": ("set", 0.2), "potencia": (P, 0.5), "potencia_coste": (P, 1.0)}),
    ("senal_de_carga", 4, ["escudazo_fuerte", "doble_escudazo", "empujon"], ["ahora"], "Señal de carga",
     "Cuando cae aturdido, los tuyos cogen aire.",
     {"energia_aliados_si_aturde": ("set", 0.05), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("guardia_solida", 4, ["tajo_ancho_g", "golpe_de_gracia"], ["cubrir_al_lado"], "Guardia sólida",
     "El escudo no baja después del golpe.",
     {"guardia_bloqueo_extra": ("set", 0.15), "potencia": (P, 0.75), "potencia_coste": (P, 1.0)}),
    ("cubrir_al_lado", 4, ["tajo_ancho_g", "golpe_de_gracia"], ["guardia_solida"], "Cubrir al de al lado",
     "Tu escudo también es el suyo.",
     {"cubre_al_lado": ("set", True), "potencia": (P, 0.625), "potencia_coste": (P, 1.0)}),
    ("mano_rapida_g", 5, ["ahora", "senal_de_carga", "guardia_solida", "cubrir_al_lado"], ["coraza_rota"], "Mano rápida",
     "Golpe, escudo y vuelta a empezar.",
     {"cooldown": ("add", -1), "potencia": (P, 0.0), "potencia_coste": (P, 1.0)}),
    # (30/11, el jefe) CORAZA ROTA (la War Armor de HSR, al reves): cada golpe de la Guardia rota le quita una carga de coraza
    # (-8 % de defensa, hasta 3, 3 turnos suyos; las mismas cargas que el Acido y el Rompearmadura). Para todo el grupo.
    ("coraza_rota", 5, ["ahora", "senal_de_carga", "guardia_solida", "cubrir_al_lado"], ["mano_rapida_g"], "Coraza rota",
     "Cada golpe arranca una placa más.",
     {"rompe_coraza": ("set", 0.08), "potencia": (P, 0.25), "potencia_coste": (P, 1.0)}),
]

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
# la CONTRA (contra_mult), que sube con el presupuesto de cada nivel (como el daño de las demas). A CONTRA FUERTE | B ESQUIVA.
def contra_postura(nv, parte):
    return round(0.75 * 1.4 ** (nv - 2) * (1.0 + 0.4 * parte), 4)


EXTRA_LINEA["postura_rodela"] = lambda nv: {"contra_mult": ("set", round(0.75 * 1.4 ** (nv - 1), 4))}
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
# enfr 6. Su "daño" es el de las entradas (esc_pct), que sube con el presupuesto como la contra de la Postura.
# Ramas: A REPARTIR EL DAÑO | B MAS GOLPES. Lo de los nodos, dentro del estado ESCOLTA.
def entrada(nv, parte):
    return round(0.75 * 1.4 ** (nv - 2) * (1.0 + 0.4 * parte), 4)


EXTRA_LINEA["escolta"] = lambda nv: {"esc_pct": ("set", round(0.75 * 1.4 ** (nv - 1), 4))}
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
    ruta = RAIZ / "resources" / "abilities" / (clave + ".tres")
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
for _extra in ("arboles_tiro.py",):
    _ruta = os.path.join(os.path.dirname(os.path.abspath(__file__)), _extra)
    exec(compile(open(_ruta, encoding="utf-8").read(), _ruta, "exec"))


if __name__ == "__main__":
    for clave in (sys.argv[1:] or list(ARBOLES)):
        escribir(clave)

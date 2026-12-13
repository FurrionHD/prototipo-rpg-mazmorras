# LOS ARBOLES DE LAS MAGIAS (05/12; memorias arboles-magia-*): lo ejecuta arboles_habilidades_3.py en SU espacio de nombres,
# con sus ayudantes (N, P, linea_fija, escribir). Las claves de MAGIAS escriben en resources/spells/<clave>.tres.
#
# LA FORMA (propuesta 05/12, copiando la de las armas): Nv2 la PUERTA de cada rama (A | B, una cierra la otra); Nv3, Nv4 y
# Nv5 dos de cada rama (una cierra la otra); en una rama que no da para dos, un nivel puede llevar uno solo. Luego la linea
# fija del 6 al 16. Los nodos van con su parte del presupuesto (lo aprobado en cada arbol) y los campos de
# scripts/items/magia/campos_arbol.gd (los lee scripts/ui/magia/nodos_magia.gd).

MAGIAS = set()
RAYO_E = 8          # StatusEffects.Id.RAYO (el Electrizado)
QUEMADURA_E = 2


def _arbol_magia(rama_a, rama_b):
    """rama = [nv2, [nv3..], [nv4..], [nv5..]]. Los de un nivel de una rama se excluyen entre si; cuelgan de los del nivel
    anterior de su rama (o de los 'padres' que traigan). Las puertas del Nv2 se excluyen. (13/12) Una rama puede tener DOS
    puertas (nv2 = lista, la Tormenta): los de su Nv3 cuelgan de cualquiera de las dos."""
    out = []
    puertas = [(r[0] if isinstance(r[0], list) else [r[0]]) for r in (rama_a, rama_b)]
    todas = puertas[0] + puertas[1]
    for n in todas:
        out.append((n["id"], 2, [], [x["id"] for x in todas if x is not n], n["nombre"], n["sabor"], n["cambios"]))
    for rama, de in zip((rama_a, rama_b), puertas):
        antes = [x["id"] for x in de]
        for nv, nodos in zip((3, 4, 5), rama[1:]):
            ids = [n["id"] for n in nodos]
            for n in nodos:
                out.append((n["id"], nv, n["padres"] if n["padres"] is not None else antes,
                            [x for x in ids if x != n["id"]], n["nombre"], n["sabor"], n["cambios"]))
            antes = ids
    return out


# ------------------------------------------------------------------ DESCARGA (memoria arboles-magia-descarga)
# Cadena desde el que apuntas: 3 rebotes al 55 %, salto <= 60 px al mas cercano no tocado; Electrizado 30 % (no en rebotes).
def _desc(s):
    return {
        "ensanarse": N("ensanarse", "Ensañarse", "La descarga no busca a nadie más: se queda con el que eligió.",
                       {"ensanarse": ("set", True), "dano_rebote": ("set", 0.80)}, 0.375),
        "vuelta": N("vuelta_al_primero", "Vuelta al primero", "Cuando la cadena se cansa, vuelve a casa.",
                    {"vuelta_primero": ("set", 1)}, 0.5),
        "sobretension": N("sobretension", "Sobretensión", "Al que ya chisporrotea le sobra un poco más.",
                          {"contra_estado": ("set", RAYO_E), "contra_estado_mult": ("set", 0.30)}, 0.375),
        "doble": N("descarga_doble", "Descarga doble", "A veces el cielo repite.", {"doble_prob": ("set", 0.15)}, 0.25),
        "viva": N("cadena_viva", "Cadena viva", "Cada salto deja los músculos temblando.",
                  {"rebote_estados": ("set", True)}, 0.5),
        "saltos": N("mas_saltos", "Más saltos", "La chispa tiene más ganas de conocer gente.",
                    {"rebotes_nuevos": ("set", 2)}, 0.375),
        "creciente": N("cadena_creciente", "Cadena creciente", "Cuanta más gente toca, más se anima.",
                       {"cadena_crece": ("set", 0.25)}, 0.375),
        "lejana": N("centella_lejana", "Centella lejana", "Salta huecos que antes la dejaban tirada.",
                    {"forma_cadena": ("set", 100.0)}, 0.75),
        "cargado": N("buscar_lo_cargado", "Buscar lo cargado", "La chispa sabe dónde la esperan.",
                     {"busca_cargado": ("set", 140.0)}, 0.625),
        "no_apaga": N("cadena_que_no_se_apaga", "Cadena que no se apaga", "Los saltos llegan casi tan enteros como el primero.",
                      {"dano_rebote": ("set", 0.70)}, 0.5),
        "electriza": N("electriza_mas_facil", "Electriza más fácil", "El primer chispazo se queda más a menudo.",
                       {"prob_estado": ("set", 0.45)}, 0.625),
        "espasmo": N("espasmo", "Espasmo", "Al que ya estaba cargado, el golpe le hace bailar.",
                     {"espasmo": ("set", 1)}, 0.5),
        "mazon": N("paraiso_del_mazon", "Paraíso del mazón", "El Electrizado que deja pone a cualquiera a tiro de mazo.",
                   {"electrizado_mult": ("set", 2.0)}, 0.625),
        "tierra": N("descarga_a_tierra", "Descarga a tierra", "Lo que sobra de la cadena se va por el suelo a los de al lado.",
                    {"a_tierra_prob": ("set", 0.30), "a_tierra_radio": ("set", 45.0)}, 0.625),
    }


_d = _desc(None)
ARBOLES["descarga"] = _arbol_magia(
    [_d["ensanarse"], [_d["sobretension"], _d["electriza"]], [_d["vuelta"], _d["espasmo"]], [_d["doble"], _d["mazon"]]],
    [_d["viva"], [_d["saltos"], _d["lejana"]], [_d["creciente"], _d["cargado"]], [_d["no_apaga"], _d["tierra"]]])
MAGIAS.add("descarga")


# ------------------------------------------------------------------ ROCIO (memoria arboles-magia-rocio)
# Ola en LINEA 160x65, 92 % a todos los de dentro, Mojado 30 %, 6 de mana, 1 frase.
def _r(nid, nombre, sabor, cambios, parte):
    return N(nid, nombre, sabor, cambios, parte)


def _gota(s):
    return _r("gota_gorda_" + s, "Gota gorda", "Cada gota pesa como una piedra pequeña.",
              {"dano_objetivo": ("set", 1.10), "dano_salpicon": ("set", 1.10)}, 0.5)


def _doble_r(s, padres=None):
    n = _r("rocio_doble_" + s, "Rocío doble", "A veces llueve dos veces en el mismo sitio.", {"doble_prob": ("set", 0.15)}, 0.25)
    n["padres"] = padres
    return n


_ola_ancha = _r("ola_ancha", "Ola ancha", "El agua no cabe en el camino de siempre.", {"forma_ancho": ("set", 90.0)}, 0.5)
_barrida = N("barrida_helada", "Barrida helada",
             "Una frase más y, detrás de la ola, el viento que la hiela.",
             {"frases": ("add", ["Escarcha, barre la orilla"]), "frases_nodo": ("set", 1), "coste_mana": ("set", 8),
              "barrida": ("set", 0.70), "barrida_congela": ("set", 3)}, 0.0)
_gota_b = _gota("b")
_doble_b = _doble_r("b")
ARBOLES["rocio"] = _arbol_magia(
    [_ola_ancha,
     [_r("empapa_mas", "Empapa más", "Nadie sale seco de esta.", {"prob_estado": ("set", 0.45)}, 0.625),
      _r("ola_larga", "Ola larga", "La ola no se cansa tan pronto.", {"forma_radio": ("set", 200.0)}, 0.5)],
     [_r("marea_que_junta", "Marea que junta", "Al retirarse, el agua se lleva a todos al mismo charco.",
         {"junta_linea": ("set", 45.0)}, 0.625), _gota("a")],
     [_doble_r("a")]],
    [_barrida,
     [_r("chaparron", "Chaparrón", "La ola cae en dos tandas: mojarse es casi seguro.",
         {"hits": ("set", 2), "dano_base": ("mult", 1.10)}, 0.5),
      _r("escarcha", "Escarcha", "Al que no se moja, el frío le muerde igual.", {"escarcha_prob": ("set", 0.50)}, 0.375)],
     [_gota_b, _doble_b],
     [dict(_doble_r("b5"), padres=[_gota_b["id"]]), dict(_gota("b5"), padres=[_doble_b["id"]])]])
MAGIAS.add("rocio")


# ------------------------------------------------------------------ BRASA (memoria arboles-magia-brasa)
# Cono LARGO y CERRADO de 5 cuñas (radio 110, 50 grados; centro 150 %, al lado 110 %, bordes 75 %), Quemadura 30 %, 6 de mana.
# PENDIENTE DEL JEFE (05/12): el nombre de Avivar (va "Atizar", PROVISIONAL), el suelo que arde (Rescoldo: nombre y dibujo; va
# en la rama B cuando lo apruebe) y Secar (la reaccion no existe: decidir).
def _largo_b(s, padres=None):
    n = N("cono_largo_" + s, "Cono largo", "La llama llega donde antes solo llegaba el calor.", {"forma_radio": ("set", 145.0)}, 0.75)
    n["padres"] = padres
    return n


def _prende(s):
    return N("prende_mas_" + s, "Prende más", "Lo que toca, arde.", {"prob_estado": ("set", 0.45)}, 0.625)


_ch_doble = N("chispa_doble", "Chispa doble", "A veces la mano suelta dos llamaradas por el precio de una.",
              {"doble_prob": ("set", 0.20)}, 0.25)
_largo_a = _largo_b("a")
_ch_mana = N("chispa_de_mana", "Chispa de maná", "Lo que arde devuelve algo de lo que costó encenderlo.",
             {"mana_por_quemado": ("set", 3)}, 0.75)
_largo_bb = _largo_b("b")
ARBOLES["brasa"] = _arbol_magia(
    [N("cono_concentrado", "Cono concentrado", "Menos abanico y más soplete.",
       {"forma_apertura": ("set", 35.0), "forma_escalas": ("set", [1.85, 1.1, 0.75])}, 0.375),
     [N("atizar", "Atizar", "Al que ya arde, se le echa más leña.",
        {"contra_estado": ("set", QUEMADURA_E), "contra_estado_mult": ("set", 0.30)}, 0.375), _prende("a")],
     [_ch_doble, _largo_a],
     [dict(_ch_doble, id="chispa_doble_a5", padres=[_largo_a["id"]]), _largo_b("a5", [_ch_doble["id"]])]],
    [N("cono_abierto", "Cono abierto", "El fuego se abre y nadie de los lados se libra.",
       {"forma_apertura": ("set", 80.0), "forma_escalas": ("set", [1.5, 1.1, 1.1])}, 0.375),
     [N("racha_por_quemados", "Racha por quemados", "Cuanto más arde el grupo, más fuerte sopla.",
        {"racha_quemados": ("set", 0.06), "racha_tope": ("set", 0.30)}, 0.375), _prende("b")],
     [_ch_mana, _largo_bb],
     [dict(_ch_mana, id="chispa_de_mana_b5", padres=[_largo_bb["id"]]), _largo_b("b5", [_ch_mana["id"]])]])
MAGIAS.add("brasa")


# ------------------------------------------------------------------ VENDAJE DE LUZ (memoria arboles-magia-vendaje)
# Clic a uno de los tuyos a <= 150: 7 % de SU vida max + la parte magica, al instante. 6 de mana, 1 frase.
# LAS CURAS NO LLEVAN EL x1,4 DEL DAÑO (regla del 04/12): lo que sube por nivel es su % de vida, +2 % (06/12, formula_cura.gd).
# Venda que salta: "a otro cercano" sin numero en el diseño: 60 px (como un salto de la Descarga) y al mas herido (05/12, mio).
def _sombra(s, padres=None):
    n = N("luz_que_no_se_ve_" + s, "Luz que no se ve", "Cura igual, pero los de enfrente ni se enteran.",
          {"cura_amenaza": ("set", 0.5)}, 0.5)
    n["padres"] = padres
    return n


_salta = N("venda_que_salta", "Venda que salta", "La luz que sobra busca al que la necesita al lado.",
           {"cura_salto": ("set", 0.5), "cura_salto_dist": ("set", 60.0)}, 0.625)
_sombra_a = _sombra("a")
_firme = N("venda_firme", "Venda firme", "Curado y con ganas de devolverla.", {"cura_fortaleza": ("set", 2)}, 0.5)
_sombra_b = _sombra("b")
ARBOLES["vendaje_de_luz"] = _arbol_magia(
    [N("venda_gruesa", "Venda gruesa", "Más tela, más luz.", {"cura_pct": ("add", 0.03)}, 0.625),
     [N("brazo_largo", "Brazo largo", "Llega a quien antes había que ir a buscar.", {"forma_rango": ("set", 220.0)}, 0.5),
      N("primeros_auxilios", "Primeros auxilios", "Uno se venda mejor a sí mismo.", {"cura_propia": ("set", 0.25)}, 0.375)],
     [_salta, _sombra_a],
     [dict(_salta, id="venda_que_salta_a5", padres=[_sombra_a["id"]]), _sombra("a5", [_salta["id"]])]],
    [N("cura_que_dura", "Cura que dura", "Menos de golpe y más poco a poco: al final, más.",
       {"cura_inmediata": ("set", 0.70), "cura_regen_turnos": ("set", 3), "cura_regen_pct": ("set", 0.15)}, 0.5),
     [N("al_limite", "Al límite", "Al que está a punto de caer, la luz además le sostiene.",
        {"cura_limite": ("set", 0.10), "cura_limite_vida": ("set", 0.30)}, 0.5),
      N("cierra_la_herida", "Cierra la herida", "Lo que sangra, deja de sangrar.", {"cura_quita_males": ("set", 1)}, 0.625)],
     [_firme, _sombra_b],
     [dict(_firme, id="venda_firme_b5", padres=[_sombra_b["id"]]), _sombra("b5", [_firme["id"]])]])
MAGIAS.add("vendaje_de_luz")


# ------------------------------------------------------------------ LUZ RESTAURADORA (memoria arboles-magia-luz-restauradora)
# Circulo de 200 que sale de ti, a todos los tuyos dentro, SE REPARTE entre todos (formula_cura.gd), 3 frases, 15 de mana.
# A LUZ QUE CURA: Circulo ancho -> Luz que se queda | Al mas herido -> Oracion corta | la otra -> la que quede.
# B LUZ QUE AMPARA: Amparo -> Escudo de luz | Limpia -> Deslumbra | la otra -> la que quede. (Sin Luz que no se ve.)
# Numeros mios (el jefe dio la Luz que se queda, 70 % + 2 x 25 %, el tope del escudo, 30 %, y la frase): Circulo ancho
# 200 -> 260, Oracion corta cura x0,85, Al mas herido peso 1 + 1,5 x lo que le falta, Amparo Baluarte +10 % 2 turnos al
# que estaba < 30 %, Deslumbra Ceguera al 35 %.
def _luz(s):
    nodos = {
        "queda": N("luz_que_se_queda", "Luz que se queda", "La luz no se va del todo: el suelo sigue brillando un rato.",
                   {"cura_inmediata": ("set", 0.70), "cura_queda_turnos": ("set", 2), "cura_queda_pct": ("set", 0.25)}, 0.5),
        "herido": N("al_mas_herido", "Al más herido", "La luz va primero adonde más falta hace.",
                    {"cura_reparto_herido": ("set", 1.5)}, 0.5),
        "oracion": N("oracion_corta", "Oración corta", "Menos palabras, la misma fe.",
                     {"frases": ("set", ["Luz sagrada, restáurame", "Mientras quede luz, aquí no cae nadie"]),
                      "cura_mult_nodo": ("set", 0.85)}, 0.0),
        "escudo": N("escudo_de_luz", "Escudo de luz", "La luz que sobra no se pierde: se queda encima.",
                    {"cura_escudo_tope": ("set", 0.30)}, 0.5),
        "limpia": N("limpia", "Limpia", "Lo que entra con la luz, sale.", {"cura_quita_males": ("set", 1)}, 0.625),
        "deslumbra": N("deslumbra", "Deslumbra", "A los de enfrente, la misma luz les quema los ojos.",
                       {"ciega_prob": ("set", 0.35)}, 0.5),
    }
    return dict(nodos[s])


def _variante(s, sufijo, padres):
    n = dict(_luz(s), id=_luz(s)["id"] + "_" + sufijo)
    n["padres"] = padres
    return n


# Rama A: Nv3 queda | herido; Nv4 la Oracion (una por cada Nv3, para saber cual queda) | la otra del Nv3; Nv5 la que quede.
_q3, _h3 = _luz("queda"), _luz("herido")
_oq, _oh = _variante("oracion", "q", [_q3["id"]]), _variante("oracion", "h", [_h3["id"]])
_q4, _h4 = _variante("queda", "4", [_h3["id"]]), _variante("herido", "4", [_q3["id"]])
_rama_a = [N("circulo_ancho", "Círculo ancho", "La luz llega a los que se quedaron atrás.", {"forma_radio": ("set", 260.0)}, 0.375),
           [_q3, _h3],
           [_oq, _oh, _q4, _h4],
           [_variante("herido", "5", [_oq["id"]]), _variante("queda", "5", [_oh["id"]]),
            _variante("oracion", "5", [_q4["id"], _h4["id"]])]]
# Rama B: igual con Escudo | Limpia y Deslumbra.
_e3, _l3 = _luz("escudo"), _luz("limpia")
_de, _dl = _variante("deslumbra", "e", [_e3["id"]]), _variante("deslumbra", "l", [_l3["id"]])
_e4, _l4 = _variante("escudo", "4", [_l3["id"]]), _variante("limpia", "4", [_e3["id"]])
_rama_b = [N("amparo", "Amparo", "Al que estaba a punto de caer, la luz además le sostiene.",
             {"cura_limite": ("set", 0.10), "cura_limite_vida": ("set", 0.30), "cura_limite_turnos": ("set", 2)}, 0.5),
           [_e3, _l3],
           [_de, _dl, _e4, _l4],
           [_variante("limpia", "5", [_de["id"]]), _variante("escudo", "5", [_dl["id"]]),
            _variante("deslumbra", "5", [_e4["id"], _l4["id"]])]]
ARBOLES["luz_restauradora"] = _arbol_magia(_rama_a, _rama_b)
MAGIAS.add("luz_restauradora")


# ------------------------------------------------------------------ PULSO MENOR (memoria arboles-magia-pulso-menor)
# Proyectil en linea fina (alcance 150, iman 28), solo al primero, 11,5 de daño, 4 de mana. Numeros aprobados 06/12 noche.
# Rama A Pulso que se reparte: Alcance largo · Iman fuerte | Atraviesa · Rebote | la otra del Nv3.
# Rama B Pulso que marca: Martilleo · Empujon | Disipar · Aturde | la otra del Nv3. Nv5 COMUN: Sello arcano | Pulso doble.
def _pul(s):
    nodos = {
        "iman": N("iman_fuerte", "Imán fuerte", "El pulso tira hacia lo que tiene vida.", {"forma_iman": ("set", 50.0)}, 0.625),
        "atraviesa": N("atraviesa", "Atraviesa", "Al primero lo cruza; a los de detrás les llega lo que queda.",
                       {"atraviesa": ("set", [0.60, 0.35])}, 0.375),
        "rebote": N("rebote", "Rebote", "Al tocar, el pulso busca a otro.",
                    {"rebotes": ("set", 1), "dano_rebote": ("set", 0.60), "forma_cadena": ("set", 120.0),
                     "rebote_a_otro": ("set", True)}, 0.5),
        "empujon": N("empujon", "Empujón", "El golpe no se queda en el sitio: lo aparta.",
                     {"forma_tiron": ("set", -60.0), "pared_mult": ("set", 0.30)}, 0.5),
        "disipar": N("disipar", "Disipar", "La magia ajena se deshace con el golpe.", {"disipa_prob": ("set", 0.30)}, 0.5625),
        "aturde": N("aturde", "Aturde", "Un golpe seco en la cabeza.", {"aturde_prob": ("set", 0.25)}, 0.5625),
    }
    return dict(nodos[s])


def _pul_v(s, sufijo, padres):
    n = dict(_pul(s), id=_pul(s)["id"] + "_" + sufijo)
    n["padres"] = padres
    return n


_pi3, _pa3 = _pul("iman"), _pul("atraviesa")
_pe3, _pd3 = _pul("empujon"), _pul("disipar")
_pul_a4 = [_pul_v("rebote", "i", [_pi3["id"]]), _pul_v("rebote", "a", [_pa3["id"]]),
           _pul_v("atraviesa", "4", [_pi3["id"]]), _pul_v("iman", "4", [_pa3["id"]])]
_pul_b4 = [_pul_v("aturde", "e", [_pe3["id"]]), _pul_v("aturde", "d", [_pd3["id"]]),
           _pul_v("disipar", "4", [_pe3["id"]]), _pul_v("empujon", "4", [_pd3["id"]])]
_pul_4 = [n["id"] for n in _pul_a4 + _pul_b4]
_pul_5 = [N("sello_arcano", "Sello arcano", "El pulso le dibuja un círculo; los golpes lo van cerrando.",
            {"sello_marcas": ("set", 5), "sello_mult": ("set", 1.5), "sello_radio": ("set", 60.0)}, 0.5, padres=_pul_4),
          N("pulso_doble", "Pulso doble", "A veces la voluntad empuja dos veces.", {"doble_prob": ("set", 0.20)}, 0.375,
            padres=_pul_4)]
ARBOLES["pulso_menor"] = _arbol_magia(
    [N("alcance_largo", "Alcance largo", "El pulso llega más lejos antes de apagarse.", {"forma_radio": ("set", 220.0)}, 0.5),
     [_pi3, _pa3], _pul_a4, _pul_5],
    [N("martilleo", "Martilleo", "Al mismo sitio, una y otra vez.",
       {"martilleo_paso": ("set", 0.10), "martilleo_tope": ("set", 0.30)}, 0.625),
     [_pe3, _pd3], _pul_b4, []])
MAGIAS.add("pulso_menor")


# ------------------------------------------------------------------ ANDANADA IGNEA (memoria arboles-magia-andanada, 10/12)
# Apuntas a <=160 y caen 4 bolas sobre los de dentro del circulo de 65; cada una revienta a 45 (el mas cercano 150 %, el
# resto 75 %), Quemadura 35 %, 11 de mana, 2 frases. Oracion corta y Secar en las DOS ramas (el jefe). Oracion corta: 1
# frase NUEVA, una bola menos, cada una al 75 % y MENOS MANA (el jefe: "tambien le tiene que bajar el mana"): un 35 % menos
# PARA SIEMPRE (multiplica el mana base; los niveles de despues suben desde ahi: "es como restarle tanto porcentaje").
MOJADO_E = 12       # StatusEffects.Id.MOJADO (el Empapado)


def _secar(s):
    return N("secar_" + s, "Secar", "Lo que estaba empapado se queda en vapor y escuece más.",
             {"contra_estado": ("set", MOJADO_E), "contra_estado_mult": ("set", 0.30), "quita_contra": ("set", True)}, 0.375)


def _oracion_and(s):
    return N("oracion_corta_" + s, "Oración corta", "Una frase y el cielo ya está ardiendo.",
             {"frases": ("set", ["Que se prenda el cielo en ascuas y nadie quede en pie"]), "hits": ("add", -1),
              "dano_base": ("mult", 0.75), "coste_mana": ("mult", 0.65)}, 0.0)


def _alcance_and(s):
    return N("alcance_largo_" + s, "Alcance largo", "La mano apunta más lejos y el cielo la sigue.",
             {"forma_rango": ("set", 220.0)}, 0.75)


ARBOLES["bola_fuego"] = _arbol_magia(
    [N("lluvia_apretada", "Lluvia apretada", "Todas las bolas, al mismo sitio.",
       {"forma_radio": ("set", 45.0), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE: pilla a menos (como la Hoja fina)
     [N("bola_gorda", "Bola gorda", "La que da de lleno, da de lleno de verdad.", {"dano_objetivo": ("set", 2.0)}, 0.25),
      N("prende_mas_a", "Prende más", "Lo que toca, arde.", {"prob_estado": ("set", 0.50)}, 0.625)],
     [_secar("a"),
      N("bola_rezagada", "Bola rezagada", "Una se lo piensa y cae cuando ya se creían a salvo.", {"rezagadas": ("set", 1)}, 0.5)],
     [_oracion_and("a"), _alcance_and("a")]],
    [N("lluvia_ancha", "Lluvia ancha", "El cielo se abre y no hay rincón seco.", {"forma_radio": ("set", 90.0)}, 0.375),
     [N("mas_bolas", "Más bolas", "Una más, aunque cada una pese algo menos.", {"hits": ("add", 1), "dano_base": ("mult", 0.85)}, 0.25),
      N("reventon", "Reventón", "Cada bola revienta más ancho.", {"reventon": ("set", 63.0)}, 0.375)],
     [_secar("b"),
      N("suelo_en_llamas", "Suelo en llamas", "Donde cae, el suelo sigue ardiendo un rato.",
        {"suelo_turnos": ("set", 1), "suelo_estado": ("set", QUEMADURA_E), "suelo_prob": ("set", 1.0)}, 0.5)],
     [_oracion_and("b"), _alcance_and("b")]])
MAGIAS.add("bola_fuego")


# ------------------------------------------------------------------ PULSO ARCANO (memoria arboles-magia-pulso-arcano, 10/12)
# Dos orbes en helice, recto (170, ancho 8, iman 28), solo al primero, DOS impactos, 8 de mana, sin elemento. La Helice
# cerrada es UN golpe (por eso Eco y Tercer orbe solo en B). El SELLO MAYOR es el Sello del Pulso menor en grande (el jefe:
# "con 8 cargas y que pegue mas"). FALTA ARTE: el proyectil unico y el de tres orbes (campo 'orbes').


def _grieta(s):
    return N("grieta_arcana_" + s, "Grieta arcana", "Donde pega, la magia ya no se cierra del todo.",
             {"grieta": ("set", 0.20), "grieta_turnos": ("set", 2)}, 0.5)


def _alcance_arc(s):
    return N("alcance_largo_" + s, "Alcance largo", "Los orbes tardan más en apagarse.", {"forma_radio": ("set", 230.0)}, 0.75)


def _silencio(s):
    return N("silencio_" + s, "Silencio", "Al que le da, se le traban las palabras.", {"silencio_prob": ("set", 0.25)}, 0.625)


def _sello_mayor(s):
    return N("sello_mayor_" + s, "Sello mayor", "Un círculo más grande, que tarda más en cerrarse y revienta más fuerte.",
             {"sello_marcas": ("set", 8), "sello_mult": ("set", 2.5), "sello_radio": ("set", 80.0)}, 0.5)


ARBOLES["pulso_arcano"] = _arbol_magia(
    [N("helice_cerrada", "Hélice cerrada", "Los dos orbes se funden en uno solo, y pesa más que los dos juntos.",
       {"hits": ("set", 1), "dano_base": ("mult", 1.2), "orbes": ("set", 1)}, 0.375),   # x1,2 para siempre (pilla a menos)
     [N("contra_lo_grande", "Contra lo grande", "Cuanto más grande es, más fácil es no fallarle.",
        {"contra_grande": ("set", 0.30)}, 0.5), _grieta("a")],
     [_silencio("a"), _alcance_arc("a")],
     [_sello_mayor("a")]],
    [N("helice_abierta", "Hélice abierta", "Los orbes se separan y cada uno busca su presa.",
       {"helice_carril": ("set", 24.0)}, 0.375),
     [N("tercer_orbe", "Tercer orbe", "Uno más en la hélice, aunque pesen algo menos.",
        {"hits": ("add", 1), "dano_base": ("mult", 1.125), "orbes": ("set", 3)}, 0.25),
      N("eco", "Eco", "El segundo golpe encuentra el camino que abrió el primero.", {"eco": ("set", 0.30)}, 0.375)],
     [_grieta("b"), _alcance_arc("b")],
     [_sello_mayor("b"), _silencio("b")]])
MAGIAS.add("pulso_arcano")


# ------------------------------------------------------------------ RAYO (memoria arboles-magia-rayo, 10/12)
# Cae del cielo sobre el que este donde apuntas (<=170) y salta en cadena 5 veces (<=75, al 55 %); salpica de serie el 50 %
# a los de a <45; Electrizado 35 %; 11 de mana, 2 frases. Impacto ancho = ese salpicon mas ancho (el jefe). Rayo clavado
# lleva ademas su x1,2 PARA SIEMPRE (pilla a menos; memoria rama-a-uno-multiplicador).


def _agua_conduce(s):
    return N("el_agua_conduce_" + s, "El agua conduce", "Por el agua, el rayo corre más lejos y entra más hondo.",
             {"contra_estado": ("set", MOJADO_E), "contra_estado_mult": ("set", 0.30), "cadena_mojado": ("set", 110.0)}, 0.375)


def _electriza_rayo(s):
    return N("electriza_mas_" + s, "Electriza más", "Lo que toca se queda chisporroteando.", {"prob_estado": ("set", 0.50)}, 0.625)


ARBOLES["rayo"] = _arbol_magia(
    [N("rayo_clavado", "Rayo clavado", "El cielo elige a uno y no lo suelta.",
       {"ensanarse": ("set", True), "dano_rebote": ("set", 0.60), "dano_base": ("mult", 1.2)}, 0.25),
     [N("trueno_que_aturde", "Trueno que aturde", "Detrás del rayo llega el trueno, y deja sordo al primero.",
        {"trueno_aturde": ("set", 0.20)}, 0.5), _agua_conduce("a")],
     [N("rayo_doble", "Rayo doble", "A veces el cielo repite.", {"doble_prob": ("set", 0.20)}, 0.375),
      N("alcance_largo", "Alcance largo", "El cielo te escucha desde más lejos.", {"forma_rango": ("set", 230.0)}, 0.75)],
     [N("rayo_que_espera", "Rayo que espera", "Si no hay nadie, el rayo se queda arriba esperando a que pase alguien.",
        {"espera": ("set", True)}, 0.625), _electriza_rayo("a")]],
    [N("cielo_partido", "Cielo partido", "El primer salto se abre en dos y la tormenta corre por los dos lados.",
       {"cielo_partido": ("set", True), "rebotes": ("set", 6)}, 0.375),
     [N("arcos_gordos", "Arcos gordos", "Cada salto llega con casi toda su fuerza.", {"dano_rebote": ("set", 0.70)}, 0.25),
      N("impacto_ancho", "Impacto ancho", "Donde cae, revienta a todo lo que tenga cerca.", {"salpicon_radio": ("set", 70.0)}, 0.5)],
     [_electriza_rayo("b"),
      N("aire_cargado", "Aire cargado", "Donde cae, el aire se queda cargado un rato.",
        {"suelo_turnos": ("set", 1), "suelo_estado": ("set", RAYO_E), "suelo_prob": ("set", 1.0)}, 0.5)],
     [N("pararrayos", "Pararrayos", "La chispa sabe dónde la esperan, y llega con ganas.",
        {"busca_cargado": ("set", 75.0), "contra_estado": ("set", RAYO_E), "contra_estado_mult": ("set", 0.15)}, 0.5),
      _agua_conduce("b")]])
MAGIAS.add("rayo")


# ------------------------------------------------------------------ TORRENTE (memoria arboles-magia-torrente, 10/12)
# Ola en linea (200 de largo, 85 de ancho), 100 % a TODOS los que pilla, empuja 18, Mojado 45 %, 11 de mana, 2 frases.
# Ninguna rama pilla a menos: A EMPUJA, B INUNDA (en las dos un nivel lleva un solo nodo). Derribado va por cargas.


def _contra_pared(s):
    return N("contra_la_pared_" + s, "Contra la pared", "El agua no se para en la pared; el que lleva delante, sí.",
             {"pared_mult": ("set", 0.40)}, 0.5)


def _derriba(s):
    return N("derriba_" + s, "Derriba", "No hay pies que aguanten la riada.", {"derriba": ("set", 1)}, 0.5)


def _avenida(s):
    return N("avenida_larga_" + s, "Avenida larga", "El río no se cansa tan pronto.", {"forma_radio": ("set", 260.0)}, 0.75)


def _charcos(s):
    return N("charcos_" + s, "Charcos", "Donde pasa, el suelo se queda encharcado.",
             {"suelo_turnos": ("set", 2), "suelo_estado": ("set", MOJADO_E), "suelo_prob": ("set", 1.0)}, 0.5)


ARBOLES["chorro_agua"] = _arbol_magia(
    [N("empuje_fuerte", "Empuje fuerte", "La ola no solo moja: arrastra.", {"forma_tiron": ("set", -40.0)}, 0.375),
     [_contra_pared("a"), _derriba("a")],
     [N("ola_que_te_lleva", "Ola que te lleva", "Te subes a la ola y avanzas con ella.", {"te_lleva": ("set", 60.0)}, 0.625),
      _avenida("a")],
     [_charcos("a")]],
    [N("desbordamiento", "Desbordamiento", "El río se sale del cauce por los dos lados.", {"forma_ancho": ("set", 120.0)}, 0.375),
     [_charcos("b"),
      N("resaca", "Resaca", "Lo que el agua se lleva, el agua lo devuelve.", {"resaca": ("set", 30.0)}, 0.5)],
     [_derriba("b"), _avenida("b")],
     [_contra_pared("b")]])
MAGIAS.add("chorro_agua")


# ------------------------------------------------------------------ LOS TRES FILOS (memoria arboles-magia-filos, 10/12)
# La misma magia con otro elemento: imbuyes a uno de los tuyos (<=150) 10 golpes, +30 % de su elemento, 30 % de su estado.
# PLANTILLA aprobada: A EN TU FILO (uno; Filo hondo con su x1,2 fijo) y B PARA TODOS (el Filo para el grupo y el campo). Por
# nivel, +1 % al daño del filo (scripts/items/magia/buff_por_nivel.gd), no el presupuesto (no tienen dano_base).


def _arbol_filo(clave, frase_grupo, elemento_n, unico_a, escudo_b, final_n, campo_n, base_pct=0.30, base_usos=10):
    """elemento_n(s), final_n(s): constructores con sufijo; unico_a: el Nv4 de A; escudo_b: el Nv3 propio de B o None; campo_n: Nv4 de B.
    base_pct/base_usos: los de la magia (raras 30 % y 10; las epicas 50 % y 15): Filo hondo x1,5, grupo x0,8 usos, Mas usos x1,4."""
    hondo = N("filo_hondo", "Filo hondo", "El elemento entra hasta el hueso.",
              {"imbue_pct": ("set", round(base_pct * 1.5, 4)), "filo_mult": ("set", 1.2)}, 0.375)   # x1,2 PARA SIEMPRE (a uno solo)
    grupo = N("filo_para_el_grupo", "Filo para el grupo", "Que lo lleven todos los que luchan a tu lado.",
              {"filo_grupo": ("set", 60.0), "imbue_usos": ("set", round(base_usos * 0.8)), "coste_mana": ("mult", 1.5),
               "frases": ("add", [frase_grupo])}, 0.0)

    def agarra(s):
        return N("agarra_mejor_" + s, "Agarra mejor", "Lo que toca, se le queda.", {"imbue_prob": ("set", 0.50)}, 0.625)

    def usos(s):
        return N("mas_usos_" + s, "Más usos", "El elemento tarda más en irse del arma.", {"imbue_usos": ("set", round(base_usos * 1.4))}, 0.25)

    def alcance(s):
        return N("alcance_largo_" + s, "Alcance largo", "Llegas a los tuyos aunque estén lejos.", {"forma_rango": ("set", 220.0)}, 0.75)

    ARBOLES[clave] = _arbol_magia(
        [hondo, [agarra("a"), usos("a")], [unico_a, elemento_n("a")], [final_n("a"), alcance("a")]],
        [grupo, [escudo_b if escudo_b is not None else agarra("b"), elemento_n("b")], [campo_n, usos("b")],
         [final_n("b"), alcance("b")]])
    MAGIAS.add(clave)


_arbol_filo(
    "filo_ardiente", "Que ardan las armas de todos los que luchan a mi lado",
    lambda s: N("ascuas_que_saltan_" + s, "Ascuas que saltan", "La quemadura no se queda quieta: busca al de al lado.",
                {"filo_salta": ("set", 0.50), "filo_salta_radio": ("set", 45.0)}, 0.5),
    N("sangre_que_arde", "Sangre que arde", "Arde más, aunque también te quema a ti.",
      {"filo_mult": ("mult", 1.25), "filo_sangre": ("set", 0.02)}, 0.25),
    None,
    lambda s: N("pira_final_" + s, "Pira final", "Cuando el fuego se va, todo lo que quemó revienta.",
                {"filo_final": ("set", 1), "filo_final_mult": ("set", 1.5)}, 0.5),
    N("campo_de_brasas", "Campo de brasas", "Dejas brasas en el suelo: todo golpe de los tuyos ahí dentro prende.",
      {"filo_campo": ("set", 1), "filo_campo_turnos": ("set", 2), "filo_campo_radio": ("set", 120.0)}, 0.5))

_arbol_filo(
    "filo_fulgurante", "Que la tormenta despierte en cada acero a mi lado",
    lambda s: N("chispa_que_salta_" + s, "Chispa que salta", "Cada golpe suelta una chispa que busca a otro.",
                {"filo_chispa": ("set", 0.40), "filo_salta_radio": ("set", 75.0)}, 0.5),
    N("pies_de_rayo", "Pies de rayo", "Con el rayo en el arma, también en las piernas.", {"filo_presteza": ("set", True)}, 0.5),
    None,
    lambda s: N("descarga_final_" + s, "Descarga final", "Lo que queda del rayo sale de golpe, de cuerpo en cuerpo.",
                {"filo_final": ("set", 2), "filo_final_mult": ("set", 0.6)}, 0.5),
    N("campo_de_tormenta", "Campo de tormenta", "Cada golpe de los tuyos ahí dentro carga la tormenta.",
      {"filo_campo": ("set", 2), "filo_campo_turnos": ("set", 2), "filo_campo_radio": ("set", 120.0)}, 0.5))

_arbol_filo(
    "filo_torrente", "Que el río corra por todas nuestras armas",
    lambda s: N("corriente_" + s, "Corriente", "Cada golpe lleva detrás la fuerza del río.", {"filo_corriente": ("set", 15.0)}, 0.5),
    N("filo_que_cura", "Filo que cura", "El agua que golpea vuelve a ti.", {"filo_cura": ("set", 0.25)}, 0.5),
    N("escudo_de_agua", "Escudo de agua", "Antes del primer golpe, el agua ya te cubre.", {"filo_escudo": ("set", 0.10)}, 0.375),
    lambda s: N("ultimo_golpe_" + s, "Último golpe", "El último tajo lleva todo el río dentro.",
                {"filo_final": ("set", 3), "filo_final_mult": ("set", 1.5)}, 0.5),
    N("campo_de_charcos", "Campo de charcos", "El suelo se encharca: los de dentro, mojados y lentos.",
      {"filo_campo": ("set", 3), "filo_campo_turnos": ("set", 2), "filo_campo_radio": ("set", 120.0)}, 0.5))

# ------------------------------------------------------------------ LOS FILOS EPICOS (memoria arboles-magia-filos-epicos, 11/12)
# La misma plantilla sobre su base (50 %, 15 usos); lo suyo en scripts/ui/magia/nodos_filos_epicos.gd.
_arbol_filo(
    "filo_radiante", "Que el sol despierte en cada acero a mi lado",
    lambda s: N("a_la_vista_" + s, "A la vista", "Lo que ya no puede esconderse, se lleva más luz.",
                {"filo_a_la_vista": ("set", 0.10)}, 0.5),
    N("filo_que_alumbra", "Filo que alumbra", "Cada tajo da un poco de luz a los que están cerca.",
      {"filo_alumbra": ("set", 0.01), "filo_alumbra_radio": ("set", 60.0)}, 0.5),
    None,
    lambda s: N("amanecer_" + s, "Amanecer", "Cuando la luz se va del arma, sale de golpe y cura a los tuyos.",
                {"filo_final": ("set", 4), "filo_final_mult": ("set", 0.05)}, 0.5),
    N("campo_de_claridad", "Campo de claridad", "Ahí dentro no hay sombra donde esconderse, ni golpe que se esquive.",
      {"filo_campo": ("set", 4), "filo_campo_turnos": ("set", 2), "filo_campo_radio": ("set", 120.0)}, 0.5),
    base_pct=0.50, base_usos=15)

_arbol_filo(
    "filo_umbrio", "Que la noche aceche en cada rincón",
    lambda s: N("golpe_en_la_oscuridad_" + s, "Golpe en la oscuridad", "Al que no ve, le entra sin que nada lo pare.",
                {"filo_verdadero": ("set", 0.10)}, 0.5),
    N("sin_avisar", "Sin avisar", "El portador se pierde en la sombra entre golpe y golpe.", {"filo_sin_avisar": ("set", 3)}, 0.5),
    None,
    lambda s: N("noche_cerrada_" + s, "Noche cerrada", "Cuando la sombra se va del arma, los que no ven se quedan con miedo.",
                {"filo_final": ("set", 5)}, 0.5),
    N("campo_de_sombras", "Campo de sombras", "Cada golpe de los tuyos ahí dentro mete un poco de miedo.",
      {"filo_campo": ("set", 5), "filo_campo_turnos": ("set", 2), "filo_campo_radio": ("set", 120.0)}, 0.5),
    base_pct=0.50, base_usos=15)


# ------------------------------------------------------------------ FORTALEZA (memoria arboles-magia-fortaleza, 10/12)
# Area de 60 a tu alrededor: a los tuyos ataque +25 % 3 turnos; 7 de mana, 2 frases. Ninguna rama pilla a menos (sin x1,2).
# Por nivel, +1 % de ataque (buff_por_nivel.gd). A: la fuerza que se llevan; B: el CAMPO (solo vale dentro).


def _fort(id_, nombre, sabor, cambios, p):
    return N(id_, nombre, sabor, cambios, p)


def _f_ancho(s):   # en la B tambien el CAMPO, que crece menos (+25 %: 120 -> 150)
    return _fort("circulo_ancho_" + s, "Círculo ancho", "La fuerza llega más lejos.",
                 {"forma_radio": ("set", 90.0), "fort_campo_radio": ("set", 150.0)}, 0.375)


def _f_fuerza(s):
    return _fort("mas_fuerza_" + s, "Más fuerza", "Los brazos se llenan del todo.", {"fort_fuerza": ("set", 0.35)}, 0.5)


def _f_dura(s):
    return _fort("dura_mas_" + s, "Dura más", "La fuerza tarda más en irse.", {"fort_turnos": ("set", 4)}, 0.5)


def _f_miedo(s):
    return _fort("sin_miedo_" + s, "Sin miedo", "Con la fuerza dentro, no hay sitio para el miedo.", {"fort_sin_miedo": ("set", True)}, 0.5)


def _f_furia(s):
    return _fort("furia_propia_" + s, "Furia propia", "Si te la das a ti, también arde tu magia.", {"fort_furia": ("set", 0.15)}, 0.5)


# ORACION CORTA (10/12, en vez de Furia propia; el jefe: "quedaria bien para este tipo de magias de apoyo"): una frase nueva,
# mana -35 % para siempre y -33 % de TURNOS, no de fuerza (regla oracion-corta-buffs-duracion).
def _f_oracion(s):
    return _fort("oracion_corta_" + s, "Oración corta", "Una frase y los brazos ya responden, aunque se canse antes.",
                 {"frases": ("set", ["Fuerza de los antiguos, colmad nuestros músculos"]), "coste_mana": ("mult", 0.65),
                  "fort_turnos_mult": ("set", 2.0 / 3.0)}, 0.0)


ARBOLES["fortaleza"] = _arbol_magia(
    [_f_ancho("a"), [_f_fuerza("a"), _f_dura("a")],
     [_fort("a_distancia", "A distancia", "No hace falta estar al lado: la mandas a donde están.",
            {"fort_distancia": ("set", True), "forma_apunte": ("set", 3), "forma_rango": ("set", 150.0)}, 0.625), _f_miedo("a")],
     [_fort("aguante_a", "Aguante", "Además de fuerza, aliento.", {"fort_aguante": ("set", 0.10)}, 0.5), _f_oracion("a")]],
    [_fort("campo_de_fuerza", "Campo de fuerza", "La fuerza se queda en el suelo; fuera de él, se pierde.",
           {"fort_campo": ("set", True)}, 0.375),
     [_fort("aguante_b", "Aguante", "Quien acaba su turno en el campo, recupera aliento.", {"fort_aguante_campo": ("set", 0.05)}, 0.5),
      _f_fuerza("b")],
     [_f_ancho("b"), _f_dura("b")],
     [_f_miedo("b"), _f_oracion("b")]])
MAGIAS.add("fortaleza")


# ------------------------------------------------------------------ DEBILIDAD (memoria arboles-magia-debilidad, 10/12)
# Circulo de 55 a <=160; a cada uno de dentro 40 % de Debil (ataque -20 %, 3 turnos); 7 de mana, 2 frases. Por nivel, la
# Debil quita +1 % (buff_por_nivel.gd). A LA MALDICION; B EL CAMPO DE QUEBRANTO (tipo Mortenax, con PUAS). La ORACION CORTA
# quita un 33 % de los TURNOS, no fuerza (el jefe: "hacer los buffs mas debiles es un poco mierda").


def _d_pega(s):
    return N("se_pega_mejor_" + s, "Se pega mejor", "Le cuesta más quitársela de encima.", {"prob_estado": ("set", 0.60)}, 0.625)


def _d_debil(s):
    return N("mas_debil_" + s, "Más débil", "Los brazos le pesan todavía más.", {"deb_fuerza": ("set", 0.30)}, 0.5)


def _d_dura(s):
    return N("dura_mas_" + s, "Dura más", "La flaqueza no se va en un rato.", {"deb_turnos": ("set", 6)}, 0.5)


def _d_oracion(s):
    return N("oracion_corta_" + s, "Oración corta", "Una frase basta, aunque se pase antes.",
             {"frases": ("set", ["Que su fuerza se le vuelva ceniza en las manos"]), "coste_mana": ("mult", 0.65),
              "deb_turnos_mult": ("set", 2.0 / 3.0)}, 0.0)


ARBOLES["debilidad"] = _arbol_magia(
    [N("doble_maldicion", "Doble maldición", "Además de pegar menos, se cubre peor.", {"deb_vulnerable": ("set", True)}, 0.375),
     [_d_pega("a"), _d_debil("a")],
     [N("lo_que_pierde_lo_ganas", "Lo que pierde, lo ganas", "Cada golpe a un maldito te llena a ti de lo que él pierde.",
        {"deb_roba": ("set", True)}, 0.5),
      N("quita_mejoras", "Quita mejoras", "Lo que le cae encima también se lleva lo bueno.", {"deb_quita": ("set", 0.30)}, 0.5)],
     [_d_dura("a"), _d_oracion("a")]],
    [N("campo_de_quebranto", "Campo de quebranto", "El círculo se queda: quien esté dentro, se cubre peor.",
       {"deb_campo": ("set", True)}, 0.375),
     [N("reciben_mas", "Reciben más", "Dentro, todo les entra más hondo.", {"deb_recibe": ("set", 0.15)}, 0.5),
      N("circulo_ancho", "Círculo ancho", "El quebranto se extiende.",
        {"forma_radio": ("set", 80.0), "deb_campo_radio": ("set", 138.0)}, 0.375)],
     [N("golpes_que_cargan", "Golpes que cargan", "Cada golpe ahí dentro despierta algo bajo el suelo.",
        {"deb_cargas": ("set", 8), "deb_puas_dano": ("set", 19.11 * 1.5)}, 0.5), _d_debil("b")],
     [_d_dura("b"), _d_oracion("b")]])
MAGIAS.add("debilidad")


# ============================================================
# MAR DE BRASAS (11/12, epica de 2 frases; memoria arboles-magia-mar-de-brasas; el jefe: "Si, asi"). SIN Oracion corta (no la
# marco). Comunes: Prende mas, Sin sitio donde pisar y Franja larga (sola en el Nv5). Campos nuevos en campos_epicas.gd.
# A FOSO pilla a menos (Franja estrecha x1,2 para siempre); B MAR pilla a muchos.
def _prende_mar(s):
    return N("prende_mas_" + s, "Prende más", "No hay quien salga de ahí sin humear.", {"prob_estado": ("set", 0.50)}, 0.625)


def _sin_pisar_mar(s):
    return N("sin_sitio_" + s, "Sin sitio donde pisar", "Entre tanta ascua no hay hueco para apartarse.",
             {"sin_pisar": ("set", True)}, 0.5)


def _larga_mar(s):
    return N("franja_larga_" + s, "Franja larga", "El suelo se acuerda de arder un buen trecho más allá.",
             {"forma_radio": ("set", 200.0)}, 0.75)


ARBOLES["mar_de_brasas"] = _arbol_magia(
    [N("franja_estrecha", "Franja estrecha", "Menos suelo, pero más hondo.",
       {"forma_ancho": ("set", 55.0), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE: pilla a menos
     [N("geiser", "Géiser", "Al que tiene más cerca, el suelo le escupe además un chorro.", {"geiser": ("set", 0.5)}, 0.375),
      _prende_mar("a")],
     [N("ceniza", "Ceniza", "El humo de la lava se mete en los ojos.", {"ceniza": ("set", 0.25)}, 0.5),
      _sin_pisar_mar("a")],
     [_larga_mar("a")]],
    [N("franja_ancha", "Franja ancha", "El mar se abre de lado a lado.", {"forma_ancho": ("set", 120.0)}, 0.375),
     [N("segunda_ola", "Segunda ola", "Cuando parece que se calma, la lava vuelve a romper.", {"segunda_ola": ("set", 0.5)}, 0.375),
      _prende_mar("b")],
     [N("mar_que_se_queda", "Mar que se queda", "La lava no se apaga: el que la pise, arde.",
        {"suelo_turnos": ("set", 2), "suelo_estado": ("set", QUEMADURA_E), "suelo_prob": ("set", 1.0)}, 0.375),
      _sin_pisar_mar("b")],
     [_larga_mar("b")]])
MAGIAS.add("mar_de_brasas")


# ============================================================
# VENABLO DE TORMENTA (11/12, epica de 2 frases; memoria arboles-magia-venablo; el jefe: "Si, asi"). Frases nuevas en la ficha.
# A LANZA UNICA (todo en un golpe) | B TRES LANZAS (mas tiradas). Nv5 comunes que se excluyen: la LANZA DEL CIELO (la ORACION
# LARGA, idea del jefe: una frase mas a cambio de algo god) | Jabalina larga. Campos nuevos en campos_epicas.gd.
def _cielo_ven(s):
    return N("lanza_del_cielo_" + s, "Lanza del cielo", "Ya no hace falta verle: el cielo sabe dónde está.",
             {"frases": ("set", ["Ni una chispa para nadie más", "Que todo el cielo caiga en una lanza",
                                 "Y que el trueno lo diga dos veces"]),
              # (11/12, el jefe: "pasa a ser de 3 frases: subir daño y coste de mana") la regla de frases (regla-dano-magias):
              # 2 frases x1,85 -> 3 frases x2,70 = x1,46 de daño, y el mana igual (mismo daño por mana).
              "dano_base": ("mult", 1.46), "coste_mana": ("mult", 1.46), "lanza_cielo": ("set", True), "forma": ("set", 0), "forma_apunte": ("set", 3),
              "forma_radio": ("set", 8.0), "forma_rango": ("set", 2000.0), "forma_iman": ("set", 36.0),
              "forma_solo_primero": ("set", False), "suelo_mapa": ("set", 45)}, 0.0)   # 45 = el rayo que cae del cielo (el del Rayo)


def _larga_ven(s):
    return N("jabalina_larga_" + s, "Jabalina larga", "La mano lanza más lejos y el rayo la sigue.",
             {"forma_radio": ("set", 250.0)}, 0.75)


ARBOLES["venablo_de_tormenta"] = _arbol_magia(
    [N("lanza_unica", "Lanza única", "Todo el cielo en una sola.", {"hits": ("set", 1), "dano_base": ("mult", 2.2)}, 0.375),
     [N("remate", "Remate", "Al que ya se tambalea, el cielo no le perdona.", {"remate": ("set", 0.40)}, 0.5),
      N("contra_lo_grande", "Contra lo grande", "Cuanto más grande, más fuerte cae.", {"contra_grande": ("set", 0.30)}, 0.5)],
     [N("empuje", "Empuje", "La lanza lo echa atrás de un golpe.", {"forma_tiron": ("set", -40.0)}, 0.5),
      N("carga_de_aturdido", "Carga de aturdido", "Cada lanza le deja temblando.", {"carga_aturde": ("set", 1)}, 0.5)],
     [_cielo_ven("a"), _larga_ven("a")]],
    [N("tres_lanzas", "Tres lanzas", "Una más, aunque cada una pese algo menos.", {"hits": ("add", 1), "dano_base": ("mult", 0.7)}, 0.375),
     [N("atraviesa", "Atraviesa", "No se para en el primero.", {"atraviesa": ("set", [0.5])}, 0.375),
      N("pararrayos", "Pararrayos", "Donde ya hay rayo, el rayo vuelve.", {"pararrayos": ("set", 0.30)}, 0.5)],
     [N("lanza_clavada", "Lanza clavada", "La última se queda dentro, chisporroteando.", {"lanza_clavada": ("set", 0.30)}, 0.5),
      N("trueno_final", "Trueno final", "Si todas caen en el mismo, el cielo lo celebra.", {"trueno_final": ("set", 0.40)}, 0.5)],
     [_cielo_ven("b"), _larga_ven("b")]])
MAGIAS.add("venablo_de_tormenta")


# ESTALLIDO SOLAR (11/12; memoria arboles-magia-estallido-solar; el jefe con el dibujo de tools/dibujo_arbol.py: "si asi
# programalo"). A ESTALLIDO (el sol de golpe) | B SEGUNDO AMANECER (la Oracion larga: el sol se queda en el cielo; su Nv4
# Luna de mediodia cambia el hechizo mientras esta). Comunes del Nv5: Mas alcance | Sol mas grande (radio x1,25: tambien
# al concentrado). Campos nuevos en campos_epicas.gd; los lee scripts/ui/magia/nodos_estallido.gd.
def _alcance_sol(s):
    return N("mas_alcance_" + s, "Más alcance", "El sol nace más lejos de tus manos.", {"forma_rango": ("set", 260.0)}, 0.75)


def _grande_sol(s):
    return N("sol_mas_grande_" + s, "Sol más grande", "Que no quede sombra donde esconderse.", {"forma_radio": ("mult", 1.25)}, 0.75)


ARBOLES["estallido_solar"] = _arbol_magia(
    [N("sol_concentrado", "Sol concentrado", "Menos cielo, pero todo él encima.",
       {"forma_radio": ("set", 60.0), "forma_caida": ("set", [1.4, 0.6]), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE
     [N("corazon_del_sol", "Corazón del sol", "Al que está en el centro, el sol le da dos veces.", {"corazon_sol": ("set", 0.60)}, 0.5),
      N("sol_abrasador", "Sol abrasador", "Nadie aguanta la guardia mirando al sol.", {"prob_estado": ("set", 0.75)}, 0.5)],
     [N("amanecer_lleno", "Amanecer lleno", "Cuantos más lo miran, más quema.", {"amanecer_lleno": ("set", 0.25)}, 0.5),
      N("contra_la_oscuridad", "Contra la oscuridad", "Lo que vive en la sombra no soporta el día.", {"contra_oscuridad": ("set", 0.30)}, 0.5)],
     [_alcance_sol("a"), _grande_sol("a")]],
    [N("segundo_amanecer", "Segundo amanecer", "El sol no se pone hasta que tú lo digas.",
       {"frases": ("add", ["Y que no se ponga hasta que yo lo diga"]), "dano_base": ("mult", 1.31), "coste_mana": ("mult", 1.31),
        "sol_turnos": ("set", 3), "sol_golpe": ("set", 0.40), "sol_cura": ("set", 0.05)}, 0.0),   # 3 -> 4 frases (x2,70 -> x3,55)
     [N("quemadura_solar", "Quemadura solar", "Quien se queda bajo este sol acaba en carne viva.", {"quemadura_solar": ("set", True)}, 0.5),
      N("sol_que_crece", "Sol que crece", "Cada turno arriba, más fuerte.", {"sol_crece": ("set", True)}, 0.5)],
     [N("luna_de_mediodia", "Luna de mediodía", "Con el sol arriba, la noche también puede salir.", {"luna_mediodia": ("set", True)}, 0.375),
      N("sol_que_cura", "Sol que cura", "Su luz cierra heridas y quema lo que sobra.", {"sol_cura": ("set", 0.10), "sol_limpia": ("set", True)}, 0.5)],
     [_alcance_sol("b"), _grande_sol("b")]])
MAGIAS.add("estallido_solar")


# ------------------------------------------------------------------ LOS MANTOS (memoria arboles-magia-mantos, 11/12)
# ARBOL COMUN a los tres (como los Filos) sobre su base (15 %, 10 golpes, 15 % de su estado); lo suyo en
# scripts/ui/magia/nodos_mantos.gd. Un nodo propio de cada uno en el Nv4 de B.
def _arbol_manto(clave, frase_grupo, propio_b, velocidad):
    hondo = N("manto_hondo", "Manto hondo", "El elemento se te mete bajo la piel.",
              {"imbue_pct": ("set", 0.25), "filo_mult": ("set", 1.2)}, 0.375)   # x1,2 PARA SIEMPRE (a uno solo)
    grupo = N("manto_para_el_grupo", "Manto para el grupo", "Que lo lleven todos los que luchan a tu lado.",
              {"filo_grupo": ("set", 60.0), "imbue_usos": ("set", 8), "coste_mana": ("mult", 1.5),
               "frases": ("add", [frase_grupo])}, 0.0)

    def agarra(s):
        return N("agarra_mejor_" + s, "Agarra mejor", "Lo que toca, se le queda.", {"imbue_prob": ("set", 0.30)}, 0.625)

    def escudo(s):
        return N("escudo_del_elemento_" + s, "Escudo del elemento", "Antes del primer golpe, el elemento ya te cubre.",
                 {"manto_escudo": ("set", 0.30)}, 0.375)

    def estalla(s):
        return N("estalla_al_acabarse_" + s, "Estalla al acabarse", "Cuando el manto se va, no se va en silencio.",
                 {"filo_final": ("set", 6), "filo_final_mult": ("set", 0.60)}, 0.5)

    ARBOLES[clave] = _arbol_magia(
        [hondo,
         [agarra("a"), N("mas_usos_a", "Más usos", "El elemento tarda más en irse.", {"imbue_usos": ("set", 15)}, 0.25)],
         [N("contragolpe", "Contragolpe", "Al que te toca, le toca a él.", {"manto_contra": ("set", 0.20)}, 0.5),
          N("aura", "Aura", "Estar a tu lado ya hace daño.", {"manto_aura": ("set", 0.10)}, 0.5)],
         [escudo("a"), estalla("a")]],
        [grupo,
         [agarra("b"), N("velocidad", "Velocidad", "El elemento también va en las piernas.",
                         {"imbue_spd_mult": ("set", velocidad)}, 0.5)],
         [N("piel_del_elemento", "Piel del elemento", "Lo tuyo ya no te hace nada.", {"manto_piel": ("set", 0.25)}, 0.5),
          propio_b],
         [escudo("b"), estalla("b")]])
    MAGIAS.add(clave)


_arbol_manto("manto_brasas", "Que ardan en la piel de todos los que luchan a mi lado",
             N("la_hoguera_no_arde", "La hoguera no arde", "El fuego que te echan, te aviva.", {"manto_hoguera": ("set", True)}, 0.5),
             1.10)
_arbol_manto("manto_centellas", "Que la tormenta corra por la piel de todos a mi lado",
             N("salto_de_chispa", "Salto de chispa", "Cada golpe suelta una chispa que busca a otro.",
               {"filo_chispa": ("set", 0.30), "filo_salta_radio": ("set", 75.0)}, 0.5),
             1.20)
_arbol_manto("manto_marea", "Que la marea cubra a todos los que luchan a mi lado",
             N("resaca", "Resaca", "Cada golpe lleva detrás la fuerza del mar.", {"filo_corriente": ("set", 15.0)}, 0.5),
             1.10)



# ------------------------------------------------------------------ MANTO AUREO (legendaria; memoria arboles-magia-manto-aureo, 12/12)
# El esqueleto de los Mantos con numeros de legendaria (base 25 %, 15 golpes, 15 % de Vulnerable) y lo suyo de luz: FARO (propio,
# Nv4 de A, el que aguanta) y los TRES finales COMUNES del Nv5 (el jefe: "los 3"): Escudo de luz | Renace | Mediodia.
def _fin_aureo(s):
    return [N("escudo_de_luz_" + s, "Escudo de luz", "Antes del primer golpe, el mediodía ya te cubre.",
              {"manto_escudo": ("set", 0.40)}, 0.375),
            N("renace_" + s, "Renace", "Lo que no tiene sombra no se queda en el suelo.", {"manto_renace": ("set", 0.25)}, 0.375),
            N("mediodia_" + s, "Mediodía", "Cuando el manto se va, se va en un destello.",
              {"filo_final": ("set", 6), "filo_final_mult": ("set", 0.80)}, 0.5)]


def _agarra_aureo(s):
    return N("agarra_mejor_" + s, "Agarra mejor", "La luz deja al descubierto lo que toca.", {"imbue_prob": ("set", 0.30)}, 0.625)


ARBOLES["manto_aureo"] = _arbol_magia(
    [N("manto_hondo", "Manto hondo", "El mediodía se te mete bajo la piel.",
       {"imbue_pct": ("set", 0.40), "filo_mult": ("set", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE (a uno solo)
     [_agarra_aureo("a"), N("mas_usos", "Más usos", "El mediodía tarda más en irse.", {"imbue_usos": ("set", 22)}, 0.25)],
     [N("contragolpe", "Contragolpe", "Al que te toca, le toca a él.", {"manto_contra": ("set", 0.30)}, 0.5),
      N("faro", "Faro", "Lo oscuro viene a por ti... y se lleva menos de lo que esperaba.", {"manto_faro": ("set", 0.15)}, 0.5)],
     _fin_aureo("a")],
    [N("manto_para_el_grupo", "Manto para el grupo", "Que lo lleven todos los que luchan a tu lado.",
       {"filo_grupo": ("set", 60.0), "imbue_usos": ("set", 12), "coste_mana": ("mult", 1.5),
        "frases": ("add", ["Que el mediodía nos alcance a todos los que luchan a mi lado"])}, 0.0),
     [_agarra_aureo("b"), N("velocidad", "Velocidad", "La luz también va en las piernas.", {"imbue_spd_mult": ("set", 1.10)}, 0.5)],
     [N("piel_de_luz", "Piel de luz", "La luz ya no te hace nada.", {"manto_piel": ("set", 0.25)}, 0.5),
      N("aura", "Aura", "Estar a tu lado ya deslumbra.", {"manto_aura": ("set", 0.15)}, 0.5)],
     _fin_aureo("b")])
MAGIAS.add("manto_aureo")

# ------------------------------------------------------------------ VORAGINE DE SOMBRA (memoria arboles-magia-voragine, 11/12)
# El jefe con el dibujo de tools/dibujo_arbol.py: "si programa la voragine". A POZO ESTRECHO (aprieta) | B DOS POZOS (la
# Oracion larga original: entrada y salida). Comunes del Nv5: Escupe | Se traga los escudos. Lo nuevo lo hace
# scripts/ui/magia/nodos_voragine.gd (campos en campos_epicas.gd).
def _sin_fuerza(s):
    return N("sin_fuerza_" + s, "Sin fuerza", "Lo que sale del pozo apenas puede levantar los brazos.",
             {"prob_estado": ("set", 0.75), "vor_debil": ("set", 0.30)}, 0.5)


def _silencio_vor(s):
    return N("silencio_" + s, "Silencio", "El pozo se traga también las palabras.", {"silencio_prob": ("set", 1.0)}, 0.5)


def _escupe(s):
    return N("escupe_" + s, "Escupe", "Lo que no puede tragarse, lo escupe.", {"escupe": ("set", 0.40)}, 0.5)


def _traga_escudos(s):
    return N("se_traga_los_escudos_" + s, "Se traga los escudos", "Ningún escudo aguanta lo que no devuelve nada.",
             {"traga_escudos": ("set", True)}, 0.625)


ARBOLES["voragine_sombra"] = _arbol_magia(
    [N("pozo_estrecho", "Pozo estrecho", "Más pequeño, pero no deja escapar a nadie.",
       {"forma_radio": ("set", 60.0), "forma_caida": ("set", [0.4, 0.25]), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE
     [_sin_fuerza("a"), _silencio_vor("a")],
     [N("mas_vueltas", "Más vueltas", "Una vuelta más antes de soltarlos.", {"hits": ("set", 4), "dano_base": ("mult", 0.85)}, 0.5),
      N("ni_el_nombre", "Ni el nombre", "Lo que se traga, lo hace crecer.", {"ni_el_nombre": ("set", 30.0)}, 0.5)],
     [_escupe("a"), _traga_escudos("a")]],
    [N("dos_pozos", "Dos pozos", "Lo que entra por uno, sale por el otro.",
       {"frases": ("add", ["Y que lo escupa donde yo diga"]), "dano_base": ("mult", 1.31), "coste_mana": ("mult", 1.31),
        "dos_pozos": ("set", True)}, 0.0),   # 3 -> 4 frases (x2,70 -> x3,55)
     [N("remolino_ancho", "Remolino ancho", "El pozo se abre y tira más fuerte.",
        {"forma_radio": ("set", 140.0), "forma_atrae": ("set", 90.0)}, 0.5),
      N("pozo_que_se_queda", "Pozo que se queda", "El pozo no se cierra al acabar.", {"pozo_turnos": ("set", 2), "pozo_golpe": ("set", 0.30)}, 0.5)],
     [_sin_fuerza("b"), _silencio_vor("b")],
     [_escupe("b"), _traga_escudos("b")]])
MAGIAS.add("voragine_sombra")


# ------------------------------------------------------------------ MANTO UMBRIO (legendaria; memoria arboles-magia-manto-umbrio, 12/12)
# El gemelo oscuro del Aureo (el jefe con el dibujo: "si asi programalo"): base 25 %, 15 golpes, 15 % de Cegado. Propios en
# el Nv4 de A: TERROR (el Contragolpe + 25 % de UNA carga de Miedo) | ACECHO (amenaza x0,3 y Sigilo). Nv5 comun: Escudo de
# sombra (40 %, como el de luz) | Pacto (2 turnos de sombra) | Medianoche.
def _fin_umbrio(s):
    return [N("escudo_de_sombra_" + s, "Escudo de sombra", "Antes del primer golpe, la medianoche ya te cubre.",
              {"manto_escudo": ("set", 0.40)}, 0.375),
            N("pacto_" + s, "Pacto", "La sombra no suelta a los suyos tan deprisa.", {"manto_pacto": ("set", 2)}, 0.375),
            N("medianoche_" + s, "Medianoche", "Cuando el manto se va, se lleva la luz con él.",
              {"filo_final": ("set", 6), "filo_final_mult": ("set", 0.80)}, 0.5)]


def _agarra_umbrio(s):
    return N("agarra_mejor_" + s, "Agarra mejor", "Lo que toca la sombra deja de ver.", {"imbue_prob": ("set", 0.30)}, 0.625)


ARBOLES["manto_umbrio"] = _arbol_magia(
    [N("manto_hondo", "Manto hondo", "La medianoche se te mete bajo la piel.",
       {"imbue_pct": ("set", 0.40), "filo_mult": ("set", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE (a uno solo)
     [_agarra_umbrio("a"), N("mas_usos", "Más usos", "La medianoche tarda más en irse.", {"imbue_usos": ("set", 22)}, 0.25)],
     [N("terror", "Terror", "Al que te toca, le toca a él... y no se le olvida.",
        {"manto_contra": ("set", 0.30), "manto_terror": ("set", 0.25)}, 0.5),
      N("acecho", "Acecho", "Lo que no se ve, no se ataca.", {"manto_acecho": ("set", 0.3)}, 0.5)],
     _fin_umbrio("a")],
    [N("manto_para_el_grupo", "Manto para el grupo", "Que lo lleven todos los que luchan a tu lado.",
       {"filo_grupo": ("set", 60.0), "imbue_usos": ("set", 12), "coste_mana": ("mult", 1.5),
        "frases": ("add", ["Que la medianoche nos cubra a todos los que luchan a mi lado"])}, 0.0),
     [_agarra_umbrio("b"), N("velocidad", "Velocidad", "La sombra también va en las piernas.", {"imbue_spd_mult": ("set", 1.10)}, 0.5)],
     [N("piel_de_sombra", "Piel de sombra", "La oscuridad ya no te hace nada.", {"manto_piel": ("set", 0.25)}, 0.5),
      N("aura", "Aura", "Estar a tu lado ya da frío.", {"manto_aura": ("set", 0.15)}, 0.5)],
     _fin_umbrio("b")])
MAGIAS.add("manto_umbrio")


# ------------------------------------------------------------------ SHOCK TERMICO FULMINANTE (legendaria; memoria arboles-magia-shock-termico, 13/12)
# El jefe con el dibujo de tools/dibujo_arbol.py: "si asi programalo". A CENTRO AL ROJO (el shock: a pocos, mas fuerte) |
# B TERCER GOLPE (el vidrio: a todos y lo que queda). Nv5 comun: Cristal | Mas alcance | Circulo mas grande. Lo nuevo lo
# hace scripts/ui/magia/nodos_shock.gd (campos en campos_epicas.gd); el suelo (Vapor, Obsidiana que corta), suelo_magia.gd.
SANGRADO_E = 1
CEGUERA_E = 33


def _siempre_prende(s):
    return N("siempre_prende_" + s, "Siempre prende", "La llama ya no pregunta.", {"prob_estado": ("set", 0.95)}, 0.5)   # el techo de la probabilidad de estado (StatusEffects: 95 %)


def _vidrio_roto(s):
    return N("vidrio_roto_" + s, "Vidrio roto", "Lo que ha pasado del fuego al agua ya no aguanta nada.",
             {"shock_vulnerable": ("set", 2)}, 0.5)


def _fin_shock(s):
    return [N("cristal_" + s, "Cristal", "Lo deja como el vidrio: el próximo golpe lo parte.", {"cristal_turnos": ("set", 1)}, 0.5),
            N("mas_alcance_" + s, "Más alcance", "El calor llega más lejos de tus manos.", {"forma_rango": ("set", 245.0)}, 0.5),
            N("circulo_mas_grande_" + s, "Círculo más grande", "Que no quede nada sin su salto de temperatura.",
              {"forma_radio": ("add", 17.5)}, 0.5)]


ARBOLES["shock_termico"] = _arbol_magia(
    [N("centro_al_rojo", "Centro al rojo", "Más pequeño, pero lo que pilla no sale entero.",
       {"forma_radio": ("set", 52.5), "forma_caida": ("set", [1.6, 1.1]), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE
     [_siempre_prende("a"), N("shock_mas_fuerte", "Shock más fuerte", "Más frío sobre más calor: el salto es mayor.",
                               {"shock_mult": ("set", 0.80)}, 0.5)],
     [_vidrio_roto("a"), N("escarcha", "Escarcha", "El agua se hiela sobre la piel caliente.", {"shock_congela": ("set", 3)}, 0.5)],
     _fin_shock("a")],
    [N("tercer_golpe", "Tercer golpe", "Tras el fuego y el agua, el vidrio se rompe.", {"tercer_golpe": ("set", 0.60)}, 0.375),
     [N("vapor", "Vapor", "Donde el agua cae sobre la llama, nadie ve nada.",
        {"suelo_turnos": ("set", 2), "suelo_estado": ("set", CEGUERA_E), "suelo_prob": ("set", 0.30)}, 0.5),
      N("obsidiana_que_corta", "Obsidiana que corta", "El suelo se queda hecho cristal negro, y corta.",
        {"suelo_turnos": ("set", 2), "suelo_estado": ("set", SANGRADO_E), "suelo_prob": ("set", 0.40),
         "suelo_dano": ("set", 0.30)}, 0.5)],
     [_siempre_prende("b"), _vidrio_roto("b")],
     _fin_shock("b")])
MAGIAS.add("shock_termico")


# ------------------------------------------------------------------ LA TORMENTA (legendaria; memoria arboles-magia-tormenta, 13/12)
# El jefe: "puedes poner 3 ramas iniciales, una que no extienda la frase y dos que si; esas dos se juntan luego a su rama
# propia"; "si asi programalo". A OJO DE LA TORMENTA (3 frases) | B TORMENTA PERFECTA o SUPERCELULA (4 frases, daño y mana
# x1,31). Lo nuevo lo hace scripts/ui/magia/nodos_tormenta.gd (campos en campos_epicas.gd).
def _mas_truenos(s):
    return N("mas_truenos_" + s, "Más truenos", "Menos agua y más cielo roto.", {"elemento_mix": ("set", {2: 0.5, 3: 0.5})}, 0.5)


def _tras_truenos(s):
    return [N("el_agua_no_se_va_" + s, "El agua no se va", "Lo empapado sigue empapado, caiga lo que caiga.", {"agua_no_se_va": ("set", True)}, 0.5),
            N("trueno_que_aturde_" + s, "Trueno que aturde", "Con el agua calada, el trueno se queda dentro.", {"trueno_mojado": ("set", 1)}, 0.5)]


def _fin_tormenta(s):
    return [N("rayo_mayor_" + s, "Rayo mayor", "El cielo se guarda el último, y sabe para quién es.", {"rayo_mayor": ("set", 0.20)}, 0.5),
            N("mas_alcance_" + s, "Más alcance", "La nube obedece desde más lejos.", {"forma_rango": ("set", 260.0)}, 0.5)]


_LARGA_TOR = {"dano_base": ("mult", 1.31), "coste_mana": ("mult", 1.31)}
ARBOLES["tormenta"] = _arbol_magia(
    [N("ojo_de_la_tormenta", "Ojo de la tormenta", "Todo el cielo, en el mismo sitio.",
       {"forma_radio": ("set", 70.0), "dano_base": ("mult", 1.2)}, 0.375),   # x1,2 PARA SIEMPRE (pilla a menos)
     [_mas_truenos("a"), N("diluvio", "Diluvio", "Gotas más pequeñas, pero muchas más.",
                           {"hits": ("set", 28), "dano_base": ("mult", 1.12)}, 0.5)],   # 28 golpes al 80 %
     _tras_truenos("a"),
     _fin_tormenta("a")],
    [[N("tormenta_perfecta", "Tormenta perfecta", "Primero el agua, luego el viento, y entonces el resto.",
        dict({"frases": ("add", ["Y que el vendaval os traiga hasta mí"]), "vendaval": ("set", 0.20)}, **_LARGA_TOR), 0.0),
      N("supercelula", "Supercélula", "No se va: cambia de sitio.",
        {"frases": ("add", ["Y que la nube no os pierda de vista"]), "supercelula": ("set", 3), "hits": ("set", 10),
         "dano_base": ("mult", 0.655), "coste_mana": ("mult", 1.31)}, 0.0)],   # la MITAD de golpes en cada descarga (x1,31 cada uno)
     [N("cielo_entero", "Cielo entero", "Desde donde mires, hay nube.",
        {"forma_radio": ("set", 160.0), "hits": ("mult", 1.3), "dano_base": ("mult", 1.3)}, 0.5), _mas_truenos("b")],
     _tras_truenos("b"),
     _fin_tormenta("b")])
MAGIAS.add("tormenta")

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
    anterior de su rama (o de los 'padres' que traigan). Las dos puertas del Nv2 se excluyen."""
    out = []
    a2, b2 = rama_a[0], rama_b[0]
    for n, otro in ((a2, b2), (b2, a2)):
        out.append((n["id"], 2, [], [otro["id"]], n["nombre"], n["sabor"], n["cambios"]))
    for rama in (rama_a, rama_b):
        antes = [rama[0]["id"]]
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

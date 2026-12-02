# tools/leer_munecos_arbol.py (25/11): LEE UNA TANDA DE MUÑECOS DE CAMINOS DE ARBOL (tools/caminos_arbol.py).
# Por habilidad y escenario (muneco, munecos, munecos_juntos), el daño por turno de cada camino en % de la misma habilidad
# SIN arbol (el nominal: el simulador le finge el nivel x1,4 por nivel). Media de sus peleas.
#   python tools/leer_munecos_arbol.py munecos_estoque2
import csv
import sys
from collections import defaultdict
from pathlib import Path

tanda = sys.argv[1] if len(sys.argv) > 1 else "munecos_estoque2"
ruta = Path(__file__).resolve().parent / "resultados_simulador" / (tanda + "_personajes.csv")
NOMBRE_A_CLAVE = {"Estocada penetrante": "estocada_penetrante", "Fintas": "fintas", "Danza de acero": "danza_de_acero",
                  "En guardia": "en_guardia", "Paso ligero": "paso_ligero", "Punzada al nervio": "punzada_al_nervio",
                  "Avance cubierto": "avance_cubierto",
                  # (26/11) la espada corta
                  "Tajo quebrantador": "tajo_quebrantador", "Doble tajo": "doble_tajo", "Cambio de ritmo": "cambio_de_ritmo",
                  "Señalar el hueco": "senalar_el_hueco", "Corte de tendones": "corte_de_tendones",
                  # (30/11) la espada larga
                  "Tajo pesado": "tajo_pesado", "Tajo desarmante": "tajo_desarmante", "Estocada marcial": "estocada_marcial",
                  "Guardia rota": "guardia_rota", "Media espada": "media_espada", "Corte en cruz": "corte_en_cruz",
                  # (02/12) la daga (para la tanda con todas las armas)
                  "Ráfaga": "rafaga", "Puñalada certera": "punalada", "Filo emponzoñado": "filo_emponzonado",
                  "Desaparecer": "desaparecer", "Oportunista": "oportunista",
                  # (02/12) la maza
                  "Golpe demoledor": "golpe_demoledor", "Rompepiernas": "rompepiernas", "Aplastamiento": "aplastamiento",
                  "Culatazo": "culatazo", "Grito de aliento": "grito_de_aliento", "Muro de aliados": "muro_de_aliados",
                  "Embestida": "embestida",
                  # (02/12) martillo, hacha y mandoble
                  "Golpe sísmico": "golpe_sismico", "Onda expansiva": "onda_expansiva", "Rompecorazas": "rompecorazas",
                  "Martillo de guerra": "martillo_de_guerra", "Temblor": "temblor", "Hendedura": "hendedura",
                  "Hachazo brutal": "hachazo_brutal", "Sed de sangre": "sed_de_sangre", "Carnicería": "carniceria",
                  "Desgarro": "desgarro", "Tajo devastador": "tajo_devastador", "Molinete": "molinete",
                  "Grito de guerra": "grito_de_guerra", "Tajo del verdugo": "tajo_del_verdugo", "Segar": "segar"}
d = defaultdict(list)
for r in csv.DictReader(open(ruta, encoding="utf-8"), delimiter=";"):
    if r.get("rol") != "guerrero":
        continue
    arma = r["arma"].split("@")[0]
    if "#" not in arma:
        # la habilidad SIN arbol sale apuntada como el arma a secas: cual era, por lo que uso (columna acciones)
        usadas = [x.split(":")[0] for x in r.get("acciones", "").split(",") if x and not x.startswith(("atacar", "defender", "Poci"))]
        if not usadas:
            continue
        hab = NOMBRE_A_CLAVE.get(usadas[0], "")
        # (02/12) los tres Golpes de escudo se llaman igual: el de su escudo
        if usadas[0] == "Golpe de escudo" and "+escudo_" in arma:
            hab = "golpe_" + arma.split("+")[1].split("#")[0]
        if not hab:
            continue
    else:
        hab = arma.split("#", 1)[1]
    camino = hab.split(":", 1)[1] if ":" in hab else ""
    hab = hab.split(":", 1)[0]
    # (30/11, espada larga) CON ESCUDO y A DOS MANOS, cada una contra SU nominal (a dos manos la base ya pega x1,2)
    if "+" in arma.split("#")[0]:
        hab += " (con " + arma.split("#")[0].split("+")[1] + ")"
    try:
        d[(hab, r["escenario"], camino)].append(float(r["dano_por_turno"]))
    except ValueError:
        pass

# (26/11) y el muñeco que PEGA (lo que solo hace algo cuando te atacan), si la tanda lo trae
ESC = ["muneco", "munecos", "munecos_juntos"] + (["muneco_pega"] if any(k[1] == "muneco_pega" for k in d) else [])
habs = sorted({k[0] for k in d})
for h in habs:
    caminos = sorted({k[2] for k in d if k[0] == h and k[2] != ""})
    print("\n== %s   (%% del nominal: 1 muñeco / corro de 10 / grupo apretado)" % h)
    nom = {e: (sum(d[(h, e, "")]) / len(d[(h, e, "")])) if d[(h, e, "")] else 0.0 for e in ESC}
    print("   nominal: " + "  ".join("%s %.0f" % (e, nom[e]) for e in ESC))
    filas = []
    for c in caminos:
        v = []
        for e in ESC:
            xs = d[(h, e, c)]
            v.append(100.0 * (sum(xs) / len(xs)) / nom[e] if xs and nom[e] > 0 else float("nan"))
        filas.append((c, v))
    for c, v in sorted(filas, key=lambda f: -f[1][0]):
        print("   " + " ".join("%5.0f" % x for x in v) + "   " + c)

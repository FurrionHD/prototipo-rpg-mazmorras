# HERRAMIENTA (12/12): busca en los volcados de descripciones y cartas de los arboles lo que incumple docs/guia_textos.md
# (secciones 1, 1b, 1c y el glosario). Uso: python -I tools/revisar_textos_arboles.py  -> lista por norma, sin repetidos.
import re, sys, collections
sys.stdout.reconfigure(encoding="utf-8")
FUENTES = ["material/descripcion_todas.txt", "material/textos_arboles.txt", "material/textos_arboles_habilidades.txt"]
CTRL = r"(Aturdido|Miedo|Parálisis|Derribado|Congelado)"
NORMAS = [
    ("control sin cargas", r"(causar|dejarlo|dejarlos|dejar con|afectar con) " + CTRL + r"|(?<!barra llena, )(?<!la llena, )\bqueda (con )?" + CTRL + r"(?![^.]*barra)"),
    ("daño relativo (no de la stat)", r"del daño del hechizo|de su daño|del daño de un golpe|del golpe del hechizo|de un básico|del daño de la bola|del daño de su ataque básico"),
    ("tú", r"\b(te|tu|tus|ti|tuyos?|tuyas?)\b|\b(haces|tienes|puedes|estás|ganas|recuperas|esquivas|conservas|pierdes|corras|defiendes|escoltas)\b"),
    ("jerga", r"encaj|\bpega\b|\bpegan\b|\bpilla\b|le entra|se come|se lleva|\bprende|\bmete\b|\bmeten\b"),
    ("barra sin decir cuál", r"\bla barra\b(?! de)(?! llena)|\bsu barra\b(?! de)(?! llena)"),
    ("límite entre paréntesis", r"\(hasta [^)]*\)\.?$|\(hasta [^)]*\)\."),
    ("duración sin durante", r"(?<!durante )(?<!en )(?<!de )(?<!tras )(?<!últimos )(?<!hasta )(?<!cada )(?<!los )(?<!sus )(?<!o )\b\d+ turnos?\b(?! (de|en|más|menos|suyos?|seguidos))"),
    ("puntos (si se suma: «suma un X %»)", r"\bpuntos? (más|de probabilidad|de crítico|de precisión)"),
    ("% más sin magnitud", r"\d+(,\d+)? ?% más[.,;]"),
    ("mayúscula en medio", r"[a-záéíóúñ,] Quien la usa|de Quien"),
    ("repetido", r"\b(\w+ \w+) \1\b|\bun un\b"),
    ("x1,2 / ×", r"\bx\d|×\d"),
    ("«compañero»", r"compañer"),
]
vistos = collections.defaultdict(dict)
for f in FUENTES:
    for linea in open(f, encoding="utf-8"):
        linea = re.sub(r"^(>> |   |\s*· |\s*\[[^]]*\] )", "", linea.rstrip("\n"))
        if linea.startswith(("###", "====", "----", "NIVEL", "DESCRIPCION:", "CON NODOS")):
            linea = linea.split(": ", 1)[1] if linea.startswith(("DESCRIPCION:", "CON NODOS")) else ""
        linea = re.sub(r"«[^»]*»", "", linea)   # el sabor puede ir en «tu» y sin cifras (guia, regla 10)
        for frase in re.split(r"(?<=\.) (?=[A-ZÁÉÍÓÚ¿])| / ", linea):
            for nombre, pat in NORMAS:
                if re.search(pat, frase):
                    clave = re.sub(r"\d+([,.]\d+)?", "N", frase)
                    vistos[nombre].setdefault(clave, frase)
for nombre, _ in NORMAS:
    v = vistos.get(nombre, {})
    print("=" * 8, nombre, len(v))
    for frase in list(v.values())[: int(sys.argv[1]) if len(sys.argv) > 1 else 400]:
        print("   ", frase[:230])

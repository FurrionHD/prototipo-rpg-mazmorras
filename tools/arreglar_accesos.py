"""Arregla los avisos ACCESO de trocear_modulo (03/12): en esa linea, X.f -> X.<tema>.f si f esta en UN solo tema de las carpetas
dadas (solo en el codigo, no en el comentario). Lo ambiguo lo deja y lo dice.

  python tools/arreglar_accesos.py "<glob de los logs>" <carpeta de temas> [<carpeta> ...]
  p.ej.  python tools/arreglar_accesos.py "$TEMP/tme_*.log" scripts/ui/personaje scripts/ui/inventario"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum)\s+(\w+)", re.M)
donde = {}
for carpeta in sys.argv[2:]:
    for f in glob.glob(os.path.join(T.RAIZ, *carpeta.split("/"), "*.gd")):
        tema = os.path.basename(f)[:-3]
        for n in DEF.findall(T.leer(f)):
            if n not in ("_init",) and not n.startswith("_T"):
                donde.setdefault(n, set()).add(tema)
lineas = set()
for lg in glob.glob(sys.argv[1]):
    for l in open(lg, encoding="utf-8"):
        m = re.match(r"  ACCESO (\S+):(\d+)  ", l)
        if m:
            lineas.add((m.group(1), int(m.group(2))))
por = {}
for rel, n in lineas:
    por.setdefault(rel, []).append(n)
hechos = 0
temas_todos = set().union(*donde.values()) if donde else set()
for rel, ns in por.items():
    f = os.path.join(T.RAIZ, rel)
    L = T.leer(f).split("\n")
    for n in ns:
        l = L[n - 1]
        if l.lstrip().startswith("#"):
            continue
        corte, en = len(l), None
        for i, ch in enumerate(l):
            if en:
                if ch == en:
                    en = None
            elif ch in "\"'":
                en = ch
            elif ch == "#":
                corte = i
                break
        cod, com = l[:corte], l[corte:]

        def rep(m):
            global hechos
            if m.group(1) in temas_todos:
                return m.group(0)
            t = donde.get(m.group(2), set())
            if len(t) != 1:
                if t:
                    print("AMBIGUO %s:%d  %s -> %s" % (rel, n, m.group(0), sorted(t)))
                return m.group(0)
            hechos += 1
            return "%s.%s.%s" % (m.group(1), next(iter(t)), m.group(2))
        L[n - 1] = re.sub(r"(?<![\w.])(\w+)\.(\w+)\b", rep, cod) + com
    T.escribir(f, "\n".join(L))
print("cambiados:", hechos)

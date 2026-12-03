"""Barrido (03/12): llamadas x.f donde f se fue a un TEMA y ya no esta en su modulo, sea cual sea x (los avisos de trocear_modulo no
salen si f existe tambien en otro archivo). Hay que mirar cada una: x puede ser otra cosa con una funcion que se llama igual.

  python tools/buscar_llamadas_idas.py [modulo ...]      (sin nada: todos los cortes de MODULOS, NODOS y LIBS)"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
import trocear_modulo as M

sys.stdout.reconfigure(encoding="utf-8")
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum)\s+(\w+)", re.M)
tabla = dict(M.MODULOS)
tabla.update(M.NODOS)
pedidos = sys.argv[1:] or list(tabla)
idos = {}       # nombre -> {modulo/tema}
propios = set()
dentro = set()  # archivos del modulo y de sus temas
for k in pedidos:
    v = tabla[k]
    mod = os.path.join(T.RAIZ, *v[0].split("/"))
    if not os.path.exists(mod):
        continue
    dm = set(DEF.findall(T.leer(mod)))
    propios.add(v[3])
    dentro.add(os.path.abspath(mod))
    for f in glob.glob(os.path.join(T.RAIZ, *v[1].split("/"), "*.gd")):
        dentro.add(os.path.abspath(f))
        for n in DEF.findall(T.leer(f)):
            if n not in dm and n not in ("_init", v[3], "_pantalla"):
                idos.setdefault(n, set()).add("%s/%s" % (k, os.path.basename(f)[:-3]))
temas = {x.split("/")[1] for s in idos.values() for x in s}
n_tot = 0
for f in T.archivos():
    if os.path.abspath(f) in dentro:
        continue
    rel = os.path.relpath(f, T.RAIZ)
    for i, l in enumerate(T.leer(f).split("\n"), 1):
        c = re.sub(r'"[^"\n]*"', '""', l).split("#")[0]
        for m in re.finditer(r"(?<![\w.])(\w+)\.(\w+)\b", c):
            if m.group(2) in idos and m.group(1) not in temas and m.group(1) not in propios and m.group(1) not in ("self", "Mod") \
                    and not m.group(1).startswith("_T"):
                n_tot += 1
                print("%s:%d  %s  -> %s" % (rel, i, m.group(0), sorted(idos[m.group(2)])))
print("TOTAL:", n_tot)

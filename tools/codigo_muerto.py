"""Funciones, const y var de scripts/ que no nombra NADIE (ni en cadenas, escenas o recursos), y las que solo usan las pruebas. Es una
lista de sospechosas: mirarlas antes de borrar. (03/12)    python tools/codigo_muerto.py [cuantas]"""
import glob
import os
import re
import sys
from collections import Counter, defaultdict

import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
TOPE = int(sys.argv[1]) if len(sys.argv) > 1 else 60
juego, pruebas, defs = Counter(), Counter(), defaultdict(list)
for f in T.archivos():
    t, rel = T.leer(f), os.path.relpath(f, T.RAIZ)
    c = juego if rel.startswith("scripts") else pruebas
    for k, v in T.tokens(t):
        for w in ([v] if k == "id" else re.findall(r"\w+", v) if k == "str" else []):
            c[w] += 1
    if c is juego:
        for p in T.partir(t)[1]:
            if p.tipo in ("func", "const", "var") and p.nombre:
                defs[p.nombre].append((p.tipo, rel, p.texto.count("\n")))
fuera = set()
for e in ("tscn", "tres", "godot"):
    for f in glob.glob(os.path.join(T.RAIZ, "**", "*." + e), recursive=True):
        if os.path.getsize(f) < 400000:
            fuera |= set(re.findall(r"\w+", open(f, encoding="utf-8", errors="ignore").read()))
from_motor = re.compile(r"_(ready|process|init|input|draw|notification|exit_tree|enter_tree|physics_process|unhandled\w*|gui_input|get_\w+|set|get|"
                        r"to_string|static_init|can_drop_data|drop_data|has_point|make_custom_tooltip|forward\w*)$")
grupos = {"NO LAS NOMBRA NADIE": [], "SOLO LAS PRUEBAS": []}
for n, d in defs.items():
    if not from_motor.match(n) and n not in fuera and juego[n] == len(d):
        grupos["SOLO LAS PRUEBAS" if pruebas[n] else "NO LAS NOMBRA NADIE"] += [(x[2], n, x[0], x[1]) for x in d]
for nom, l in grupos.items():
    fs = sorted([x for x in l if x[2] == "func"], reverse=True)
    print("== %s: %d funciones (%d lineas), %d const/var" % (nom, len(fs), sum(x[0] for x in fs), len(l) - len(fs)))
    print(" | ".join("%d %s %s" % (x[0], x[1], os.path.basename(x[3])) for x in fs[:TOPE]))
    print("   const/var: " + " ".join(x[1] for x in l if x[2] != "func")[:TOPE * 30])

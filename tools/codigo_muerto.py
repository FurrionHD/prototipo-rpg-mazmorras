"""Funciones, const y var de scripts/ que no nombra NADIE (ni en cadenas, escenas o recursos), y las que solo usan las pruebas. Es una
lista de sospechosas: mirarlas antes de borrar. (03/12)
  python tools/codigo_muerto.py [cuantas]
  python tools/codigo_muerto.py --borrar [-nombre_que_se_queda ...]   borra las que no nombra nadie (ni @export ni @rpc), en rondas"""
import glob
import os
import re
import sys
from collections import Counter, defaultdict

import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
BORRAR = "--borrar" in sys.argv
QUEDAN = {a[1:] for a in sys.argv[1:] if a.startswith("-") and not a.startswith("--")} | {"_COMBATE_ANTES"}   # (esa manda en el orden de carga)
NUM = [a for a in sys.argv[1:] if a.isdigit()]
TOPE = int(NUM[0]) if NUM else 60
fuera = set()
for e in ("tscn", "tres", "godot"):
    for f in glob.glob(os.path.join(T.RAIZ, "**", "*." + e), recursive=True):
        if os.path.getsize(f) < 400000:
            fuera |= set(re.findall(r"\w+", open(f, encoding="utf-8", errors="ignore").read()))
from_motor = re.compile(r"_(ready|process|init|input|draw|notification|exit_tree|enter_tree|physics_process|unhandled\w*|gui_input|get_\w+|set|get|"
                        r"to_string|static_init|can_drop_data|drop_data|has_point|make_custom_tooltip|forward\w*)$")


def mirar():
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
    grupos = {"NO LAS NOMBRA NADIE": [], "SOLO LAS PRUEBAS": []}
    for n, d in defs.items():
        if not from_motor.match(n) and n not in fuera and juego[n] == len(d):
            grupos["SOLO LAS PRUEBAS" if pruebas[n] else "NO LAS NOMBRA NADIE"] += [(x[2], n, x[0], x[1]) for x in d]
    return grupos


def borrar(l):
    """Quita esas piezas de sus archivos, con el comentario pegado encima (los rotulos de seccion se quedan)."""
    por_f, n = defaultdict(set), 0
    for _lin, nombre, _tipo, rel in l:
        if nombre not in QUEDAN:
            por_f[rel].add(nombre)
    for rel, nombres in por_f.items():
        f = os.path.join(T.RAIZ, rel)
        cab, pz, cola = T.partir(T.leer(f))
        out = cab
        for p in pz:
            if p.nombre in nombres and p.tipo in ("func", "const", "var") and not p.texto.startswith("@"):
                out += T.sin_comentario_pegado(p.pre)
                print("  - %s  (%s)" % (p.nombre, os.path.basename(rel)))
                n += 1
            else:
                out += p.pre + p.texto
        T.escribir(f, out + cola)
    return n


if BORRAR:
    while borrar(mirar()["NO LAS NOMBRA NADIE"]):
        print("-- otra ronda")
    sys.exit(0)
grupos = mirar()
for nom, l in grupos.items():
    fs = sorted([x for x in l if x[2] == "func"], reverse=True)
    print("== %s: %d funciones (%d lineas), %d const/var" % (nom, len(fs), sum(x[0] for x in fs), len(l) - len(fs)))
    print(" | ".join("%d %s %s" % (x[0], x[1], os.path.basename(x[3])) for x in fs[:TOPE]))
    print("   const/var: " + " ".join(x[1] for x in l if x[2] != "func")[:TOPE * 30])

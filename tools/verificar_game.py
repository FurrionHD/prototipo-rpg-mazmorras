"""Comprueba que toda referencia a Game.<x> y Game.<tema>.<x> (y en game.gd, <tema>.<x>) apunte a algo que EXISTE: Godot no lo mira
siempre al compilar. Va con tools/trocear_game.py (03/12)."""
import glob
import os
import re
import sys

import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum|class)\s+(\w+)", re.M)
NODO = {"get", "set", "has_method", "call", "call_deferred", "get_tree", "is_inside_tree", "name", "process_mode", "get_script", "has_signal",
        "get_viewport", "get_window", "get_property_list", "set_process", "set_physics_process", "set_meta", "get_meta", "has_meta",
        "process_frame", "create_tween", "connect", "remove_meta", "get_instance_id", "tree_exiting"} | T.DE_NODO


def defs(t):
    d = set(DEF.findall(t))
    for e in re.findall(r"^enum\s*\{([^}]*)\}", t, re.M):
        d |= set(re.findall(r"\b([A-Z_]\w*)", e))
    return d


g = T.leer(T.GAME)
de_game = defs(g)
temas = {t: defs(T.leer(os.path.join(T.CARPETA, t + ".gd"))) for t in T.temas_de(g)}
fallos = 0
for f in T.archivos():
    t = T.leer(f)
    es_game = os.path.abspath(f) == os.path.abspath(T.GAME)
    codigo = "".join(" " if k == "com" else ('""' if k == "str" else v) for k, v in T.tokens(t))
    rel = os.path.relpath(f, T.RAIZ)
    lin = codigo.split("\n")
    for n, l in enumerate(lin, 1):
        for m in re.finditer(r"(?<![\w.])Game\.(\w+)(?:\.(\w+))?", l):
            a, b = m.groups()
            if a not in de_game and a not in NODO:
                print("%s:%d  Game.%s NO EXISTE" % (rel, n, a)); fallos += 1
            elif a in temas and b and b not in temas[a] and b not in NODO:
                print("%s:%d  Game.%s.%s NO EXISTE" % (rel, n, a, b)); fallos += 1
        if es_game:
            for m in re.finditer(r"(?<![\w.])(\w+)\.(\w+)", l):
                a, b = m.groups()
                if a in temas and b not in temas[a] and b not in NODO and b != "new":
                    print("%s:%d  %s.%s NO EXISTE" % (rel, n, a, b)); fallos += 1
print("VERIFICACION:", "limpia" if fallos == 0 else "%d problemas" % fallos)
sys.exit(1 if fallos else 0)

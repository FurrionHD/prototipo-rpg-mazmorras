"""Devuelve al MODULO las variables que trocear_modulo se llevo a sus temas (03/12): en los efectos (BestiaAire, MagiaAire...)
cada instancia se rellena desde fuera (var e = Clase.new(); e._r = ...) y la var tiene que estar en el nodo.

  python tools/devolver_vars.py <modulo> <carpeta de temas> <propio> [nombre ...]   (sin nombres: TODAS las var de los temas)

En el tema: 'var x...' fuera, y x -> <propio>.x. En el modulo: la var vuelve (antes de la marca de los temas) y <tema>.x -> x."""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
from trocear_game import tokens

sys.stdout.reconfigure(encoding="utf-8")
mod_r, carpeta, propio = sys.argv[1:4]
solo = set(sys.argv[4:])
MARCA = "# <<< FIN DE LOS TEMAS >>>\n"
mod = os.path.join(T.RAIZ, *mod_r.split("/"))
mt = T.leer(mod)
assert MARCA in mt, "el modulo no tiene la marca de los temas"
vueltas = []
n_tot = 0
for tf in sorted(glob.glob(os.path.join(T.RAIZ, *carpeta.split("/"), "*.gd"))):
    tema = os.path.basename(tf)[:-3]
    t = T.leer(tf)
    lineas = t.split("\n")
    nombres, quedan = [], []
    i = 0
    while i < len(lineas):
        m = re.match(r"^var (\w+)\b", lineas[i])
        if m and m.group(1) != propio and (not solo or m.group(1) in solo):
            # la declaracion y sus lineas de continuacion (sangradas o con { [ abiertos)
            bloque = [lineas[i]]
            prof = lineas[i].count("{") + lineas[i].count("[") + lineas[i].count("(") - lineas[i].count("}") - lineas[i].count("]") - lineas[i].count(")")
            i += 1
            while i < len(lineas) and (prof > 0 or lineas[i].startswith("\t")):
                prof += lineas[i].count("{") + lineas[i].count("[") + lineas[i].count("(") - lineas[i].count("}") - lineas[i].count("]") - lineas[i].count(")")
                bloque.append(lineas[i])
                i += 1
            nombres.append(m.group(1))
            vueltas.append("\n".join(bloque))
            continue
        quedan.append(lineas[i])
        i += 1
    if not nombres:
        continue
    t2 = "\n".join(quedan)
    tk = tokens(t2)
    out = []
    for j, (g, v) in enumerate(tk):
        prev = T.ant(tk, j) if g == "id" else ""
        out.append("%s.%s" % (propio, v) if g == "id" and v in nombres and prev != "." else v)
    T.escribir(tf, "".join(out))
    mt = re.sub(r"(?<![\w.])%s\.(%s)\b" % (tema, "|".join(nombres)), r"\1", mt)
    n_tot += len(nombres)
    print("%s: %s" % (tema, " ".join(nombres)))
mt = mt.replace(MARCA, MARCA + "\n# (03/12) Variables de cada instancia (las rellenan desde fuera): viven en el nodo, no en los temas.\n"
                + "\n".join(vueltas) + "\n")
T.escribir(mod, mt)
print("devueltas:", n_tot)

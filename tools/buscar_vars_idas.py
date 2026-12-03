"""Variables que trocear_modulo se llevo a un TEMA pero alguien toca como x.var (otra instancia: var e = Clase.new(); e._r = ...,
o Game.item_meta por un alias). trocear_modulo no lo ve como uso (03/12). Salida: modulo | tema | var | donde."""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
import trocear_modulo as M

sys.stdout.reconfigure(encoding="utf-8")
tabla = dict(M.MODULOS)
tabla.update(M.NODOS)
tabla["game"] = ("scripts/core/game.gd", "scripts/core/game", None, "Game")
codigo = {f: re.sub(r'"[^"\n]*"', '""', "\n".join(l.split("#")[0] for l in T.leer(f).split("\n"))) for f in T.archivos()}
for k, v in tabla.items():
    if not os.path.exists(v[0]):
        continue
    for tf in glob.glob(os.path.join(v[1], "*.gd")):
        tema = os.path.basename(tf)[:-3]
        for n in re.findall(r"^(?:static\s+)?var\s+(\w+)", T.leer(tf), re.M):
            if n in ("_pantalla", v[3]) or n.startswith("_T"):
                continue
            for f, c in codigo.items():
                for m in re.finditer(r"(?<![\w.])(\w+)\.%s\b" % re.escape(n), c):
                    if m.group(1) not in (v[3], tema, "self") and not (os.path.abspath(f) == os.path.abspath(tf)):
                        print("%s | %s | %s | %s %s" % (k, tema, n, os.path.relpath(f, T.RAIZ), m.group(0)))

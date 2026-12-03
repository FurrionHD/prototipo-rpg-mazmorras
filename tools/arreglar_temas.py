"""Tras trocear un NODO en varios temas: en los temas, <propio>.x que ya no esta en el modulo (se fue a OTRO tema despues) pasa a
<propio>.<tema>.x; y en el modulo, <tema>.x tiene que existir (03/12).

  python tools/arreglar_temas.py <modulo> <carpeta de temas> <propio>     p.ej. scripts/ui/maestro_menu.gd scripts/ui/maestro _menu
  (sin --arreglar solo informa)"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
import trocear_modulo as M

sys.stdout.reconfigure(encoding="utf-8")
mod_r, carpeta, propio = sys.argv[1], sys.argv[2], sys.argv[3]
arreglar = "--arreglar" in sys.argv
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum)\s+(\w+)", re.M)
mod = os.path.join(T.RAIZ, *mod_r.split("/"))
dm = set(DEF.findall(T.leer(mod)))
temas = {os.path.basename(f)[:-3]: set(DEF.findall(T.leer(f))) for f in glob.glob(os.path.join(T.RAIZ, *carpeta.split("/"), "*.gd"))}
donde = {}
for t, d in temas.items():
    for n in d:
        if n not in ("_init", propio):
            donde.setdefault(n, set()).add(t)
heredados = set()
for tabla in (M.NODOS, M.MODULOS):
    for v in tabla.values():
        if v[0] == mod_r and len(v) > 4:
            heredados = set(v[4])
OBJ = {"get", "set", "call", "call_deferred", "has_method", "connect", "emit_signal", "new", "get_meta", "set_meta", "has_meta"}
mal = hechos = 0
for f in glob.glob(os.path.join(T.RAIZ, *carpeta.split("/"), "*.gd")) + [mod]:
    t = T.leer(f)
    es_mod = os.path.abspath(f) == os.path.abspath(mod)
    t2 = t
    if not es_mod:
        def cambia(m):
            global mal, hechos
            a = m.group(1)
            if a in temas or a in dm or a in heredados or a in OBJ:
                return m.group(0)
            dt = donde.get(a, set())
            if len(dt) == 1 and arreglar:
                hechos += 1
                return "%s.%s.%s" % (propio, next(iter(dt)), a)
            mal += 1
            print("%s  %s.%s -> %s" % (os.path.relpath(f, T.RAIZ), propio, a, dt or "NO EXISTE"))
            return m.group(0)
        t2 = re.sub(r"(?<![\w.])%s\.(\w+)" % re.escape(propio), cambia, t)
    for m in re.finditer(r"(?<![\w.])(\w+)\.(\w+)", re.sub(r"#[^\n]*", "", re.sub(r'"[^"\n]*"', '""', t2))):
        if m.group(1) in temas and m.group(2) not in temas[m.group(1)] and m.group(2) not in OBJ:
            mal += 1
            print("%s  %s.%s NO EXISTE en el tema" % (os.path.relpath(f, T.RAIZ), m.group(1), m.group(2)))
    if t2 != t:
        T.escribir(f, t2)
print("cambiados: %d, sin arreglar: %d" % (hechos, mal))

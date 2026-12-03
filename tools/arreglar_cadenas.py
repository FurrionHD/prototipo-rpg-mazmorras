"""Tras trocear un NODO (piso, fx, pantalla...): arregla lo que se llama POR CADENA a algo que se fue a un tema (03/12).

  python tools/arreglar_cadenas.py <carpeta de temas> <archivo del modulo>
  p.ej.  python tools/arreglar_cadenas.py scripts/world/piso scripts/world/dungeon_floor.gd

  X.has_method("f")          -> (X.get("<tema>") != null)        (sigue preguntando "¿es un piso?")
  X.call_deferred("f", ...)  -> X.<tema>.call_deferred("f", ...)  (en el propio tema, si X es la capa: call_deferred("f"))
  call_deferred("f") suelto en el modulo -> <tema>.call_deferred("f")"""
import glob
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
carpeta, modulo = sys.argv[1], os.path.abspath(os.path.join(T.RAIZ, sys.argv[2]))
DEF = re.compile(r"^(?:static\s+)?func\s+(\w+)", re.M)
donde, ruta_de = {}, {}
for f in glob.glob(os.path.join(T.RAIZ, *carpeta.split("/"), "*.gd")):
    tema = os.path.basename(f)[:-3]
    ruta_de[os.path.abspath(f)] = tema
    for n in DEF.findall(T.leer(f)):
        if n != "_init":
            donde.setdefault(n, set()).add(tema)
unico = {n: next(iter(t)) for n, t in donde.items() if len(t) == 1}
# (03/12) Un nombre que existe tambien en OTRO archivo (p.ej. _cerrar en todos los menus) no se toca: has_method("_cerrar") puede ser
# de cualquiera. Esos se miran a mano.
fuera = set()
for f in T.archivos():
    fa = os.path.abspath(f)
    if fa != modulo and fa not in ruta_de:
        fuera |= set(DEF.findall(T.leer(f)))
for n in list(unico):
    if n in fuera:
        del unico[n]
hechos = 0
for f in T.archivos():
    t = T.leer(f)
    absf = os.path.abspath(f)
    mi_tema = ruta_de.get(absf)

    def has(m):
        global hechos
        tema = unico.get(m.group(2))
        if not tema:
            return m.group(0)
        hechos += 1
        return '(%s.get("%s") != null)' % (m.group(1), tema)

    def cd(m):
        global hechos
        rec, n = m.group(1), m.group(2)
        tema = unico.get(n)
        if not tema or rec.endswith("." + tema):
            return m.group(0)
        hechos += 1
        if rec is None or rec == "":
            return '%s.call_deferred("%s"' % (tema, n)
        if mi_tema == tema and rec in ("_piso", "_c", "_fx", "_pantalla"):
            return 'call_deferred("%s"' % n
        return '%s.%s.call_deferred("%s"' % (rec, tema, n)

    t2 = re.sub(r"([\w.]+)\.has_method\(\"(\w+)\"\)", has, t)
    t2 = re.sub(r"([\w.]+)\.call_deferred\(\"(\w+)\"", cd, t2)
    if absf == modulo:
        t2 = re.sub(r"(?<![\w.])call_deferred\(\"(\w+)\"",
                    lambda m: ('%s.call_deferred("%s"' % (unico[m.group(1)], m.group(1))) if m.group(1) in unico else m.group(0), t2)
    if t2 != t:
        T.escribir(f, t2)
print("cambiados:", hechos)

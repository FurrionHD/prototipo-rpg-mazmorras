"""Arregla lo que encuentra tools/verificar_modulos.py cuando el nombre se ha ido a un TEMA del modulo (03/12): en la linea que
dice '<alias>.<x> NO EXISTE', cambia <alias>.<x> por <alias>.<tema>.<x> (solo en el codigo, no en el comentario).

  python tools/arreglar_modulos.py <modulo>        (tactico, enemigos, habilidades, magia, espejo)

Lo que no sepa a que tema va (o este en varios) lo deja y lo dice."""
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
import trocear_modulo as M

sys.stdout.reconfigure(encoding="utf-8")
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum)\s+(\w+)", re.M)

ruta_m, carpeta, acceso, propio = M.MODULOS[sys.argv[1]]
mod = T.leer(os.path.join(T.RAIZ, *ruta_m.split("/")))
donde = {}
for tema, clase in M.temas_de(mod).items():
    m = re.search(r"^const %s = preload\(\"res://([^\"]+)\"\)" % clase, mod, re.M)
    for n in DEF.findall(T.leer(os.path.join(T.RAIZ, *m.group(1).split("/")))):
        if n not in ("_init", "_pantalla", propio):
            donde.setdefault(n, set()).add(tema)

sal = subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "verificar_modulos.py")],
                     capture_output=True, text=True, encoding="utf-8").stdout
cambios = {}
for rel, n, alias, x in re.findall(r"^(\S+):(\d+)\s+([\w.]+)\.(\w+) NO EXISTE", sal, re.M):
    if "." in alias:
        print("SIN TOCAR (dos puntos):", rel, n, alias + "." + x)
        continue
    temas = donde.get(x, set())
    if len(temas) != 1:
        print("SIN TOCAR (%s):" % ("no esta en ningun tema" if not temas else "en varios: " + ",".join(sorted(temas))), rel, n, alias + "." + x)
        continue
    cambios.setdefault(rel, []).append((int(n), alias, x, next(iter(temas))))

hechos = 0
for rel, lista in cambios.items():
    f = os.path.join(T.RAIZ, rel)
    lineas = T.leer(f).split("\n")
    for n, alias, x, tema in lista:
        l = lineas[n - 1]
        # el codigo es lo de antes del primer '#' que no este dentro de una cadena
        corte, en_cad = len(l), None
        for i, ch in enumerate(l):
            if en_cad:
                if ch == en_cad and l[i - 1] != "\\":
                    en_cad = None
            elif ch in "\"'":
                en_cad = ch
            elif ch == "#":
                corte = i
                break
        cod, com = l[:corte], l[corte:]
        nuevo, k = re.subn(r"(?<![\w.])%s\.%s\b" % (re.escape(alias), x), "%s.%s.%s" % (alias, tema, x), cod)
        if k:
            lineas[n - 1] = nuevo + com
            hechos += k
    T.escribir(f, "\n".join(lineas))
print("cambiados:", hechos)

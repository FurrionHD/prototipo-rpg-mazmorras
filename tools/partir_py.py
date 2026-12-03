"""Parte una herramienta .py muy larga en TROZOS SEGUIDOS (03/12), sin cambiar nada de lo que hace: el archivo principal se queda con
la cabecera (imports, constantes del principio) y el 'if __name__', y ejecuta los trozos EN ORDEN y en SU MISMO espacio de nombres
(exec en globals()): es como si siguieran dentro. Quien lo importa (import arboles_habilidades as A; A.f()) no nota nada.

  python tools/partir_py.py <archivo.py> <carpeta de trozos> [lineas_max=900]

Se parte por SENTENCIAS completas de primer nivel (ast): nunca a mitad de una funcion o de una tabla."""
import ast
import os
import sys

ruta, carpeta = sys.argv[1], sys.argv[2]
tope = int(sys.argv[3]) if len(sys.argv) > 3 else 900
fuente = open(ruta, encoding="utf-8").read()
crlf = "\r\n" in fuente
lineas = fuente.replace("\r\n", "\n").split("\n")
arbol = ast.parse(fuente)
st = arbol.body
# el 'if __name__' del final se queda en el principal
fin_main = None
if st and isinstance(st[-1], ast.If) and "__name__" in ast.get_source_segment(fuente, st[-1].test or st[-1]):
    fin_main = st[-1]
    st = st[:-1]
# cabecera: docstring, imports y lo que haya antes de la primera def/class
i0 = 0
while i0 < len(st) and not isinstance(st[i0], (ast.FunctionDef, ast.ClassDef, ast.AsyncFunctionDef)):
    i0 += 1
cab_fin = (st[i0].lineno - 1) if i0 < len(st) else len(lineas)
# los comentarios pegados encima de la primera def van con ella
while cab_fin > 0 and lineas[cab_fin - 1].startswith("#"):
    cab_fin -= 1


def inicio(s):
    a = s.lineno - 1
    if getattr(s, "decorator_list", None):
        a = min(d.lineno - 1 for d in s.decorator_list)
    while a > 0 and (lineas[a - 1].startswith("#") or lineas[a - 1].strip() == "") and a - 1 >= cab_fin:
        a -= 1
    return a


trozos = []
actual, desde = [], None
resto = st[i0:]
for k, s in enumerate(resto):
    a = inicio(s) if k else cab_fin
    b = s.end_lineno
    if desde is None:
        desde = a
    if actual and (b - desde) > tope:
        trozos.append((desde, inicio(s)))
        desde = inicio(s)
        actual = []
    actual.append(s)
fin_cuerpo = (fin_main.lineno - 1) if fin_main else len(lineas)
while fin_cuerpo > 0 and lineas[fin_cuerpo - 1].startswith("#"):
    fin_cuerpo -= 1
if desde is not None:
    trozos.append((desde, fin_cuerpo))
base = os.path.splitext(os.path.basename(ruta))[0]
os.makedirs(carpeta, exist_ok=True)
nombres = []
for n, (a, b) in enumerate(trozos, 1):
    nom = "%s_%d.py" % (base, n)
    cuerpo = "\n".join(lineas[a:b]).strip("\n") + "\n"
    cab = "# TROZO %d de %s (03/12): lo ejecuta %s en SU espacio de nombres (no se importa solo).\n" % (n, os.path.basename(ruta), os.path.basename(ruta))
    t = cab + cuerpo
    open(os.path.join(carpeta, nom), "w", encoding="utf-8", newline="").write(t.replace("\n", "\r\n") if crlf else t)
    nombres.append(nom)
    print("%s: lineas %d-%d (%d)" % (nom, a + 1, b, b - a))
rel = os.path.relpath(carpeta, os.path.dirname(os.path.abspath(ruta))).replace("\\", "/")
carga = ["", "# (03/12) EL CUERPO, EN TROZOS (%s/): se ejecutan aqui, en orden y en este mismo espacio de nombres." % rel,
         "import os as _os_trozos",
         "for _trozo in %r:" % nombres,
         "    _ruta_trozo = _os_trozos.path.join(_os_trozos.path.dirname(_os_trozos.path.abspath(__file__)), %r, _trozo)" % rel,
         "    exec(compile(open(_ruta_trozo, encoding=\"utf-8\").read(), _ruta_trozo, \"exec\"), globals())", ""]
nuevo = lineas[:cab_fin] + carga + (lineas[fin_cuerpo:] if fin_main else [])
t = "\n".join(nuevo)
open(ruta, "w", encoding="utf-8", newline="").write(t.replace("\n", "\r\n") if crlf else t)
print("%s: %d lineas" % (os.path.basename(ruta), len(nuevo)))

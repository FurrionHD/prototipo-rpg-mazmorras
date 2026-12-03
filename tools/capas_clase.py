"""Parte una CLASE de datos muy usada (Combatant, AbilityData) en CAPAS QUE HEREDAN (03/12): nadie de fuera cambia nada.

  campos.gd          extends <lo de antes>     las var/const/enum/signal (los campos)
  funciones_N.gd     extends la anterior       funciones "de abajo": solo llaman a funciones de su capa o de las de debajo
  <archivo>.gd       extends la ultima capa    class_name de siempre + el resto de funciones (las que llaman a todo)

  python tools/capas_clase.py <archivo.gd> <carpeta> [lineas_max_por_capa=1300]   (SECO=1: solo informa)

Las capas se eligen por el GRAFO DE LLAMADAS: nivel(f) = 1 + el mayor nivel de las que llama (los ciclos, juntos). Una capa de abajo
nunca llama a una de arriba (Godot no lo compilaria)."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
ruta = sys.argv[1]
carpeta = sys.argv[2]
tope = int(sys.argv[3]) if len(sys.argv) > 3 else 1300
seco = os.environ.get("SECO") == "1"
f_abs = os.path.join(T.RAIZ, *ruta.split("/"))
txt = T.leer(f_abs)
cab, piezas, cola = T.partir(txt)
assert cab + "".join(p.pre + p.texto for p in piezas) + cola == txt
ext = next(p for p in piezas if p.tipo == "extends").texto.strip()
cn = next(p for p in piezas if p.tipo == "class_name").texto.strip()
campos = [p for p in piezas if p.tipo in ("var", "const", "enum", "signal")]
funcs = [p for p in piezas if p.tipo == "func"]
nombres_f = {p.nombre for p in funcs}
# lo que llama cada funcion (por nombre suelto o self.x, fuera de cadenas y comentarios)
llama = {}
for p in funcs:
    tk = T.tokens(p.texto)
    s = set()
    for i, (g, v) in enumerate(tk):
        if g == "id" and v in nombres_f and v != p.nombre:
            a = T.ant(tk, i)
            if a != "." or (i >= 2 and tk[i - 2][1] == "self"):
                s.add(v)
    llama[p.nombre] = s
# los que deben ir ARRIBA del todo (los del motor y _init: arrancan con todo montado)
ARRIBA = {"_init", "_to_string", "_notification", "_get", "_set", "_get_property_list"}
# niveles con ciclos: iterar hasta que no cambie (un ciclo sube junto)
nivel = {n: 0 for n in nombres_f}
for _ in range(len(nombres_f) + 2):
    cambia = False
    for n in nombres_f:
        nv = 1 + max([nivel[m] for m in llama[n]], default=-1)
        if nv > nivel[n] and nv < len(nombres_f) + 1:
            nivel[n] = nv
            cambia = True
    if not cambia:
        break
for n in ARRIBA & nombres_f:
    nivel[n] = 10 ** 6
# ciclos: si f llama a g y nivel(g) >= nivel(f), juntarlos al mayor (repetir)
cambia = True
while cambia:
    cambia = False
    for n in nombres_f:
        for m in llama[n]:
            if nivel[m] >= nivel[n] and nivel[n] < 10 ** 6:
                nivel[n] = nivel[m] + (0 if m in llama.get(m, ()) else 0)
                if nivel[m] > nivel[n] or (nivel[m] == nivel[n] and n in llama[m]):
                    pass
    # comprobacion de verdad: nadie llama hacia arriba
    for n in nombres_f:
        for m in llama[n]:
            if nivel[m] > nivel[n]:
                nivel[n] = nivel[m]
                cambia = True
por = {p.nombre: p for p in funcs}
tam = {n: (por[n].pre + por[n].texto).count("\n") for n in nombres_f}
orden = sorted(nombres_f, key=lambda n: (nivel[n], list(por).index(n)))
capas = [[]]
usado = 0
lineas_campos = sum((p.pre + p.texto).count("\n") for p in campos)
print("campos: %d lineas (%d piezas)" % (lineas_campos, len(campos)))
for n in orden:
    if nivel[n] >= 10 ** 6:
        continue
    if usado + tam[n] > tope and capas[-1]:
        # no partir un nivel por la mitad si alguno de ese nivel llama a otro de ese nivel (ciclo): basta con que nadie llame arriba
        capas.append([])
        usado = 0
    capas[-1].append(n)
    usado += tam[n]
arriba = [n for n in orden if nivel[n] >= 10 ** 6]
# la ultima capa se queda en el archivo de siempre con lo de ARRIBA
final = capas.pop() + arriba if capas else arriba
# comprobacion: ninguna funcion llama a otra de una capa superior
capa_de = {}
for i, c in enumerate(capas):
    for n in c:
        capa_de[n] = i
for n in final:
    capa_de[n] = len(capas)
malos = [(n, m) for n in nombres_f for m in llama[n] if capa_de[m] > capa_de[n]]
for i, c in enumerate(capas):
    print("funciones_%d: %d funciones, %d lineas" % (i + 1, len(c), sum(tam[n] for n in c)))
print("%s: %d funciones, %d lineas" % (os.path.basename(ruta), len(final), sum(tam[n] for n in final) + cab.count("\n")))
if malos:
    print("LLAMADAS HACIA ARRIBA (no compilaria):", malos[:10])
    sys.exit(1)
if seco:
    sys.exit(0)
os.makedirs(os.path.join(T.RAIZ, *carpeta.split("/")), exist_ok=True)
raya = "# " + "=" * 60 + "\n"
base = "res://%s/campos.gd" % carpeta
nombre = os.path.basename(ruta)
T.escribir(os.path.join(T.RAIZ, *carpeta.split("/"), "campos.gd"),
           raya + "# LOS CAMPOS DE %s (03/12): la clase base de sus capas. Nadie de fuera la nombra: se usa como %s.\n" % (nombre, cn.split()[-1])
           + raya + ext + "\n\n" + "".join(p.pre + p.texto for p in campos).strip("\n") + "\n")
anterior = base
for i, c in enumerate(capas):
    nom = "funciones_%d.gd" % (i + 1)
    T.escribir(os.path.join(T.RAIZ, *carpeta.split("/"), nom),
               raya + "# FUNCIONES DE %s, capa %d (03/12): solo llaman a funciones de esta capa o de las de debajo.\n" % (nombre, i + 1)
               + raya + 'extends "%s"\n\n' % anterior + "".join(por[n].pre + por[n].texto for n in sorted(c, key=list(por).index)).strip("\n") + "\n")
    anterior = "res://%s/%s" % (carpeta, nom)
resto = cab + 'extends "%s"\n%s\n' % (anterior, cn)
resto += "# (03/12) LAS CAPAS: los campos en %s/campos.gd y las funciones de abajo en %s/funciones_N.gd (heredan una de otra).\n" % (carpeta, carpeta)
resto += "".join(por[n].pre + por[n].texto for n in sorted(final, key=list(por).index)) + cola
T.escribir(f_abs, resto)
print("hecho")

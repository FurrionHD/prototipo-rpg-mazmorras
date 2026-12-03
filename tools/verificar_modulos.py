"""Comprueba que cada <modulo>.<x> y <modulo>.<tema>.<x> de la pantalla de combate apunte a algo que EXISTE (03/12). Los modulos
(combat.turno_mapa, _pantalla.enemigos...) no van tipados, asi que Godot no lo mira al compilar: un nombre que se ha ido a un tema
o se ha borrado solo revienta al jugar. Va con tools/trocear_modulo.py.

  python tools/verificar_modulos.py          (desde la raiz o desde tools/)

Mira: (1) en todo el juego y las pruebas, <acceso>.<x>[.<y>] de cada modulo de combat.gd (y los alias: var tm = combat.turno_mapa);
(2) dentro de cada modulo, <tema>.<y>; (3) dentro de cada tema, Mod.<x> y <propio>.<x> (_tm.x)."""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trocear_game as T
import trocear_modulo as M

sys.stdout.reconfigure(encoding="utf-8")
DEF = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(?:func|var|const|signal|enum|class)\s+(\w+)", re.M)
# Lo que ya trae un RefCounted / Object
OBJ = {"get", "set", "has_method", "call", "call_deferred", "callv", "get_script", "set_meta", "get_meta", "has_meta", "remove_meta",
       "connect", "disconnect", "is_connected", "emit_signal", "get_instance_id", "new", "free", "notification", "get_class", "is_class",
       "set_script", "get_property_list", "get_method_list", "has_signal", "to_string", "reference", "unreference", "_init"}
COMBAT = os.path.join(T.RAIZ, "scripts", "ui", "combat.gd")


def defs(t):
    d = set(DEF.findall(t))
    for e in re.findall(r"^enum\s+\w*\s*\{([^}]*)\}", t, re.M):
        d |= set(re.findall(r"\b([A-Z_]\w*)", e))
    return d


def limpio(t):
    """El codigo sin comentarios ni cadenas (se cuentan como vacias)."""
    return "".join(" " if k == "com" else ('""' if k == "str" else v) for k, v in T.tokens(t))


# Los modulos de combat.gd: var <acceso> = <Const>.new(self) con const <Const> = preload("res://...")
c = T.leer(COMBAT)
pre = dict(re.findall(r"^const (\w+) *:?= *preload\(\"res://([^\"]+)\"\)", c, re.M))
mods = {}   # acceso -> (ruta, propio o None)
for acceso, k in re.findall(r"^var (\w+)\s*(?::[^=\n]*)?=\s*(\w+)\.new\(self\)", c, re.M):
    if k in pre and pre[k].startswith("scripts/ui/"):
        mods[acceso] = (pre[k], None)
for nombre, (ruta, carpeta, acceso, propio) in M.MODULOS.items():
    mods[acceso] = (ruta, propio)

info = {}   # acceso -> (defs del modulo, {tema: defs del tema}, ruta, propio)
for acceso, (ruta, propio) in mods.items():
    f = os.path.join(T.RAIZ, *ruta.split("/"))
    if not os.path.exists(f):
        continue
    t = T.leer(f)
    temas = {}
    for tema, clase in M.temas_de(t).items():
        m = re.search(r"^const %s = preload\(\"res://([^\"]+)\"\)" % clase, t, re.M)
        if m:
            temas[tema] = defs(T.leer(os.path.join(T.RAIZ, *m.group(1).split("/"))))
    info[acceso] = (defs(t), temas, f, propio)

fallos = 0


def mal(rel, n, txt):
    global fallos
    print("%s:%d  %s NO EXISTE" % (rel, n, txt))
    fallos += 1


def mirar(rel, lin, nombre, d, temas, permitir=()):
    """Busca <nombre>.<x>[.<y>] en las lineas y comprueba x en d (o es tema) y, si es tema, y en el tema."""
    pat = re.compile(r"(?<![\w])%s\.(\w+)(?:\.(\w+))?" % re.escape(nombre))
    for n, l in enumerate(lin, 1):
        for m in pat.finditer(l):
            a, b = m.groups()
            if a in temas:
                if b and b not in temas[a] and b not in OBJ:
                    mal(rel, n, "%s.%s.%s" % (nombre, a, b))
            elif a not in d and a not in OBJ and a not in permitir:
                mal(rel, n, "%s.%s" % (nombre, a))


archivos = T.archivos()
rutas_temas = {}
for acceso, (d, temas, f, propio) in info.items():
    t = T.leer(f)
    for clase_ruta in re.findall(r"^const _T\w+ = preload\(\"res://([^\"]+)\"\)", t, re.M):
        rutas_temas[os.path.abspath(os.path.join(T.RAIZ, *clase_ruta.split("/")))] = acceso

# ALIAS DE CLASE: 'var t = null' arriba y luego 't = combat.turno_mapa' dentro de una funcion valen para TODO el archivo y para los
# que heredan de el (extends "res://tools/base_prueba_arbol.gd").
de_clase = {}   # ruta absoluta -> {acceso: {nombres}}
for f in archivos:
    t = T.leer(f)
    for acceso in info:
        for n in re.findall(r"^\s+(\w+)\s*=\s*[\w.]+\.%s\s*$" % acceso, t, re.M):
            if re.search(r"^var %s\b" % n, t, re.M):
                de_clase.setdefault(os.path.abspath(f), {}).setdefault(acceso, set()).add(n)


def heredados_de(t):
    out = {}
    m = re.search(r"^extends\s+\"res://([^\"]+)\"", t, re.M)
    if m:
        padre = os.path.abspath(os.path.join(T.RAIZ, *m.group(1).split("/")))
        for acc, ns in de_clase.get(padre, {}).items():
            out.setdefault(acc, set()).update(ns)
        if os.path.exists(padre):
            for acc, ns in heredados_de(T.leer(padre)).items():
                out.setdefault(acc, set()).update(ns)
    return out


for f in archivos:
    t = T.leer(f)
    rel = os.path.relpath(f, T.RAIZ)
    lin = limpio(t).split("\n")
    absf = os.path.abspath(f)
    clase_al = heredados_de(t)
    for acc, ns in de_clase.get(absf, {}).items():
        clase_al.setdefault(acc, set()).update(ns)
    for acceso, (d, temas, fm, propio) in info.items():
        for x in clase_al.get(acceso, ()):
            mirar(rel, lin, x, d, temas)
        # (1) desde fuera: X.<acceso>.<a>[.<b>] y sus alias
        pat = re.compile(r"(?<![\w.])(?:_pantalla|pantalla|combat|_combat|pelea|_pelea|espejo|anfitrion|cp|pv)\.%s\.(\w+)(?:\.(\w+))?" % acceso)
        for n, l in enumerate(lin, 1):
            for m in pat.finditer(l):
                a, b = m.groups()
                if a in temas:
                    if b and b not in temas[a] and b not in OBJ:
                        mal(rel, n, "%s.%s.%s" % (acceso, a, b))
                elif a not in d and a not in OBJ:
                    mal(rel, n, "%s.%s" % (acceso, a))
        if propio:
            # alias: var tm = combat.turno_mapa / = combat.get("turno_mapa") (solo esos, no cualquier 'var t = ...enemigos')
            pre_ok = r"(?:_pantalla|pantalla|combat|_combat|pelea|_pelea|espejo|anfitrion|cp|pv)"
            # Un alias vale desde su linea hasta la siguiente 'func' de primer nivel (o todo el archivo si es de primer nivel).
            # turno_mapa es un nombre unico: vale con cualquier delante (h.turno_mapa, c.pelea.turno_mapa...). Y los suyos por tipo.
            pre_x = r"[\w.()\[\]\"]+" if acceso == "turno_mapa" else pre_ok
            decl = re.compile(r"^(\s*)(?:var\s+)?([A-Za-z_]\w*)\s*(?::[^=]*)?=\s*%s\.(?:%s\b(?!\s*\.)\s*$|get\(\"%s\"\))" % (pre_x, acceso, acceso))
            if acceso == "turno_mapa":
                decl = re.compile(decl.pattern + r"|^(\s*)var\s+([A-Za-z_]\w*)\s*:\s*TacticoDePrueba\b")
                if re.search(r"^var _t = null\s*#\s*CombatTactico", t, re.M):
                    mirar(rel, lin, "_t", d, temas)
            crudo = t.split("\n")
            for i, l in enumerate(crudo):
                m = decl.match(l)
                if not m:
                    continue
                g = [x for x in m.groups() if x is not None]
                sangria, nombre = (g[0], g[1]) if len(g) == 2 else ("", g[0])
                if nombre in (propio, "self", "_pantalla", "combat", "pelea"):
                    continue
                fin = len(lin)
                if sangria:
                    for j in range(i + 1, len(crudo)):
                        if re.match(r"(static\s+)?func\s", crudo[j]):
                            fin = j
                            break
                tramo = [""] * i + lin[i:fin]
                # Lo que añade la clase de prueba (class TacticoDePrueba extends combat_tactico) tambien vale
                propios_prueba = set(re.findall(r"^\t(?:var|func)\s+(\w+)", t.split("class TacticoDePrueba", 1)[1].split("\nfunc ", 1)[0], re.M)) \
                    if "class TacticoDePrueba" in t else set()
                mirar(rel, tramo, nombre, d, temas, propios_prueba)
        # (2) dentro del modulo: <tema>.<b>
        if absf == os.path.abspath(fm):
            for tema, dt in temas.items():
                mirar(rel, lin, tema, dt, {})
        # (3) dentro de un tema: Mod.<x> y <propio>.<x>
        if rutas_temas.get(absf) == acceso:
            mirar(rel, lin, "Mod", d, {})
            if propio:
                mirar(rel, lin, propio, d, temas)

# (4) LOS TEMAS DE LA PANTALLA (combat.gd): <pre>.<tema>.<x> tiene que existir, y <pre>.<x> no puede ser algo que ya se fue a un tema.
temas_p = {}
for tema, clase in M.temas_de(c).items():
    m = re.search(r"^const %s = preload\(\"res://([^\"]+)\"\)" % clase, c, re.M)
    if m:
        temas_p[tema] = defs(T.leer(os.path.join(T.RAIZ, *m.group(1).split("/"))))
if temas_p:
    de_c = defs(c)
    idos = set().union(*temas_p.values()) - de_c - OBJ - {"_pantalla"}
    pre_p = re.compile(r"(?<![\w.])(%s)\.(\w+)(?:\.(\w+))?" % M.PRE_PANTALLA)
    for f in archivos:
        rel = os.path.relpath(f, T.RAIZ)
        es_c = os.path.abspath(f) == os.path.abspath(COMBAT)
        for n, l in enumerate(limpio(T.leer(f)).split("\n"), 1):
            for m in pre_p.finditer(l):
                p, a, b = m.groups()
                if a in temas_p:
                    if b and b not in temas_p[a] and b not in OBJ:
                        mal(rel, n, "%s.%s.%s" % (p, a, b))
                elif a in idos and p in ("_pantalla", "pantalla", "combat", "_combat"):
                    mal(rel, n, "%s.%s (se fue a un tema)" % (p, a))
            if es_c:
                for m in re.finditer(r"(?<![\w.])(\w+)\.(\w+)", l):
                    if m.group(1) in temas_p and m.group(2) not in temas_p[m.group(1)] and m.group(2) not in OBJ:
                        mal(rel, n, "%s.%s" % m.groups())

# (5) X._TClase.f: por la CLASE solo lo estatico (static func, const, enum). Una func normal por la clase da Nil (prueba_runas, 03/12).
clases = {}
for f in archivos:
    for cl, rt in re.findall(r"^const (_T\w+) = preload\(\"res://([^\"]+)\"\)", T.leer(f), re.M):
        ruta_t = os.path.join(T.RAIZ, *rt.split("/"))
        if os.path.exists(ruta_t):
            s = T.leer(ruta_t)
            clases[cl] = set(re.findall(r"^static (?:func|var) (\w+)", s, re.M)) | set(re.findall(r"^(?:const|enum) (\w+)", s, re.M))
for f in archivos:
    rel = os.path.relpath(f, T.RAIZ)
    for n, l in enumerate(limpio(T.leer(f)).split("\n"), 1):
        for m in re.finditer(r"\b(_T[A-Z][a-z]\w*)\.(\w+)", l):
            if m.group(1) in clases and m.group(2) != "new" and m.group(2) not in clases[m.group(1)]:
                mal(rel, n, "%s.%s (no es estatico: va por la instancia)" % m.groups())

print("VERIFICACION DE MODULOS:", "limpia" if fallos == 0 else "%d problemas" % fallos)
sys.exit(1 if fallos else 0)

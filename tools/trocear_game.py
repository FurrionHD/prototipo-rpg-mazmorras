"""Saca funciones de scripts/core/game.gd a un TEMA: un Node hijo de Game en scripts/core/game/<tema>.gd, que se usa
Game.<tema>.<funcion> (03/12, memoria trocear-tras-ballesta). Reescribe el tema, lo que queda en game.gd y TODAS las llamadas.

  python tools/trocear_game.py <tema> "<cabecera>" <func1>..<func2> [<funcX> ...] [-<func a excluir>]   (SECO=1: solo informa)

Se llevan con ellas las const/var/enum que SOLO usan ellas (dentro de game.gd). Se queda en Game lo que tiene get/set, lo que se nombra en
una CADENA por ahi (Game.get("x")) y lo que se inicializa con algo que se queda. Las const que son un preload se COPIAN.
Al final avisa de lo que no puede arreglar solo: cadenas con el nombre de algo mudado y accesos x.<mudado> que no son de Game.
Despues: tools/verificar_game.py y prueba_cargar_todo."""
import glob
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(RAIZ, "scripts", "core", "game.gd")
CARPETA = os.path.join(RAIZ, "scripts", "core", "game")
TOK = re.compile(r'(?P<com>#[^\n]*)|(?P<str>[&^$r]?"""[\s\S]*?"""|[&^$r]?"(?:\\[\s\S]|[^"\\])*"|[&^$r]?\'(?:\\[\s\S]|[^\'\\])*\')'
                 r'|(?P<num>\d[\w.]*)|(?P<id>[A-Za-z_]\w*)|(?P<esp>[ \t\r]+)|(?P<nl>\n)|(?P<otro>.)')
# metodos de Node que en el tema tienen que seguir siendo los de Game
DE_NODO = {"add_child", "remove_child", "get_children", "get_child", "get_child_count", "get_node", "get_node_or_null", "has_node",
           "move_child", "call_deferred", "set_process", "set_physics_process", "process_mode"}


def leer(p):
    return open(p, encoding="utf-8", newline="").read().replace("\r\n", "\n")


def escribir(p, t):
    crlf = os.path.exists(p) and b"\r\n" in open(p, "rb").read()
    open(p, "w", encoding="utf-8", newline="").write(t.replace("\n", "\r\n") if crlf else t)


def tokens(t):
    return [(m.lastgroup, m.group()) for m in TOK.finditer(t)]


def sig(tk, i):
    for k in range(i + 1, len(tk)):
        if tk[k][0] not in ("esp", "nl", "com"):
            return tk[k][1]
    return ""


def ant(tk, i):
    for k in range(i - 1, -1, -1):
        if tk[k][0] != "esp":
            return tk[k][1]
    return ""


class Pieza:
    """Una cosa de primer nivel (func, var, const, enum, class) con sus comentarios de encima."""
    def __init__(self, texto, tipo, nombre, pre):
        self.texto, self.tipo, self.nombre, self.pre = texto, tipo, nombre, pre

    def usa(self, nombres):
        return refs(self.texto, nombres)


def locales(tk):
    """Nombres propios de una funcion: parametros (suyos y de sus lambdas), var, const y for."""
    out = set()
    for i, (g, v) in enumerate(tk):
        if g != "id":
            continue
        if v in ("var", "const", "for"):
            for k in range(i + 1, len(tk)):
                if tk[k][0] == "id":
                    out.add(tk[k][1])
                    break
        elif v == "func":
            k = i + 1
            while k < len(tk) and tk[k][1] != "(":
                k += 1
            prof, espera = 0, True
            while k < len(tk):
                s = tk[k][1]
                if s in "([{" and tk[k][0] == "otro":
                    prof += 1
                elif s in ")]}" and tk[k][0] == "otro":
                    prof -= 1
                    if prof == 0:
                        break
                elif s == "," and prof == 1:
                    espera = True
                elif tk[k][0] == "id" and espera and prof == 1:
                    out.add(s)
                    espera = False
                k += 1
    return out


def recorrer(texto, nombres, fn):
    """Cambia cada referencia suelta a uno de 'nombres' por fn(nombre)."""
    tk = tokens(texto)
    es_func = any(v == "func" for g, v in tk[:40] if g == "id") or "\nfunc " in "\n" + texto or "\nstatic func " in "\n" + texto
    loc = locales(tk) if es_func else set()
    out = []
    for i, (g, v) in enumerate(tk):
        if g == "id" and v in nombres and ant(tk, i) not in (".", "func", "var", "const", "enum", "for", "signal", "class"):
            s = sig(tk, i)
            if v not in loc or (s == "(" and nombres[v] == "func"):
                v = fn(v)
        out.append(v)
    return "".join(out)


def refs(texto, nombres):
    vistas = set()
    recorrer(texto, nombres, lambda n: (vistas.add(n), n)[1])
    return vistas


def partir(txt):
    """Cabecera + lista de piezas, en orden. La union de todo es el texto original."""
    tk = tokens(txt)
    ini, pos, prof, col0 = [], 0, 0, True
    for g, v in tk:
        if g == "nl":
            col0 = True
        elif g == "otro" and v in "([{":
            prof += 1; col0 = False
        elif g == "otro" and v in ")]}":
            prof -= 1; col0 = False
        else:
            if col0 and prof == 0 and (g == "id" or v == "@"):
                # una anotacion sola en su linea (@rpc(...)) es de la funcion de debajo
                if not (ini and re.match(r"@\w+(\([^)]*\))?(\s|#[^\n]*\n)*\Z", txt[ini[-1]:pos])):
                    ini.append(pos)
            col0 = False
        pos += len(v)
    piezas, fin_ant = [], None
    cab = txt[:ini[0]]
    for k, a in enumerate(ini):
        b = ini[k + 1] if k + 1 < len(ini) else len(txt)
        tramo = txt[a:b]
        # el final (comentarios de columna 0 y lineas en blanco) es de la pieza siguiente
        lin = tramo.split("\n")
        n = len(lin)
        while n > 1 and (lin[n - 1].strip() == "" or lin[n - 1].startswith("#")):
            n -= 1
        cuerpo, cola = "\n".join(lin[:n]), "\n".join(lin[n:])
        if n < len(lin):
            cuerpo += "\n"
        pre = fin_ant if fin_ant is not None else ""
        m = re.match(r"(?:@[\w]+(?:\([^)]*\))?(?:\s|#[^\n]*\n)+)*(?:static\s+)?(func|var|const|enum|class|signal|extends|class_name)\b\s*(\w*)", cuerpo)
        assert m, cuerpo[:80]
        piezas.append(Pieza(cuerpo, m.group(1), m.group(2), pre))
        fin_ant = cola
    return cab, piezas, fin_ant or ""


def sin_comentario_pegado(pre):
    """Lo que hay encima de una pieza que se borra, sin SU comentario (los rotulos de seccion se quedan)."""
    pre = pre.rstrip("\n")
    corte = pre.rfind("\n\n")
    bloque = pre[corte + 2:] if corte >= 0 else pre.lstrip("\n")
    if "====" in bloque or "---" in bloque:
        return pre + "\n"
    return pre[:corte] + "\n" if corte >= 0 else ""


def archivos():
    return [f for c in ("scripts", "tools") for f in glob.glob(os.path.join(RAIZ, c, "**", "*.gd"), recursive=True)]


def temas_de(txt):
    """tema -> clase const, de las lineas 'var <tema>: _T<Clase> = ...'"""
    return dict(re.findall(r"^var (\w+): (_T\w+) = _T\w+\.new\(\)", txt, re.M))


def main():
    tema, cabecera, marcas = sys.argv[1], sys.argv[2], sys.argv[3:]
    seco = os.environ.get("SECO") == "1"
    txt = leer(GAME)
    cab, piezas, cola = partir(txt)
    assert cab + "".join(p.pre + p.texto for p in piezas) + cola == txt, "el partidor no cuadra"
    nombres = {p.nombre: p.tipo for p in piezas if p.nombre and p.tipo not in ("extends", "class_name")}
    for v in {v for g, v in tokens(txt) if g == "id"}:
        assert v != tema or os.path.exists(os.path.join(CARPETA, tema + ".gd")), "el nombre '%s' ya se usa en game.gd" % tema
    ordf = [p.nombre for p in piezas if p.tipo == "func"]
    elegidas = []
    for m in marcas:
        if m.startswith("-"):
            elegidas = [e for e in elegidas if e != m[1:]]
        elif ".." in m:
            a, b = m.split("..")
            assert ordf.index(a) <= ordf.index(b), m
            elegidas += ordf[ordf.index(a):ordf.index(b) + 1]
        else:
            assert m in ordf, m
            elegidas.append(m)
    assert not any(e in ("_ready", "_process", "_init", "_unhandled_key_input", "_notification") for e in elegidas), "lleva una del motor"
    mudadas = set(elegidas)

    # lo que solo usan ellas
    por = {p.nombre: p for p in piezas if p.nombre}
    usos = {n: set() for n in nombres}
    for p in piezas:
        for r in p.usa(nombres):
            if r != p.nombre:
                usos[r].add(p.nombre)
    todo = {f: leer(f) for f in archivos()}
    cadenas = set()
    for f, t in todo.items():
        cadenas |= set(re.findall(r"[\"'](\w+)[\"']", t))
    es_preload = {n for n, p in por.items() if p.tipo == "const" and re.search(r"=\s*preload\(", p.texto)}
    cand = {n for n, p in por.items() if p.tipo in ("const", "var", "enum") and n not in es_preload and n not in mudadas
            and usos[n] and not (p.tipo == "var" and (n in cadenas or p.texto.lstrip().startswith("@")
                                                     or re.search(r":\s*\n\s+(get|set)\b", p.texto)))
            and not p.texto.startswith("var") * bool(re.match(r"var \w+: _T\w+ = _T", p.texto))}
    cambia = True
    while cambia:
        cambia = False
        for n in list(cand):
            # todos sus usos van en el tema, y lo que usa para nacer tambien
            dentro = por[n].usa(nombres) - {n} - es_preload
            if not usos[n] <= (mudadas | cand) or not dentro <= (mudadas | cand) or dentro & set(ordf):
                cand.discard(n)
                cambia = True
    mudadas |= cand
    copias = set()
    for n in mudadas:
        copias |= por[n].usa(nombres) & es_preload

    # --- el tema
    quedan = {n: t for n, t in nombres.items() if n not in mudadas and n not in copias}
    ya = temas_de(txt)

    def en_tema(t):
        t = recorrer(t, quedan, lambda n: "Game." + n)
        tk = tokens(t)
        loc = locales(tk)
        out = []
        for i, (g, v) in enumerate(tk):
            if g == "id" and ant(tk, i) != "." and v not in loc:
                if v == "self":
                    v = "Game"
                elif v in DE_NODO:
                    v = "Game." + v
            out.append(v)
        return "".join(out)

    cuerpo, huecos = "", 0
    for p in piezas:
        if p.nombre in mudadas:
            cuerpo += en_tema(p.pre + p.texto)
    ruta = os.path.join(CARPETA, tema + ".gd")
    raya = "# " + "=" * 60 + "\n"
    cab_t = "# %s\n" % "\n# ".join(cabecera.split("\\n"))
    cps = "".join(p.texto for p in piezas if p.nombre in copias)
    nuevo = raya + cab_t + raya + "extends Node\n\n" + (cps + "\n" if cps else "") + "\n" + cuerpo.strip("\n") + "\n"

    # --- lo que queda en game.gd
    mud_t = {n: nombres[n] for n in mudadas}
    resto = cab
    for p in piezas:
        if p.nombre in mudadas:
            # una cabecera de seccion que va delante se va con ella
            continue
        resto += p.pre + recorrer(p.texto, mud_t, lambda n: tema + "." + n)
    resto += cola
    clase = "_T" + "".join(x.capitalize() for x in tema.split("_"))
    linea = 'const %s = preload("res://scripts/core/game/%s.gd")\nvar %s: %s = %s.new()   # %s\n' % (
        clase, tema, tema, clase, clase, cabecera.split("\\n")[0].split(":")[0].strip().lower())
    MARCA = "# <<< FIN DE LOS TEMAS >>>\n"
    assert MARCA in resto, "falta la marca de los temas en game.gd"
    resto = resto.replace(MARCA, linea + MARCA)

    print("%s: %d funciones, %d const/var (%s), %d lineas; game.gd %d -> %d" % (
        tema, len(elegidas), len(cand), " ".join(sorted(cand))[:300], nuevo.count("\n"), txt.count("\n"), resto.count("\n")))
    if seco:
        return
    os.makedirs(CARPETA, exist_ok=True)
    assert not os.path.exists(ruta), "ya existe " + ruta
    open(ruta, "w", encoding="utf-8", newline="").write(nuevo)
    escribir(GAME, resto)

    # --- las llamadas de fuera (y las de los otros temas)
    pat = re.compile(r"\bGame\.(%s)\b" % "|".join(sorted(mudadas, key=len, reverse=True)))
    n_f = 0
    for f, t in todo.items():
        if os.path.abspath(f) in (os.path.abspath(GAME), os.path.abspath(ruta)):
            continue
        t2 = pat.sub(lambda m: "Game.%s.%s" % (tema, m.group(1)), t)
        if t2 != t:
            escribir(f, t2)
            n_f += 1
    print("  llamadas cambiadas en %d archivos" % n_f)

    # --- avisos
    otras = set()
    for f in archivos():
        if os.path.abspath(f) in (os.path.abspath(GAME), os.path.abspath(ruta)):
            continue
        otras |= set(re.findall(r"^\s*(?:static\s+)?(?:func|var|const)\s+(\w+)", leer(f), re.M))
    for f in archivos():
        rel = os.path.relpath(f, RAIZ)
        for n, l in enumerate(leer(f).split("\n"), 1):
            for m in re.finditer(r"[\"'](\w+)[\"']", l.split("  #")[0] if not l.lstrip().startswith("#") else ""):
                if m.group(1) in mudadas and re.search(r"(call|call_deferred|get|set|has_method|Callable)\w*\([^)]*$", l[:m.start()]):
                    print("  CADENA %s:%d  %s" % (rel, n, l.strip()[:130]))
            if not l.lstrip().startswith("#"):
                for m in re.finditer(r"(\w+)\.(\w+)\b", l):
                    if m.group(2) in mudadas and m.group(2) not in otras and m.group(1) != tema and m.group(1) != "Game":
                        print("  ACCESO %s:%d  %s" % (rel, n, l.strip()[:130]))


if __name__ == "__main__":
    main()

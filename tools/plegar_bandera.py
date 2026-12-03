"""Da por VERDADERA una bandera del codigo y borra lo que ya no se alcanza (03/12: 'tactico', al quitar el combate en fila).
  python tools/plegar_bandera.py tactico archivo.gd [...]    (SECO=1: solo cuenta)
Entiende: if/elif/else/while, A if bandera else B, and/or/not y los parentesis. 'x.bandera' tambien cuenta (x = _pantalla, combat, self, p).
Lo de detras de un return suelto en el mismo bloque se borra. Lo raro (asignarla, pasarla) se queda y se lista."""
import os
import re
import sys

import trocear_game as T

sys.stdout.reconfigure(encoding="utf-8")
BAND = sys.argv[1]
V, F = "\x01V", "\x01F"
SIGUE = chr(92) + chr(10)   # la barra de "sigue en la linea de abajo"
ABRE, CIERRA = "([{", ")]}"


def toks(s):
    out = []
    for k, v in T.tokens(s.replace(SIGUE, "")):
        if v == "=" and out and out[-1] in tuple("!=<>+-*/%&|^:"):   # != == <= += := son UN operador
            out[-1] += v
        else:
            out.append(v)
    return out


def marcar(tk):
    out, i = [], 0
    while i < len(tk):
        if tk[i] in ("_pantalla", "combat", "self", "p", "_p", "_combat", "pantalla") and tk[i + 1:i + 3] == [".", BAND]:
            out.append(V); i += 3; continue
        if tk[i] == BAND and (not out or out[-1] != ".") and not (i + 1 < len(tk) and tk[i + 1] == "("):
            j = i + 1
            while j < len(tk) and tk[j].isspace():
                j += 1
            if not (j < len(tk) and tk[j] == "=") and not (j < len(tk) and tk[j] == ":" and "var" in tk[:i]):
                out.append(V); i += 1; continue
        out.append(tk[i]); i += 1
    return out


def partir(tk, seps):
    """Trozos de nivel 0 y sus separadores."""
    tr, s, prof, act = [], [], 0, []
    for v in tk:
        if len(v) == 1 and v in ABRE:
            prof += 1
        elif len(v) == 1 and v in CIERRA:
            prof -= 1
        if prof == 0 and v in seps:
            tr.append(act); s.append(v); act = []
        else:
            act.append(v)
    tr.append(act)
    return tr, s


def val(tk):
    j = "".join(tk).strip()
    return j if j in (V, F) else None


def borde(tk):
    a = "".join(tk)
    return a[:len(a) - len(a.lstrip())], a[len(a.rstrip()):]


def expr(tk):
    if V not in tk and F not in tk:
        return tk
    # ternario: A if C else B
    tr, s = partir(tk, ("if", "else"))
    if s[:2] == ["if", "else"]:
        c = expr(tr[1])
        a = expr(tr[0])
        resto = tk[sum(len(x) for x in tr[:2]) + 2:]
        b = expr(resto)
        if val(c) == V:
            return a[:-1] if a and a[-1].isspace() else a
        if val(c) == F:
            return b[1:] if b and b[0].isspace() else b
        return a + ["if"] + c + ["else"] + b
    for op, neutro, manda in (("or", F, V), ("and", V, F)):
        tr, s = partir(tk, (op,))
        if s:
            ini, fin = borde(tr[0])[0], borde(tr[-1])[1]
            quedan = []
            for x in tr:
                y = expr(x)
                if val(y) == manda:
                    return [ini, manda, fin]
                if val(y) != neutro:
                    quedan.append(y)
            if not quedan:
                return [ini, neutro, fin]
            out = []
            for k, y in enumerate(quedan):
                t = "".join(y)
                if k == 0:
                    t = ini + t.lstrip()
                if k < len(quedan) - 1 and not t[-1:].isspace():
                    t += " "
                if k > 0 and not t[:1].isspace():
                    t = " " + t
                if k == len(quedan) - 1:
                    t = t.rstrip() + fin
                out += ([op] if k else []) + [t]
            return out if len(quedan) > 1 else [out[0]]
    # not
    k = 0
    while k < len(tk) and tk[k].isspace():
        k += 1
    if k < len(tk) and tk[k] == "not":
        y = expr(tk[k + 1:])
        if val(y):
            return tk[:k] + [F if val(y) == V else V] + [borde(y)[1]]
        return tk[:k + 1] + y
    # parentesis: cada uno por dentro
    out, i = [], 0
    while i < len(tk):
        if len(tk[i]) == 1 and tk[i] in ABRE:
            prof, j = 0, i
            while j < len(tk):
                if len(tk[j]) == 1 and tk[j] in ABRE:
                    prof += 1
                elif len(tk[j]) == 1 and tk[j] in CIERRA:
                    prof -= 1
                    if prof == 0:
                        break
                j += 1
            dentro = sentencia(tk[i + 1:j])
            solo = tk[i] == "(" and (not out or not re.match(r"[\w)\]]", "".join(out).rstrip()[-1:] or " ") or "".join(out).split()[-1:] and
                                     "".join(out).split()[-1] in ("and", "or", "not", "if", "else", "return", "in", "elif"))
            if solo and val(dentro):
                out.append(val(dentro))
            else:
                out += [tk[i]] + dentro + [tk[j]] if j < len(tk) else [tk[i]] + dentro
            i = j + 1
        else:
            out.append(tk[i]); i += 1
    return out


def sentencia(tk):
    """Una lista separada por , : = (argumentos, diccionarios, asignaciones)."""
    if V not in tk and F not in tk:
        return tk
    # el final de la linea (espacios, comentario, salto) va aparte: si no, se iba con la rama que se borra
    n = len(tk)
    while n > 0 and (tk[n - 1].isspace() or tk[n - 1].startswith("#")):
        n -= 1
    if n < len(tk):
        return sentencia(tk[:n]) + tk[n:]
    tr, s = partir(tk, (",", ":", "=", ":="))
    out = []
    for k, x in enumerate(tr):
        # 'return EXPR'
        m = [i for i, v in enumerate(x) if v == "return"]
        out += (x[:m[0] + 1] + expr(x[m[0] + 1:])) if m else expr(x)
        if k < len(s):
            out.append(s[k])
    return out


class Linea:
    """Una linea logica: sangria, texto (puede ocupar varias) y si es codigo."""
    def __init__(self, texto):
        self.texto = texto
        cuerpo = texto.lstrip("\t")
        self.sang = len(texto) - len(cuerpo)
        self.codigo = bool(cuerpo.strip()) and not cuerpo.startswith("#")


def logicas(t):
    out, act, prof = [], "", 0
    tk = T.tokens(t)
    for i, (k, v) in enumerate(tk):
        act += v
        if k == "otro" and v in ABRE:
            prof += 1
        elif k == "otro" and v in CIERRA:
            prof -= 1
        elif k == "nl" and prof == 0 and not act.rstrip("\n").endswith("\\"):
            out.append(Linea(act)); act = ""
    if act:
        out.append(Linea(act))
    return out


def reducir(l):
    m = re.match(r"(\t*)(if|elif|while)\b([\s\S]*)", l.texto)
    tk = marcar(toks(l.texto))
    if V not in tk:
        return None
    if m:
        i = next(k for k, v in enumerate(tk) if v in ("if", "elif", "while"))
        prof = 0
        for j in range(i + 1, len(tk)):
            if len(tk[j]) == 1 and tk[j] in ABRE:
                prof += 1
            elif len(tk[j]) == 1 and tk[j] in CIERRA:
                prof -= 1
            elif tk[j] == ":" and prof == 0:
                break
        c = expr(tk[i + 1:j])
        if val(c) and tk[i] != "while":
            return (tk[i], val(c), "".join(sentencia(tk[j + 1:])))
        return "".join(tk[:i + 1]) + "".join(c) + "".join([":"] + sentencia(tk[j + 1:]))
    return "".join(sentencia(tk))


def bloque(ls, i, sang):
    """Indice del final del bloque que cuelga de ls[i-1] (todo lo de mas sangria; los comentarios de detras, si los sigue codigo suyo)."""
    fin = i
    k = i
    while k < len(ls):
        if ls[k].codigo:
            if ls[k].sang <= sang:
                break
            fin = k + 1
        elif ls[k].texto.strip() and ls[k].sang > sang:
            fin = k + 1
        k += 1
    return fin


def menos(ls, n=1):
    out = []
    for l in ls:
        t = "\n".join(x[n:] if x.startswith("\t" * n) else x for x in l.texto.split("\n"))
        out.append(Linea(t))
    return out


def plegar(ls):
    cuenta = 0
    i = 0
    while i < len(ls):
        l = ls[i]
        if not l.codigo:
            i += 1; continue
        r = reducir(l)
        if r is None:
            i += 1; continue
        cuenta += 1
        if isinstance(r, str):
            ls[i] = Linea(r); i += 1; continue
        que, v, cola = r
        en_linea = cola.strip() and not cola.strip().startswith("#")
        fin = i + 1 if en_linea else bloque(ls, i + 1, l.sang)
        cuerpo = [Linea("\t" * l.sang + cola.strip() + "\n")] if en_linea else menos(ls[i + 1:fin])
        # la cadena de elif/else que sigue
        fines, k = [], fin
        while True:
            q = k
            while q < len(ls) and not ls[q].codigo:
                q += 1
            if q < len(ls) and ls[q].sang == l.sang and re.match(r"\t*(elif|else)\b", ls[q].texto):
                e = bloque(ls, q + 1, l.sang)
                fines.append((k, q, e)); k = e
            else:
                break
        if v == V:
            final = fines[-1][2] if fines else fin
            if que == "if":
                ls[i:final] = cuerpo
            else:   # elif VERDAD -> else
                ls[i:final] = [Linea("\t" * l.sang + "else:\n")] + (ls[i + 1:fin] if not en_linea else [Linea("\t" * (l.sang + 1) + cola.strip() + "\n")])
                i += 1
        else:
            if fines:
                k, q, e = fines[0]
                if que == "if":
                    if re.match(r"\t*elif\b", ls[q].texto):
                        ls[q] = Linea(re.sub(r"^(\t*)elif\b", r"\1if", ls[q].texto))
                        ls[i:fin] = []
                    else:
                        c2 = ls[q].texto.split("else:", 1)[1]
                        cu = [Linea("\t" * l.sang + c2.strip() + "\n")] if c2.strip() and not c2.strip().startswith("#") else menos(ls[q + 1:e])
                        ls[i:e] = cu
                else:
                    ls[i:fin] = []
            else:
                ls[i:fin] = []
    return cuenta


def sin_cola(ls):
    """Borra lo que va detras de un return/continue/break suelto en su mismo bloque."""
    n = 0
    i = 0
    while i < len(ls):
        l = ls[i]
        if l.codigo and l.sang > 0 and re.match(r"\t*(return|continue|break)\b", l.texto):
            k = i + 1
            while k < len(ls) and not (ls[k].codigo and ls[k].sang < l.sang):
                k += 1
            cod = [x for x in range(i + 1, k) if ls[x].codigo]
            if cod:
                fin = bloque(ls, i + 1, l.sang - 1)
                n += sum(x.texto.count("\n") for x in ls[i + 1:fin])
                del ls[i + 1:fin]
        i += 1
    return n


if __name__ == "__main__":
    for f in sys.argv[2:]:
        t = T.leer(f)
        ls = logicas(t)
        assert "".join(l.texto for l in ls) == t, f
        c = plegar(ls)
        m = sin_cola(ls) if c else 0
        s = "".join(l.texto for l in ls).replace(V, "true").replace(F, "false").replace("", SIGUE)
        # un bloque que se queda vacio
        print("%s: %d sitios, %d -> %d lineas (%d inalcanzables)" % (os.path.basename(f), c, t.count("\n"), s.count("\n"), m))
        raros = [(n, l.strip()[:110]) for n, l in enumerate(s.split("\n"), 1) if re.search(r"\b%s\b" % BAND, re.sub(r"#.*|\"[^\"]*\"", "", l))]
        for n, l in raros:
            print("   queda %d: %s" % (n, l))
        if os.environ.get("SECO") != "1" and s != t:
            T.escribir(f, s)

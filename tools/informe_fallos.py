# -*- coding: utf-8 -*-
"""
informe_fallos.py -- QUE HA FALLADO Y POR QUE (14/12/2026, el jefe: "que el banco te avise que es y porque ha fallado; lo que haces es
pasarla de nuevo y nos falta info para arreglarlo"). Lo usa pasar_pruebas.py: de cada prueba que no sale bien deja, EN EL MOMENTO, un
informe en tools/resultados_pruebas/informes/<nombre>.md con todo lo que hace falta para arreglarla sin repetirla:
  - el PORQUE en una frase (que comprobacion, que error del juego y en que linea, o donde se quedo colgada)
  - QUE PRUEBA eso (la cabecera de su .gd)
  - cada fallo con su SEGUNDO, lo que se imprimio justo antes y despues, y la linea del .gd que lo comprueba
  - los errores del motor agrupados, con su pila de llamadas y los ultimos commits que tocaron esos archivos
  - COMO ESTABA EL PC (CPU y RAM mientras corria) y que otras pruebas iban a la vez; lo que suele tardar
  - la cola de los registros de los OTROS procesos (la sala, el otro jugador) que escribieron durante la prueba
  - y, al final del banco, si SOLA vuelve a fallar igual, falla distinto o pasa (repetir)
Aqui no se decide si una prueba va bien: eso es de pasar_pruebas._juzgar.
"""
import ctypes
import json
import os
import re
import subprocess
import threading
import time
from collections import deque
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SALIDA = RAIZ / "tools" / "resultados_pruebas"
INFORMES = SALIDA / "informes"
TIEMPOS = SALIDA / "tiempos.json"      # lo que tarda cada una cuando va bien (media movil)
R_PILA = re.compile(r"^\s*(at:|\[\d+\]|GDScript backtrace|C\+\+ backtrace)")
R_SITIO = re.compile(r"res://([\w/\.\-]+\.gd):(\d+)")


# ------------------------------------------------------------------------------------------------ COMO VA EL PC
class Vigia:
    """CPU y RAM cada 2 s, y que pruebas estan en marcha."""
    def __init__(self):
        self.muestras = deque(maxlen=4000)     # (hora, cpu %, ram libre GB)
        self.en_marcha = {}
        self._antes = None
        threading.Thread(target=self._bucle, daemon=True).start()

    def _cpu(self):
        a, b, c = (ctypes.c_ulonglong() for _ in range(3))
        ctypes.windll.kernel32.GetSystemTimes(ctypes.byref(a), ctypes.byref(b), ctypes.byref(c))
        ocio, total = a.value, b.value + c.value
        antes, self._antes = self._antes, (ocio, total)
        if not antes or total == antes[1]:
            return 0.0
        return 100.0 * (1.0 - (ocio - antes[0]) / float(total - antes[1]))

    def _ram(self):
        class M(ctypes.Structure):
            _fields_ = [("n", ctypes.c_ulong), ("carga", ctypes.c_ulong)] + [(x, ctypes.c_ulonglong) for x in "abcdefg"]
        m = M(); m.n = ctypes.sizeof(M)
        ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
        return m.b / 1e9       # b = memoria fisica libre

    def _bucle(self):
        while os.name == "nt":
            try:
                self.muestras.append((time.time(), self._cpu(), self._ram()))
            except Exception:
                return
            time.sleep(2.0)

    def entre(self, t0, t1):
        m = [x for x in list(self.muestras) if t0 - 2 <= x[0] <= t1 + 2]
        if not m:
            return "sin datos"
        return "CPU %.0f %% de media (pico %.0f %%), RAM libre minima %.1f GB" % (
            sum(x[1] for x in m) / len(m), max(x[1] for x in m), min(x[2] for x in m))


VIGIA = Vigia()


# ------------------------------------------------------------------------------------------------ LANZAR, con la hora de cada linea
def correr(cmd, tope, cwd, env):
    """Como subprocess.run, pero sabiendo en que segundo salio cada linea: (texto, codigo, colgada, [(segundo, linea)])."""
    t0 = time.time()
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, cwd=cwd, env=env)
    lineas = []

    def leer():
        for b in iter(p.stdout.readline, b""):
            lineas.append((time.time() - t0, b.decode("utf-8", "replace").rstrip("\r\n")))
    h = threading.Thread(target=leer, daemon=True)
    h.start()
    colgada = False
    try:
        p.wait(timeout=tope)
    except subprocess.TimeoutExpired:
        colgada = True
        p.kill()
        p.wait()
    h.join(timeout=5.0)     # (si un nieto suyo se queda con la tuberia abierta, no se espera para siempre)
    ls = list(lineas)
    return "\n".join(l for _t, l in ls), (None if colgada else p.returncode), colgada, ls


# ------------------------------------------------------------------------------------------------ EL INFORME
def _cabecera(raiz, nombre):
    f = raiz / "tools" / (nombre + ".gd")
    if not f.exists():
        return [], []
    codigo = f.read_text(encoding="utf-8", errors="replace").splitlines()
    cab = []
    for l in codigo[:40]:
        if l.startswith("#"):
            cab.append(l.lstrip("# ").rstrip())
        elif cab and l.strip():
            break
    return [c for c in cab if c and not set(c) <= set("=-")][:14], codigo


def _linea_que_comprueba(codigo, texto):
    """En que linea del .gd de la prueba sale ese texto (por sus trozos fijos, que los numeros cambian)."""
    trozos = [t.strip() for t in re.split(r"[\d\.,%\(\)\[\]:«»\"']+", re.sub(r"^\W*(MAL|FALLA|FALLO)\W*", "", texto)) if len(t.strip()) > 7]
    mejor, donde = 0, 0
    for i, l in enumerate(codigo):
        n = sum(len(t) for t in trozos if t in l)
        if n > mejor:
            mejor, donde = n, i + 1
    return donde


def _errores(lineas, es_error):
    """Los errores del motor agrupados: [(cuantos, primer segundo, texto, pila)]."""
    grupos = {}
    for i, (t, l) in enumerate(lineas):
        if not es_error(l):
            continue
        pila = []
        for _t2, l2 in lineas[i + 1:i + 14]:
            if not R_PILA.match(l2):
                break
            pila.append(l2.strip())
        clave = (l.strip(), tuple(pila[:3]))
        if clave in grupos:
            grupos[clave][0] += 1
        else:
            grupos[clave] = [1, t, l.strip(), pila]
    return sorted(grupos.values(), key=lambda g: g[1])


def _commits(raiz, archivo):
    try:
        out = subprocess.run(["git", "log", "-3", "--format=%h %ad %s", "--date=format:%d/%m %H:%M", "--", archivo], cwd=str(raiz),
                             capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=20).stdout
        return [l[:130] for l in out.splitlines()]
    except Exception:
        return []


def _otros_registros(carpeta, t0, tope=4):
    """La cola de los .log que se han escrito durante la prueba en su carpeta de datos (la sala, los otros jugadores)."""
    salen = []
    if not carpeta or not Path(carpeta).exists():
        return salen
    for f in Path(carpeta).rglob("*.log"):
        try:
            if f.stat().st_mtime >= t0 - 1:
                salen.append((f.stat().st_mtime, f))
        except OSError:
            pass
    return [f for _m, f in sorted(salen, reverse=True)[:tope]]


def escribir(raiz, r, lineas, carpeta, t0, r_fallo, r_motor, r_ruido, a_la_vez):
    """Deja el informe y devuelve EL PORQUE en una frase."""
    INFORMES.mkdir(parents=True, exist_ok=True)
    nombre = r["nombre"]
    lineas = [(t, l) for t, l in lineas if not r_ruido.search(l)]
    cab, codigo = _cabecera(raiz, nombre)
    errores = _errores(lineas, lambda l: bool(r_motor.search(l)))
    avisos = _errores(lineas, lambda l: l.startswith("ERROR:") and not r_motor.search(l))
    malos = [i for i, (_t, l) in enumerate(lineas) if r_fallo.search(l) and not re.match(r"^\W*(FIN|RESULTADO|HAY)\b", l)]
    ultima = next(((t, l.strip()) for t, l in reversed(lineas) if l.strip() and not R_PILA.match(l)), (0.0, "(no llego a decir nada)"))

    sitio = ""
    if errores:
        m = next((R_SITIO.search(p) for p in errores[0][3] if R_SITIO.search(p)), None)
        sitio = " en %s:%s" % (m.group(1), m.group(2)) if m else ""
    if r["estado"] == "COLGADA":
        porque = "se quedo parada: lo ultimo que dijo fue «%s» en el segundo %.0f (tope %d s)" % (ultima[1][:110], ultima[0], r["tope"])
        if ultima[1].startswith("Godot Engine v"):
            porque = "no le dio tiempo ni a arrancar en %d s (el PC muy cargado, o se atasca al cargar el proyecto)" % r["tope"]
        if errores:
            porque += "; antes hubo un error del juego%s: %s" % (sitio, errores[0][2][:110])
    elif errores and (not malos or errores[0][1] <= lineas[malos[0]][0]):
        porque = "error del juego%s: %s" % (sitio, errores[0][2][:150])
    elif malos:
        porque = "no se cumple: «%s»%s" % (lineas[malos[0]][1].strip()[:150], " (y %d mas)" % (len(malos) - 1) if len(malos) > 1 else "")
    elif r["estado"] == "SIN MARCA":
        porque = "acabo sin decir si iba bien o mal; lo ultimo: «%s»" % ultima[1][:110]
    else:
        porque = "salio con codigo %s sin decir por que (¿se cerro de golpe?); lo ultimo: «%s» en el segundo %.0f" % (r["codigo"], ultima[1][:110], ultima[0])

    suele = leer_tiempos().get(nombre)
    o = ["# %s: %s" % (r["estado"], nombre), "", "**POR QUE:** " + porque, "",
         "- Tardo %.0f s (tope %d)%s. Codigo de salida: %s." % (r["dur"], r["tope"], "; cuando va bien suele tardar %.0f s" % suele if suele else "", r["codigo"]),
         "- El PC mientras: %s." % VIGIA.entre(t0, t0 + r["dur"]),
         "- A la vez iban: %s." % (", ".join(a_la_vez) or "ninguna"), ""]
    if cab:
        o += ["## Que comprueba", *("> " + c for c in cab), ""]
    if malos:
        o += ["## Lo que no se cumple (%d)" % len(malos)]
        for i in malos[:12]:
            n = _linea_que_comprueba(codigo, lineas[i][1])
            o += ["", "### Segundo %.1f%s" % (lineas[i][0], " -> tools/%s.gd:%d" % (nombre, n) if n else ""), "```"]
            o += [("%6.1f %s %s" % (t, ">>" if j == i else "  ", l))[:400] for j, (t, l) in enumerate(lineas) if i - 12 <= j <= i + 4]
            o += ["```"]
            if n:
                o += ["La comprobacion:", "```gdscript", *codigo[max(0, n - 6):n + 1], "```"]
        o += [""]
    for titulo, lista, tope in (("Errores del juego", errores, 8), ("Otros avisos ERROR (a lo mejor no tienen que ver)", avisos, 6)):
        if lista:
            o += ["## %s (%d distintos)" % (titulo, len(lista))]
            for n, t, texto, pila in lista[:tope]:
                o += ["", "- x%d, la primera en el segundo %.1f: `%s`" % (n, t, texto[:300]), *("      " + p for p in pila)]
                if titulo.startswith("Errores"):
                    for arch in list(dict.fromkeys(m.group(1) for p in pila for m in [R_SITIO.search(p)] if m))[:2]:
                        o += ["    Ultimos cambios de %s:" % arch, *("      " + c for c in _commits(raiz, arch))]
            o += [""]
    o += ["## Lo ultimo que dijo", "```", *(("%6.1f  %s" % x)[:300] for x in lineas[-40:]), "```", ""]
    for f in _otros_registros(carpeta, t0):
        try:
            cola = f.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError:
            continue
        suyas = {l.strip() for _t, l in lineas}
        if sum(1 for l in cola if l.strip() and l.strip() not in suyas) <= 3:
            continue   # es su propio registro: ya esta entero arriba
        raros = [l for l in cola if r_motor.search(l) or l.startswith("ERROR")][:8]
        o += ["## Otro proceso: %s" % f.name] + (["Errores suyos:", "```", *raros, "```"] if raros else []) + ["Su final:", "```", *(l[:300] for l in cola[-30:]), "```", ""]
    (INFORMES / (nombre + ".md")).write_text("\n".join(o), encoding="utf-8")
    return porque


def anadir(nombre, texto):
    with open(INFORMES / (nombre + ".md"), "a", encoding="utf-8") as f:
        f.write("\n" + texto + "\n")


# ------------------------------------------------------------------------------------------------ LO QUE SUELE TARDAR
_cerrojo = threading.Lock()


def leer_tiempos():
    try:
        return json.loads(TIEMPOS.read_text(encoding="utf-8"))
    except Exception:
        return {}


def apuntar_tiempo(nombre, dur):
    with _cerrojo:
        d = leer_tiempos()
        d[nombre] = round(dur if nombre not in d else d[nombre] * 0.7 + dur * 0.3, 1)
        TIEMPOS.write_text(json.dumps(d, indent=1, sort_keys=True), encoding="utf-8")

# ============================================================
#  glifos_estados_pixel.py -- LOS GLIFOS DE LOS ESTADOS (30/11, memoria iconos-genericos-compartidos): en vez de un dibujo por
#  estado, ~20 GLIFOS simples de UN COLOR sobre un CIRCULO OSCURO, como hace HSR (el icono dice el TIPO de efecto; el nombre
#  y los numeros van en la ficha). El COLOR dice la familia. Cada estado con nombre elegira glifo + color.
#
#  Uso: python tools/glifos_estados_pixel.py [--abrir]   -> Desktop/iconos_estados/lamina_glifos.png (BORRADOR para el jefe)
#
#  Cada glifo se dibuja en el Lienzo de 12 x 12 de los iconos (tools/iconos_habilidades_pixel.py, contorno automatico) con
#  TRES letras: '1' luz, '2' medio, '3' sombra; al pintarlo se cambian por los tres tonos de su familia.
# ============================================================
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import Lienzo, N  # noqa: E402

# LAS FAMILIAS (lo que dice el color). Tres tonos cada una: luz, medio, sombra.
FAMILIAS = {
    "buff":     ("Mejora tuya (azul)",        (205, 232, 255), (112, 182, 250), (46, 98, 182)),
    "debuff":   ("Castigo al enemigo (rojo)", (255, 196, 186), (236, 74, 70), (128, 26, 36)),
    "control":  ("Control (morado)",          (232, 206, 255), (172, 112, 242), (88, 48, 150)),
    "especial": ("Especial / único (dorado)", (255, 242, 176), (242, 194, 62), (150, 102, 22)),
    "neutro":   ("Defensa / neutro (blanco)", (255, 255, 255), (206, 212, 224), (118, 124, 144)),
    "cura":     ("Cura (verde)",              (206, 255, 206), (92, 212, 112), (30, 112, 52)),
}


def _g(fn):
    def f():
        L = Lienzo()
        fn(L)
        return L.hecho()
    return f


# ------------------------------------------------------------------ los glifos
def ataque(L):        # espada en diagonal, punta arriba a la derecha
    L.linea(3, 8, 10, 1, ['2', '1', '1'])
    L.linea(4, 8, 10, 2, ['3', '2', '2'])
    L.linea(1, 6, 5, 10, ['2'])
    L.linea(1, 10, 3, 8, ['3'])
    L.px(1, 11, '2'); L.px(0, 10, '2')


def defensa(L):       # escudo
    L.filas(2, 1, ["11111111", "12222223", "12222223", "12222223", "12222223",
                   ".122223.", ".122223.", "..1223..", "..1223..", "...23..."])


def velocidad(L):     # bota con rayas de velocidad
    L.filas(4, 1, ["1222", "1222", "1222", "1222", "12223", "1222222", "12222223", "33333333"])
    L.linea(0, 4, 2, 4, ['1']); L.linea(0, 6, 2, 6, ['1']); L.linea(1, 8, 2, 8, ['1'])


def golpe(L):         # la estrella de 4 puntas (critico, siguiente golpe, potenciado)
    L.filas(1, 0, ["....1.....", "....1.....", "...121....", "...121....", "..12221...",
                   "1122222211", "..12223...", "...123....", "...13.....", "....3.....", "....3....."])


def cura(L):          # corazon
    L.filas(1, 2, [".11...11..", "1221.1221.", "1222122223", "1222222223", ".12222223.",
                   "..122223..", "...1223...", "....23...."])


def sangrado(L):      # gota
    L.filas(3, 1, ["...1....", "...1....", "..121...", "..1223..", ".122223.", "1122222.",
                   "1222223.", "1222223.", ".12223..", "..333..."])


def quemadura(L):     # llama
    L.filas(2, 0, ["...1....", "...11...", "..121...", "..1221.1", ".12221.1", ".122221.",
                   "1221222.", "12211223", "12211223", ".122223.", "..3333.."])


def veneno(L):        # calavera
    L.filas(2, 1, [".111111.", "11222222", "12222223", "1233.333", "1233.333", "12222223",
                   ".122223.", ".1.2.3..", ".1.2.3.."])


def marca(L):         # diana
    L.disco(6, 6, 5.4, '2', luz='1', sombra='3')
    L.disco(6, 6, 3.6, '.')
    L.disco(6, 6, 2.2, '2', luz='1', sombra='3')


def atrapado(L):      # dos eslabones de cadena (enraizado, atrapado)
    L.filas(0, 1, ["..1111......", ".12..21.....", ".1....2.....", ".1...1111...", ".12.12..21..",
                   "..1112...2..", "....2....3..", "....23..32..", ".....3333..."])


def aturdido(L):      # espiral con estrellitas
    L.arco(6.0, 6.5, 4.2, 180, 520, ['1', '2', '2', '3'], paso=10)
    L.arco(6.0, 6.5, 2.0, 0, 300, ['1', '2', '3'], paso=18)
    L.filas(0, 0, [".1.", "121", ".1."]); L.filas(9, 0, [".1.", "121", ".1."])


def sigilo(L):        # el ojo cerrado (no te ven)
    L.filas(0, 4, ["1..........3", ".12......23.", "..12222223..", "...122223...", "..1.2..2.3..", ".1..2..2..3."])


def tiempo(L):        # reloj de arena (retraso, duracion, espera)
    L.filas(2, 0, ["11111111", ".122223.", "..1223..", "...23...", "...12...", "..1..3..",
                   ".1.11.3.", "1222222.", "33333333"])


def orden(L):         # bocina (ordenes, gritos, animo)
    L.filas(0, 2, ["........12.", "......1222.", "11..122222.", "1221222222.", "1222222222.",
                   "1221222222.", "33..322222.", "......3322.", "........33."])


def barrera(L):       # burbuja con brillo (escudos que absorben)
    L.disco(6, 6, 5.4, '2', luz='1', sombra='3')
    L.disco(6, 6, 4.2, '.')
    L.filas(3, 3, ["11", "1."])


def rayo(L):          # rayo
    L.filas(3, 0, ["....11", "...122", "..122.", ".1223.", "122222", "...223", "..123.", ".123..",
                   ".23...", "13....", "3....."])


def hielo(L):         # copo / cristal
    L.linea(6, 0, 6, 11, ['1', '2', '3'])
    L.linea(1, 3, 11, 9, ['1', '2', '3'])
    L.linea(1, 9, 11, 3, ['1', '2', '3'])
    L.filas(5, 1, ["1.1"]); L.filas(5, 10, ["3.3"])


def debil(L):         # espada partida (te pegan menos): el filo cae
    L.linea(1, 10, 5, 6, ['2', '1', '1'])
    L.linea(2, 10, 5, 7, ['3', '2'])
    L.linea(0, 7, 3, 10, ['2'])
    L.linea(8, 5, 11, 8, ['1', '2', '3'])
    L.linea(8, 6, 10, 8, ['2', '3'])


def vulnerable(L):    # escudo roto (recibe mas)
    L.filas(2, 1, ["1111.111", "1222.223", "122.2223", "1222.223", "12222.23",
                   ".1223.3.", ".122.23.", "..12.3..", "..123...", "...2...."])


def miedo(L):         # cara asustada: ojos grandes y boca abierta
    L.disco(6, 6, 5.4, '2', luz='1', sombra='3')
    L.filas(3, 3, ["oo..oo", "oo..oo"])
    L.filas(4, 7, ["oooo", "o..o", "oooo"])


def silencio(L):      # boca cosida (no puede usar habilidades)
    L.disco(6, 6, 5.4, '2', luz='1', sombra='3')
    L.filas(3, 7, ["oooooo"])
    L.filas(3, 6, [".o..o."]); L.filas(3, 8, [".o..o."])
    L.filas(3, 3, ["oo..oo"])


def derribado(L):     # (01/12, la maza) tumbado boca abajo, con las piernas que ya no le sostienen, sobre el suelo
    L.filas(0, 2, ["....1.1.....", ".....1......", "....1.1....."])
    L.filas(0, 5, [".11.........", "1221.22222..", "12212222222.", ".33.333.3.3.", ".......3...3"])
    L.filas(0, 11, ["333333333333"])


def cojera(L):        # (01/12, la maza) el hueso de la pierna, partido
    L.filas(0, 0, ["11..........", "1221........", ".12221......", "..12223.....", "...1223.....", "....33.3....",
                   ".....3.3....", "......1223..", ".......12223", "........1221", "..........11"])


def energia(L):       # gota con rayo (energia, mana)
    L.filas(2, 0, ["....1...", "...121..", "..12223.", ".1222223", "12222223", "12222223",
                   "12222223", ".122223.", "..3333.."])
    L.filas(4, 3, ["..1", ".1.", "111", ".1.", "1.."])


def arriba(L):        # para los extra: el glifo de "mas" (sube) y "menos" (baja) que va en la esquina
    pass


# Lo que se enseña: (clave, nombre, dibujo, familia propuesta, para que estados de ahora)
GLIFOS = [
    ("ataque", "Ataque", ataque, "buff", "Afilado, Furia de filo, Voz de mando"),
    ("defensa", "Defensa", defensa, "neutro", "Baluarte, Juramento, Guardia del buey"),
    ("velocidad", "Velocidad", velocidad, "buff", "Presteza, Pies ligeros, Compás"),
    ("golpe", "Golpe potenciado", golpe, "especial", "Hueco señalado, Grito de victoria"),
    ("cura", "Cura", cura, "cura", "Regeneración, platos de cura"),
    ("sangrado", "Sangrado", sangrado, "debuff", "Sangrado, Desjarretado"),
    ("quemadura", "Quemadura", quemadura, "debuff", "Quemadura, Rescoldo, Encendido"),
    ("veneno", "Veneno", veneno, "cura", "Veneno, Corrosión (verde: el del veneno)"),
    ("marca", "Marca", marca, "debuff", "Marca, Marca de luna, Hueco señalado"),
    ("atrapado", "Atrapado", atrapado, "control", "Enraizado, Pegajoso, Enroscado"),
    ("aturdido", "Aturdido", aturdido, "control", "Aturdido, Parálisis, Calambre"),
    ("sigilo", "Sigilo", sigilo, "neutro", "Sigilo, Velo de humo, Al acecho"),
    ("tiempo", "Tiempo", tiempo, "control", "Lento, retraso de barra, Guardia vencida"),
    ("orden", "Orden", orden, "especial", "Voz de mando, Grito, Decreto"),
    ("barrera", "Barrera", barrera, "neutro", "Resguardo, Escolta, escudos que absorben"),
    ("rayo", "Rayo", rayo, "especial", "Rayo, Imantado"),
    ("hielo", "Hielo", hielo, "buff", "Congelación, Congelado, Mojado"),
    ("debil", "Débil", debil, "debuff", "Débil, Desarmado, Nervio tocado"),
    ("vulnerable", "Vulnerable", vulnerable, "debuff", "Vulnerable, Herida profunda, Coraza rota"),
    ("miedo", "Miedo", miedo, "control", "Miedo"),
    ("silencio", "Silencio", silencio, "control", "Silencio, Ceguera"),
    ("energia", "Energía", energia, "buff", "Segundo aliento, Regen. de maná, Sed de maná"),
    ("derribado", "Derribado", derribado, "control", "Derribado (la maza)"),
    ("cojera", "Cojera", cojera, "debuff", "Cojera (la maza: Pierna rota)"),
]


def pintar(filas, fam: str) -> Image.Image:
    """El glifo (12 x 12) con los tonos de su familia."""
    _n, luz, medio, sombra = FAMILIAS[fam]
    base.PAL.update({'1': luz, '2': medio, '3': sombra})
    return base.icono(filas)


def en_circulo(ic: Image.Image, P: int = 4) -> Image.Image:
    """Como en HSR: el glifo sobre un circulo oscuro de 16 x 16 (borde un poco mas claro)."""
    n = 16
    im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    c = n / 2.0
    for y in range(n):
        for x in range(n):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c)
            if d <= c:
                im.putpixel((x, y), ((58, 58, 66) if d > c - 1 else (34, 34, 40)) + (255,))
    im.alpha_composite(ic, (2, 2))
    return im.resize((n * P, n * P), Image.NEAREST)


def lamina(archivo: str) -> str:
    try:
        f13 = ImageFont.truetype("arial.ttf", 13)
        f11 = ImageFont.truetype("arial.ttf", 11)
        f16 = ImageFont.truetype("arialbd.ttf", 16)
    except OSError:
        f13 = f11 = f16 = None
    col, fila_alto, por_fila = 170, 150, 8
    filas_g = (len(GLIFOS) + por_fila - 1) // por_fila
    fams = list(FAMILIAS)
    alto = 50 + filas_g * fila_alto + 60 + 4 * 80 + 20
    lam = Image.new('RGB', (30 + col * por_fila, alto), (13, 14, 19))
    d = ImageDraw.Draw(lam)
    d.text((20, 14), "LOS GLIFOS, cada uno en el color que le propongo (debajo: para que estados de ahora)", fill=(235, 235, 235), font=f16)
    for k, (clave, nombre, fn, fam, usos) in enumerate(GLIFOS):
        x = 20 + (k % por_fila) * col
        y = 50 + (k // por_fila) * fila_alto
        ic = en_circulo(pintar(_g(fn)(), fam), 5)
        lam.paste(ic, (x + 20, y), ic)
        d.text((x, y + 86), nombre, fill=(235, 235, 235), font=f13)
        # el texto de usos, partido en dos lineas si no cabe
        palabras, l1, l2 = usos.split(" "), "", ""
        for p in palabras:
            if len(l1) + len(p) < 26 and not l2:
                l1 += ("" if not l1 else " ") + p
            else:
                l2 += ("" if not l2 else " ") + p
        d.text((x, y + 104), l1, fill=(150, 150, 160), font=f11)
        d.text((x, y + 118), l2, fill=(150, 150, 160), font=f11)
    # LAS FAMILIAS: cuatro glifos en los seis colores, para ver que el color se lee solo
    y0 = 50 + filas_g * fila_alto + 10
    d.text((20, y0), "LAS FAMILIAS (el color dice el tipo): los mismos glifos en los seis colores", fill=(235, 235, 235), font=f16)
    y0 += 34
    for j, fam in enumerate(fams):
        d.text((20 + 130 * j + 140, y0), FAMILIAS[fam][0], fill=FAMILIAS[fam][2], font=f11)
    for i, clave in enumerate(["ataque", "defensa", "velocidad", "golpe"]):
        fn = next(g[2] for g in GLIFOS if g[0] == clave)
        y = y0 + 18 + i * 80
        d.text((20, y + 26), next(g[1] for g in GLIFOS if g[0] == clave), fill=(235, 235, 235), font=f13)
        for j, fam in enumerate(fams):
            ic = en_circulo(pintar(_g(fn)(), fam), 4)
            lam.paste(ic, (20 + 130 * j + 160, y), ic)
    carpeta = os.path.join(os.path.expanduser('~'), 'Desktop', 'iconos_estados')
    os.makedirs(carpeta, exist_ok=True)
    ruta = os.path.join(carpeta, archivo)
    lam.save(ruta)
    return ruta


# EL PASO 2 (30/11, colores aprobados): CADA ESTADO DEL CATALOGO -> (glifo, familia). Los parecidos comparten dibujo (como en HSR:
# las cuatro prisas, la bota azul). Elementos con su color de siempre: veneno verde, hielo azul, rayo dorado, sangre y fuego rojos.
# Los buffs de ENEMIGOS y las pasivas de mutantes, dorado (especial). Lo que sale aqui lo revisa el jefe antes de tocar el juego.
ASIGNACION = {
    # daño con el tiempo
    "VENENO": ("veneno", "cura"), "SANGRADO": ("sangrado", "debuff"), "QUEMADURA": ("quemadura", "debuff"),
    "RESCOLDO": ("quemadura", "debuff"), "MUSGO_QUEMADO": ("quemadura", "debuff"), "INFECTADO": ("veneno", "cura"),
    "DESJARRETADO": ("sangrado", "debuff"), "COSTRA_SANGRE": ("sangrado", "especial"),
    # bajadas al enemigo
    "LENTO": ("velocidad", "debuff"), "PEGAJOSO": ("velocidad", "debuff"), "DEBIL": ("debil", "debuff"), "HOJA_TRABADA": ("debil", "debuff"), "AL_ABRIGO": ("barrera", "neutro"), "PROMESA_ROTA": ("ataque", "buff"), "CORAZA_ALZADA": ("defensa", "neutro"), "RETADO": ("marca", "debuff"),
    "DERRIBADO": ("derribado", "control"), "COJERA": ("cojera", "debuff"),
    "NERVIO_TOCADO": ("debil", "debuff"), "GUARDIA_VENCIDA": ("debil", "debuff"), "COLMILLOS_ROTOS": ("debil", "debuff"),
    "VULNERABLE": ("vulnerable", "debuff"), "CORROSION": ("vulnerable", "cura"), "SAVIA_NEGRA": ("vulnerable", "debuff"),
    "GUARDIA_LEIDA": ("vulnerable", "debuff"), "MARCA": ("marca", "debuff"), "HUECO_SENALADO": ("marca", "debuff"),
    "MARCA_LUNA": ("marca", "debuff"), "DECRETO": ("orden", "debuff"), "HERIDA_PROFUNDA": ("cura", "debuff"),
    "CEGUERA": ("sigilo", "debuff"), "A_OSCURAS": ("sigilo", "debuff"), "PICOR": ("energia", "debuff"),
    "PRINGADO": ("silencio", "debuff"), "ADHERIDO": ("atrapado", "debuff"), "PEGADO": ("atrapado", "debuff"),
    "CONGELACION": ("hielo", "buff"),
    # control
    "ATURDIDO": ("aturdido", "control"), "PARALISIS": ("aturdido", "control"), "MIEDO": ("miedo", "control"),
    "SILENCIO": ("silencio", "control"), "ENRAIZADO": ("atrapado", "control"), "ENROSCADO": ("atrapado", "control"),
    "RESINADO": ("atrapado", "control"), "ENCAPULLADO": ("atrapado", "control"), "IMANTADO": ("rayo", "control"),
    "CONGELADO": ("hielo", "control"), "DESARMADO": ("debil", "control"), "RAYO": ("rayo", "especial"),
    # mejoras tuyas
    "FORTALEZA": ("ataque", "buff"), "AFILADO": ("ataque", "buff"), "FURIA_FILO": ("ataque", "buff"),
    "AL_ACECHO": ("sigilo", "buff"), "PRESTEZA": ("velocidad", "buff"), "PIES_LIGEROS": ("velocidad", "buff"),
    "COMPAS": ("velocidad", "buff"), "A_CONTRATIEMPO": ("velocidad", "buff"), "ESQUIVO": ("velocidad", "neutro"),
    "REGENERACION": ("cura", "cura"), "REGEN_MANA": ("energia", "buff"), "SEGUNDO_ALIENTO": ("energia", "buff"),
    "MOJADO": ("sangrado", "buff"), "CONCENTRACION": ("golpe", "buff"), "GRITO_VICTORIA": ("orden", "buff"),
    "ESCOLTA": ("barrera", "buff"), "OPORTUNISTA": ("golpe", "especial"),
    # defensa / neutro
    "BALUARTE": ("defensa", "neutro"), "JURAMENTO": ("defensa", "neutro"), "RESGUARDO": ("barrera", "neutro"),
    "SIGILO": ("sigilo", "neutro"), "VELO_HUMO": ("sigilo", "neutro"), "DESHIELO": ("hielo", "neutro"),
    "EN_VUELO": ("velocidad", "neutro"),
    # especiales (tus posturas y ordenes, y lo de los enemigos)
    "GUARDIA_BUEY": ("defensa", "especial"), "VOZ_MANDO": ("orden", "especial"), "GUARDIA_CARNE": ("barrera", "especial"),
    "ENCENDIDO": ("ataque", "especial"), "AVIVADO": ("quemadura", "especial"), "FURIA_REY": ("ataque", "especial"),
    "EN_SOMBRAS": ("sigilo", "especial"), "LIMADURAS": ("defensa", "especial"), "UNA_CABEZA": ("aturdido", "especial"),
    "FLORECIDO": ("cura", "especial"), "ORBITA": ("velocidad", "especial"), "CORAZA_IMAN": ("defensa", "especial"),
    "ELITROS": ("defensa", "especial"), "OJOS_INSOMNES": ("silencio", "especial"), "SED_MANA": ("energia", "especial"),
    "BEBE_LUZ": ("energia", "especial"), "RACIMO": ("golpe", "especial"), "PACIENCIA": ("tiempo", "especial"),
    "FASES_LUNA": ("tiempo", "especial"), "LUZ_LUNA": ("golpe", "especial"), "NOCHE_LUNA": ("sigilo", "especial"),
    # los platos (comida, 20 minutos)
    "PLATO_GUARDIA": ("defensa", "cura"), "PLATO_BRIO": ("velocidad", "cura"), "PLATO_FURIA": ("ataque", "cura"),
    "PLATO_ARCANO": ("golpe", "cura"), "PLATO_NUCLEO": ("energia", "buff"), "PLATO_REMEDIO": ("cura", "cura"),
    "PLATO_ESTOMAGO": ("barrera", "cura"), "PLATO_FORTUNA": ("golpe", "especial"),
}


import glifos_tiro_pixel as GT  # noqa: E402  (03/12) los del arco y la ballesta, en su archivo
GLIFOS += GT.GLIFOS
ASIGNACION.update(GT.ASIGNACION)


# El catalogo de estados: estaba en scripts/core/status_effects.gd y al trocearlo paso a scripts/core/estados/tabla_estados.gd
# (con "StatusEffects.Id.X"); se leen los dos (07/12: desde el troceo no encontraba ningun emoji).
def _catalogo(raiz: str) -> str:
    s = ''
    for partes in (('scripts', 'core', 'status_effects.gd'), ('scripts', 'core', 'estados', 'tabla_estados.gd')):
        ruta = os.path.join(raiz, *partes)
        if os.path.exists(ruta):
            s += open(ruta, encoding='utf-8').read() + '\n'
    return s


def nombres_del_catalogo() -> dict:
    """ID -> nombre, leidos de scripts/core/status_effects.gd."""
    import re
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    s = _catalogo(raiz)
    out = {}
    for k, b in re.findall(r'\t(?:StatusEffects\.)?Id\.([A-Z_]+): \{(.*?)\n\t\},', s, re.S):
        m = re.search(r'"nombre": "([^"]*)"', b)
        out[k] = m.group(1) if m else k
    return out


# EL PASO 3 (30/11, el jefe: "hornea los 95"). El juego pinta el icono de un estado por el EMOJI de su catalogo
# (scripts/ui/fuente_iconos_tabla.gd: emoji -> assets/ui/estados/<clave>.png). Cada estado de ASIGNACION escribe ESE png con
# su glifo (12 x 12, sin circulo: va dentro del texto y de los chips). Los que compartian emoji con otro de glifo distinto
# estrenaron el suyo (EMOJI de iconos_estados_pixel). NUNCA se pisan los genericos de la interfaz:
NO_PISAR = {"arma", "viento", "provocado", "corona", "magia", "foco"}


def _emoji_de_estados() -> dict:
    import re
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    s = _catalogo(raiz)
    out = {}
    for k, b in re.findall(r'\t(?:StatusEffects\.)?Id\.([A-Z_]+): \{(.*?)\n\t\},', s, re.S):
        m = re.search(r'"icono": "([^"]*)"', b)
        if m:
            out[k] = m.group(1).replace('️', '')
    return out


def destinos() -> dict:
    """ID del estado -> clave del png que pinta (la de su emoji). Falla si dos estados de glifo distinto caen en el mismo."""
    import iconos_estados_pixel as IE
    emojis = _emoji_de_estados()
    out, quien = {}, {}
    for k, (g, fam) in ASIGNACION.items():
        if k not in emojis:
            continue   # (07/12) un estado que ya no esta en el catalogo (el Deshielo, 05/12): nada que pintar
        clave = IE.EMOJI.get(emojis.get(k, ''))
        assert clave, "%s: su emoji %r no esta en la tabla EMOJI" % (k, emojis.get(k))
        assert clave not in NO_PISAR, "%s pisaria el icono generico '%s': darle emoji propio" % (k, clave)
        if clave in quien:
            assert ASIGNACION[quien[clave]] == (g, fam), "%s y %s comparten '%s' con glifo distinto" % (k, quien[clave], clave)
        quien[clave] = k
        out[k] = clave
    return out


def claves_con_glifo() -> set:
    """Las claves de png que dibujan los glifos (para la comprobacion de iconos_estados_pixel)."""
    return {k.lower() for k in ASIGNACION} | set(destinos().values()) | set(GT.CHIPS)


def hornear_estados() -> str:
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    carpeta = os.path.join(raiz, 'assets', 'ui', 'estados')
    fn_de = {g[0]: g[2] for g in GLIFOS}
    hechos = set()
    for k, clave in destinos().items():
        if clave in hechos:
            continue
        g, fam = ASIGNACION[k]
        pintar(_g(fn_de[g])(), fam).save(os.path.join(carpeta, clave + '.png'))
        hechos.add(clave)
    for clave, (fn, fam) in GT.CHIPS.items():
        pintar(_g(fn)(), fam).save(os.path.join(carpeta, clave + '.png'))
    print("glifos: %d iconos de estado en %s" % (len(hechos), carpeta))
    return carpeta


def lamina_estados(archivo: str) -> str:
    """Los estados del catalogo con su glifo y color, agrupados por glifo (para que el jefe lo revise)."""
    try:
        f11 = ImageFont.truetype("arial.ttf", 11)
        f14 = ImageFont.truetype("arialbd.ttf", 14)
    except OSError:
        f11 = f14 = None
    nombres = nombres_del_catalogo()
    falta = [k for k in nombres if k not in ASIGNACION]
    por_glifo = {}
    for k, (g, fam) in ASIGNACION.items():
        por_glifo.setdefault(g, []).append((k, fam))
    orden = [g[0] for g in GLIFOS]
    col, alto_fila, max_por_fila = 112, 96, 12
    filas = sum((len(por_glifo.get(g, [])) + max_por_fila - 1) // max_por_fila for g in orden)
    lam = Image.new('RGB', (150 + col * max_por_fila, 50 + filas * alto_fila + (40 if falta else 0)), (13, 14, 19))
    d = ImageDraw.Draw(lam)
    d.text((16, 14), "PASO 2: cada estado con su glifo y su color (%d estados)" % len(ASIGNACION), fill=(235, 235, 235), font=f14)
    y = 46
    for g in orden:
        lista = por_glifo.get(g, [])
        if not lista:
            continue
        fn = next(x[2] for x in GLIFOS if x[0] == g)
        d.text((16, y + 26), next(x[1] for x in GLIFOS if x[0] == g), fill=(235, 235, 235), font=f14)
        for i, (k, fam) in enumerate(lista):
            if i and i % max_por_fila == 0:
                y += alto_fila
            x = 150 + (i % max_por_fila) * col
            ic = en_circulo(pintar(_g(fn)(), fam), 3)
            lam.paste(ic, (x + 32, y), ic)
            nom = nombres.get(k, k)
            d.text((x + 2, y + 54), nom[:18], fill=FAMILIAS[fam][1], font=f11)
            if len(nom) > 18:
                d.text((x + 2, y + 67), nom[18:36], fill=FAMILIAS[fam][1], font=f11)
        y += alto_fila
    if falta:
        d.text((16, y + 6), "SIN ASIGNAR: " + ", ".join(falta), fill=(255, 120, 120), font=f11)
    carpeta = os.path.join(os.path.expanduser('~'), 'Desktop', 'iconos_estados')
    ruta = os.path.join(carpeta, archivo)
    lam.save(ruta)
    return ruta


if __name__ == '__main__':
    r = lamina_estados('lamina_estados_glifos.png') if '--estados' in sys.argv else lamina('lamina_glifos.png')
    print(r)
    if '--abrir' in sys.argv:
        subprocess.Popen(['mspaint', r])

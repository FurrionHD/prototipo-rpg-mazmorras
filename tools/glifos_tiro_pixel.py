# ============================================================
#  glifos_tiro_pixel.py -- LOS GLIFOS DE ESTADO DEL ARCO Y LA BALLESTA (03/12): los 7 estados nuevos y los 3 chips sin estado
#  (Firme, Afianzado, Tomar distancia). Los tonos 1/2/3 (luz, medio, sombra) son de la familia, como en glifos_estados_pixel,
#  que carga esto y los hornea con los demas.
#  Uso: python tools/glifos_tiro_pixel.py [--abrir]  -> Desktop/iconos_estados/lamina_estados_tiro.png
# ============================================================


def clavadas(L):      # dos flechas clavadas, con la pluma fuera
    L.linea(3, 3, 5, 8, ['1', '2', '2', '3'])
    L.linea(9, 3, 7, 8, ['1', '2', '2', '3'])
    L.filas(1, 0, ["1.1", "121", ".1."])
    L.filas(8, 0, ["1.1", "121", ".1."])
    L.filas(1, 9, ["2222222222", ".33333333."])


def coraza_abierta(L):   # el peto con el agujero del virote
    L.filas(1, 1, ["111..1112.", "1221122223", "1222222223", ".12oo2223.", ".12oo2223.", ".12222223.", ".12222223.", "..122223..", "..333333.."])


def detonador(L):     # la bomba con la mecha encendida
    L.disco(5, 7.5, 4.2, '2', luz='1', sombra='3')
    L.filas(7, 2, [".33", "3.."])
    L.filas(9, 0, ["1.1", ".1.", "1.1"])


def presa(L):         # la cabeza del ciervo
    L.filas(1, 0, ["1.1....1.1", "111....111", ".11....11.", "..11..11..", "2.222222.2", "2222222223",
                   "..2o22o3..", "..222223..", "...2223...", "...2oo3...", "....33...."])


def a_la_vista(L):    # el ojo abierto de par en par
    L.filas(0, 2, ["....1111....", "..11222211..", ".1221331221.", "122133331221", "122133331221", "122133331221",
                   ".1221331221.", "..33222233..", "....3333...."])


def senalado(L):      # la mano que señala
    L.filas(0, 3, ["....11......", "...122......", "112222111111", "122222222223", "12222233333.", "1222223.....", "1222223.....", "33333......."])


def garfios(L):       # el gancho con su cuerda
    L.filas(2, 0, ["....11..", "...1..2.", "....22..", "....12..", "....12..", "1...12..", "11..12..", "12..12..", ".12122..", ".12223..", "..333..."])


def firme(L):         # el ancla
    L.filas(1, 0, ["....11....", "...1..2...", "....22....", "..111222..", "....12....", "....12....", "1...12...2", "12..12..23", ".12.12.23.", "..122223..",
                   "....33...."])


def afianzado(L):     # la montaña: de ahi no lo mueve nadie
    L.filas(0, 2, ["....11......", "...1112.....", "...1122..1..", "..122223112.", "..1222231223", ".12222232223", ".12222222223", "122222222223", "333333333333"])


def distancia(L):     # dos puntas y lo que hay en medio
    L.filas(0, 3, ["1..........2", "1..1....2..2", "1.11....22.2", "111111222222", "1.22....33.3", "2..2....3..3", "2..........3"])


GLIFOS = [
    ("clavadas", "Flechas clavadas", clavadas, "debuff", "Flechas clavadas (el arco)"),
    ("coraza_abierta", "Coraza abierta", coraza_abierta, "debuff", "Coraza abierta (la ballesta)"),
    ("detonador", "Detonador", detonador, "debuff", "Detonador (la ballesta)"),
    ("presa", "Presa", presa, "debuff", "La presa (Flecha clavadora)"),
    ("a_la_vista", "A la vista", a_la_vista, "debuff", "A la vista (Lluvia de flechas)"),
    ("senalado", "Señalado", senalado, "debuff", "Señalado (Disparo cargado)"),
    ("garfios", "Garfios", garfios, "debuff", "Garfios (Virote de clavo)"),
]
ASIGNACION = {"FLECHAS_CLAVADAS": ("clavadas", "debuff"), "CORAZA_ABIERTA": ("coraza_abierta", "debuff"),
              "DETONADOR": ("detonador", "especial"), "PRESA": ("presa", "debuff"), "A_LA_VISTA": ("a_la_vista", "debuff"),
              "SENALADO": ("senalado", "debuff"), "GARFIOS": ("garfios", "debuff")}
# los chips que no son un estado: clave del png -> (dibujo, familia)
CHIPS = {"firme": (firme, "buff"), "afianzado": (afianzado, "neutro"), "distancia": (distancia, "buff")}
EMOJI = {"📌": "flechas_clavadas", "🕳": "coraza_abierta", "🧨": "detonador", "🦌": "presa", "🔦": "a_la_vista", "👉": "senalado",
         "🪝": "garfios", "⚓": "firme", "⛰": "afianzado", "📏": "distancia"}


def lamina():
    import os
    from PIL import Image, ImageDraw, ImageFont
    import glifos_estados_pixel as G
    cosas = [(n, fn, dict((g[0], ASIGNACION[k][1]) for k, v in ASIGNACION.items() for g in GLIFOS if g[0] == v[0])[c])
             for c, n, fn, _f, _p in GLIFOS]
    cosas += [("Firme", firme, "buff"), ("Afianzado", afianzado, "neutro"), ("Tomar distancia", distancia, "buff")]
    lam = Image.new('RGB', (20 + 130 * 5, 2 * 160 + 10), (13, 14, 19))
    d, f = ImageDraw.Draw(lam), ImageFont.truetype("arial.ttf", 12)
    for i, (n, fn, fam) in enumerate(cosas):
        x, y = 20 + (i % 5) * 130, 12 + (i // 5) * 160
        ic = G.pintar(G._g(fn)(), fam)
        g = ic.resize((84, 84), Image.NEAREST)
        lam.paste(g, (x, y), g)
        c = G.en_circulo(ic, 2)
        lam.paste(c, (x + 88, y + 40), c)
        d.text((x, y + 96), n, fill=G.FAMILIAS[fam][1], font=f)
    ruta = os.path.join(os.path.expanduser('~'), 'Desktop', 'iconos_estados', 'lamina_estados_tiro.png')
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    lam.save(ruta)
    return ruta


if __name__ == '__main__':
    import subprocess
    import sys
    r = lamina()
    print(r)
    if '--abrir' in sys.argv:
        subprocess.Popen(['mspaint', r])

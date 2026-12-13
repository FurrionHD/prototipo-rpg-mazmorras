# ============================================================
#  iconos_magias_pixel.py -- LOS ICONOS DE LOS NODOS DE LOS ARBOLES DE MAGIAS (10/12, memoria iconos-arboles-magias).
#  Ninguna magia los tenia: cada nodo enseñaba el libro de su magia. Mismo estilo y piezas que los de las armas
#  (tools/iconos_habilidades_pixel.py): 12 x 12, contorno oscuro que sale solo, sombra, medio, luz y brillo; en los nodos,
#  el dibujo de la magia + una marca de lo que hace.
#
#  Empieza por el PULSO MENOR (el orbe violeta en linea fina). Las demas, cuando el jefe apruebe el estilo.
#
#  Uso: python tools/iconos_magias_pixel.py [magia] [--abrir]   -> material/iconos_magias/lamina_<magia>.png
#  Cada magia en su archivo (iconos_magias_luz.py...); aqui solo se juntan.
#       python tools/iconos_magias_pixel.py --hornear   -> assets/ui/habilidades/<magia>__<nodo>.png (SOLO tras su visto bueno)
# ============================================================
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iconos_habilidades_pixel as base  # noqa: E402
from iconos_habilidades_pixel import Lienzo, _n, icono, en_nodo, N  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# colores de mas (el PAL es comun: se añaden, no se pisan). Numeros para no chocar con las letras de las armas.
base.PAL.update({
    '1': (246, 232, 255), '2': (196, 150, 255), '3': (140, 88, 228), '4': (78, 44, 150),   # el ORBE violeta del Pulso
})

ENEMIGO_P = ["..r..", ".rrr.", "rrrrr", "rrrrR"]
ENEMIGO_C = [".r.", "rrr", "rrR"]


# ------------------------------------------------------------------ piezas del Pulso
def orbe(L, cx, cy, r=2.2):
    """El orbe violeta con su brillo arriba a la izquierda."""
    L.disco(cx, cy, r, '3', luz='2', sombra='4')
    L.px(cx - r * 0.45, cy - r * 0.45, '1')


def estela(L, x0, x1, y):
    """La linea fina que deja detras: oscura al salir, clara junto al orbe."""
    L.linea(x0, y, x1, y, ['4', '3', '2'])


# ------------------------------------------------------------------ los nodos
def _alcance_largo(L):   # 150 -> 220: la estela cruza todo y una regla debajo
    estela(L, 0, 8, 5)
    orbe(L, 9.6, 5.5, 2.1)
    for x in range(0, 12, 2):
        L.px(x, 10, '2')
    L.px(0, 9, '2')
    L.px(11, 9, '2')


def _iman_fuerte(L):   # 28 -> 50: el orbe con un aro de atraccion a trozos
    orbe(L, 6, 6, 2.0)
    for a0 in range(0, 360, 60):
        L.arco(6, 6, 4.9, a0, a0 + 28, ['2'])


def _atraviesa(L):   # sigue al siguiente de la linea: la estela pasa por dentro del bicho
    L.filas(3, 3, ENEMIGO_P)
    estela(L, 0, 9, 5)
    orbe(L, 10.4, 5.5, 1.6)


def _rebote(L):   # salta a uno cercano: un arco de uno a otro
    L.filas(0, 8, ENEMIGO_C)
    L.filas(9, 8, ENEMIGO_C)
    L.arco(5.5, 7.5, 4.0, 195, 320, ['4', '3', '2'])
    orbe(L, 9.0, 5.2, 1.4)


def _martilleo(L):   # al mismo, una y otra vez: el orbe contra el bicho y tres marcas que crecen
    L.filas(6, 5, ENEMIGO_P)
    orbe(L, 3.2, 7.2, 2.1)
    L.px(7, 3, 'E')
    L.linea(8, 2, 8, 3, ['E'])
    L.linea(10, 1, 10, 3, ['E'])


def _aturde(L):   # carga de Aturdido: estrellas sobre la cabeza
    L.filas(5, 6, ENEMIGO_P)
    orbe(L, 2.2, 8.4, 1.8)
    for x, y in ((5, 3), (7, 2), (9, 3)):
        L.px(x, y, 'E')
    L.px(7, 3, 'F')


def _disipar(L):   # le quita un buff: la flecha de mejora rota encima
    L.filas(4, 8, ENEMIGO_P)
    L.filas(4, 0, ["..g..", ".qgg.", "g.g.G"])
    L.filas(5, 4, [".g.", ".G."])
    orbe(L, 1.6, 9.0, 1.5)
    L.px(2, 3, '2')
    L.px(9, 5, '2')


def _empujon(L):   # lo echa atras: el bicho y la flecha hacia fuera
    orbe(L, 2.4, 6, 2.1)
    L.filas(5, 4, [".rrr", "rrrr", "rrrr", "rrrR"])
    L.filas(9, 3, ["l..", ".w.", "..w", "..w", ".w.", "l.."])


def _pulso_doble(L):   # sale dos veces: dos orbes, uno tras otro
    estela(L, 0, 3, 8)
    orbe(L, 4.4, 8.2, 1.8)
    estela(L, 2, 7, 3)
    orbe(L, 8.6, 3.6, 2.2)


def _sello_arcano(L):   # la corona de runas: el aro y sus cinco runas doradas
    L.arco(6, 6, 4.6, 0, 360, ['4', '3'])
    orbe(L, 6, 6, 1.3)
    for k in range(5):
        import math
        a = math.radians(-90 + 72 * k)
        x, y = 6 + 4.6 * math.cos(a), 6 + 4.6 * math.sin(a)
        L.px(x, y, 'a')
        L.px(x + (0.6 if math.cos(a) >= 0 else -0.6), y, 'A')


# (magia, nombre, [(rama, [(clave del nodo, nombre, dibujo)])]): las claves son los ids del .tres (los repetidos de
# nivel 3 y 4 llevan el mismo dibujo).
PULSO = ("pulso_menor", "Pulso menor", [
    ("A  Pulso que se reparte", [
        ("alcance_largo", "Alcance largo", _alcance_largo),
        ("iman_fuerte", "Imán fuerte", _iman_fuerte),
        ("atraviesa", "Atraviesa", _atraviesa),
        ("rebote_i", "Rebote", _rebote),
        ("sello_arcano", "Sello arcano", _sello_arcano),
        ("pulso_doble", "Pulso doble", _pulso_doble),
    ]),
    ("B  Pulso que marca", [
        ("martilleo", "Martilleo", _martilleo),
        ("aturde_e", "Aturde", _aturde),
        ("disipar", "Disipar", _disipar),
        ("empujon", "Empujón", _empujon),
    ]),
])
# los ids repetidos (mismo nodo en otro nivel o rama): mismo dibujo
REPES = {"pulso_menor": {"rebote_a": "rebote_i", "atraviesa_4": "atraviesa", "iman_fuerte_4": "iman_fuerte",
                         "aturde_d": "aturde_e", "disipar_4": "disipar", "empujon_4": "empujon"}}
from iconos_magias_luz import LUZ, REPES_LUZ  # noqa: E402
REPES["luz_restauradora"] = REPES_LUZ
from iconos_magias_brasa import BRASA, REPES_BRASA  # noqa: E402
from iconos_magias_rocio import ROCIO, REPES_ROCIO  # noqa: E402
from iconos_magias_descarga import DESCARGA, REPES_DESCARGA  # noqa: E402
from iconos_magias_vendaje import VENDAJE, REPES_VENDAJE  # noqa: E402
REPES.update({"brasa": REPES_BRASA, "rocio": REPES_ROCIO, "descarga": REPES_DESCARGA, "vendaje_de_luz": REPES_VENDAJE})
from iconos_magias_andanada import ANDANADA, REPES_ANDANADA  # noqa: E402
from iconos_magias_arcano import ARCANO, REPES_ARCANO  # noqa: E402
from iconos_magias_rayo import RAYO, REPES_RAYO  # noqa: E402
from iconos_magias_torrente import TORRENTE, REPES_TORRENTE  # noqa: E402
REPES.update({"bola_fuego": REPES_ANDANADA, "pulso_arcano": REPES_ARCANO, "rayo": REPES_RAYO, "chorro_agua": REPES_TORRENTE})
from iconos_magias_filos import FILO_ARD, FILO_FUL, FILO_TOR, REPES_FILOS  # noqa: E402
from iconos_magias_buffs import FORTALEZA, DEBILIDAD, REPES_FORTALEZA, REPES_DEBILIDAD  # noqa: E402
REPES.update(REPES_FILOS)
REPES.update({"fortaleza": REPES_FORTALEZA, "debilidad": REPES_DEBILIDAD})
from iconos_magias_filos_epicos import FILO_RAD, FILO_UMB, REPES_FILOS_EPICOS  # noqa: E402
REPES.update(REPES_FILOS_EPICOS)
from iconos_magias_mar_brasas import MAR, REPES_MAR  # noqa: E402
REPES.update({"mar_de_brasas": REPES_MAR})
from iconos_magias_estallido import SOL, REPES_SOL  # noqa: E402
REPES.update({"estallido_solar": REPES_SOL})
from iconos_magias_mantos import MANTO_BRA, MANTO_CEN, MANTO_MAR, MANTO_AUR, MANTO_UMB, REPES_MANTOS  # noqa: E402
REPES.update(REPES_MANTOS)
from iconos_magias_voragine import VORAGINE, REPES_VORAGINE  # noqa: E402
REPES.update({"voragine_sombra": REPES_VORAGINE})
from iconos_magias_shock import SHOCK, REPES_SHOCK  # noqa: E402
REPES.update({"shock_termico": REPES_SHOCK})
from iconos_magias_tormenta import TORMENTA, REPES_TORMENTA  # noqa: E402
REPES.update({"tormenta": REPES_TORMENTA})
from iconos_magias_fauces import FAUCES, REPES_FAUCES  # noqa: E402
REPES.update({"eclipse": REPES_FAUCES})
from iconos_magias_heraldo import HERALDO, REPES_HERALDO  # noqa: E402
REPES.update({"manto_prismatico": REPES_HERALDO})
MAGIAS = [PULSO, LUZ, BRASA, ROCIO, DESCARGA, VENDAJE, ANDANADA, ARCANO, RAYO, TORRENTE, FILO_ARD, FILO_FUL, FILO_TOR,
          FORTALEZA, DEBILIDAD, FILO_RAD, FILO_UMB, MAR, SOL, MANTO_BRA, MANTO_CEN, MANTO_MAR, VORAGINE, MANTO_AUR, MANTO_UMB, SHOCK, TORMENTA, FAUCES, HERALDO]


# ------------------------------------------------------------------ salida
def lamina(magia):
    clave_m, nombre_m, ramas = magia
    col, alto = 150, 210
    ancho = 20 + col * max(len(n) for _, n in ramas)
    lam = Image.new("RGB", (ancho, 40 + alto * len(ramas)), (13, 14, 19))
    d = ImageDraw.Draw(lam)
    try:
        fuente = ImageFont.truetype("arial.ttf", 13)
        fuente_t = ImageFont.truetype("arial.ttf", 16)
    except OSError:
        fuente = fuente_t = None
    d.text((20, 10), nombre_m, fill=(240, 200, 110), font=fuente_t)
    for j, (rama, nodos) in enumerate(ramas):
        y = 40 + j * alto
        if len(rama) > 1:   # (las de una letra solo separan filas: no son el nombre de la rama)
            d.text((20, y), rama, fill=(200, 180, 240), font=fuente)
        for k, (_clave, nombre, fn) in enumerate(nodos):
            x = 20 + k * col
            ic = icono(_n(fn)())
            g = ic.resize((N * 9, N * 9), Image.NEAREST)
            lam.paste(g, (x, y + 22), g)
            nodo = en_nodo(ic, 3, 'cuadro', (150, 156, 170))
            lam.paste(nodo, (x + 112 - 48, y + 136), nodo)
            nodo1 = en_nodo(ic, 1, 'cuadro', (150, 156, 170))
            lam.paste(nodo1, (x, y + 150), nodo1)
            d.text((x, y + 188), nombre, fill=(225, 225, 225), font=fuente)
    carpeta = os.path.join(RAIZ, 'material', 'iconos_magias')
    os.makedirs(carpeta, exist_ok=True)
    ruta = os.path.join(carpeta, 'lamina_%s.png' % clave_m)
    lam.save(ruta)
    return ruta


def hornear():
    carpeta = os.path.join(RAIZ, 'assets', 'ui', 'habilidades')
    for clave_m, _nombre, ramas in MAGIAS:
        dib = {}
        for _rama, nodos in ramas:
            for clave, _n2, fn in nodos:
                dib[clave] = fn
        for repe, origen in REPES.get(clave_m, {}).items():
            dib[repe] = dib[origen]
        for clave, fn in dib.items():
            icono(_n(fn)()).save(os.path.join(carpeta, '%s__%s.png' % (clave_m, clave)))
    return carpeta


if __name__ == '__main__':
    if '--hornear' in sys.argv:
        print(hornear())
    else:
        cual = [a for a in sys.argv[1:] if not a.startswith('--')]
        for m in MAGIAS:
            if cual and m[0] not in cual:
                continue
            r = lamina(m)
            print(r)
            if '--abrir' in sys.argv:
                subprocess.Popen(['mspaint', r])

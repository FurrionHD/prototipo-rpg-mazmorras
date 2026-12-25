# ============================================================
#  lamina_tiers_armas.py -- LA LAMINA DE LA FORMA DE CADA ARMA POR TIER (25/12): cada arma SOLA, de canto y de cara, T1 a T3,
#  ampliada (arriba) y a la escala del juego x4 (abajo). Para mirar, no entra en el juego.
#  python tools/sprites_sdf/lamina_tiers_armas.py [arma ...]  ->  tools/salida/sdf/personajes/tiers_armas/<arma>.png y todas.png
# ============================================================
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_comun as sc
import personaje_tiers_armas as ta

SALIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'salida', 'sdf', 'personajes', 'tiers_armas')
FONDO = (40, 40, 48, 255)
R = np.array([[0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]])   # de canto: la cara hacia la camara, la punta a la derecha


# (el arco y la ballesta van en sus huesos: el arco de lado con las palas de arriba abajo; la ballesta vista desde arriba)
ARCOS = {'arco': ('arco', np.array([[0.0, 1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]]), (0.0, 0.0, 7.4), 15.0),
         'ballesta': ('ballesta', np.array([[0.0, 1.0, 0.0], [0.0, 0.0, -1.0], [1.0, 0.0, 0.0]]), (-1.6, 0.0, 5.4), 12.0)}


def una(arma, tier, escala, W, H, mat=None):
    import personaje_prueba_sdf as pj
    import personaje_tiers_arcos as tarc
    mo = sc.Modelo(escala, (W, H), (W // 2, int(H * 0.86)), mat or pj.MAT, pj.MODELO.borde, brillan=('ojo', 'brillo'))
    if arma in ARCOS:
        hueso, Ra, o, _ = ARCOS[arma]
        e = sc.Escena({hueso: (Ra, np.array(o))})
        tarc.dibujar(arma, tier, e)
    else:
        a, b = ta.LARGOS[arma]
        e = sc.Escena({'arma': (R, np.array((-(a + b) / 2.0, 0.0, 3.6)))})
        ta.dibujar(arma, tier, e, (0.0, 0.0, 0.0), 'arma')
    im = sc.render(mo, e.L, 0)
    return (im if isinstance(im, Image.Image) else Image.fromarray(np.asarray(im))).convert('RGBA')


def fila(arma):
    if arma in ARCOS:   # alto: el arco de pie (las palas) y la ballesta de lado a lado
        L = ARCOS[arma][3]; alto = L
    else:
        a, b = ta.LARGOS[arma]
        L = b - a; alto = 9.0
    eg = min(16.0, 250.0 * 1.15 / L)
    Wg = int(L * eg / 1.15) + 30; Hg = int(alto * eg / 1.15)
    Wc = int(L * 3.45 / 1.15) + 8; Hc = int(alto * 3.45 / 1.15)
    celdas = []
    for t in (1, 2, 3):
        g = una(arma, t, eg, Wg, Hg)
        c = una(arma, t, 3.45, Wc, Hc).resize((Wc * 4, Hc * 4), Image.NEAREST)
        cel = Image.new('RGBA', (max(g.width, c.width) + 16, g.height + c.height + 26), FONDO)
        cel.alpha_composite(g, (0, 20)); cel.alpha_composite(c, (0, 24 + g.height))
        ImageDraw.Draw(cel).text((6, 4), '%s  T%d' % (arma, t), fill=(255, 255, 255, 255))
        celdas.append(cel)
    F = Image.new('RGBA', (sum(c.width for c in celdas), max(c.height for c in celdas)), FONDO)
    x = 0
    for c in celdas:
        F.alpha_composite(c, (x, 0)); x += c.width
    return F


if __name__ == '__main__':
    os.makedirs(SALIDA, exist_ok=True)
    filas = []
    for arma in (sys.argv[1:] or ta.ARMAS + ['arco', 'ballesta']):
        f = fila(arma)
        f.save(os.path.join(SALIDA, arma + '.png')); filas.append(f)
        print(arma)
    T = Image.new('RGBA', (max(f.width for f in filas), sum(f.height for f in filas)), FONDO)
    y = 0
    for f in filas:
        T.alpha_composite(f, (0, y)); y += f.height
    T.save(os.path.join(SALIDA, 'todas.png'))

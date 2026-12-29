# ============================================================
#  lamina_baston_mejoras.py -- EL BASTON POR TIER Y MEJORA (25/12, el jefe): filas T1..T3 (su forma, personaje_tiers_armas),
#  columnas +0 +3 +6 +9 +12 +15. Los colores son los del juego (paleta_equipo.gd por tier y banda de mejora: la madera LEÑO,
#  el metal METAL, el cuero FIBRA) y el brillo del metal sube con la mejora (en el juego lo pone el shader; aqui se imita
#  aclarando la luz). El CRISTAL, de un color por tier. Para mirar, no entra en el juego.
# ============================================================
import os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_comun as sc
import personaje_paleta as paleta
import personaje_tiers_armas as ta

SALIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'salida', 'sdf', 'personajes', 'tiers_armas')
FONDO = (40, 40, 48, 255)
MEJORAS = (0, 3, 6, 9, 12, 15)
CRISTAL = {1: [(0.16, 0.40, 0.22), (0.30, 0.66, 0.38), (0.70, 0.95, 0.70)],     # T1 verde
           2: [(0.18, 0.32, 0.62), (0.36, 0.62, 0.95), (0.78, 0.92, 1.0)],      # T2 azul (el de ahora)
           3: [(0.38, 0.16, 0.58), (0.66, 0.36, 0.92), (0.92, 0.80, 1.0)]}      # T3 violeta
R = np.array([[1.0, 0.0, 0.0], [0.0, 0.0, -1.0], [0.0, 1.0, 0.0]])   # de pie, de cara


def colores(tier, mejoras):
    import personaje_prueba_sdf as pj
    i, b = tier - 1, paleta.banda(mejoras)
    brillo = mejoras / 15.0 * 0.85
    metal = paleta.TABLA['METAL'][i][b]
    t = paleta._tonos(metal, brillo=True)
    t[3] = paleta._derivar(metal, 1.3 + 0.25 * brillo, 0.85)   # (25/12, el jefe: el brillo del color de su metal, no blanco)
    mat = dict(pj.MAT)
    mat.update({'mango': paleta._tonos(paleta.TABLA['LEÑO'][i][b]), 'laton': t, 'hierro_g': t,
                'cuero': paleta._tonos(paleta.TABLA['FIBRA'][i][b]), 'cristal_b': CRISTAL[tier]})
    return mat


def una(tier, mejoras, escala, W, H):
    import personaje_prueba_sdf as pj
    mo = sc.Modelo(escala, (W, H), (W // 2, int(H * 0.97)), colores(tier, mejoras), pj.MODELO.borde, brillan=('ojo', 'brillo'))
    e = sc.Escena({'arma': (R, np.array((0.0, 0.0, 9.9)))})
    ta.dibujar('baston', tier, e, (0.0, 0.0, 0.0), 'arma')
    im = sc.render(mo, e.L, 0)
    return (im if isinstance(im, Image.Image) else Image.fromarray(np.asarray(im))).convert('RGBA')


if __name__ == '__main__':
    eg = 13.0
    Wg, Hg = int(6.0 * eg / 1.15), int(21.0 * eg / 1.15)
    Wc, Hc = int(6.0 * 3.45 / 1.15), int(21.0 * 3.45 / 1.15)
    cw = Wg + Wc * 3 + 24
    L = Image.new('RGBA', (cw * len(MEJORAS) + 40, (Hg + 30) * 3 + 20), FONDO)
    d = ImageDraw.Draw(L)
    for j, mj in enumerate(MEJORAS):
        d.text((44 + j * cw, 4), '+%d' % mj, fill=(255, 255, 255, 255))
    for i, t in enumerate((1, 2, 3)):
        y = 20 + i * (Hg + 30)
        d.text((6, y + Hg // 2), 'T%d' % t, fill=(255, 255, 255, 255))
        for j, mj in enumerate(MEJORAS):
            x = 40 + j * cw
            L.alpha_composite(una(t, mj, eg, Wg, Hg), (x, y))
            c = una(t, mj, 3.45, Wc, Hc).resize((Wc * 3, Hc * 3), Image.NEAREST)
            L.alpha_composite(c, (x + Wg + 8, y + Hg - c.height))
        print('T%d' % t)
    L.save(os.path.join(SALIDA, 'baston_mejoras.png'))
    L.resize((L.width * 2, L.height * 2), Image.NEAREST).save(os.path.join(SALIDA, 'baston_mejoras_x2.png'))

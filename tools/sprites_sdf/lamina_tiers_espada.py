# ============================================================
#  lamina_tiers_espada.py -- LA LAMINA DE LOS TIERS DE LA ESPADA CORTA (25/12): la espada SOLA, de pie y de cara,
#  a la escala del juego (la de los muñecos) y ampliada al lado para ver el diseño. Para mirar, no entra en el juego.
#  (solo la forma; los tiers decididos, 1 a 3)  python tools/sprites_sdf/lamina_tiers_espada.py  ->  tools/salida/sdf/personajes/tiers_espada_corta/lamina_espadas.png
# ============================================================
import os, sys, math, importlib
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_comun as sc

SALIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'salida', 'sdf', 'personajes', 'tiers_espada_corta')


def una(tier, escala, lado):
    os.environ['ESPADA_TIER'] = str(tier)
    import personaje_espada_tiers as et
    importlib.reload(et)
    import personaje_prueba_sdf as pj
    mat = dict(pj.MAT, **et.MAT)
    mo = sc.Modelo(escala, (lado * 2, int(lado * 1.3)), (lado, int(lado * 1.12)), mat, pj.MODELO.borde, brillan=('ojo', 'brillo', 'fuego', 'luz'))
    # de canto al suelo, la CARA PLANA hacia la camara y la guarda de arriba abajo; la punta a la derecha
    R = np.array([[0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]])
    e = sc.Escena({'espada': (R, np.array((-4.0, 0.0, 3.2)))})
    et.espada(e, (0.0, 0.0, 0.0), 'espada')
    im = sc.render(mo, e.L, 0)
    return im if isinstance(im, Image.Image) else Image.fromarray(np.asarray(im))


if __name__ == '__main__':
    os.makedirs(SALIDA, exist_ok=True)
    celdas = []
    for t in range(1, 4):
        chica = una(t, 3.45, 22).convert('RGBA').resize((44 * 4, int(22 * 1.3) * 4), Image.NEAREST)   # la del juego, x4
        grande = una(t, 16.0, 100).convert('RGBA')
        c = Image.new('RGBA', (max(chica.width, grande.width), chica.height + grande.height + 30), (40, 40, 48, 255))
        c.alpha_composite(grande, (0, 20))
        c.alpha_composite(chica, (0, 26 + grande.height))
        ImageDraw.Draw(c).text((6, 4), 'T%d' % t, fill=(255, 255, 255, 255))
        celdas.append(c)
        print('T%d' % t)
    W, H = celdas[0].size
    L = Image.new('RGBA', (W * 3, H), (40, 40, 48, 255))
    for k, c in enumerate(celdas):
        L.alpha_composite(c, (k * W, 0))
    L.save(os.path.join(SALIDA, 'lamina_espadas.png'))
    print(os.path.join(SALIDA, 'lamina_espadas.png'))

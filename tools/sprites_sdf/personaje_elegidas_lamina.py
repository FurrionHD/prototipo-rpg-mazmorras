# ============================================================
#  personaje_elegidas_lamina.py -- LAS ARMADURAS ELEGIDAS por el jefe (18/12): cuero C, tela C (con el pecho la capucha en
#  cono; solo el casco, el gorro en cono), hierro C, hierro completo C con el yelmo de la A y cinto, placas B con el yelmo de
#  rejilla y la cresta. Columnas = tier 2 al S, SE, E, N y NO, y el tier 1 y 3 al sur. En guardia con espada. x4.
#  Uso: python tools/sprites_sdf/personaje_elegidas_lamina.py -> tools/salida/sdf/personaje_pruebas/personaje_elegidas.png
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
SALIDA = 'tools/salida/sdf/personaje_pruebas/'
COLS = [(2, 0), (2, 1), (2, 2), (2, 4), (2, 5), (1, 0), (3, 0)]   # (tier, direccion)
TODAS = ('casco', 'pecho', 'manos', 'pantalones', 'botas')
FILAS = [('tela', 'C', TODAS), ('tela', 'C', ('casco',)), ('cuero', 'C', TODAS), ('hierro', 'C', TODAS),
         ('hierro_completo', 'C', TODAS), ('placas', 'B', TODAS)]


def _uno(args):
    fila, tier, d = args
    tipo, estilo, piezas = FILAS[fila]
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    import personaje_prueba_sdf as pj
    p = pj.anim_guardia(0.0)
    p.update(armadura=tipo, estilo=estilo, tier=tier, piezas=piezas)
    return args, pj.fotograma(p, d)


if __name__ == '__main__':
    import personaje_prueba_sdf as pj
    W, H = pj.MODELO.W * ESC, pj.MODELO.H * ESC
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        hechos = dict(pool.map(_uno, [(r, ti, d) for r in range(len(FILAS)) for ti, d in COLS]))
    hoja = Image.new('RGBA', (W * len(COLS), H * len(FILAS)), FONDO)
    for r in range(len(FILAS)):
        for c, (ti, d) in enumerate(COLS):
            hoja.alpha_composite(hechos[(r, ti, d)].resize((W, H), Image.NEAREST), (c * W, r * H))
    hoja.save(SALIDA + 'personaje_elegidas.png')
    print('personaje_elegidas.png')

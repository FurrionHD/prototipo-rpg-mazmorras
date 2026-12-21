# ============================================================
#  personaje_material_lamina.py -- LAS ARMADURAS EN SUS VERSIONES para elegir (18/12): una fila por tipo y version (A, B,
#  C); columnas = tier 2 al S, SE, E y N, y el tier 1 y 3 al sur (el color de su material). En guardia con espada.
#  Todo a x4 y sin suavizar.
#  Uso: python tools/sprites_sdf/personaje_material_lamina.py [tipos separados por comas] [nombre]
#       -> tools/salida/sdf/personaje_pruebas/personaje_armaduras_<nombre>.png
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
SALIDA = 'tools/salida/sdf/personaje_pruebas/'
COLS = [(2, 0), (2, 1), (2, 2), (2, 4), (1, 0), (3, 0)]   # (tier, direccion)


def _uno(args):
    tipo, estilo, tier, d = args
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    import personaje_prueba_sdf as pj
    p = pj.anim_guardia(0.0)
    p.update(armadura=tipo, estilo=estilo, tier=tier)
    return args, pj.fotograma(p, d)


if __name__ == '__main__':
    import personaje_prueba_sdf as pj
    tipos = (sys.argv[1] if len(sys.argv) > 1 else 'tela,cuero,hierro,hierro_completo,placas').split(',')
    nombre = sys.argv[2] if len(sys.argv) > 2 else 'versiones'
    filas = [(t, s) for t in tipos for s in 'ABC']
    W, H = pj.MODELO.W * ESC, pj.MODELO.H * ESC
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        hechos = dict(pool.map(_uno, [(t, s, ti, d) for t, s in filas for ti, d in COLS]))
    hoja = Image.new('RGBA', (W * len(COLS), H * len(filas)), FONDO)
    for r, (t, s) in enumerate(filas):
        for c, (ti, d) in enumerate(COLS):
            hoja.alpha_composite(hechos[(t, s, ti, d)].resize((W, H), Image.NEAREST), (c * W, r * H))
    hoja.save(SALIDA + 'personaje_armaduras_%s.png' % nombre)
    print('personaje_armaduras_%s.png' % nombre)

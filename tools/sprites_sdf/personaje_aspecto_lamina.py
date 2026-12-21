# ============================================================
#  personaje_aspecto_lamina.py -- EL CUERPO DESNUDO Y LO QUE SE ELIGE (18/12, el jefe: "el cuerpo va desnudo y luego le
#  eliges la ropa, el pelo, etc."): una fila por combinacion de ropa (personaje_ropa.py), peinado (personaje_pelo.py) y
#  colores; columnas S, SE, E, N. En guardia con espada. Todo a x4 y sin suavizar.
#  Uso: python tools/sprites_sdf/personaje_aspecto_lamina.py -> tools/salida/sdf/personaje_pruebas/personaje_aspecto.png
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
SALIDA = 'tools/salida/sdf/personaje_pruebas/'
DIRS = [0, 1, 2, 4]
# (torso, piernas, peinado, color de la ropa, color del pelo)
FILAS = [
    ('', '', '', (0.5, 0.5, 0.5), (0.5, 0.3, 0.15)),                          # desnudo y calvo: la base
    ('camisa', 'pantalon', 'corto', (0.24, 0.45, 0.60), (0.52, 0.29, 0.15)),
    ('tunica', 'pantalon', 'largo', (0.36, 0.55, 0.30), (0.86, 0.70, 0.36)),
    ('chaleco', 'bombacho', 'coleta', (0.66, 0.22, 0.20), (0.16, 0.13, 0.14)),
    ('camisa', 'faldon', 'bob', (0.48, 0.32, 0.62), (0.72, 0.30, 0.14)),
    ('tunica', 'bombacho', 'mono', (0.55, 0.55, 0.52), (0.62, 0.46, 0.30)),
    ('chaleco', 'pantalon', 'rapado', (0.70, 0.58, 0.32), (0.30, 0.20, 0.12)),
]


def _uno(args):
    fila, d = args
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    import personaje_prueba_sdf as pj
    torso, piernas, pelo, cr, cp = FILAS[fila]
    p = pj.anim_guardia(0.0)
    p.update(ropa_torso=torso, ropa_piernas=piernas, pelo=pelo, color_ropa=cr, color_pelo=cp)
    return args, pj.fotograma(p, d)


if __name__ == '__main__':
    import personaje_prueba_sdf as pj
    W, H = pj.MODELO.W * ESC, pj.MODELO.H * ESC
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        hechos = dict(pool.map(_uno, [(f, d) for f in range(len(FILAS)) for d in DIRS]))
    hoja = Image.new('RGBA', (W * len(DIRS), H * len(FILAS)), FONDO)
    for f in range(len(FILAS)):
        for c, d in enumerate(DIRS):
            hoja.alpha_composite(hechos[(f, d)].resize((W, H), Image.NEAREST), (c * W, f * H))
    hoja.save(SALIDA + 'personaje_aspecto.png')
    print('personaje_aspecto.png')

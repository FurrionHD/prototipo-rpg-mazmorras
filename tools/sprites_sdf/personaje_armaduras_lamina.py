# ============================================================
#  personaje_armaduras_lamina.py -- LA LAMINA DE LAS ARMADURAS del personaje 3D de prueba (18/12): una fila por tipo (sin
#  nada, tela, cuero, hierro, hierro completo, placas), en guardia con espada, mirando a S, SE, E, NE y N; y un GIF de
#  todas andando hacia el sur y el sureste. Solo para MIRAR. Todo a x4 y sin suavizar.
#  Uso: python tools/sprites_sdf/personaje_armaduras_lamina.py -> tools/salida/sdf/personaje_pruebas/personaje_armaduras.png/.gif
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
SALIDA = 'tools/salida/sdf/personaje_pruebas/'
TIPOS = ['', 'tela', 'cuero', 'hierro', 'hierro_completo', 'placas']
DIRS = [0, 1, 2, 3, 4]


def _uno(args):
    tipo, anim, t, d = args
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    import personaje_prueba_sdf as pj
    p = pj.ANIMS[anim][1](t)
    p['armadura'] = tipo
    return args, pj.fotograma(p, d)


if __name__ == '__main__':
    os.makedirs(SALIDA, exist_ok=True)
    import personaje_prueba_sdf as pj
    W, H = pj.MODELO.W * ESC, pj.MODELO.H * ESC
    trabajos = [(tp, 'guardia', 0.0, d) for tp in TIPOS for d in DIRS] + \
               [(tp, 'andar', i / 8.0, d) for tp in TIPOS for d in (0, 1) for i in range(8)]
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        hechos = dict(pool.map(_uno, trabajos))
    hoja = Image.new('RGBA', (W * len(DIRS), H * len(TIPOS)), FONDO)
    for r, tp in enumerate(TIPOS):
        for c, d in enumerate(DIRS):
            hoja.alpha_composite(hechos[(tp, 'guardia', 0.0, d)].resize((W, H), Image.NEAREST), (c * W, r * H))
    hoja.save(SALIDA + 'personaje_armaduras.png')
    cuadros = []
    for i in range(8):
        q = Image.new('RGBA', (W * len(TIPOS), H * 2), FONDO)
        for c, tp in enumerate(TIPOS):
            for r, d in enumerate((0, 1)):
                q.alpha_composite(hechos[(tp, 'andar', i / 8.0, d)].resize((W, H), Image.NEAREST), (c * W, r * H))
        cuadros.append(q)
    cuadros[0].save(SALIDA + 'personaje_armaduras.gif', save_all=True, append_images=cuadros[1:], duration=110, loop=0,
                    disposal=2)
    print('personaje_armaduras.png y .gif')

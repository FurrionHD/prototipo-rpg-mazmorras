# ============================================================
#  personaje_opciones_lamina.py -- LAMINAS DE OPCIONES para elegir (18/12 noche): una fila por opcion, columnas S, SE, E,
#  N y NO, en guardia con espada.
#    tela      las cabezas de la tela C (personaje_tela_cabezas.py)
#    peinados  todos los peinados (personaje_pelo.py y personaje_pelo_arriba.py)
#  Uso: python tools/sprites_sdf/personaje_opciones_lamina.py tela|peinados
#       -> tools/salida/sdf/personaje_pruebas/personaje_opciones_<cual>.png
# ============================================================
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ESC = 4
FONDO = (46, 44, 52, 255)
DIRS = (0, 1, 2, 4, 5)


def _filas(cual):
    if cual == 'tela':
        import personaje_tela_cabezas as tc
        return [({'armadura': 'tela', 'estilo': 'C'}, {'CABEZA_TELA': c}) for c in tc.CABEZAS]
    import personaje_pelo as pelo
    return [({'pelo': p}, {}) for p in pelo.PEINADOS]


def _uno(args):
    cual, fila, d = args
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    pose, entorno = _filas(cual)[fila]
    os.environ.update(entorno)
    import personaje_prueba_sdf as pj
    p = pj.anim_guardia(0.0)
    p.update(pose)
    return args, pj.fotograma(p, d)


if __name__ == '__main__':
    cual = sys.argv[1] if len(sys.argv) > 1 else 'peinados'
    import personaje_prueba_sdf as pj
    n = len(_filas(cual))
    W, H = pj.MODELO.W * ESC, pj.MODELO.H * ESC
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        hechos = dict(pool.map(_uno, [(cual, r, d) for r in range(n) for d in DIRS]))
    hoja = Image.new('RGBA', (W * len(DIRS), H * n), FONDO)
    for r in range(n):
        for c, d in enumerate(DIRS):
            hoja.alpha_composite(hechos[(cual, r, d)].resize((W, H), Image.NEAREST), (c * W, r * H))
    hoja.save('tools/salida/sdf/personaje_pruebas/personaje_opciones_%s.png' % cual)
    print('personaje_opciones_%s.png' % cual)

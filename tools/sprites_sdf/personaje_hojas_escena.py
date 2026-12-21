# ============================================================
#  personaje_hojas_escena.py -- LAS HOJAS para ver a los personajes nuevos en las escenas de verdad del juego (21/12): las
#  lee tools/visores/muneco_nuevo.gd. No es el horno del juego: solo cuatro personajes y las animaciones que salen en ellas.
#  Una fila por animacion y direccion, una columna por fotograma; escena.json dice donde esta cada una.
#  Uso: python tools/sprites_sdf/personaje_hojas_escena.py nora|teo|iris|bruno   -> tools/salida/sdf/personajes/escena/
# ============================================================
import sys, os, json
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

SALIDA = 'tools/salida/sdf/personajes/escena/'
SIN_CASCO = ('pecho', 'manos', 'pantalones', 'botas')
TODAS = ('casco',) + SIN_CASCO
QUIEN = {
    'nora': (dict(ARMA='una', ARMADURA='hierro', ESTILO='C', PELO='coleta'), dict(piezas=SIN_CASCO, tier=2, color_pelo=(0.62, 0.26, 0.14), color_ropa=(0.72, 0.28, 0.25))),
    'teo': (dict(ARMA='arco', ARMADURA='cuero', ESTILO='C', PELO='alborotado'), dict(piezas=SIN_CASCO, tier=2, color_pelo=(0.80, 0.62, 0.30), color_ropa=(0.30, 0.50, 0.32))),
    'iris': (dict(ARMA='', ARMADURA='tela', ESTILO='C', PELO='largo'), dict(piezas=TODAS, tier=2, color_pelo=(0.30, 0.22, 0.36), color_ropa=(0.40, 0.36, 0.70))),
    'bruno': (dict(ARMA='dos', ARMADURA='placas', ESTILO='B', PELO='corto'), dict(piezas=TODAS, tier=3, color_ropa=(0.68, 0.52, 0.24))),
}
ANIMS = {'quieto': range(8), 'pasear': range(8), 'celebrar': range(8)}
DE_NORA = {'arrancar': (4,), 'girarse': (4,), 'leer': (0,), 'capullo': (0,), 'estallido': (0,)}


ARMA_DE = [QUIEN[sys.argv[1]][0]['ARMA'] if len(sys.argv) > 1 else '']


def _uno(a):
    anim, d, i, mas = a
    import warnings; warnings.filterwarnings('ignore')
    import numpy as np; np.seterr(all='ignore')
    import personaje_prueba_sdf as pj
    if pj.ARMA != ARMA_DE[0]:   # (en Windows una variable vacia no llega: sin arma salia con espada)
        pj.elegir(ARMA_DE[0])
    p = pj.ANIMS[anim][1](pj.instante(anim, i))
    p.update(mas)
    return anim, d, i, pj.fotograma(p, d)


if __name__ == '__main__':
    quien = sys.argv[1]
    env, mas = QUIEN[quien]
    os.environ.update(env)
    import personaje_prueba_sdf as pj
    anims = dict(ANIMS, **(DE_NORA if quien == 'nora' else {}))
    filas = [(a, d) for a, ds in anims.items() for d in ds]
    W, H = pj.MODELO.W, pj.MODELO.H
    hoja = Image.new('RGBA', (W * max(pj.ANIMS[a][0] for a in anims), H * len(filas)))
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 3))) as pool:
        for a, d, i, im in pool.map(_uno, [(a, d, i, mas) for a, d in filas for i in range(pj.ANIMS[a][0])]):
            hoja.paste(im, (i * W, filas.index((a, d)) * H))
    os.makedirs(SALIDA, exist_ok=True)
    hoja.save(SALIDA + quien + '.png')
    json.dump({'%s_%d' % f: [k, pj.ANIMS[f[0]][0]] for k, f in enumerate(filas)}, open(SALIDA + quien + '.json', 'w'))
    print(quien, hoja.size)

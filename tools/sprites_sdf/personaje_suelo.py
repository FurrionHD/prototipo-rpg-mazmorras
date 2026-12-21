# personaje_suelo.py -- SE HUNDE EL ARMA EN EL SUELO? (21/12) Lo mas bajo del arma en cada fotograma (el suelo es z = 0).
#   python tools/sprites_sdf/personaje_suelo.py [arma] : saca los que bajan de -1 (clavarse un poco esta bien)
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import personaje_prueba_sdf as pj
from sdf_comun import aplica
from concurrent.futures import ProcessPoolExecutor


def medir(a):
    arma, n = a
    if pj.ARMA != arma:
        pj.elegir(arma)
    m = pj.MANO(-1); k, fn = pj.ANIMS[n]
    pts = pj.pesadas.de(arma).puntos(m) if pj.pesadas.de(arma) else [m + np.array((0.0, y, 0.0)) for y in (-2.0, pj.armas.largo(arma) + 1.3)]
    return n, [min(aplica(X, q)[2] for q in pts) for X in (pj.huesos(fn(pj.instante(n, i)))['espada'] for i in range(k))]


if __name__ == '__main__':
    arma = (sys.argv[1:] or ['hacha'])[0]
    pj.elegir(arma); mal = 0
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 8))) as pool:
        for n, z in pool.map(medir, [(arma, n) for n in pj.ANIMS]):
            if min(z) < -1.0:
                mal += 1; print('%-20s %s' % (n, ' '.join('%d:%.1f' % (i, v) for i, v in enumerate(z) if v < -1.0)))
    print('FIN:', arma, 'BIEN' if not mal else '%d se hunden' % mal)

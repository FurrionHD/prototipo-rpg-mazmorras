# MEDIR EL LIENZO (09/12): que fotogramas de una hoja horneada tocan el borde de su celda (= el dibujo se sale y se corta).
# Uso: python tools/sprites_sdf/medir_lienzo.py <carpeta de hojas> [anim ...]
# Dice, por animacion, en cuantos fotogramas toca cada lado (arriba, abajo, izq, der) y el hueco minimo que queda en cada lado.
import json
import os
import sys

import numpy as np
from PIL import Image


def medir(carpeta, anims=None):
    meta = json.load(open(os.path.join(carpeta, 'hojas.json')))
    W, H = meta['lienzo']
    res = {}
    for nm, a in meta['anims'].items():
        if anims and nm not in anims:
            continue
        al = np.asarray(Image.open(os.path.join(carpeta, nm + '.png')).convert('RGBA'))[:, :, 3] > 8
        toca = {'arr': 0, 'aba': 0, 'izq': 0, 'der': 0}
        hueco = {'arr': H, 'aba': H, 'izq': W, 'der': W}
        for d in range(a['dirs']):
            for i in range(a['fotogramas']):
                c = al[d * H:(d + 1) * H, i * W:(i + 1) * W]
                ys, xs = np.nonzero(c)
                if len(ys) == 0:
                    continue
                h = {'arr': ys.min(), 'aba': H - 1 - ys.max(), 'izq': xs.min(), 'der': W - 1 - xs.max()}
                for k, v in h.items():
                    hueco[k] = min(hueco[k], int(v))
                    if v == 0:
                        toca[k] += 1
        res[nm] = (toca, hueco)
    return (W, H, meta['pies']), res


if __name__ == '__main__':
    (W, H, pies), res = medir(sys.argv[1], sys.argv[2:] or None)
    print('lienzo %dx%d pies %s' % (W, H, pies))
    for nm, (toca, hueco) in res.items():
        print('%-12s toca %s  hueco min %s' % (nm, toca, hueco))

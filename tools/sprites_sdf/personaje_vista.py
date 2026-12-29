# personaje_vista.py -- VISTA RAPIDA para revisar mientras se hace un gesto (21/12): solo las direcciones pedidas.
#   PROCESOS=10 python tools/sprites_sdf/personaje_vista.py salida.png dos:devastador:02 dos:segar:02
import sys, os
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
REC = [int(x) for x in os.environ.get('RECORTE', '16,18,112,114').split(',')]   # el trozo del lienzo que se enseña
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def _uno(a):
    arma, anim, d, i = a
    import personaje_prueba_sdf as pj
    if pj.ARMA != arma:
        pj.elegir(arma)
    return pj.fotograma(pj.ANIMS[anim][1](pj.instante(anim, i)), d)


if __name__ == '__main__':
    import personaje_prueba_sdf as pj
    filas = []
    for x in sys.argv[2:]:
        arma, anim, ds = x.split(':')
        pj.elegir(arma)
        filas += [[(arma, anim, int(d), i) for i in range(pj.ANIMS[anim][0])] for d in ds]
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 8))) as pool:
        hechos = iter(list(pool.map(_uno, [c for f in filas for c in f], chunksize=2)))
    W, H = REC[2] - REC[0], REC[3] - REC[1]
    o = Image.new('RGBA', (W * max(map(len, filas)), H * len(filas)), (46, 44, 52, 255))
    for y, f in enumerate(filas):
        for x in range(len(f)):
            o.alpha_composite(next(hechos).crop(REC), (x * W, y * H))
    o.resize((o.width * 2, o.height * 2), Image.NEAREST).convert('RGB').save(sys.argv[1])

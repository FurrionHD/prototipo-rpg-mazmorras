# ============================================================
#  personaje_cara_caida.py -- LA CARA DEL CAIDO (21/12): con la cabeza tumbada no valen los dibujos de frente (saldrian del
#  reves). Los ojos CERRADOS, dos rayitas en su punto de la piel, en la direccion que tenga la cabeza en cada vista.
# ============================================================
import numpy as np
from PIL import Image
from sdf_comun import a_pantalla, aplica, giro_de, F_
import personaje_cabeza as cabeza
import personaje_cara as cara
from personaje_cara_torcida import _piel, OJO


def estampar(img, mo, X, dir_i):
    px = np.array(img); piel = _piel(px, mo)
    ca, sa = giro_de(dir_i)
    for s in (1, -1):
        for dx in (-0.33, 0.0, 0.33):
            p, n = cabeza.superficie(s * OJO[0] + dx, OJO[1])
            m = X['cabeza'][0] @ n
            m = np.array((m[0] * ca + m[1] * sa, -m[0] * sa + m[1] * ca, m[2]))
            if -float(m @ F_) < 0.1:
                continue
            x, y = (int(round(v)) for v in a_pantalla(mo, aplica(X['cabeza'], p), dir_i))
            if 0 <= x < px.shape[1] and 0 <= y < px.shape[0] and piel[y, x]:
                px[y, x, :3] = [int(c * 255) for c in cara.LINEA]
    return Image.fromarray(px, 'RGBA')

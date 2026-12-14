# ============================================================
#  minotauro_almas_lamina.py -- LA BARRA DE ALMAS DEL REY INMORTAL, lamina (14/12/2026, idea 3 elegida por el jefe: LA CADENA de
#  calaveras sobre la vida Y la llama del pecho a la vez). 5 calaveras: cada una, un 3 % de su vida (el alma entera = 15 %).
#  Uso: python tools/sprites_sdf/minotauro_almas_lamina.py -> material/enemigos/minotauro_almas_lamina.png
# ============================================================
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_capas_versiones as C
import minotauro_rey_sdf as R
sc, B, V, Z = C.sc, C.B, C.V, C.Z
from PIL import Image, ImageDraw, ImageFont

# la calavera de toro, 11 x 9: c = cuerno, h = hueso, s = sombra, o = cuenca (el alma), . = nada
CAL = ['c.........c', 'cc.......cc', '.cchhhhhcc.', '..hhhhhhh..', '..hoohooh..', '..hoohooh..', '...hhhhh...', '...shhhs...', '....shs....']
VIVA = {'c': (150, 138, 112), 'h': (230, 222, 196), 's': (170, 158, 130), 'o': (90, 255, 190)}
MUERTA = {'c': (62, 60, 64), 'h': (88, 86, 90), 's': (66, 64, 68), 'o': (24, 22, 28)}
N = 5


def escena(alma, cae=0.0):
    """El Rey con su capa de almas, con el alma que le queda (0 = rota). cae = 1: el monton con la llama encima."""
    R.ALMA = alma
    p = R.anim_montado(0.12) if cae else R.anim_idle(0.0)
    return R.escena(p)


def barra(vida, alma, rota=False, quita=None):
    """(en px del juego) la vida de siempre y, encima, la cadena."""
    W, H = 92, 26
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rectangle((0, 18, W - 1, 24), fill=(16, 13, 16, 255)); d.rectangle((1, 19, W - 2, 23), fill=(58, 22, 24, 255))
    if vida > 0:
        x = 1 + int((W - 3) * vida); d.rectangle((1, 19, x, 23), fill=(186, 44, 40, 255)); d.line((1, 19, x, 19), fill=(228, 92, 76, 255))
    paso = (W - 11) / (N - 1)
    vivas = alma * N
    for k in range(N):
        x0 = int(round(k * paso)); lleno = min(max(vivas - k, 0.0), 1.0)
        if k < N - 1:          # los eslabones
            for j, x in enumerate(range(x0 + 12, int(round((k + 1) * paso)) - 1, 3)):
                col = (70, 235, 175, 255) if vivas > k + 1 else (74, 70, 72, 255)
                y = 9 + (j % 2)
                if rota:
                    y += int(2 + abs(math.sin(k * 2.3 + j)) * 4)
                    if j == 1: continue
                d.rectangle((x, y, x + 1, y + 1), fill=col)
        for yy, f in enumerate(CAL):
            for xx, ch in enumerate(f):
                if ch == '.': continue
                viva = lleno > 0 and (xx + 0.5) / 11.0 <= lleno + 0.001
                y = yy + 5 + (3 if rota and k % 2 else 0)
                im.putpixel((x0 + xx, y), (VIVA if viva else MUERTA)[ch] + (255,))
        if lleno > 0.0:        # la llamita sobre la calavera encendida
            for (dx, dy, c2) in ((5, 4, (60, 220, 160)), (4, 5, (60, 220, 160)), (6, 5, (60, 220, 160)), (5, 5, (190, 255, 230)), (5 + (k % 2), 3, (40, 170, 130))):
                im.putpixel((x0 + dx, dy), c2 + (255,))
    return im


CASOS = [('1  ENTERO', 'Cinco almas. La llama llena el pecho.', 1.0, 1.0, False, 0), ('2  LE PEGAN CON LUZ', 'Se apagan las calaveras y los jirones.', 0.75, 0.5, False, 0),
         ('3  ÚLTIMA ALMA', 'Solo le queda una chispa.', 0.5, 0.2, False, 0), ('4  CAE CON ALMA...', '...y al turno siguiente se levanta.', 0.0, 0.2, False, 1),
         ('5  ALMA ROTA', 'La cadena se parte. Ya no vuelve.', 0.35, 0.0, True, 0)]


def main():
    import warnings; warnings.filterwarnings('ignore')
    import sdf_gpu
    fotos = {(i, d): sdf_gpu.render_lote([(C.MODELO, escena(c[3] if not c[5] else 0.8, c[5]), d)])[0] for i, c in enumerate(CASOS) for d in (1, 4)}
    caja = {}
    cs = [f.getbbox() for f in fotos.values()]
    x0, x1 = min(b[0] for b in cs) - 4, max(b[2] for b in cs) + 4
    for d in (1, 4):
        b = [f.getbbox() for (i, dd), f in fotos.items() if dd == d]; caja[d] = (x0, min(q[1] for q in b) - 2, x1, max(q[3] for q in b) + 2)
    K = 3; cw = (x1 - x0) * K; alto = sum((caja[d][3] - caja[d][1]) * K + 14 for d in (1, 4))
    lam = Image.new('RGB', (cw * len(CASOS) + 40, 225 + alto), (44, 42, 50)); d_ = ImageDraw.Draw(lam)
    f1, f2, f3 = ImageFont.truetype('arialbd.ttf', 36), ImageFont.truetype('arialbd.ttf', 26), ImageFont.truetype('arial.ttf', 20)
    d_.text((24, 14), 'REY INMORTAL: LA BARRA DE ALMAS', fill=(240, 200, 110), font=f1)
    for i, (t, s, v, al, r, cae) in enumerate(CASOS):
        x = 20 + i * cw
        d_.text((x + 10, 66), t, fill=(120, 255, 205) if al else (230, 110, 100), font=f2); d_.text((x + 10, 98), s, fill=(215, 215, 222), font=f3)
        b = barra(v, al, r); b = b.resize((b.width * 3, b.height * 3), Image.NEAREST); lam.paste(b, (x + (cw - b.width) // 2, 130), b)
        y = 220
        for d in (1, 4):
            g = fotos[(i, d)].crop(caja[d]); g = g.resize((g.width * K, g.height * K), Image.NEAREST); lam.paste(g, (x, y), g); y += g.height + 14
    sal = 'material/enemigos/minotauro_almas_lamina.png'; lam.save(sal); print(sal, lam.size)


if __name__ == '__main__':
    main()

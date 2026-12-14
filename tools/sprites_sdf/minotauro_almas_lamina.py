# ============================================================
#  minotauro_almas_lamina.py -- LA BARRA DE ALMAS DEL REY INMORTAL, lamina (14/12/2026, idea 3 elegida por el jefe: LA CADENA de
#  calaveras sobre la vida Y la llama del pecho a la vez). 5 calaveras: cada una, un 3 % de su vida (el alma entera = 15 %).
#  Uso: python tools/sprites_sdf/minotauro_almas_lamina.py -> material/enemigos/minotauro_almas_lamina.png
# ============================================================
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_capas_versiones as C
sc, B, V, Z = C.sc, C.B, C.V, C.Z
from PIL import Image, ImageDraw, ImageFont

# la calavera de toro, 11 x 9: c = cuerno, h = hueso, s = sombra, o = cuenca (el alma), . = nada
CAL = ['c.........c', 'cc.......cc', '.cchhhhhcc.', '..hhhhhhh..', '..hoohooh..', '..hoohooh..', '...hhhhh...', '...shhhs...', '....shs....']
VIVA = {'c': (150, 138, 112), 'h': (230, 222, 196), 's': (170, 158, 130), 'o': (90, 255, 190)}
MUERTA = {'c': (62, 60, 64), 'h': (88, 86, 90), 's': (66, 64, 68), 'o': (24, 22, 28)}
N = 5


def escena(alma):
    """El coronado con el alma del pecho al tamaño que le queda (0 = apagada)."""
    pose = B.anim_idle(0.0); pose['hacha'] = 'ninguna'
    L = []; c = Z(0, 0.8, 27.6)
    for x in V.ancestral(pose, True):
        r = x[0](sc.SONDA)
        pecho = x[1] == 'alma' and x[5] == 'torso'
        if pecho:
            continue
        if alma <= 0 and x[1] == 'alma':
            x = (x[0], 'alma_osc') + tuple(x[2:])
        L.append(x)
    X = B.huesos(pose)['torso']
    if alma > 0:
        # una LLAMA: bola y tres lenguas que suben entre las costillas (mas grande cuanta mas alma)
        r0 = 1.2 + 2.0 * alma
        L.append((lambda P: sc.sd_esfera(P, c, r0), 'alma', 'alma', 0.0, X, 'torso'))
        for dx, alto in ((0.0, 5.0), (-1.3, 3.2), (1.3, 3.6)):
            a = c + np.array([dx * alma, 0.6, 0.6]); b = a + np.array([dx * 0.5, 0.5, alto * alma * 1.2 + 0.3])
            L.append((lambda P, a=a, b=b: sc.sd_cono(P, a, b, r0 * 0.6, 0.15), 'alma', 'alma', 0.0, X, 'torso'))
    return L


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


CASOS = [('1  Entero', 'Cinco almas. La llama llena el pecho.', 1.0, 1.0, False), ('2  Le pegan con luz', 'Se apagan calaveras, la llama encoge.', 0.9, 0.5, False),
         ('3  Última alma', 'Una chispa que tiembla.', 0.7, 0.2, False), ('4  ALMA ROTA', 'La cadena se parte y cae. Ya no se levanta.', 0.6, 0.0, True)]


def main():
    import warnings; warnings.filterwarnings('ignore')
    import sdf_gpu
    fotos = []
    for _a, _b, _v, al, _r in CASOS:
        fotos += sdf_gpu.render_lote([(C.MODELO, escena(al), 0)])
    cs = [f.getbbox() for f in fotos]
    c = (min(x[0] for x in cs) - 4, min(x[1] for x in cs) - 2, max(x[2] for x in cs) + 4, max(x[3] for x in cs) + 2)
    E = 4; cw, ch = (c[2] - c[0]) * E, (c[3] - c[1]) * E
    lam = Image.new('RGB', (cw * len(CASOS) + 40, 60 + 70 + 120 + ch + 10), (44, 42, 50)); d = ImageDraw.Draw(lam)
    f1, f2, f3 = ImageFont.truetype('arial.ttf', 30), ImageFont.truetype('arialbd.ttf', 24), ImageFont.truetype('arial.ttf', 17)
    d.text((20, 10), 'REY INMORTAL: LA BARRA DE ALMAS (cadena de calaveras + la llama del pecho)', fill=(240, 200, 110), font=f1)
    for i, ((t, s, v, al, r), f) in enumerate(zip(CASOS, fotos)):
        x = 20 + i * cw
        d.text((x, 58), t, fill=(120, 255, 205) if al else (230, 110, 100), font=f2); d.text((x, 90), s, fill=(215, 215, 222), font=f3)
        b = barra(v, al, r); b = b.resize((b.width * 3, b.height * 3), Image.NEAREST); lam.paste(b, (x + (cw - b.width) // 2, 130), b)
        g = f.crop(c).resize((cw, ch), Image.NEAREST); lam.paste(g, (x, 225), g)
    sal = 'material/enemigos/minotauro_almas_lamina.png'; lam.save(sal); print(sal, lam.size)


if __name__ == '__main__':
    main()

# ============================================================
#  minotauro_alzar_lamina.py -- «ALZAR LOS MUROS» DEL SEÑOR DEL LABERINTO, lamina para su visto bueno (14/12/2026, el jefe:
#  "que use la mano que tiene libre y la levante con fuerza, como que los esta forzando a surgir hacia arriba").
#  Cuerpo «Muralla» (minotauro_mutantes_versiones.laberinto). 8 marcos: se encorva y hunde el brazo del bloque de muro en el
#  suelo (1-3), TIRA hacia arriba (4) y en el 5 (M[4]) el puño queda en alto: AHI BROTAN LOS MUROS; aguanta temblando y vuelve.
#  Uso: python tools/sprites_sdf/minotauro_alzar_lamina.py  -> material/enemigos/minotauro_alzar_lamina.png
# ============================================================
import sys, os, math
from multiprocessing import Pool
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_sdf as B
import minotauro_mutantes_versiones as V
from minotauro_sdf import POSE, tramos, M

DIRS = (0, 1, 3)


def anim_alzar(t):
    # el cuerpo: se encorva hacia el suelo (1-3), se yergue de golpe al tirar (4) y se queda erguido aguantando (5-6)
    agacha = tramos(t, [(M[0], 0.0), (M[1], 0.9), (M[2], 1.6), (M[3], 1.2), (M[4], -0.4), (M[5], -0.35), (M[6], 0.0), (M[7], 0.0)])
    inclina = tramos(t, [(M[0], 0.0), (M[1], 0.2), (M[2], 0.38), (M[3], 0.2), (M[4], -0.16), (M[5], -0.14), (M[6], -0.04), (M[7], 0.0)])
    cabeza = tramos(t, [(M[0], 0.0), (M[2], -0.25), (M[3], -0.1), (M[4], 0.35), (M[5], 0.3), (M[6], 0.1), (M[7], 0.0)])
    # el brazo del bloque: abajo y al frente, a ras de suelo (2), y ARRIBA con el puño en alto (4-5)
    adel = tramos(t, [(M[0], 0.0), (M[1], 0.5), (M[2], 0.75), (M[3], 1.3), (M[4], 2.7), (M[5], 2.65), (M[6], 1.2), (M[7], 0.0)])
    abre = tramos(t, [(M[0], 0.0), (M[2], 0.2), (M[4], 0.25), (M[6], 0.1), (M[7], 0.0)])
    codo = tramos(t, [(M[0], 0.0), (M[2], 0.15), (M[3], 0.6), (M[4], 0.5), (M[5], 0.55), (M[7], 0.0)])
    tiembla = 0.035 * math.sin(2 * math.pi * t * 7.0) * (1.0 if M[4] - 1e-6 <= t <= M[5] + 1e-6 else 0.0)
    # el del hacha se abre un poco hacia atras para equilibrar
    hacha = tramos(t, [(M[0], 0.0), (M[2], 0.5), (M[4], 0.6), (M[6], 0.2), (M[7], 0.0)])
    return POSE(agacha=agacha, inclina=inclina + tiembla, cabeza=cabeza + tiembla,
                brazo_i=(adel, abre, codo), brazo_d=(-0.2 * hacha, 0.35 * hacha + 0.05, 0.2),
                pies={'i': (0.0, -0.6, 0.0), 'd': (0.0, 0.6, 0.0)}, cola=4.0 * tiembla)


def _una(args):
    d, i = args
    B.escena = lambda p: V.laberinto(p, True)
    return d, i, B.render(d, anim_alzar(i / 7.0))


def main():
    with Pool(6) as pool:
        hechos = pool.map(_una, [(d, i) for d in DIRS for i in range(8)])
    caja = None
    for _d, _i, im in hechos:
        bb = im.getbbox()
        if bb:
            caja = bb if caja is None else (min(caja[0], bb[0]), min(caja[1], bb[1]), max(caja[2], bb[2]), max(caja[3], bb[3]))
    ESC = 2
    cw, ch = (caja[2] - caja[0]) * ESC, (caja[3] - caja[1]) * ESC
    lam = Image.new('RGB', (20 + cw * 8 + 20, 60 + (ch + 20) * len(DIRS) + 10), (40, 38, 44))
    dr = ImageDraw.Draw(lam)
    try:
        f = ImageFont.truetype('arial.ttf', 22)
        f2 = ImageFont.truetype('arial.ttf', 16)
    except OSError:
        f = f2 = None
    dr.text((20, 10), "SEÑOR DEL LABERINTO: ALZAR LOS MUROS (8 marcos; en el 5 brotan los muros)", fill=(240, 200, 110), font=f)
    for i in range(8):
        dr.text((20 + i * cw + cw // 2 - 20, 38), ("%d  MUROS" % (i + 1)) if i == 4 else str(i + 1),
                fill=(255, 210, 90) if i == 4 else (200, 200, 210), font=f2)
    for d, i, im in hechos:
        x = 20 + i * cw
        y = 60 + DIRS.index(d) * (ch + 20)
        if i == 4:
            dr.rectangle((x, y, x + cw - 1, y + ch - 1), fill=(56, 50, 44))
        g = im.crop(caja).resize((cw, ch), Image.NEAREST)
        lam.paste(g, (x, y), g)
    sal = os.path.join('material', 'enemigos', 'minotauro_alzar_lamina.png')
    os.makedirs(os.path.dirname(sal), exist_ok=True)
    lam.save(sal)
    print(sal)


if __name__ == '__main__':
    main()

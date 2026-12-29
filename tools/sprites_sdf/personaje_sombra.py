# ============================================================
#  personaje_sombra.py -- FUNDIRSE EN SOMBRA (22/12, el Oportunista de la daga: "fundirse en la sombra y moverse hasta el
#  enemigo convertido en sombra"). Sobre la imagen ya pintada (sirve en la grafica y en el procesador, va por pj.cara):
#    'sombra'  0 a 1: se oscurece DE LOS PIES HACIA ARRIBA hasta quedar negro y violeta (el color del juego, DagaAire SOMBRA)
#    'hunde'   0 a 1: se hunde en el suelo (lo que queda por debajo de los pies no se ve)
#    'charco'  0 a 1: el charco de sombra a sus pies, por detras de el
# ============================================================
import numpy as np
from PIL import Image, ImageDraw

OSCURO = np.array((0.07, 0.04, 0.11))
VIOLETA = np.array((0.40, 0.24, 0.58))


def en_sombra(img, pose, mo):
    k, h, c = pose.get('sombra', 0.0), pose.get('hunde', 0.0), pose.get('charco', 0.0)
    if k <= 0.0 and h <= 0.0 and c <= 0.0:
        return img
    a = np.asarray(img.convert('RGBA')).astype(np.float32) / 255.0
    filas = np.where(a[:, :, 3].max(axis=1) > 0)[0]
    pies = int(round(mo.OY))
    arriba = int(filas.min()) if len(filas) else pies - 20
    alto = max(pies - arriba, 1)
    if k > 0.0:   # de los pies hacia arriba: por debajo de la raya, sombra (lo claro, violeta; lo oscuro, casi negro)
        y = np.arange(a.shape[0])[:, None]
        raya = pies - k * alto * 1.15
        w = np.clip((y - raya) / 2.0 + 0.5, 0.0, 1.0)[:, :, None]   # dos pixeles de paso: sin escalon
        luz = (a[:, :, :3] @ np.array((0.3, 0.55, 0.15)))[:, :, None]
        tono = OSCURO + (VIOLETA - OSCURO) * np.clip(luz * 1.6, 0.0, 1.0)
        a[:, :, :3] = a[:, :, :3] * (1 - w) + tono * w
    if h > 0.0:   # se hunde: baja entero y lo de por debajo del suelo se corta
        b = int(round(h * (alto + 2)))
        a = np.roll(a, b, axis=0)
        a[:b] = 0.0
        a[pies + 1:, :, 3] = 0.0
    out = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')
    if c > 0.0:
        fondo = Image.new('RGBA', out.size, (0, 0, 0, 0))
        rx, ry = 9.0 * c * mo.ppu / 2.6, 3.2 * c * mo.ppu / 2.6
        d = ImageDraw.Draw(fondo)
        d.ellipse((mo.OX - rx, pies - ry, mo.OX + rx, pies + ry), fill=(int(VIOLETA[0] * 120), int(VIOLETA[1] * 120), int(VIOLETA[2] * 140), 235))
        d.ellipse((mo.OX - rx * 0.7, pies - ry * 0.6, mo.OX + rx * 0.7, pies + ry * 0.6), fill=(18, 10, 28, 245))
        fondo.alpha_composite(out)
        out = fondo
    return out

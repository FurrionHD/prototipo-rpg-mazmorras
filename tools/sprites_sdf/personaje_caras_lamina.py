# ============================================================
#  personaje_caras_lamina.py -- TODOS LOS OJOS Y TODAS LAS BOCAS para elegir (18/12 noche). La cabeza se pinta una vez
#  (de frente, de 3/4 y de perfil) y se le estampa cada cara; con su nombre debajo. Primero los ojos (con la boca recta), despues las
#  bocas (con los ojos chibi).
#  Uso: python tools/sprites_sdf/personaje_caras_lamina.py -> tools/salida/sdf/personaje_pruebas/personaje_caras.png
# ============================================================
import sys, os, warnings
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
warnings.filterwarnings('ignore')
import numpy as np
np.seterr(all='ignore')
from PIL import Image, ImageDraw
import personaje_prueba_sdf as pj
import personaje_cara as cara
import personaje_cara_torcida as torcida

ESC = 7
COLS = 5
FONDO = (46, 44, 52, 255)

if __name__ == '__main__':
    p = pj.anim_guardia(0.0)
    p.update(arma='')
    X = pj.huesos(p)
    bases = {d: pj.render(pj.MODELO, pj.escena(p), d) for d in (0, 1, 2)}
    caja = bases[0].getbbox()
    alto = int((caja[3] - caja[1]) * 0.5)   # la mitad de arriba: la cabeza y los hombros
    recorte = lambda im: im.crop((caja[0] - 4, caja[1] - 2, caja[2] + 4, caja[1] + alto))
    celdas = [('ojos: ' + o, o, 'recta') for o in cara.OJOS] + [('boca: ' + b, 'chibi', b) for b in cara.BOCAS]
    w0, h0 = recorte(bases[0]).size
    cw, ch = w0 * 3 * ESC + 10, h0 * ESC + 22
    filas = (len(celdas) + COLS - 1) // COLS
    hoja = Image.new('RGBA', (cw * COLS, ch * filas), FONDO)
    dib = ImageDraw.Draw(hoja)
    for i, (nombre, o, b) in enumerate(celdas):
        x, y = (i % COLS) * cw, (i // COLS) * ch
        for k, d in enumerate((0, 1, 2)):
            im = recorte(torcida.estampar(bases[d].copy(), pj.MODELO, X, d, o, b))
            hoja.alpha_composite(im.resize((w0 * ESC, h0 * ESC), Image.NEAREST), (x + k * w0 * ESC, y))
        dib.text((x + 6, y + h0 * ESC + 4), nombre.replace('ñ', 'n'), fill=(230, 230, 230, 255))
    hoja.save('tools/salida/sdf/personaje_pruebas/personaje_caras.png')
    print('personaje_caras.png', len(celdas), 'caras')

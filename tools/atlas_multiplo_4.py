# (08/12) RELLENA A MULTIPLO DE 4 los atlas que van comprimidos (BC7). El jefe: "este sprite esta desfasado, mira el
# slime de veneno"; "se cuelan dos lineas enteras de pixeles". La compresion rellena la textura hasta multiplo de 4
# (965 -> 968) pero Godot sigue midiendo los recortes contra 965: todo se estira un 0,3 % y los fotogramas de la
# derecha de la hoja salen corridos hasta 3 px (cortados y con la tira del vecino). Rellenando con transparente a la
# derecha y abajo, los recortes (x, y) no cambian y no hay nada que estirar. Lo hace ya tools/compactar_hojas.py al
# compactar; esto arregla las que ya estaban.
#   py -3.14 tools/atlas_multiplo_4.py            (todas las de assets/)
import glob
import sys
from PIL import Image


def rellenar(png):
    im = Image.open(png)
    w, h = im.size
    w4, h4 = -(-w // 4) * 4, -(-h // 4) * 4
    if (w4, h4) == (w, h):
        return False
    modo = im.mode
    nueva = Image.new(modo, (w4, h4), 0 if modo in ('L', 'P') else (0,) * len(modo))
    nueva.paste(im, (0, 0))
    nueva.save(png, optimize=True)
    return True


def main():
    n = 0
    for imp in glob.glob('assets/**/*.png.import', recursive=True):
        with open(imp, encoding='utf-8') as f:
            t = f.read()
        if 'compress/mode=2' not in t and 'compress/mode=1' not in t:
            continue
        if rellenar(imp[:-len('.import')]):
            n += 1
    print('rellenadas a multiplo de 4:', n)


if __name__ == '__main__':
    sys.exit(main())

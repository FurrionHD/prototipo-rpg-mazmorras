# pixel_grueso.py -- (11/12) PIXEL MAS GRUESO en una hoja ya hecha (el jefe: el sol y la luna "se ven demasiado
# realistas"). Cada bloque de FxF pixeles pasa a ser UNO (el color que mas sale en el bloque; si el bloque es casi
# transparente, se queda vacio) y se vuelve a agrandar a lo vecino: la hoja tiene EL MISMO TAMAÑO, asi que el juego no
# cambia nada al usarla.
#
#   python tools/sprites_sdf/pixel_grueso.py <entrada.png> <salida.png> [--f 2]
import sys
from collections import Counter

from PIL import Image


def engordar(im: Image.Image, f: int) -> Image.Image:
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    sw, sh = (w + f - 1) // f, (h + f - 1) // f
    peq = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    pp = peq.load()
    for by in range(sh):
        for bx in range(sw):
            bloque = [px[x, y] for y in range(by * f, min(by * f + f, h)) for x in range(bx * f, min(bx * f + f, w))]
            llenos = [c for c in bloque if c[3] > 0]
            if len(llenos) * 2 < len(bloque):   # mas vacio que lleno: vacio (borde limpio)
                continue
            pp[bx, by] = Counter(llenos).most_common(1)[0][0]
    return peq.resize((sw * f, sh * f), Image.NEAREST).crop((0, 0, w, h))


if __name__ == "__main__":
    f = int(sys.argv[sys.argv.index("--f") + 1]) if "--f" in sys.argv else 2
    engordar(Image.open(sys.argv[1]), f).save(sys.argv[2])
    print("GRUESO", sys.argv[2])

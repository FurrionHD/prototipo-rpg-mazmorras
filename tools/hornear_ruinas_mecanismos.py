"""HORNEA LOS MECANISMOS DEL PUZLE DE LAS RUINAS (10/12, visto bueno del jefe a material/mazmorra/ruinas/mecanismos_bajos.png:
"si hornealo"). Los de PARED (antorcha, espada, palanquita) llevan YA su engaste (la grieta, el hollin y la luz, el anclaje,
el nicho y su sombra) como capa semitransparente: el muro del juego es un tilemap y no se puede pintar debajo, asi que lo
que oscurece es negro con alfa y lo que aclara es su color con alfa (lo mismo que multiplicar el muro). La ESTANTERIA es un
mueble de pie: solo su sombra en el suelo. Las PLACAS son la baldosa del suelo del juego (una por fila par/impar).
Salida en assets/sprites/ambiente/ruinas/:
  mec_<antorcha|espada|libro|palanquita>_<0|1>_<E>.png   0 = en reposo, 1 = tirado; la fila de abajo = PIE (ver PIES)
  placa_<sol|luna|ojo>_<0|1>_<E>_<fila>.png              16x16, fila = posmod(celda.y, 2) como ruinas_vista; 1 = pisada
  nota.png                                               el pergamino del acertijo, en el suelo
Uso: python tools/hornear_ruinas_mecanismos.py
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import arte_recolectables_ideas as B  # noqa: E402
import arte_ruinas_ideas as R  # noqa: E402
import arte_ruinas_engaste as E  # noqa: E402
import arte_ruinas_mecanismos as M  # noqa: E402
import arte_ruinas_mecanismos_bajos as MB  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "ambiente", "ruinas")
GRIS = 128.0
PAD = 4   # aire alrededor para la luz de la antorcha y las grietas
PIES = {"libro": 7}   # px de arte del pie del dibujo por debajo del pie del muro (el resto: 1). Lo lee ruinas_mecanismo.gd


def _pared(tipo, t, pieza):
    """Lo mismo que la lamina (arte_ruinas_mecanismos_bajos.tira) pero sobre un muro gris liso: luego se saca el factor."""
    w, h = pieza.w + PAD * 2, pieza.h + PAD * 2
    fondo = Image.new("RGBA", (w, h), (128, 128, 128, 255))
    x, y0, base = PAD, PAD, PAD + pieza.h
    MB.engastar(fondo, tipo, t, x, y0)
    E.sombra(fondo, pieza, x, base)
    f = np.array(fondo).astype(np.float32)[:, :, :3] / GRIS
    out = np.zeros((h, w, 4), dtype=np.float32)
    m = f.mean(axis=2)
    osc = m < 0.999
    out[osc, 3] = (1.0 - m[osc]) * 255.0                       # oscurece: negro con alfa
    cla = m > 1.001
    if cla.any():                                              # aclara: su color con alfa
        extra = np.clip(f[cla] - 1.0, 0.0, None)
        tope = np.maximum(extra.max(axis=1, keepdims=True), 1e-4)
        out[cla, :3] = 255.0 * extra / tope
        out[cla, 3] = np.clip(extra.max(axis=1), 0.0, 1.0) * 255.0
    capa = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
    capa.alpha_composite(Image.fromarray(pieza.p, "RGBA"), (x, y0))
    return capa.crop((0, 0, w, base + 1))


def _mueble(pieza):
    """De pie en el suelo: la mancha de sombra bajo el pie (como las piezas de la cueva) y sin engaste."""
    G = B.Lienzo(pieza.w + PAD * 2, pieza.h + PAD)
    G.p[PAD:, PAD:PAD + pieza.w] = pieza.p
    G.sombra_suelo(G.w / 2, G.h - 2, pieza.w * 0.5, 2.5)
    return Image.fromarray(G.p, "RGBA").crop((0, 0, G.w, G.h))


def main():
    os.makedirs(SALIDA, exist_ok=True)
    n = 0
    for k in R.VERSIONES:
        for tipo, f in MB.PIEZAS.items():
            for t in (0, 1):
                pieza = f(k, bool(t))
                im = _mueble(pieza) if tipo == "libro" else _pared(tipo, bool(t), pieza)
                im.save(os.path.join(SALIDA, "mec_%s_%d_%s.png" % (tipo, t, k)))
                n += 1
        for i, g in enumerate(E.GLIFOS):
            for t in (0, 1):
                for fila in (0, 1):
                    L = E.placa_presion(k, bool(t), g, R.VERSIONES, fila, i)
                    Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "placa_%s_%d_%s_%d.png" % (g, t, k, fila)))
                    n += 1
    Image.fromarray(M.nota().p, "RGBA").save(os.path.join(SALIDA, "nota.png"))
    for viejo in os.listdir(SALIDA):                           # las placas de antes (sin fila)
        if viejo.startswith("placa_") and viejo.count("_") == 3:
            os.remove(os.path.join(SALIDA, viejo))
    print("hecho:", n + 1, "piezas en", SALIDA)


if __name__ == "__main__":
    main()

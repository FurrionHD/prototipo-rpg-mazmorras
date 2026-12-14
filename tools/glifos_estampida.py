# ============================================================
#  glifos_estampida.py -- EL GLIFO DEL SET ESTAMPIDA (el Minotauro mutante), propuestas (14/12/2026, memoria minotauro-mutante).
#  El efecto (elegido por el jefe): ARMA, tus golpes y hechizos pueden soltar un TORO FANTASMA en linea que arrolla y empuja.
#  9 x 9 y TRES TONOS: '#' marfil (cuernos y testuz), '+' oro (aros, polvo), '=' oscuro. Disco de cuero viejo.
#  Uso: python tools/glifos_estampida.py [--abrir] -> material/enemigos/glifos_estampida.png
# ============================================================
import os, subprocess, sys
from PIL import Image, ImageDraw, ImageFont

COL = (0.50, 0.27, 0.12)
TONOS = {'#': (250, 236, 206), '+': (255, 190, 74), '=': (34, 16, 10)}
GLIFOS = {
    'A  Testuz': ("#.......#", "##.....##", ".##+++##.", "..#####..", ".##=#=##.", "...###...", "...###...", "...+#+...", "....+...."),
    'B  Embestida': (".........", "......#.#", "+.+...###", "..#######", "+#######=", ".#######.", "+.#####..", ".#.#.#.#.", "#...#...#"),
    'C  Cuernos y polvo': ("#.......#", "#.......#", "##.....##", ".##...##.", "..##+##..", "....+....", ".+..+..+.", "..+...+..", "+...+...+"),
    'D  Laberinto con cuernos': ("#.......#", "##.....##", ".#######.", ".+.....+.", ".+.+++.+.", ".+.+.+.+.", ".+.+...+.", ".+.+++++.", ".+......."),
}


def sello(glifo, r):
    n = len(glifo); lado = int(r * 2 + 8); lado += lado % 2
    im = Image.new('RGB', (lado, lado), (13, 15, 20)); d = ImageDraw.Draw(im); c = lado / 2
    osc = tuple(int(v * 255 * 0.65) for v in COL); cla = tuple(int(min(1.0, v + (1 - v) * 0.45) * 255) for v in COL)
    d.ellipse([c - r + 2, c - r + 2, c + r + 2, c + r + 2], fill=(0, 0, 0))
    d.ellipse([c - r, c - r, c + r, c + r], fill=osc, outline=cla, width=max(2, int(r * 0.17)))
    lg = r * 1.25; px = lg / n; x0 = c - lg / 2
    for j, f in enumerate(glifo):
        assert len(f) == n, (glifo, f)
        for i, ch in enumerate(f):
            if ch in TONOS:
                d.rectangle([round(x0 + i * px), round(x0 + j * px), round(x0 + (i + 1) * px) - 1, round(x0 + (j + 1) * px) - 1], fill=TONOS[ch])
    return im


if __name__ == '__main__':
    lam = Image.new('RGB', (400 * 2 + 20, 60 + 250 * 2), (40, 42, 50)); d = ImageDraw.Draw(lam)
    f1, f2 = ImageFont.truetype('arialbd.ttf', 26), ImageFont.truetype('arialbd.ttf', 20)
    d.text((20, 14), 'RUNA DEL MINOTAURO: SET ESTAMPIDA', fill=(255, 208, 110), font=f1)
    for i, (nombre, g) in enumerate(GLIFOS.items()):
        x, y = 20 + (i % 2) * 400, 60 + (i // 2) * 250
        d.text((x, y), nombre, fill=(230, 230, 235), font=f2); lam.paste(sello(g, 86), (x, y + 34))
        peq = sello(g, 14); lam.paste(peq, (x + 215, y + 50)); lam.paste(peq.resize((peq.width * 2, peq.height * 2), Image.NEAREST), (x + 215, y + 100))
        d.text((x + 260, y + 58), 'tamaño real', fill=(170, 170, 178), font=ImageFont.truetype('arial.ttf', 14))
    ruta = os.path.join('material', 'enemigos', 'glifos_estampida.png'); lam.save(ruta); print(ruta)

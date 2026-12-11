# HERRAMIENTA. EL SOL DEL CIELO DEL ESTALLIDO SOLAR (Segundo amanecer, 11/12; memoria arboles-magia-estallido-solar) CON EL
# MISMO ESTILO QUE LA LUNA DEL CAZADOR LUNAR (el jefe: "el sol no tiene el estilo visual ni de cerca parecido"): las mismas
# piezas de tools/sprites_sdf/acechador_efectos_pixel.py (esfera con luz arriba a la izquierda en 4 tonos con trama Bayer,
# brillo, borde de luz por detras, resplandor que respira, haces que nacen y se apagan, vaiven de flotar) en tonos de sol.
# Tres versiones para el visto bueno, al lado de la luna llena DE VERDAD (luna_viva 'llena'):
#   1 HACES     la esfera y sus haces de luz (como la luna, en oro)
#   2 CORONA    la esfera con una corona de lenguas de fuego tramadas que bailan
#   3 MANCHAS   la esfera con manchas solares que giran y un resplandor mas ancho
#   python tools/sprites_sdf/sol_estallido_pixel.py   -> <proyecto>/material/efectos/estallido_solar/sol_estilo_luna.png
# NO hornea nada (sin su visto bueno no se hornea).
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import acechador_efectos_pixel as L   # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SALIDA = os.path.join(RAIZ, 'material', 'efectos', 'estallido_solar')
CALIDO = [(150, 64, 10), (226, 124, 24), (252, 196, 64), (255, 244, 190)]
RAYO_SOL = (255, 222, 120)
RESPLANDOR = (255, 196, 90)
XX, YY, R, CX, CY, N = L.XX, L.YY, L.R, L.CX, L.CY, L.N_ANIM


def resplandor(a, cx, cy, f, ancho=10.0, fuerza=0.65):
    resp = 0.85 + 0.15 * math.sin(f / N * math.tau)
    dist = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
    alfa = np.clip(1.0 - (dist - R) / ancho, 0, 1) ** 1.6 * fuerza * resp
    L.mezcla(a, dist > R - 0.5, RESPLANDOR, alfa)


def haces(a, cx, cy, f, sem=7):
    rnd = random.Random(sem)
    ang = np.arctan2(YY - cy, XX - cx)
    dist = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
    for k in range(6):
        a0 = rnd.uniform(0, math.tau)
        ancho = rnd.uniform(0.14, 0.24)
        largo = rnd.uniform(R * 2.0, R * 2.6)
        t = f / N + k / 6.0
        vida = math.sin((t % 1.0) * math.pi) ** 2
        if vida < 0.08:
            continue
        a_k = a0 + int(t) * 2.3
        dif = np.abs((ang - a_k + math.pi) % math.tau - math.pi)
        alfa = vida * 0.5 * np.clip(1.0 - (dist - R) / (largo - R), 0, 1) * np.clip(1.0 - dif / ancho, 0, 1) ** 0.6
        L.mezcla(a, (dif < ancho) & (dist > R * 0.8) & (dist < largo), RAYO_SOL, alfa)


def corona(a, cx, cy, f):
    """Lenguas de fuego tramadas alrededor del disco que suben y bajan."""
    ang = np.arctan2(YY - cy, XX - cx)
    dist = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
    alto = 3.5 + 2.5 * np.sin(ang * 9 + f / N * math.tau * 2) + 1.5 * np.sin(ang * 5 - f / N * math.tau)
    m = (dist > R - 0.5) & (dist < R + alto)
    u = np.clip((dist - R) / np.maximum(alto, 0.1), 0, 1)
    L.poner(a, m & (u + L.TRAMA * 0.3 < 0.55), CALIDO[2])
    L.poner(a, m & (u + L.TRAMA * 0.3 >= 0.55) & (a[..., 3] == 0), CALIDO[1])


def esfera(a, cx, cy, f, manchas=False):
    d = L.disco_m(cx, cy, R)
    nx = (XX - cx) / R
    ny = (YY - cy) / R
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    luz = np.clip(-0.45 * nx - 0.55 * ny + 0.7 * nz, 0, 1)
    tono = np.clip((luz * 3.6 + L.TRAMA * 0.35).astype(int), 0, 3)
    for k in range(4):
        L.poner(a, d & (tono == k), CALIDO[k])
    if manchas:   # manchas solares que dan la vuelta despacio (se mueven de izquierda a derecha y se meten por el borde)
        for (x0, y, r) in ((-6, -3, 3), (4, 6, 2.5), (-1, -10, 2)):
            x = ((x0 + f * 0.8 + R) % (2 * R)) - R
            L.poner(a, d & L.disco_m(cx + x, cy + y, r), CALIDO[0])
            L.poner(a, d & L.disco_m(cx + x - 1, cy + y - 1, max(1, r - 1.5)), CALIDO[1])
    L.poner(a, d & L.disco_m(cx - 7, cy - 8, 2.2), (255, 255, 240))
    rim = d & ~L.disco_m(cx - 1, cy - 1, R - 1)
    L.poner(a, rim & (XX > cx + 3) & (YY > cy + 2), CALIDO[2])


def sol(a, version, f):
    dy = round(1.5 * math.sin(f / N * math.tau))
    cx, cy = CX, CY + dy
    if version == 1:
        resplandor(a, cx, cy, f)
        haces(a, cx, cy, f)
        esfera(a, cx, cy, f)
    elif version == 2:
        resplandor(a, cx, cy, f, 12.0, 0.5)
        corona(a, cx, cy, f)
        esfera(a, cx, cy, f)
    else:
        resplandor(a, cx, cy, f, 16.0, 0.75)
        esfera(a, cx, cy, f, manchas=True)


def principal():
    os.makedirs(SALIDA, exist_ok=True)
    fotos = list(range(0, N, 3))
    filas = []
    for fila in range(4):   # 0 = la luna llena de verdad; 1..3 los soles
        celdas = []
        for f in fotos:
            a = L.nuevo()
            if fila == 0:
                L.luna_viva(a, 'llena', f)
            else:
                sol(a, fila, f)
            fondo = np.zeros_like(a)
            fondo[...] = (*L.NOCHE, 255)
            al = a[..., 3:4].astype(float) / 255.0
            mix = (a[..., :3] * al + fondo[..., :3] * (1 - al)).astype(np.uint8)
            celdas.append(Image.fromarray(mix, 'RGB').resize((L.W * 4, L.H * 4), Image.NEAREST))
        filas.append(celdas)
    w, h = celdas[0].size
    hoja = Image.new('RGB', (w * len(fotos), h * 4), L.NOCHE)
    for j, celdas in enumerate(filas):
        for i, c in enumerate(celdas):
            hoja.paste(c, (i * w, j * h))
    ruta = os.path.join(SALIDA, 'sol_estilo_luna.png')
    hoja.save(ruta)
    print('LAMINA:', ruta)
    # y un GIF de cada sol, para verlo moverse
    for v in (1, 2, 3):
        gif = []
        for f in range(N):
            a = L.nuevo()
            sol(a, v, f)
            fondo = np.zeros_like(a)
            fondo[...] = (*L.NOCHE, 255)
            al = a[..., 3:4].astype(float) / 255.0
            gif.append(Image.fromarray((a[..., :3] * al + fondo[..., :3] * (1 - al)).astype(np.uint8), 'RGB')
                       .resize((L.W * 4, L.H * 4), Image.NEAREST))
        gif[0].save(os.path.join(SALIDA, 'sol_%d.gif' % v), save_all=True, append_images=gif[1:], duration=110, loop=0)


# ---- EL ECLIPSE TOTAL (11/12, el jefe: "el eclipse del final no tiene el estilo ni del sol ni de la luna") ----
# La luna DELANTE: una esfera de noche con la misma luz (4 tonos tramados, borde de luz por detras) y detras, asomando,
# la CORONA del sol elegido. Tres versiones:
#   1 ANILLO DE FUEGO   la corona del sol (oro) asoma entera alrededor y el resplandor calido respira
#   2 DIAMANTE          un aro fino de luz y un destello gordo en un borde que late, con sus haces
#   3 SOL NEGRO         la corona mitad oro mitad morado, la esfera con tonos morados y el halo azul de la luna
NOCHE4 = [(14, 12, 26), (26, 22, 44), (44, 38, 70), (70, 62, 104)]
MORADO4 = [(24, 10, 40), (44, 20, 70), (72, 36, 108), (110, 66, 150)]
MORADO = (150, 80, 210)


def esfera_noche(a, cx, cy, tonos, borde):
    d = L.disco_m(cx, cy, R)
    nx = (XX - cx) / R
    ny = (YY - cy) / R
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    luz = np.clip(-0.45 * nx - 0.55 * ny + 0.7 * nz, 0, 1)
    tono = np.clip((luz * 2.2 + L.TRAMA * 0.35).astype(int), 0, 2)   # oscura: solo los 3 tonos de abajo
    for k in range(3):
        L.poner(a, d & (tono == k), tonos[k])
    rim = d & ~L.disco_m(cx, cy, R - 1)
    L.poner(a, rim, borde)   # el borde encendido por el sol de detras


def corona_dos(a, cx, cy, f, col_a, col_b, alto0=3.5):
    ang = np.arctan2(YY - cy, XX - cx)
    dist = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
    alto = alto0 + 2.5 * np.sin(ang * 9 + f / N * math.tau * 2) + 1.5 * np.sin(ang * 5 - f / N * math.tau)
    m = (dist > R - 0.5) & (dist < R + alto)
    u = np.clip((dist - R) / np.maximum(alto, 0.1), 0, 1)
    L.poner(a, m & (u + L.TRAMA * 0.3 < 0.55), col_a)
    L.poner(a, m & (u + L.TRAMA * 0.3 >= 0.55) & (a[..., 3] == 0), col_b)


def eclipse(a, version, f):
    dy = round(1.5 * math.sin(f / N * math.tau))
    cx, cy = CX, CY + dy
    if version == 1:
        resplandor(a, cx, cy, f, 13.0, 0.55)
        corona_dos(a, cx, cy, f, CALIDO[2], CALIDO[1], 4.5)
        esfera_noche(a, cx, cy, NOCHE4, CALIDO[3])
    elif version == 2:
        resplandor(a, cx, cy, f, 9.0, 0.35)
        anillo = L.disco_m(cx, cy, R + 1.5) & ~L.disco_m(cx, cy, R - 0.5)
        L.poner(a, anillo, CALIDO[3])
        esfera_noche(a, cx, cy, NOCHE4, CALIDO[3])
        late = 0.7 + 0.3 * math.sin(f / N * math.tau * 2)
        px, py = cx + R * 0.72, cy - R * 0.72
        dist = np.sqrt((XX - px) ** 2 + (YY - py) ** 2)
        L.mezcla(a, dist < 9 * late, (255, 250, 220), np.clip(1 - dist / (9 * late), 0, 1) ** 1.2)
        cruz = ((np.abs(XX - px) < 1) & (np.abs(YY - py) < 12 * late)) | ((np.abs(YY - py) < 1) & (np.abs(XX - px) < 12 * late))
        L.poner(a, cruz, (255, 255, 240))
        L.poner(a, L.disco_m(px, py, 2.2 * late + 0.8), (255, 255, 255))
    else:
        dist = np.sqrt((XX - cx) ** 2 + (YY - cy) ** 2)
        L.mezcla(a, dist > R - 0.5, (150, 170, 250), np.clip(1.0 - (dist - R) / 14.0, 0, 1) ** 1.6 * 0.5)
        ang = np.arctan2(YY - cy, XX - cx)
        a1 = L.nuevo()
        corona_dos(a1, cx, cy, f, CALIDO[2], CALIDO[1], 4.5)
        a2 = L.nuevo()
        corona_dos(a2, cx, cy, f + 5, MORADO, MORADO4[2], 4.5)
        mitad = np.sin(ang * 4 + f / N * math.tau) > 0   # oro y morado a gajos que giran
        a[mitad & (a1[..., 3] > 0)] = a1[mitad & (a1[..., 3] > 0)]
        a[~mitad & (a2[..., 3] > 0)] = a2[~mitad & (a2[..., 3] > 0)]
        esfera_noche(a, cx, cy, MORADO4, MORADO)


def lamina_eclipse():
    """El sol elegido (2 Corona), la luna llena de verdad y los tres eclipses totales, en el mismo estilo."""
    fotos = list(range(0, N, 3))
    def celda(fn):
        a = L.nuevo()
        fn(a)
        fondo = np.zeros_like(a)
        fondo[...] = (*L.NOCHE, 255)
        al = a[..., 3:4].astype(float) / 255.0
        return Image.fromarray((a[..., :3] * al + fondo[..., :3] * (1 - al)).astype(np.uint8), 'RGB').resize(
            (L.W * 4, L.H * 4), Image.NEAREST)
    filas = [[celda(lambda a, f=f: sol(a, 2, f)) for f in fotos],
             [celda(lambda a, f=f: L.luna_viva(a, 'llena', f)) for f in fotos]]
    for v in (1, 2, 3):
        filas.append([celda(lambda a, f=f, v=v: eclipse(a, v, f)) for f in fotos])
    w, h = filas[0][0].size
    hoja = Image.new('RGB', (w * len(fotos), h * len(filas)), L.NOCHE)
    for j, fila in enumerate(filas):
        for i, c in enumerate(fila):
            hoja.paste(c, (i * w, j * h))
    ruta = os.path.join(SALIDA, 'eclipse_estilo_luna.png')
    hoja.save(ruta)
    print('LAMINA:', ruta)


def tira_eclipse(version):
    hoja = Image.new('RGBA', (L.W * N, L.H))
    for f in range(N):
        a = L.nuevo()
        eclipse(a, version, f)
        hoja.paste(Image.fromarray(a, 'RGBA'), (f * L.W, 0))
    ruta = os.path.join(SALIDA, 'eclipse_tira_%d.png' % version)
    hoja.save(ruta)
    print('TIRA:', ruta)


def tira(version=2):
    """(11/12, el jefe eligio la 2 CORONA) una TIRA provisional (transparente, N fotos de W x H) para verla en la lamina del
    eclipse sin hornear: <proyecto>/material/efectos/estallido_solar/sol_tira.png."""
    hoja = Image.new('RGBA', (L.W * N, L.H))
    for f in range(N):
        a = L.nuevo()
        sol(a, version, f)
        hoja.paste(Image.fromarray(a, 'RGBA'), (f * L.W, 0))
    ruta = os.path.join(SALIDA, 'sol_tira.png')
    hoja.save(ruta)
    print('TIRA:', ruta)


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == '--tiras-eclipse':
        for v in (1, 2, 3):
            tira_eclipse(v)
    elif len(sys.argv) > 1 and sys.argv[1] == '--eclipse':
        lamina_eclipse()
    elif len(sys.argv) > 1 and sys.argv[1] == '--tira':
        tira(int(sys.argv[2]) if len(sys.argv) > 2 else 2)
    else:
        principal()

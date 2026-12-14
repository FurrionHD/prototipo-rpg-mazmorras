# ============================================================
#  minotauro_muros_lamina.py -- COMO SE VERIAN LOS MUROS DEL SEÑOR DEL LABERINTO (14/12/2026, memoria minotauro-mutante).
#  El jefe: "quiero ver como se verian visualmente los muros en general". Con el horno del Minotauro (misma camara, misma
#  escala: 1 px del dibujo = 1 px del mapa), y junto a el con su cuerpo de verdad («Muralla»), nada de cuadrados.
#    Fila 1  TROZO DE MURO (Encerrona y Pasillos): entero / agrietado (menos de media vida) / roto, en 3 direcciones.
#    Fila 2  MURO QUE PARA: brota del suelo / entero / se rompe al comerse el golpe.
#    Fila 3  LA ENCERRONA: el anillo de 8 trozos (radio 100 px, 14/12 el jefe) alrededor de el, en 3 direcciones.
#    Fila 4  LOS PASILLOS: los 2 muros paralelos de 160 px que pasan por el.
#    Fila 5  PISOTON DE PIEDRA: pinchos en el centro (40 px) y el anillo bajo de losas (70 px) con sus 3 huecos.
#  Salida: material/enemigos/minotauro_muros_lamina.png
# ============================================================
import os, sys, math, random
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_sdf as B
import minotauro_mutantes_versiones as V   # trae los materiales de piedra y runa, y el cuerpo «Muralla»
from minotauro_sdf import sd_caja, sd_cono, ESTIRA

B.MAT.update({
    'muro':   [(0.30, 0.29, 0.31), (0.44, 0.43, 0.44), (0.58, 0.57, 0.55)],
    'muro2':  [(0.25, 0.24, 0.27), (0.37, 0.36, 0.38), (0.50, 0.49, 0.48)],
    'tierra': [(0.20, 0.17, 0.15), (0.29, 0.25, 0.22), (0.38, 0.33, 0.29)],
})
B.NOMBRES = list(B.MAT.keys())
PX = B.PPU                      # px del mapa por unidad del modelo
# EL LIENZO, MAS ANCHO solo para la lamina: la Encerrona a 100 px (200 de lado a lado + los muros) no cabe en el del Minotauro.
B.W = 300; B.OX = B.W / 2
MUNDO = (np.eye(3), np.zeros(3))


def V3(x, y, z):
    return np.array([x, y, z * ESTIRA], dtype=float)


def _caja_rot(c, medio, gira=0.0, inclina=0.0, red=0.35):
    """Una caja girada en el suelo ('gira') e inclinada sobre su eje largo ('inclina', hacia fuera)."""
    ca, sa = math.cos(gira), math.sin(gira)
    ex = np.array([ca, sa, 0.0])
    ey0 = np.array([-sa, ca, 0.0])
    ci, si = math.cos(inclina), math.sin(inclina)
    ey = ey0 * ci + np.array([0, 0, 1.0]) * si
    ez = -ey0 * si + np.array([0, 0, 1.0]) * ci
    return lambda P: sd_caja(P, c, [ex, ey, ez], np.array(medio, dtype=float), red)


def _a_mundo(cx, cy, ang, lx, ly, z):
    ca, sa = math.cos(ang), math.sin(ang)
    return V3(cx + lx * ca - ly * sa, cy + lx * sa + ly * ca, z)


# ------------------------------------------------------------------ UN TROZO DE MURO
LARGO_TROZO = 2 * (55 / PX) * math.sin(math.pi / 8)   # la cuerda del anillo de 8 a 55 px
ALTO_HILADA = 3.4
HILADAS = 4
GRUESO = 4.6


def trozo(cx, cy, ang, estado=0, semilla=1, largo=LARGO_TROZO):
    """estado 0 = entero, 1 = agrietado, 2 = roto. Sillares en hiladas a tresbolillo, almenas arriba y la runa ambar en meandro
    en la cara de delante (la misma del pecho del Señor: es su magia)."""
    rnd = random.Random(semilla)
    L = []
    def add(fn, m, g='muro'):
        L.append((fn, m, g, 0.0, MUNDO, 'mundo'))
    hiladas = HILADAS if estado < 2 else 1
    for h in range(hiladas):
        x = -largo / 2 + (0.0 if h % 2 == 0 else -1.6)
        while x < largo / 2 - 0.4:
            l = min(rnd.uniform(3.6, 5.4), largo / 2 - x)
            if l < 1.0:
                break
            quita = estado == 1 and h == hiladas - 1 and rnd.random() < 0.45
            if not quita:
                z = 0.2 + h * ALTO_HILADA + ALTO_HILADA / 2
                sale = rnd.uniform(-0.25, 0.25)
                gira_extra = rnd.uniform(-0.12, 0.12) if estado == 1 and h >= 2 else 0.0
                c = _a_mundo(cx, cy, ang, x + l / 2, sale, z)
                add(_caja_rot(c, [l / 2 - 0.22, GRUESO / 2, ALTO_HILADA / 2 * ESTIRA - 0.2], ang + gira_extra, 0.0, 0.45),
                    'muro' if rnd.random() < 0.6 else 'muro2')
            x += l
    if estado == 0:
        # LAS ALMENAS
        for k in (-1, 0, 1):
            c = _a_mundo(cx, cy, ang, k * largo / 3.2, 0.0, HILADAS * ALTO_HILADA + 1.6)
            add(_caja_rot(c, [largo / 9, GRUESO / 2 - 0.3, 1.5 * ESTIRA], ang, 0.0, 0.4), 'muro')
    if estado < 2:
        # LA RUNA: un meandro griego en la cara que mira fuera (+y local), saliendo un pelo
        y = GRUESO / 2 + 0.1
        zc = (HILADAS * ALTO_HILADA) * 0.55
        tramos = [((-3.0, 0.0), (3.0, 0.0)), ((-3.0, 0.0), (-3.0, 2.4)), ((-3.0, 2.4), (1.0, 2.4)),
                  ((1.0, 2.4), (1.0, 1.0)), ((3.0, 0.0), (3.0, -2.4)), ((3.0, -2.4), (-1.0, -2.4)), ((-1.0, -2.4), (-1.0, -1.0))]
        if estado == 1:
            tramos = tramos[:4]   # agrietado: media runa apagada
        for (a0, a1), (b0, b1) in tramos:
            pa = _a_mundo(cx, cy, ang, a0 * 0.55, y, zc + a1 * 0.55)
            pb = _a_mundo(cx, cy, ang, b0 * 0.55, y, zc + b1 * 0.55)
            add(lambda P, a=pa, b=pb: sd_cono(P, a, b, 0.42, 0.42), 'runa', 'runa')
    # ESCOMBRO al pie (mas cuanto mas roto)
    for k in range((2, 4, 9)[estado]):
        lx = rnd.uniform(-largo / 2 - 1, largo / 2 + 1)
        ly = rnd.choice((-1, 1)) * rnd.uniform(GRUESO / 2 + 0.4, GRUESO / 2 + 3.0)
        r = rnd.uniform(0.7, 1.4) if estado < 2 else rnd.uniform(0.9, 2.0)
        c = _a_mundo(cx, cy, ang, lx, ly, r * 0.6)
        add(_caja_rot(c, [r, r * 0.8, r * 0.6 * ESTIRA], rnd.uniform(0, 3), rnd.uniform(-0.4, 0.4), 0.35), 'muro2', 'escombro')
    return L


# ------------------------------------------------------------------ EL MURO QUE PARA
def muro_que_para(fase):
    """fase 0 = brotando (asoma media altura, el suelo levantado), 1 = entero, 2 = roto (las dos mitades caidas)."""
    L = []
    def add(fn, m, g='muro'):
        L.append((fn, m, g, 0.0, MUNDO, 'mundo'))
    largo, alto, grueso = 13.0, 15.0, 5.0
    if fase < 2:
        sube = 0.45 if fase == 0 else 1.0
        zc = alto * sube / 2
        add(_caja_rot(V3(0, 0, zc), [largo / 2, grueso / 2, zc * ESTIRA], 0.0, 0.0, 0.6), 'muro')
        # vetas de sillar
        for k in (-1, 1):
            add(_caja_rot(V3(k * largo / 4, grueso / 2 + 0.05, zc), [0.18, 0.1, zc * ESTIRA * 0.9], 0.0, 0.0, 0.05), 'muro2', 'veta')
        # la RUNA grande: un cuadrado de meandro que brilla mas al brotar
        zr = zc + (1.0 if fase == 1 else 0.0)
        for (a, b) in (((-2.2, -2.2), (2.2, -2.2)), ((2.2, -2.2), (2.2, 2.2)), ((2.2, 2.2), (-2.2, 2.2)),
                       ((-2.2, 2.2), (-2.2, -0.6)), ((-2.2, -0.6), (0.6, -0.6)), ((0.6, -0.6), (0.6, 0.8))):
            pa = V3(a[0], grueso / 2 + 0.15, zr + a[1]); pb = V3(b[0], grueso / 2 + 0.15, zr + b[1])
            add(lambda P, a=pa, b=pb: sd_cono(P, a, b, 0.5, 0.5), 'runa', 'runa')
        if fase == 0:
            for k in range(8):
                a = k * math.pi / 4
                c = V3(math.cos(a) * 7.5, math.sin(a) * 4.5, 0.6)
                add(_caja_rot(c, [1.6, 1.0, 0.7 * ESTIRA], a, 0.5, 0.3), 'tierra', 'escombro')
    else:
        for s in (-1, 1):
            add(_caja_rot(V3(s * 4.2, 0.8 * s, 3.4), [largo / 4, grueso / 2, 3.2 * ESTIRA], 0.25 * s, 0.55 * s, 0.6), 'muro')
        rnd = random.Random(7)
        for k in range(10):
            c = V3(rnd.uniform(-9, 9), rnd.uniform(-5, 6), 0.7)
            r = rnd.uniform(0.8, 1.7)
            add(_caja_rot(c, [r, r * 0.8, r * 0.6 * ESTIRA], rnd.uniform(0, 3), 0.3, 0.3), 'muro2', 'escombro')
    return L


# ------------------------------------------------------------------ LO COMPUESTO CON EL SEÑOR
def encerrona(radio_px=100.0, rotos=()):
    L = []
    R = radio_px / PX
    largo = 2 * R * math.sin(math.pi / 8)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        L += trozo(R * math.cos(a), R * math.sin(a), a + math.pi / 2, 2 if k in rotos else 0, 10 + k, largo)
    return L


def pasillos():
    L = []
    largo = 160 / PX
    n = 4
    for y in (-15.0, 15.0):
        for k in range(n):
            x = -largo / 2 + largo / n * (k + 0.5)
            L += trozo(x, y, 0.0 if y > 0 else math.pi, 0, 30 + k + int(y), largo / n)
    return L


def pisoton():
    """Pinchos de piedra en el nucleo (40 px) y el anillo BAJO de losas a 70 px, 12 puestos con 3 HUECOS para salir."""
    L = []
    def add(fn, m, g='losa'):
        L.append((fn, m, g, 0.0, MUNDO, 'mundo'))
    rnd = random.Random(3)
    R = 66 / PX
    N = 30
    huecos = {0, 1, 2, 10, 11, 12, 20, 21, 22}   # 3 huecos de 3 puestos: por ahi se sale
    for k in range(N):
        if k in huecos:
            continue
        a = (k - 1) * 2 * math.pi / N
        c = V3(R * math.cos(a), R * math.sin(a), 1.7)
        add(_caja_rot(c, [R * math.pi / N - 0.15, 0.9, 2.2 * ESTIRA], a + math.pi / 2, -0.35 + rnd.uniform(-0.12, 0.12), 0.35),
            'muro' if rnd.random() < 0.55 else 'muro2')
        c2 = V3((R + 1.8) * math.cos(a), (R + 1.8) * math.sin(a), 0.45)
        add(_caja_rot(c2, [R * math.pi / N, 1.3, 0.45 * ESTIRA], a + math.pi / 2, 0.0, 0.3), 'tierra', 'escombro')
    for k in range(9):
        a = rnd.uniform(0, 2 * math.pi); r = rnd.uniform(9.0, 40 / PX)
        base = V3(r * math.cos(a), r * math.sin(a), 0.0)
        punta = base + np.array([math.cos(a) * 0.8, math.sin(a) * 0.8, rnd.uniform(4.0, 6.0) * ESTIRA])
        add(lambda P, b=base, p=punta: sd_cono(P, b, p, 1.3, 0.1), 'muro', 'pincho')
    return L


SENOR = lambda p: V.laberinto(p, True)
FILAS = [
    ("TROZO DE MURO (Encerrona y Pasillos): entero / agrietado / roto", [
        (lambda p: trozo(0, 0, 0, 0, 1), 0), (lambda p: trozo(0, 0, 0, 1, 1), 0), (lambda p: trozo(0, 0, 0, 2, 1), 0),
        (lambda p: trozo(0, 0, 0, 0, 1), 1), (lambda p: trozo(0, 0, 0, 0, 1), 2)]),
    ("MURO QUE PARA: brota / entero / se rompe", [
        (lambda p: muro_que_para(0), 0), (lambda p: muro_que_para(1), 0), (lambda p: muro_que_para(2), 0)]),
    ("LA ENCERRONA: 8 trozos a 100 px (el jefe: \"el minotauro es muy grande\")", [
        (lambda p: SENOR(p) + encerrona(100.0), 0), (lambda p: SENOR(p) + encerrona(100.0), 1), (lambda p: SENOR(p) + encerrona(100.0), 3)]),
    ("LOS PASILLOS: 2 muros de 160 px", [
        (lambda p: SENOR(p) + pasillos(), 0), (lambda p: SENOR(p) + pasillos(), 1), (lambda p: SENOR(p) + pasillos(), 2)]),
    ("PISOTON DE PIEDRA: pinchos (40 px) y losas bajas (70 px) con 3 huecos", [
        (lambda p: SENOR(p) + pisoton(), 0), (lambda p: SENOR(p) + pisoton(), 1)]),
]


# (14/12, el jefe: "una lamina con el circulo de la encerrona con uno de los muros rotos, para otro ejemplo de algo que
# puede intentar la gente y no deberia funcionar"). Con:  python tools/sprites_sdf/minotauro_muros_lamina.py rota
FILAS_ROTA = [
    ("LA ENCERRONA CON UN TROZO ROTO (el de delante a la derecha)", [
        (lambda p: SENOR(p) + encerrona(100.0, (1,)), 0), (lambda p: SENOR(p) + encerrona(100.0, (1,)), 1),
        (lambda p: SENOR(p) + encerrona(100.0, (1,)), 3)]),
]
if len(sys.argv) > 1 and sys.argv[1] == 'rota':
    FILAS = FILAS_ROTA


def _una(args):
    f, k = args
    fn, d = FILAS[f][1][k]
    B.escena = fn
    return f, k, B.render(d, B.anim_idle(0.0))


def main():
    with Pool(6) as pool:
        hechos = pool.map(_una, [(f, k) for f in range(len(FILAS)) for k in range(len(FILAS[f][1]))])
    caja = None
    for _f, _k, im in hechos:
        bb = im.getbbox()
        if bb:
            caja = bb if caja is None else (min(caja[0], bb[0]), min(caja[1], bb[1]), max(caja[2], bb[2]), max(caja[3], bb[3]))
    ESC = 2
    cw, ch = (caja[2] - caja[0]) * ESC, (caja[3] - caja[1]) * ESC
    cols = max(len(f[1]) for f in FILAS)
    lam = Image.new('RGB', (40 + cw * cols, 50 + (ch + 40) * len(FILAS)), (40, 38, 44))
    dr = ImageDraw.Draw(lam)
    try:
        fu = ImageFont.truetype('arial.ttf', 22)
    except OSError:
        fu = None
    dr.text((20, 12), "SEÑOR DEL LABERINTO: LOS MUROS (quieto; 1 px = 1 px del mapa, x2)", fill=(240, 200, 110), font=fu)
    for f, k, im in hechos:
        y = 50 + f * (ch + 40)
        if k == 0:
            dr.text((20, y), FILAS[f][0], fill=(230, 230, 235), font=fu)
        g = im.crop(caja).resize((cw, ch), Image.NEAREST)
        lam.paste(g, (20 + k * cw, y + 32), g)
    sal = os.path.join('material', 'enemigos', 'minotauro_encerrona_rota.png' if FILAS is FILAS_ROTA else 'minotauro_muros_lamina.png')
    os.makedirs(os.path.dirname(sal), exist_ok=True)
    lam.save(sal)
    print(sal)


if __name__ == '__main__':
    main()

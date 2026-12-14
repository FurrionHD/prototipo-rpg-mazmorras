# ============================================================
#  minotauro_rey_efectos.py -- LAS HABILIDADES DEL REY INMORTAL, lamina (14/12/2026, memoria minotauro-mutante). Todo a la escala del
#  juego (1 celda = 1,15 px del mapa) y con muñecos de verdad (las capas de assets/sprites/player).
#    ANILLOS            centro 0-60 (al soltar) y anillo 60-130 (su turno siguiente): brotan cuernos de hueso entre fuego de alma
#    ESPECTROS DE TORO  6 toros fantasma cada 60 grados, 150 px, que se deshacen al final
#    LANZAMIENTO CORTO  el circulo (35 px) persigue al mas lejano y le cae encima una calavera de toro gigante
#    EL BASTON          una calaverita en llamas que vuela al objetivo
#  SU CIRCULO: greca de laberinto (de donde viene), calaveras de toro y cuernos. Verde de alma: no es el de ninguna magia nuestra.
#  Uso: python tools/sprites_sdf/minotauro_rey_efectos.py -> material/enemigos/minotauro_rey_habilidades.png
# ============================================================
import os, sys, math, json, random
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
import minotauro_rey_sdf as R
from minotauro_almas_lamina import CAL
R.ALMA = 1.0
sc, B, V, Z, E = R.sc, R.B, R.V, R.Z, R.E

U = 1.15
AL = [(10, 52, 46), (24, 112, 92), (52, 190, 150), (120, 255, 205), (225, 255, 245)]     # el alma, de oscuro a blanco
HU = [(34, 24, 26), (112, 102, 82), (176, 164, 136), (226, 218, 194)]                     # el hueso (0 = contorno)
W, H = 276, 340
YY, XX = np.mgrid[0:H, 0:W].astype(float)


# ---------------------------------------------------------------- PINTAR
def suelo(sem=1, w=W, h=H):
    r = np.random.RandomState(sem); n = r.rand(h // 4 + 2, w // 4 + 2); n = np.kron(n, np.ones((4, 4)))[:h, :w] * 0.6 + r.rand(h, w) * 0.4
    a = np.zeros((h, w, 3)); a[:] = (30, 29, 37); a += (np.round(n * 4) / 4 - 0.5)[..., None] * 9
    return a


def pon(a, m, col, alfa=1.0):
    al = np.round(np.clip(np.broadcast_to(alfa, m.shape), 0, 1) * 8) / 8 * m
    a += (np.array(col, float) - a) * al[..., None]


def suma_img(a, im, x, y, alfa=1.0):
    """pega 'im' (RGBA) con su esquina en x, y."""
    b = np.asarray(im).astype(float); x, y = int(round(x)), int(round(y))
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + b.shape[1], a.shape[1]), min(y + b.shape[0], a.shape[0])
    if x1 <= x0 or y1 <= y0: return
    b = b[y0 - y:y1 - y, x0 - x:x1 - x]; al = np.round(b[..., 3:4] / 255 * alfa * 8) / 8
    a[y0:y1, x0:x1] += (b[..., :3] - a[y0:y1, x0:x1]) * al


def llama(a, x, y, alto, ancho, sem=0.0, alfa=0.95):
    """Una lengua de fuego de alma: silueta llena en 4 tonos, sin rayas, que se tuerce al subir."""
    t = (y - YY) / max(alto, 1.0)
    d = (t > -0.12) & (t < 1)
    tc = np.clip(t, 0, 1)
    eje = x + ancho * 0.55 * np.sin(tc * 4.2 + sem) * tc
    base = np.sqrt(np.clip(1 - ((t - 0.2) / 0.32) ** 2, 0, 1)) * (t < 0.2) + (t >= 0.2) * np.clip(1 - (tc - 0.2) / 0.8, 0, 1) ** 0.85
    for k, (f, c, al) in enumerate(((1.0, AL[1], 0.75), (0.74, AL[2], 0.95), (0.48, AL[3], 1.0), (0.22, AL[4], 1.0))):
        sube = (t < 1.0 - 0.16 * k)
        pon(a, d & sube & (np.abs(XX - eje) <= ancho * base * f), c, al * alfa)


def cuerno(a, x, y, alto, curva, gr=5.0):
    """Un cuerno de hueso que sale del suelo, relleno y con su contorno."""
    t = (y - YY) / alto; d = (t >= 0) & (t <= 1); eje = x + curva * np.clip(t, 0, 1) ** 2
    an = gr * np.clip(1 - t, 0, 1) ** 0.8
    pon(a, (t >= -0.06) & (t <= 1.08) & (np.abs(XX - eje) <= an + 1.2), HU[0])
    pon(a, d & (np.abs(XX - eje) <= an), HU[2]); pon(a, d & (XX - eje > an * 0.25) & (XX - eje <= an), HU[1]); pon(a, d & (XX - eje < -an * 0.35) & (XX - eje >= -an), HU[3])
    pon(a, (np.abs(XX - x) <= gr + 3) & (np.abs(YY - y) <= 1.5), (54, 50, 54))


def motas(a, pts, sem, n, r):
    g = random.Random(sem)
    for _ in range(n):
        x, y = pts(g); s = g.choice((1, 1, 2)); pon(a, (np.abs(XX - x) < s) & (np.abs(YY - y) < s), AL[g.choice((2, 3, 3, 4))], 1.0)


GRECA = ['##########', '#........#', '#.######.#', '#.#....#.#', '#.#.##.#.#', '#.#..#.#.#', '..####.#..', '##########']


def circulo(a, cx, cy, r, giro=0.0, fuerza=1.0, r_in=0.0, calaveras=6, relleno=0.22, giro_greca=0.0):
    """SU CIRCULO MAGICO: banda de greca (el laberinto), calaveras de toro y, dentro, un cerco de cuernos."""
    d = np.hypot(XX - cx, YY - cy); ang = np.arctan2(YY - cy, XX - cx) + giro
    dentro = (d <= r) & (d >= r_in)
    pon(a, dentro, AL[1], relleno * fuerza * (0.45 + 0.75 * ((d - r_in) / max(r - r_in, 1)) ** 2))
    pon(a, (d <= r + 5) & (d > r), AL[1], 0.35 * fuerza * (1 - (d - r) / 5))
    al = min(8.0, (r - r_in) * 0.28)
    n = max(8, int(round(2 * math.pi * (r - al / 2) / 11.0)))
    u = (((ang + giro_greca) / (2 * math.pi) * n) % 1.0 * 10).astype(int) % 10; v = ((r - d) / al * 8).astype(int)
    g = np.array([[c == '#' for c in f] for f in GRECA]); m = (d <= r) & (d > r - al)
    pon(a, m & g[np.clip(v, 0, 7), u], AL[3], 0.95 * fuerza)
    if r_in > 0:
        pon(a, (d >= r_in) & (d < r_in + 2), AL[3], 0.9 * fuerza)
    ri = r - al - 3
    if calaveras and r - r_in > 22:
        rc = (ri + r_in) / 2 if r_in > 0 else ri - 8
        if r_in == 0:
            pon(a, (d <= rc - 8) & (d > rc - 10), AL[2], 0.9 * fuerza)
            for k in range(6):        # cuernos en corro, mirando hacia fuera
                f = k * math.pi / 3 + giro; x, y = cx + (rc - 18) * math.cos(f), cy + (rc - 18) * math.sin(f); q = max(5.0, r * 0.14)
                pon(a, (np.hypot(XX - x, YY - y) <= q) & (np.hypot(XX - x - q * 0.55 * math.cos(f), YY - y - q * 0.55 * math.sin(f)) > q * 0.86), AL[3], 0.85 * fuerza)
        for k in range(calaveras):
            f = k * 2 * math.pi / calaveras - math.pi / 2 + giro; x0, y0 = int(cx + rc * math.cos(f)) - 5, int(cy + rc * math.sin(f)) - 4
            for yy, fila in enumerate(CAL):
                for xx, ch in enumerate(fila):
                    if ch != '.' and 0 <= y0 + yy < a.shape[0] and 0 <= x0 + xx < a.shape[1]:
                        a[y0 + yy, x0 + xx] += (np.array(AL[4] if ch in 'ch' else AL[0], float) - a[y0 + yy, x0 + xx]) * min(1.0, 0.9 * fuerza)


# ---------------------------------------------------------------- LOS MUÑECOS Y LOS CUERPOS
CAPAS = [('cuerpo', (225, 178, 140)), ('armadura_%s_pantalones', None), ('armadura_%s_botas', None), ('armadura_%s_pecho', None), ('armadura_%s_manos_izq', None),
         ('armadura_%s_manos_der', None), ('armadura_%s_casco', None), ('arma_espada_corta_mano_der', (205, 210, 222))]
TELAS = {'placas': (170, 176, 196), 'cuero': (150, 104, 66), 'hierro': (120, 130, 152), 'tela': (112, 84, 140)}


def muneco(clase, d):
    im = Image.new('RGBA', (84, 84), (0, 0, 0, 0))
    for nm, col in CAPAS:
        b = 'assets/sprites/player/%s_1.00' % (nm % clase if '%s' in nm else nm)
        if not os.path.exists(b + '.json'): continue
        j = json.load(open(b + '.json')); an = {x['n']: x for x in j['anims']}
        k = next((q for q in ('idle_%d' % d, 'quieto_%d' % d, 'idle_espada_%d' % d) if q in an), None)
        if k is None: continue
        x, y, w, h, ox, oy = an[k]['f'][0]
        if w == 0: continue
        p = np.asarray(Image.open(b + '.png').convert('RGBA').crop((x, y, x + w, y + h))).astype(float)
        c = col or TELAS[clase]
        if j.get('gris'): p[..., :3] *= np.array(c) / 255.0
        q = Image.fromarray(p.astype(np.uint8), 'RGBA'); im.alpha_composite(q, (ox, oy))
    q = np.asarray(im).astype(float); q[..., :3] = 255 * np.clip(q[..., :3] / 255, 0, 1) ** 0.62      # (la sala de la lamina no tiene farolillos)
    return Image.fromarray(q.astype(np.uint8), 'RGBA')


def rey(anim, i, d):
    import sdf_gpu
    n, _f, loop, _d, fn = R.ANIMS[anim]
    return sdf_gpu.render_lote([(R.MODELO, R.escena(fn(i / n if loop else i / (n - 1))), d)])[0]


def pon_rey(a, im, x, y):
    ox, oy = R.MODELO.OX, R.MODELO.OY
    pon(a, ((XX - x) / 22) ** 2 + ((YY - y) / 9) ** 2 <= 1, (10, 9, 14), 0.5)
    suma_img(a, im, x - ox, y - oy)


def pon_muneco(a, im, x, y, alfa=1.0):
    bb = im.getbbox(); pon(a, ((XX - x) / 8) ** 2 + ((YY - y) / 3.5) ** 2 <= 1, (10, 9, 14), 0.5 * alfa)
    suma_img(a, im, x - (bb[0] + bb[2]) / 2, y - bb[3] + 1, alfa)


# EL FANTASMA: materiales de alma para lo que se modela
B.MAT.update({'esp0': [tuple(c / 255 for c in AL[0]), tuple(c / 255 for c in AL[1]), tuple(c / 255 for c in AL[2])],
              'esp1': [tuple(c / 255 for c in AL[1]), tuple(c / 255 for c in AL[2]), tuple(c / 255 for c in AL[3])],
              'esp2': [tuple(c / 255 for c in AL[2]), tuple(c / 255 for c in AL[3]), tuple(c / 255 for c in AL[4])],
              'espo': [(0.95, 1.0, 0.98)] * 3})
BORDE_A = (0.03, 0.16, 0.14)


def toro(ang, paso):
    """Un toro de alma a la carga hacia 'ang' (en pantalla, 0 = derecha): testuz baja, cuernos delante y el lomo deshecho en jirones."""
    import sdf_gpu
    mo = sc.Modelo(1.75, (110, 110), (55, 66), B.MAT, BORDE_A, suaves=('cuerpo',), brillan=('espo',))
    # el bicho mira a +Y; el suelo de la pantalla NO se aplasta en las areas del juego: se busca el giro que se ve en 'ang'
    vx, vy = math.cos(ang), math.sin(ang) / sc.C
    X = (B.rz(math.atan2(vy, vx) - math.pi / 2), np.zeros(3)); L = []
    X = (X[0] if True else None, X[1])
    P3 = lambda x, y, z: np.array([x, y, z], float)
    def add(fn, m, k=0.0, g='cuerpo'): L.append((fn, m, g, k, X, 'raiz'))
    el = lambda c, r, m, k=2.0: add(lambda P, c=P3(*c), r=np.array(r, float): sc.sd_elipsoide(P, c, r), m, k)
    co = lambda p, q, r1, r2, m, k=0.0, g='duro': add(lambda P, p=P3(*p), q=P3(*q): sc.sd_cono(P, p, q, r1, r2), m, k, g)
    el((0, 5, 10.5), (5.2, 6.5, 6.2), 'esp1', 0); el((0, -2, 9.5), (4.4, 7.0, 4.8), 'esp1'); el((0, 8, 14), (3.4, 4.5, 3.4), 'esp1')
    el((0, 13, 9.5), (2.9, 4.2, 3.2), 'esp2', 1.5); el((0, 16.5, 7.4), (2.0, 2.2, 1.8), 'esp2', 1.0)
    for s in (-1, 1):
        co((2.2 * s, 13, 12), (6.4 * s, 13.6, 12.6), 1.3, 1.1, 'esp2', g='cuerno'); co((6.4 * s, 13.6, 12.6), (8.0 * s, 17.5, 14.8), 1.1, 0.7, 'esp2', g='cuerno')
        co((8.0 * s, 17.5, 14.8), (7.0 * s, 21.5, 16.6), 0.7, 0.15, 'espo', g='cuerno')
        add(lambda P, c=P3(1.9 * s, 15.0, 11.2): sc.sd_esfera(P, c, 0.95), 'espo', 0, 'ojo')
        f = math.sin(paso + (0 if s > 0 else 0.9))
        co((2.6 * s, 7, 6), (2.8 * s, 9.5 + 4 * f, 0.8), 1.5, 0.8, 'esp1', g='pata%d' % s)
        co((2.4 * s, -5, 6), (2.8 * s, -8 + 3 * f, 1.2), 1.5, 0.5, 'esp0', g='patat%d' % s)
    for k in range(7):        # los jirones en que se deshace por detras
        x = (k - 3) * 1.5; co((x, -5, 9.5 + 2.2 * math.cos(x)), (x * 1.7 + math.sin(paso + k), -15 - 4 * ((k * 5) % 3), 9 + 3.5 * math.cos(x * 1.1 + paso)), 1.9, 0.15, 'esp0' if k % 2 else 'esp1', g='jiron%d' % (k % 3))
    return sdf_gpu.render_lote([(mo, L, 0)])[0]


def calavera(escala, d=0):
    """La calavera de toro gigante (la del propio Rey, en alma)."""
    import sdf_gpu
    p = B.anim_idle(0.0); p['hacha'] = 'ninguna'; p['cabeza'] = -0.25
    L = [x for x in V.ancestral(p, True) if x[5] == 'cabeza']
    cam = {'hueso': 'esp2', 'hueso2': 'esp1', 'tela': 'esp0', 'oro_viejo': 'esp2', 'alma': 'espo'}
    L = [(x[0], cam[x[1]]) + tuple(x[2:]) for x in L]
    mo = sc.Modelo(escala, (160, 160), (80, 150), B.MAT, BORDE_A, brillan=('espo',))
    im = sdf_gpu.render_lote([(mo, L, d)])[0]; return im.crop(im.getbbox())


CALAV = {}
def calaverita():
    return CALAV.setdefault('p', calavera(1.15))


# ---------------------------------------------------------------- LOS PANELES
CX, CY = W // 2, 198


def grupo(a, pts, alfa=1.0):
    for (cl, d), (x, y) in pts:
        pon_muneco(a, muneco(cl, d), x, y, alfa)


def anillos(p):
    a = suelo(3); r1, r2 = 60 / U, 130 / U
    g = random.Random(5)
    if p == 0:
        circulo(a, CX, CY, r2, 0.1, 0.5, r1, 8, 0.12); circulo(a, CX, CY, r1, 0.0, 1.0, 0, 6, 0.42)
    elif p == 1:
        circulo(a, CX, CY, r2, 0.1, 0.5, r1, 8, 0.12); pon(a, np.hypot(XX - CX, YY - CY) <= r1, AL[2], 0.5)
    elif p == 2:
        pon(a, np.hypot(XX - CX, YY - CY) <= r1, (16, 22, 24), 0.75); circulo(a, CX, CY, r2, 0.35, 1.0, r1, 8, 0.42)
        motas(a, lambda q: (CX + q.uniform(-45, 45), CY + q.uniform(-45, 45)), 4, 26, 0)
    else:
        pon(a, np.hypot(XX - CX, YY - CY) <= r1, (16, 22, 24), 0.75); d = np.hypot(XX - CX, YY - CY); pon(a, (d <= r2) & (d > r1), AL[2], 0.5)
    cosas = []
    if p == 1:
        for k in range(46):
            f = k * 2.39996; r = (r1 - 4) * math.sqrt((k + 4) / 50); cosas.append((CY + r * math.sin(f), k, CX + r * math.cos(f)))
    if p == 3:
        for j, (rr, n) in enumerate(((r1 + 9, 26), (r1 + 24, 34), (r1 + 39, 42), (r2 - 6, 50))):
            for i in range(n):
                f = (i + g.uniform(-0.3, 0.3) + 0.5 * j) * 2 * math.pi / n; r = rr + g.uniform(-4, 4); cosas.append((CY + r * math.sin(f), i + j * 3, CX + r * math.cos(f)))
    im = rey('rey_canaliza' if p in (0, 2) else 'rey_suelta', 2 if p in (0, 2) else 3, 1)
    us = {0: [(('placas', 0), (CX + 34, CY + 26)), (('cuero', 1), (CX - 66, CY + 60))], 1: [(('placas', 0), (CX + 72, CY + 62)), (('cuero', 1), (CX - 66, CY + 60))],
          2: [(('placas', 0), (CX + 34, CY + 30)), (('cuero', 1), (CX - 30, CY + 38))], 3: [(('placas', 0), (CX + 30, CY + 24)), (('cuero', 1), (CX - 26, CY + 34))]}[p]
    todo = [(y, 'f', (k, x)) for y, k, x in cosas] + [(CY, 'rey', None)] + [(y, 'm', (m, x)) for m, (x, y) in us]
    for y, q, dato in sorted(todo, key=lambda z: z[0]):
        if q == 'rey': pon_rey(a, im, CX, CY)
        elif q == 'm': pon_muneco(a, muneco(*dato[0]), dato[1], y)
        else:
            k, x = dato
            if k % 4 == 0: cuerno(a, x, y, 20 + (k * 7) % 12, 7 * (1 if x > CX else -1), 4.2)
            else: llama(a, x, y, 18 + (k * 5) % 17, 5.0 + k % 3, k * 1.3)
    return a


def espectros(p):
    a = suelo(8); L = 150 / U; an = [math.radians(30 + 60 * k) for k in range(6)]
    d = np.hypot(XX - CX, YY - CY)
    for f in an:         # las 6 calles marcadas
        u = (XX - CX) * math.cos(f) + (YY - CY) * math.sin(f); v = -(XX - CX) * math.sin(f) + (YY - CY) * math.cos(f)
        m = (u > 24) & (u < L) & (np.abs(v) < 13)
        pon(a, m, AL[1], (0.42 if p == 0 else 0.18) * (1 - 0.5 * u / L))
        if p == 0:
            z = (u + np.abs(v) * 0.9) % 22; pon(a, m & (np.abs(v) < 10) & (z < 5), AL[3], 0.8)
    circulo(a, CX, CY, 38, 0.2, 1.0 if p == 0 else 0.6, 0, 6, 0.4)
    cosas = []
    if p:
        u = {1: 46, 2: 86, 3: 122}[p]
        for k, f in enumerate(an):
            x, y = CX + u * math.cos(f), CY + u * math.sin(f)
            for j in range(1, 4): cosas.append((y - 1 - j * 0.1, 'est', (CX + (u - 15 - 12 * j) * math.cos(f), CY + (u - 15 - 12 * j) * math.sin(f), j, k)))
            cosas.append((y, 'toro', (f, p * 1.4 + k, x, y, 0.92 if p < 3 else 0.62)))
            if p == 3:
                for j in range(4): cosas.append((y + 2, 'est', (x + 9 * math.cos(f + j * 1.6), y + 9 * math.sin(f + j * 1.6), 1, k + j)))
    us = [(('placas', 1), (CX + 84 if p < 2 else CX + (100 if p == 2 else 112), CY + 58 if p < 2 else CY + (66 if p == 2 else 70))), (('hierro', 0), (CX + 4, CY + 92))]
    im = rey('rey_canaliza' if p == 0 else 'rey_suelta', 2 if p == 0 else min(2 + p, 5), 1)
    todo = cosas + [(CY, 'rey', None)] + [(y, 'm', (m, x)) for m, (x, y) in us]
    for y, q, t in sorted(todo, key=lambda z: z[0]):
        if q == 'rey': pon_rey(a, im, CX, CY)
        elif q == 'm': pon_muneco(a, muneco(*t[0]), t[1], y)
        elif q == 'toro': suma_img(a, toro(t[0], t[1]), t[2] - 55, t[3] - 62, t[4])
        else: llama(a, t[0], t[1], 17 - 3 * t[2], 5.5 - t[2], t[3] * 1.7 + t[2], 0.8)
    return a


def lanzamiento(p):
    a = suelo(12); rx, ry = 62, 168; px, py = 204, 236; r = 35 / U
    d = np.hypot(XX - px, YY - py)
    if p == 0:
        pon(a, np.hypot(XX - px + 24, YY - py + 12) <= r, AL[1], 0.14); circulo(a, px, py, r, 0.2, 1.0, 0, 0, 0.5)
        for f in range(4):  # el corro de cuernos de dentro
            q = f * math.pi / 2 + 0.6; x, y = px + 13 * math.cos(q), py + 13 * math.sin(q); pon(a, (np.hypot(XX - x, YY - y) <= 6) & (np.hypot(XX - x - 3.4 * math.cos(q), YY - y - 3.4 * math.sin(q)) > 5.2), AL[3], 0.9)
    elif p == 1:
        circulo(a, px, py, r, 0.6, 1.0, 0, 0, 0.5); pon(a, d <= r * 0.7, (8, 14, 16), 0.55)
    else:
        pon(a, d <= r + 4, (13, 18, 20), 0.8); pon(a, d <= r, AL[1], 0.55 if p == 2 else 0.25)
    pon_rey(a, rey('rey_canaliza' if p == 0 else 'rey_suelta', 2 if p == 0 else 2 + p, 1), rx, ry)
    quien = muneco('cuero', 7)
    grupo(a, [(('placas', 6), (118, 190))])
    c = calavera(3.1)
    if p == 0: pon_muneco(a, quien, px, py + 6)
    elif p == 1:
        pon_muneco(a, quien, px, py + 6)
        for k in range(7): llama(a, px - 27 + 9 * k, py - 78 - 3 * abs(k - 3), 46 - 7 * abs(k - 3), 7, k * 1.1, 0.85)
        suma_img(a, c, px - c.width / 2, py - 72 - c.height / 2, 0.95)
    elif p == 2:
        for k in range(15):
            f = k / 15 * 2 * math.pi
            if math.sin(f) < 0: llama(a, px + 31 * math.cos(f), py + 27 * math.sin(f), 30 + (k * 7) % 16, 6.5, k)
        suma_img(a, c, px - c.width / 2, py - c.height + 18, 1.0)
        for k in range(15):
            f = k / 15 * 2 * math.pi
            if math.sin(f) >= 0: llama(a, px + 32 * math.cos(f), py + 27 * math.sin(f), 18 + (k * 7) % 14, 5.5, k)
    else:
        motas(a, lambda q: (px + q.gauss(0, 24), py - 14 + q.gauss(0, 22)), 9, 60, 0)
        for k in range(6): llama(a, px - 24 + 10 * k, py + 6 * math.sin(k * 2), 10 + (k * 5) % 9, 4, k, 0.8)
        pon_muneco(a, quien, px + 40, py + 14)
    return a


def baston(p):
    a = suelo(17); rx, ry = 52, 168; px, py = 248, 176
    pon_rey(a, rey('rey_vara', (2, 4, 4, 5)[p], 1), rx, ry)
    c = calaverita(); x0, y0 = 163, 143
    def bola(x, y, f):
        for k in range(7, 0, -1): llama(a, x - 8 * k, y + 8 - 2.6 * k, 17 - 1.6 * k, 6.5 - 0.7 * k, k + f, 0.5 + 0.06 * (7 - k))
        llama(a, x, y + 12, 32, 12, f, 0.9); suma_img(a, c, x - c.width / 2, y - c.height / 2)
    if p == 1:
        pon(a, np.hypot(XX - x0, YY - y0) <= 15, AL[2], np.clip(1 - np.hypot(XX - x0, YY - y0) / 15, 0, 1)); llama(a, x0 + 3, y0 + 8, 24, 9, 1)
    if p < 3: pon_muneco(a, muneco('hierro', 6), px, py)
    if p == 2: bola(214, 152, 2.0)
    if p == 3:
        pon_muneco(a, muneco('hierro', 6), px + 3, py)
        for k in range(9): f = k / 9 * 2 * math.pi; llama(a, px + 17 * math.cos(f), py - 10 + 13 * math.sin(f), 13 + (k * 5) % 11, 4.5, k, 0.9)
        motas(a, lambda q: (px + q.gauss(0, 17), py - 18 + q.gauss(0, 15)), 2, 34, 0)
    return a


FILAS = [
    ('ANILLOS', 'centro x1,8 y, en su turno siguiente, el anillo de fuera x1,8', anillos, ('CARGA: el centro brilla, el anillo apenas', 'SUELTA: cuernos y fuego en el centro', 'SE LE CARGA EL DE FUERA: hay que meterse dentro', 'REVIENTA EL ANILLO: el centro es lo seguro')),
    ('ESPECTROS DE TORO', '6 toros a la vez, x1,3 y te empujan; entre calle y calle no pega', espectros, ('CARGA: se marcan las 6 calles', 'SALEN LOS TOROS', 'EMBISTEN: al de la calle se lo llevan', 'SE DESHACEN al final (150 px)')),
    ('LANZAMIENTO CORTO', 'al que esté más lejos, x2,0', lanzamiento, ('CARGA: el círculo te persigue un poco (30 px)', 'CAE LA CALAVERA', 'IMPACTO', 'SI TE SALES, NADA')),
    ('EL BASTÓN', 'su básico, x1,0 mágico, sin carga', baston, ('ECHA EL BASTÓN ATRÁS', 'APUNTA', 'UNA CALAVERITA EN LLAMAS', 'IMPACTO')),
]


def main():
    import warnings; warnings.filterwarnings('ignore')
    K = 2; corte = {'LANZAMIENTO CORTO': (8, 292), 'EL BASTÓN': (8, 200)}
    f1, f2, f3, f4 = (ImageFont.truetype('arialbd.ttf', 40), ImageFont.truetype('arialbd.ttf', 30), ImageFont.truetype('arial.ttf', 22), ImageFont.truetype('arialbd.ttf', 19))
    altos = [(lambda c: (c[1] - c[0]) * K + 92)(corte.get(f[0], (0, H))) for f in FILAS]
    lam = Image.new('RGB', (4 * (W * K + 10) + 30, 70 + sum(altos)), (18, 17, 23)); dr = ImageDraw.Draw(lam)
    dr.text((20, 12), 'REY INMORTAL: SUS HABILIDADES', fill=(240, 200, 110), font=f1); y = 66
    solo = sys.argv[1:]
    for (t, s, fn, pies), al in zip(FILAS, altos):
        dr.text((20, y + 6), t, fill=(120, 255, 205), font=f2); dr.text((34 + dr.textlength(t, font=f2), y + 13), s, fill=(205, 205, 214), font=f3)
        c = corte.get(t, (0, H))
        for p in range(4):
            x = 20 + p * (W * K + 10)
            dr.text((x, y + 46), '%d  %s' % (p + 1, pies[p]), fill=(235, 235, 240), font=f4)
            a = np.clip(fn(p), 0, 255).astype(np.uint8)[c[0]:c[1]]
            lam.paste(Image.fromarray(a).resize((W * K, a.shape[0] * K), Image.NEAREST), (x, y + 72))
        y += al
    sal = 'material/enemigos/minotauro_rey_habilidades.png'; lam.save(sal); print(sal, lam.size)


if __name__ == '__main__':
    main()

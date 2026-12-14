# ============================================================
#  minotauro_mutantes_versiones.py -- LOS MUTANTES DEL MINOTAURO, propuestas en QUIETO (14/12/2026, memoria minotauro-mutante).
#  Una linea: Minotauro -> MAESTRO DEL LABERINTO (sigue con el hacha y empieza a usar magia de piedra: muros que encierran y
#  que paran) -> ANCESTRAL (domino la magia y la inmortalidad pero perdio la carne: solo huesos, sin hacha, circulos magicos).
#    LABERINTO A  «PIEDRA VIVA»   la piel se le hace piedra por placas (hombros, antebrazos, espinillas), runas del laberinto
#                                 grabadas en el pecho que brillan, cuernos de piedra mas largos y el hacha de piedra.
#    LABERINTO B  «MURALLA»       lo de la A y ademas la espalda hecha muro (almenas sobre los hombros) y el brazo izquierdo
#                                 metido en un bloque de muro: el escudo con el que para (el Muro que para).
#    ANCESTRAL A  «EL SUDARIO»    esqueleto de toro con un manto hecho jirones, los ojos y el pecho con la llama del alma.
#    ANCESTRAL B  «EL CORONADO»   sin manto: una corona de cuernos, oro viejo, y el ALMA en la caja del pecho bien a la vista
#                                 (lo que habria que romper para que no se levante: Inmortal).
#  Arriesgando el cuerpo (memoria mutante-cambia-el-cuerpo-entero). Colores: piedra y ambar en el laberinto; hueso y verde
#  de alma en el ancestral (nada del violeta del Vacio: los enemigos no reusan los colores de las magias).
#  Uso: python tools/sprites_sdf/minotauro_mutantes_versiones.py  -> material/enemigos/minotauro_mutantes_versiones.png
# ============================================================
import sys, os, math
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_sdf as B
from minotauro_sdf import Z, sd_esfera, sd_elipsoide, sd_cono, sd_caja, ESTIRA, HOMBRO, CODO, MUNECA, CADERA, RODILLA

B.MAT.update({
    'piel_lab': [(0.36, 0.25, 0.19), (0.47, 0.34, 0.26), (0.58, 0.44, 0.34)],
    'piedra':   [(0.33, 0.32, 0.33), (0.47, 0.46, 0.46), (0.62, 0.61, 0.58)],
    'piedra2':  [(0.25, 0.24, 0.26), (0.36, 0.35, 0.37), (0.50, 0.49, 0.49)],
    'runa':     [(1.00, 0.70, 0.22), (1.00, 0.80, 0.35), (1.00, 0.92, 0.62)],
    'hueso':    [(0.58, 0.54, 0.46), (0.76, 0.72, 0.62), (0.90, 0.87, 0.77)],
    'hueso2':   [(0.44, 0.40, 0.33), (0.58, 0.54, 0.45), (0.70, 0.66, 0.56)],
    'alma':     [(0.36, 1.00, 0.74), (0.50, 1.00, 0.82), (0.80, 1.00, 0.94)],
    'tela':     [(0.10, 0.12, 0.12), (0.16, 0.19, 0.19), (0.24, 0.28, 0.27)],
    'pezuna':   [(0.16, 0.14, 0.13), (0.26, 0.23, 0.21), (0.38, 0.35, 0.31)],
    'oro_viejo': [(0.52, 0.40, 0.14), (0.70, 0.56, 0.22), (0.86, 0.72, 0.36)],
})
B.NOMBRES = list(B.MAT.keys())
ORIGINAL = B.escena
LUCEN = ('ojo', 'runa', 'alma')


def _caja(c, medio, gira=0.0, red=0.25):
    ca, sa = math.cos(gira), math.sin(gira)
    ejes = [np.array([ca, sa, 0.0]), np.array([-sa, ca, 0.0]), np.array([0.0, 0.0, 1.0])]
    return lambda P: sd_caja(P, c, ejes, np.array(medio, dtype=float), red)


# ------------------------------------------------------------------ EL LABERINTO
def laberinto(pose, muralla):
    X = B.huesos(pose)
    L = []
    for fn, m, g, k, Xh, nh in ORIGINAL(pose):
        m = {'piel': 'piel_lab', 'cuero': 'piedra2', 'hierro': 'piedra', 'filo': 'runa', 'cuerno': 'piedra',
             'madera': 'piedra2', 'ojo': 'runa'}.get(m, m)
        L.append((fn, m, g, k, Xh, nh))

    def add(fn, mat, grupo='placa', hueso='torso'):
        L.append((fn, mat, grupo, 0.0, X[hueso], hueso))

    for s, nom in ((B.HACHA_LADO, 'd'), (-B.HACHA_LADO, 'i')):
        h = HOMBRO(s)
        # HOMBRERAS de losa, dos capas
        add(_caja(h + Z(1.2 * s, 0.0, 1.0) - Z(0, 0, 0), [3.4, 3.6, 1.2], 0.25 * s), 'piedra')
        add(_caja(h + Z(2.4 * s, 0.0, -1.3) - Z(0, 0, 0), [2.6, 3.2, 1.0], 0.35 * s), 'piedra2')
        # ESPINILLAS
        rod = RODILLA(s)
        add(_caja(rod + Z(0, 1.8, -2.4), [1.9, 0.9, 2.4], 0.0), 'piedra', hueso='pierna_' + nom)
    # RUNAS DEL LABERINTO en el pecho: un meandro de trazos ambar
    for (x0, z0, x1, z1) in ((-3.5, 30.5, 3.5, 30.5), (3.5, 30.5, 3.5, 27.5), (3.5, 27.5, -1.5, 27.5),
                             (-1.5, 27.5, -1.5, 25.0), (-1.5, 25.0, 2.0, 25.0), (-3.5, 30.5, -3.5, 26.0)):
        a, b = Z(x0, 6.2, z0), Z(x1, 6.2, z1)
        add(lambda P, a=a, b=b: sd_cono(P, a, b, 0.45, 0.45), 'runa', 'runa')
    # CUERNOS MAS LARGOS: una punta de piedra que sigue la curva
    for s in (-1, 1):
        add(lambda P, s=s: sd_cono(P, Z(7.6 * s, 2.0, 44.6), Z(8.6 * s, 3.4, 47.4), 0.9, 0.2), 'piedra', 'cuerno', 'cabeza')
    if muralla:
        # LA ESPALDA HECHA MURO: un lienzo de piedra sobre los hombros con sus almenas
        add(_caja(Z(0, -4.2, 33.5), [9.0, 1.6, 2.2], 0.0, 0.1), 'piedra2')
        for x in (-7.5, -2.5, 2.5, 7.5):
            add(_caja(Z(x, -4.2, 36.6), [1.6, 1.6, 1.3], 0.0, 0.1), 'piedra')
        for x in (-5.0, 0.0, 5.0):
            add(lambda P, a=Z(x, -4.0, 34.5), b=Z(x + 1.5, -4.0, 32.6): sd_cono(P, a, b, 0.3, 0.3), 'runa', 'runa')
        # EL BRAZO IZQUIERDO en un bloque de muro: el escudo con el que para
        mun = MUNECA(-B.HACHA_LADO); codo = CODO(-B.HACHA_LADO)
        c = codo + (mun - codo) * 0.55 + Z(0.8 * -B.HACHA_LADO, 1.0, 0) - Z(0, 0, 0)
        add(_caja(c, [3.4, 3.0, 4.6], 0.0, 0.2), 'piedra', 'muro', 'antebrazo_i')
        for dz in (-2.0, 1.0):
            add(lambda P, a=c + Z(-3.0, 3.2, 0) - Z(0, 0, 0) + np.array([0, 0, dz]), b=c + Z(3.0, 3.2, 0) - Z(0, 0, 0) + np.array([0, 0, dz]):
                sd_cono(P, a, b, 0.35, 0.35), 'runa', 'runa', 'antebrazo_i')
    return L


# ------------------------------------------------------------------ EL ANCESTRAL
def ancestral(pose, coronado):
    pose = dict(pose)
    X = B.huesos(pose)
    L = []

    def add(fn, mat, grupo='hueso', hueso='torso'):
        L.append((fn, mat, grupo, 0.0, X[hueso], hueso))

    def hueso_largo(a, b, r, hueso, mat='hueso'):
        add(lambda P: sd_cono(P, a, b, r, r * 0.85), mat, 'hueso', hueso)
        add(lambda P: sd_esfera(P, a, r * 1.45), mat, 'hueso', hueso)
        add(lambda P: sd_esfera(P, b, r * 1.3), mat, 'hueso', hueso)

    # PELVIS Y COLUMNA
    add(lambda P: sd_elipsoide(P, Z(0, -0.6, 20.4), np.array([3.8, 2.2, 1.5 * ESTIRA])), 'hueso2', 'hueso', 'raiz')
    for k in range(9):
        z = 21.5 + k * 1.45
        add(lambda P, c=Z(0, -2.2 + 0.25 * math.sin(k * 0.6), z): sd_elipsoide(P, c, np.array([0.95, 0.95, 0.6 * ESTIRA])), 'hueso2', 'columna')
    # LA CAJA DEL PECHO: costillas en arco de la espalda al esternon
    for i, z in enumerate((24.6, 26.6, 28.6, 30.4)):
        rx = 4.6 + 0.9 * i if i < 3 else 6.0
        for s in (-1, 1):
            pts = []
            for k in range(11):
                a = math.pi * (0.06 + 0.9 * k / 10.0)
                pts.append(Z(s * rx * math.sin(a), -2.0 + 2.6 * (1 - math.cos(a)) * 1.05 - 0.4, z - 0.9 * math.sin(a)))
            for a, b in zip(pts, pts[1:]):
                add(lambda P, a=a, b=b: sd_cono(P, a, b, 0.48, 0.48), 'hueso', 'costilla')
    add(lambda P: sd_cono(P, Z(0, 3.6, 31.0), Z(0, 3.4, 24.6), 0.8, 0.6), 'hueso', 'costilla')
    # EL ALMA en el pecho (lo que le levanta)
    add(lambda P: sd_esfera(P, Z(0, 0.8, 27.6), 2.3 if coronado else 1.6), 'alma', 'alma')
    # CLAVICULAS Y OMOPLATOS
    for s in (-1, 1):
        add(lambda P, s=s: sd_cono(P, Z(0, 2.6, 32.2), HOMBRO(s) + Z(0, 0.8, 0) - Z(0, 0, 0), 0.6, 0.55), 'hueso', 'costilla')
        add(lambda P, s=s: sd_elipsoide(P, Z(4.0 * s, -3.0, 30.2), np.array([2.4, 0.5, 2.8 * ESTIRA])), 'hueso2', 'columna')
        if coronado:
            add(lambda P, s=s: sd_cono(P, HOMBRO(s) + Z(0.4 * s, -1.2, 1.0) - Z(0, 0, 0),
                                       HOMBRO(s) + Z(2.6 * s, -2.6, 6.0) - Z(0, 0, 0), 0.8, 0.1), 'hueso', 'puas')
    # BRAZOS Y MANOS (garras de hueso)
    for s, nom in ((B.HACHA_LADO, 'd'), (-B.HACHA_LADO, 'i')):
        h, c, m = HOMBRO(s), CODO(s), MUNECA(s)
        hueso_largo(h, c, 0.85, 'brazo_' + nom)
        hueso_largo(c, m, 0.7, 'antebrazo_' + nom)
        hueso_largo(c + Z(0.5 * s, 0.4, 0) - Z(0, 0, 0), m + Z(0.5 * s, 0.4, 0) - Z(0, 0, 0), 0.45, 'antebrazo_' + nom, 'hueso2')
        for f in (-1, 0, 1):
            a = m + Z(0.2 * s, 0.3, -0.6) - Z(0, 0, 0)
            b = a + Z(0.9 * f, 0.8, -2.6) - Z(0, 0, 0)
            add(lambda P, a=a, b=b: sd_cono(P, a, b, 0.42, 0.18), 'hueso', 'mano', 'antebrazo_' + nom)
        # PIERNAS: femur, tibia y la pezuña de hueso
        cad, rod = CADERA(s), RODILLA(s)
        cor = Z(4.3 * s, -1.2, 5.6); pie = Z(4.4 * s, 0.6, 1.3)
        hueso_largo(cad, rod, 0.95, 'muslo_' + nom)
        hueso_largo(rod, cor, 0.75, 'pierna_' + nom)
        hueso_largo(cor, pie, 0.6, 'pierna_' + nom)
        # LA PEZUÑA (14/12, el jefe: "cambia los pies por pezuñas"): casco ancho de cuerno oscuro, partido en dos dedos
        add(lambda P, a=pie, b=Z(4.4 * s, 0.9, 0.9): sd_cono(P, a, b, 0.75, 1.35), 'pezuna', 'pezuna', 'pierna_' + nom)
        for dedo in (-1, 1):
            add(lambda P, c=Z(4.4 * s + 0.75 * dedo, 1.5, 0.75): sd_elipsoide(P, c, np.array([0.8, 1.45, 0.8 * ESTIRA])),
                'pezuna', 'pezuna', 'pierna_' + nom)
    # LA CALAVERA DE TORO: craneo, cara larga, mandibula, cuencas con el alma y los cuernos
    hc = 'cabeza'
    add(lambda P: sd_elipsoide(P, Z(0, 0.6, 39.2), np.array([3.4, 3.2, 3.0 * ESTIRA])), 'hueso', 'craneo', hc)
    add(lambda P: sd_cono(P, Z(0, 2.0, 38.8), Z(0, 7.4, 35.8), 2.8, 1.6), 'hueso', 'craneo', hc)
    add(lambda P: sd_cono(P, Z(0, 2.6, 36.0), Z(0, 6.6, 34.2), 1.3, 0.8), 'hueso2', 'mandibula', hc)
    for s in (-1, 1):
        add(lambda P, s=s: sd_esfera(P, Z(2.1 * s, 4.4, 38.9), 1.15), 'alma', 'alma', hc)
        add(lambda P, s=s: sd_elipsoide(P, Z(0.8 * s, 8.0, 36.0), np.array([0.5, 0.4, 0.6 * ESTIRA])), 'tela', 'craneo', hc)
        p = Z(3.0 * s, 0.4, 41.0); th = 0.25; r = 1.9
        for k in range(10 if coronado else 9):
            d = np.array([math.cos(th) * s, 0.10 + 0.05 * k, math.sin(th) * ESTIRA]); d /= np.linalg.norm(d)
            q = p + d * 1.9; r2 = max(0.35, r - 0.17)
            add(lambda P, a=p, b=q, ra=r, rb=r2: sd_cono(P, a, b, ra, rb), 'hueso2', 'cuerno', hc)
            if coronado and k in (2, 5):
                add(lambda P, a=p, rr=r * 1.15: sd_esfera(P, a, rr), 'oro_viejo', 'oro', hc)
            p = q; r = r2; th += 0.27
    if coronado:
        # LA CORONA DE CUERNOS: cinco puntas pequeñas sobre el craneo, y el aro de oro del morro
        for k in range(5):
            a = -0.9 + 0.45 * k
            base = Z(2.6 * math.sin(a), 0.6 - 1.6 * math.cos(a) + 1.2, 41.4)
            add(lambda P, a_=base, b_=base + Z(0.8 * math.sin(a), -0.4, 3.4) - Z(0, 0, 0): sd_cono(P, a_, b_, 0.6, 0.12), 'hueso', 'corona', hc)
        add(_caja(Z(0, 0.9, 41.4), [3.4, 2.6, 0.5], 0.0, 0.3), 'oro_viejo', 'oro', hc)
        # oro en las muñecas y el aro del alma
        for s, nom in ((B.HACHA_LADO, 'd'), (-B.HACHA_LADO, 'i')):
            m = MUNECA(s); c = CODO(s)
            add(lambda P, a=c + (m - c) * 0.7, b=c + (m - c) * 0.9: sd_cono(P, a, b, 1.25, 1.25), 'oro_viejo', 'oro', 'antebrazo_' + nom)
        _baston(add, B.HACHA_LADO)
    else:
        # EL SUDARIO: un cuello de tela y jirones que caen por la espalda y los hombros
        for k in range(14):
            a = 2 * math.pi * k / 14
            add(lambda P, c=Z(4.8 * math.sin(a), -0.6 + 3.6 * math.cos(a), 33.0): sd_elipsoide(P, c, np.array([1.7, 1.7, 1.5 * ESTIRA])), 'tela', 'tela')
        for k, (x, largo) in enumerate(((-6.5, 9.0), (-4.0, 13.0), (-1.5, 10.5), (1.0, 14.0), (3.5, 9.5), (6.0, 12.0))):
            a = Z(x, -3.6 - 0.2 * abs(x), 33.0); b = a + np.array([0.3 * x / 6, -1.6, -largo * ESTIRA])
            eje = (b - a) / np.linalg.norm(b - a); ex = np.array([1.0, 0, 0]); ey = np.cross(eje, ex)
            add(lambda P, a=a, b=b, ex=ex, ey=ey, eje=eje: sd_caja(P, (a + b) / 2, [ex, ey, eje],
                np.array([1.25, 0.3, np.linalg.norm(b - a) / 2]), 0.2), 'tela', 'tela')
        for x in (-2.0, 2.0):
            add(_caja(Z(x, 3.8, 17.5), [1.4, 0.3, 3.8], 0.0, 0.2), 'tela', 'tela', 'raiz')
    return L


def _baston(add, s):
    """EL BASTON DEL CORONADO (14/12, el jefe: "le falta un baston bien guapo"): una columna de vertebras en pie junto a la
    mano, anillos de oro viejo, regaton de oro abajo y arriba una media luna de cuernos que sostiene un ALMA flotando."""
    h = 'antebrazo_d'
    m = MUNECA(s)
    x, y = m[0] + 0.9 * s, m[1] + 1.0
    abajo, arriba = 1.6, 42.5
    def pt(z, dx=0.0, dy=0.0):
        return Z(x + dx * s, y + dy, z)
    # el alma de la vara y sus vertebras: un nudo cada 2,6 de alto, mas gordo cada tres
    add(lambda P: sd_cono(P, pt(abajo), pt(arriba), 0.6, 0.75), 'hueso2', 'baston', h)
    z, k = abajo + 1.4, 0
    while z < arriba - 1.0:
        r = 1.25 if k % 3 == 0 else 0.95
        add(lambda P, c=pt(z), r=r: sd_elipsoide(P, c, np.array([r, r, 0.45 * ESTIRA])), 'hueso', 'baston', h)
        z += 2.6; k += 1
    # regaton de oro y anillos (bajo el puño, sobre el puño y bajo la cabeza)
    add(lambda P: sd_cono(P, pt(abajo + 1.2), pt(abajo - 0.6), 0.75, 0.15), 'oro_viejo', 'oro', h)
    for zc in (m[2] / ESTIRA - 3.2, m[2] / ESTIRA + 1.4, arriba - 0.6):
        add(lambda P, a=pt(zc - 0.5), b=pt(zc + 0.5): sd_cono(P, a, b, 1.35, 1.35), 'oro_viejo', 'oro', h)
    # LA CABEZA: dos cuernos que salen del tope, se abren y vuelven hacia dentro (media luna) con la punta en oro
    for lado in (-1, 1):
        p = pt(arriba); th = 0.0; r = 1.05
        for j in range(8):
            th += 0.40
            q = p + np.array([lado * 1.55 * math.cos(th) * s, 0.0, 1.55 * math.sin(th) * ESTIRA * 1.2])
            r2 = r * 0.84
            add(lambda P, a=p, b=q, ra=r, rb=r2: sd_cono(P, a, b, ra, rb), 'oro_viejo' if j >= 6 else 'hueso', 'baston', h)
            p, r = q, r2
    # el ALMA que flota entre los cuernos, con su cerco de oro debajo
    add(lambda P: sd_esfera(P, pt(arriba + 5.2), 2.0), 'alma', 'alma', h)
    add(lambda P: sd_elipsoide(P, pt(arriba + 0.7), np.array([1.8, 1.8, 0.5 * ESTIRA])), 'oro_viejo', 'oro', h)


VERS = [("Minotauro (el de hoy)", None), ("LABERINTO A: Piedra viva", lambda p: laberinto(p, False)),
        ("LABERINTO B: Muralla", lambda p: laberinto(p, True)), ("ANCESTRAL A: El sudario", lambda p: ancestral(p, False)),
        ("ANCESTRAL B: El coronado", lambda p: ancestral(p, True))]
# (14/12) LOS ELEGIDOS, para enseñarlos (el jefe: "para pasarla por discord"):
#     python tools/sprites_sdf/minotauro_mutantes_versiones.py elegidos
ELEGIDOS = len(sys.argv) > 1 and sys.argv[1] == 'elegidos'
if ELEGIDOS:
    VERS = [("Minotauro (el de siempre)", None), ("1.a MUTACION: SEÑOR DEL LABERINTO", lambda p: laberinto(p, True)),
            ("2.a MUTACION: REY INMORTAL", lambda p: ancestral(p, True))]
DIRS = (0, 1, 3)


def _una(args):
    v, d = args
    fn = VERS[v][1]
    B.escena = ORIGINAL if fn is None else fn
    pose = B.anim_idle(0.0)
    if (v >= 3 and not ELEGIDOS) or (ELEGIDOS and v == 2):
        pose['hacha'] = 'ninguna'
    return v, d, B.render(d, pose)


def main():
    # el ancestral no lleva hacha: 'ninguna' cae en la del torso del original, pero ancestral() no la pinta
    with Pool(6) as pool:
        hechos = pool.map(_una, [(v, d) for v in range(len(VERS)) for d in DIRS])
    caja = None
    for _v, _d, im in hechos:
        bb = im.getbbox()
        if bb:
            caja = bb if caja is None else (min(caja[0], bb[0]), min(caja[1], bb[1]), max(caja[2], bb[2]), max(caja[3], bb[3]))
    ESC = 3
    cw, ch = (caja[2] - caja[0]) * ESC, (caja[3] - caja[1]) * ESC
    lam = Image.new('RGB', (30 + cw * len(DIRS) + 20, 50 + (ch + 40) * len(VERS)), (40, 38, 44))
    dr = ImageDraw.Draw(lam)
    try:
        f = ImageFont.truetype('arial.ttf', 22)
    except OSError:
        f = None
    dr.text((20, 12), "MINOTAURO MUTANTE: LOS ELEGIDOS" if ELEGIDOS else "MINOTAURO MUTANTE: propuestas de cuerpo (quieto, 3 direcciones)",
            fill=(240, 200, 110), font=f)
    for v, d, im in hechos:
        x = 20 + DIRS.index(d) * cw
        y = 50 + v * (ch + 40)
        if DIRS.index(d) == 0:
            dr.text((20, y), VERS[v][0], fill=(230, 230, 235), font=f)
        g = im.crop(caja).resize((cw, ch), Image.NEAREST)
        lam.paste(g, (x, y + 32), g)
    sal = os.path.join('material', 'enemigos', 'minotauro_mutantes_elegidos.png' if ELEGIDOS else 'minotauro_mutantes_versiones.png')
    os.makedirs(os.path.dirname(sal), exist_ok=True)
    lam.save(sal)
    print(sal)


if __name__ == '__main__':
    main()

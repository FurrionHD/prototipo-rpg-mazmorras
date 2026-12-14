# ============================================================
#  minotauro_rey_sdf.py -- EL HORNO DEL REY INMORTAL (14/12/2026, 2a mutacion del minotauro, memoria minotauro-mutante).
#  «El coronado» con su baston y la CAPA DE ALMAS (elegida: "este de manual"). Segun su barra de almas:
#    MINO_REY=rey         el alma entera: la llama llena el pecho y los jirones de la capa arden
#    MINO_REY=rey_medio   le queda poca: la llama encoge y los jirones se apagan por arriba
#    MINO_REY=rey_roto    el alma rota: sin llama, ojos y baston apagados, la capa muerta
#  EL BASTON tiene su hueso ('vara' = cuanto se vence (adelante, hacia fuera)): sigue a la mano pero no gira con el antebrazo.
#  DESMORONARSE ('cae' 0..1): los huesos se sueltan a un monton, la capa se posa y el baston queda CLAVADO con la llama encima.
#  Uso: python tools/sprites_sdf/minotauro_rey_sdf.py lamina        -> material/enemigos/minotauro_rey_animaciones.png
#       MINO_REY=rey python tools/sprites_sdf/minotauro_rey_sdf.py [anim ...] -> assets/sprites/enemigos/minotauro_sdf_<MINO_REY>/
# ============================================================
import os, sys, math
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_capas_versiones as C
sc, B, V, Z, E = C.sc, C.B, C.V, C.Z, C.E
from minotauro_sdf import POSE, tramos, M

VAR = os.environ.get('MINO_REY', 'rey')
ALMA = {'rey': 1.0, 'rey_medio': 0.4, 'rey_roto': 0.0}[VAR]
SALIDA = 'assets/sprites/enemigos/minotauro_sdf_%s/' % VAR
VISTAS = 'tools/salida/sdf/'
# MAS LIENZO que el del Señor (la punta del baston se salia al apuntar y al alzarlo): lo MISMO por cada lado, que el juego pone el
# nodo en el centro y los pies no se mueven.
MAS = (76, 42)
MODELO = sc.Modelo(C.MM.ESCALA, (C.MM.LIENZO[0] + 2 * MAS[0], C.MM.LIENZO[1] + 2 * MAS[1]), (C.MM.PIES[0] + MAS[0], C.MM.PIES[1] + MAS[1]),
                   B.MAT, B.BORDE, suaves=B.SUAVES, estira=E, salto_grupos=B.SALTO_ENTRE_GRUPOS)
TAU = 2 * math.pi


def _cuantas_del_baston():
    n = []
    V._baston(lambda *a, **k: n.append(1), B.HACHA_LADO)
    return len(n)


N_BASTON = _cuantas_del_baston()
MANO = B.MUNECA(B.HACHA_LADO) + np.array([0.9 * B.HACHA_LADO, 1.0, 0.0])      # por donde coge la vara

# EL MONTON: donde acaba cada hueso (x, y, z) y cuanto gira (grados en x, y, z) al desmoronarse
MONTON = {'raiz': ((0, 0, 1.6), (70, 10, 20)), 'torso': ((0, 2.5, 3.2), (82, 0, -14)), 'cabeza': ((1.0, 7.5, 5.2), (14, 12, -24)),
          'brazo_d': ((-6, 5, 1.2), (80, 20, 40)), 'brazo_i': ((7, 4, 1.2), (85, -30, -50)), 'antebrazo_d': ((-8, 9, 1.0), (88, 0, -35)),
          'antebrazo_i': ((6, 10, 1.0), (88, 10, 60)), 'muslo_d': ((-5, -1, 1.2), (85, 30, 70)), 'muslo_i': ((5, -2, 1.2), (85, -20, -65)),
          'pierna_d': ((-9, 2, 1.0), (88, 15, 25)), 'pierna_i': ((10, 1, 1.0), (88, -15, -20))}
PIVOTE = {'raiz': Z(0, -0.4, 21.0), 'torso': Z(0, 0, 27.5), 'cabeza': Z(0, 2, 39.0), 'brazo_d': B.HOMBRO(B.HACHA_LADO), 'brazo_i': B.HOMBRO(-B.HACHA_LADO),
          'antebrazo_d': B.CODO(B.HACHA_LADO), 'antebrazo_i': B.CODO(-B.HACHA_LADO), 'muslo_d': B.CADERA(B.HACHA_LADO), 'muslo_i': B.CADERA(-B.HACHA_LADO),
          'pierna_d': B.RODILLA(B.HACHA_LADO), 'pierna_i': B.RODILLA(-B.HACHA_LADO)}
# primero lo de abajo (ceden las piernas), la cabeza la ultima
TURNO = {'pierna_d': 0.0, 'pierna_i': 0.05, 'muslo_d': 0.08, 'muslo_i': 0.1, 'raiz': 0.12, 'brazo_i': 0.2, 'antebrazo_i': 0.15, 'torso': 0.18,
         'brazo_d': 0.2, 'antebrazo_d': 0.15, 'cabeza': 0.3}


def _suelta(nombre, X, cae):
    """El hueso 'nombre' camino de su sitio en el monton (cae con la gravedad: empieza despacio)."""
    f = min(max((cae - TURNO[nombre]) / (1.0 - 0.3), 0.0), 1.0)
    if f <= 0.0:
        return X
    f2 = f * f
    piv = PIVOTE[nombre]; aqui = B.aplica(X, piv)
    (x, y, z), g = MONTON[nombre]
    gx, gy, gz = (math.radians(a) * f2 for a in g)
    R = B.rz(gz) @ B.ry(gy) @ B.rx(-gx) @ X[0]
    va = aqui + (np.array([x, y, z * E]) - aqui) * f2
    return R, va - R @ piv


def escena(pose):
    cae = pose.get('cae', 0.0)
    alma = ALMA * pose.get('alma', 1.0)
    X = B.huesos(pose)
    torso = X['torso']
    L0 = V.ancestral(pose, True)
    resto, vara = L0[:-N_BASTON], L0[-N_BASTON:]
    L = []
    tr = {n: _suelta(n, X[n], cae) for n in MONTON}
    for fn, m, g, k, Xh, nh in resto:
        if m == 'alma' and nh == 'torso':
            continue          # la llama del pecho va aparte
        if m == 'alma' and (alma <= 0.0 or cae > 0.55):
            m = 'pezuna' if cae > 0.55 else 'alma_osc'
        L.append((fn, m, g, k, tr.get(nh, Xh), nh))
    # EL BASTON: va con la mano, con su propia inclinacion (y al desmoronarse se queda clavado donde estaba)
    ad, af = pose.get('vara', (0.0, 0.0))
    Rv = B.ry(af) @ B.rx(ad)
    mano = B.aplica(X['antebrazo_d'], MANO) + np.array([0.0, 0.0, pose.get('vara_z', 0.0) * E])
    tv = mano - Rv @ MANO
    cv = pose.get('vara_cae', 0.0)
    if cv > 0.0:              # se vence al suelo (la muerte de verdad)
        pie = np.array([mano[0], mano[1], 1.0]); R2 = B.ry(1.38 * cv * cv)     # hacia dentro, sobre el monton (hacia fuera se salia del lienzo)
        Rv, tv = R2 @ Rv, R2 @ (tv - pie) + pie
    for fn, m, g, k, Xh, nh in vara:
        if m == 'alma' and (ALMA <= 0.0 or pose.get('apaga_vara')):
            m = 'alma_osc'
        L.append((fn, m, g, k, (Rv, tv), 'vara'))

    # LA CAPA DE ALMAS, con su vuelo
    ph = pose.get('fase', 0.0); amp = pose.get('vuelo', 0.35); atras = pose.get('atras', 0.0)
    def mueve(k, c):
        c = max(c, 0.0)
        return np.array([amp * 1.6 * c * math.sin(TAU * ph + k * 0.5 - 2.5 * c), -(atras + amp * 1.3 * math.sin(TAU * ph + k * 0.9)) * c * c * 1.5, 0.35 * atras * c * c])
    Xc = torso
    if cae > 0.0:             # se posa detras del monton
        f = min(max((cae - 0.1) / 0.8, 0.0), 1.0) ** 2
        piv = Z(0, -3.0, 33.0); a = B.aplica(torso, piv)
        R = B.rx(1.38 * f) @ torso[0]
        va = a + (np.array([0.0, 11.0, 3.0]) - a) * f
        Xc = (R, va - R @ piv)
    def add(fn, mat, grupo='capa', hueso='capa'):
        L.append((fn, mat, grupo, 0.0, Xc, hueso))
    arde = alma * (1.0 - min(cae * 1.6, 1.0))
    C.tela(add, 'sudario', -82, 82, C._roto(5, 2.0, 8.0), n=17, vuelo=1.1, mueve=mueve,
           llama=None if arde <= 0.02 else 2.0 + 10.0 * arde + 1.0 * math.sin(TAU * ph))
    C.cuello(add, 'sudario', 1.75, dentro='sudario2')
    C.broche(add, 1); C.broche(add, -1); C.cadena(add)
    if ALMA <= 0.0:
        L = [(x[0], 'alma_osc' if x[1] == 'alma' else x[1]) + tuple(x[2:]) for x in L]

    # LA LLAMA: en el pecho; al desmoronarse sale y flota sobre el monton
    if alma > 0.0:
        a = B.aplica(torso, Z(0, 0.8, 27.6))
        sal = min(max((cae - 0.35) / 0.5, 0.0), 1.0); sal = sal * sal * (3 - 2 * sal)
        c = a + (np.array([0.0, 4.0, 19.0 * E]) - a) * sal + np.array([0.0, 0.0, 0.5 * math.sin(TAU * ph)])
        r0 = (1.2 + 2.0 * alma) * (1.0 + 0.35 * sal) * (1.0 + 0.06 * math.sin(TAU * ph * 2))
        I = B.IDENT
        L.append((lambda P: sc.sd_esfera(P, c, r0), 'alma', 'alma', 0.0, I, 'mundo'))
        for j, (dx, alto) in enumerate(((0.0, 5.0), (-1.3, 3.2), (1.3, 3.6))):
            lam = 1.0 + 0.3 * math.sin(TAU * ph + j * 2.1)
            p = c + np.array([dx * alma, 0.3, 0.6]); q = p + np.array([dx * 0.5 + 0.5 * math.sin(TAU * ph + j), 0.3, alto * alma * 1.3 * lam * (1 + 0.7 * sal) + 0.3])
            L.append((lambda P, p=p, q=q: sc.sd_cono(P, p, q, r0 * 0.62, 0.15), 'alma', 'alma', 0.0, I, 'mundo'))
    return L


# ------------------------------------------------------------------ LAS ANIMACIONES
def _rey(**k):
    k.setdefault('hacha', 'ninguna')
    extra = {n: k.pop(n) for n in ('fase', 'vuelo', 'atras', 'vara', 'vara_z', 'cae', 'alma', 'vara_cae', 'apaga_vara') if n in k}
    p = POSE(**k); p.update(extra)
    return p


PIES = {'i': (0.0, 0.0, 0.0), 'd': (0.0, 0.0, 0.0)}


def anim_idle(t):
    s = math.sin(TAU * t)
    return _rey(agacha=0.25 + 0.25 * s, cabeza=0.04 * s, brazo_i=(0.05 * s, 0.06 + 0.03 * s, 0.1), pies=PIES, fase=t, vuelo=0.45)


def anim_walk(t):
    # anda como un rey: erguido, el baston marca el paso y la capa se va atras
    p = B.anim_walk(t); s = math.sin(TAU * t)
    p.update(hacha='ninguna', brazo_d=(0.16 * s, 0.05, 0.1), fase=t, vuelo=0.8, atras=2.6, vara=(0.10 * s, 0.0))
    return p


def anim_vara(t):
    # EL BASICO: echa el baston atras y APUNTA con la cabeza de la vara; en el 5o sale el disparo de alma
    a = tramos(t, [(M[0], 0.0), (M[2], -0.35), (M[3], 0.5), (M[4], 1.25), (M[5], 1.2), (M[7], 0.0)])
    v = tramos(t, [(M[0], 0.0), (M[2], -0.35), (M[3], 0.45), (M[4], 1.05), (M[5], 0.95), (M[7], 0.0)])
    inc = tramos(t, [(M[0], 0.0), (M[2], -0.10), (M[4], 0.22), (M[5], 0.2), (M[7], 0.0)])
    return _rey(agacha=0.4 + 1.2 * max(inc, 0.0), inclina=inc, gira=-0.5 * v * 0.4, brazo_d=(a, 0.1, 0.25 * max(a, 0.0)), brazo_i=(-0.35 * a, 0.25, 0.2),
                vara=(v, 0.0), vara_z=2.0 * max(a, 0.0), pies=PIES, fase=t, vuelo=0.6, atras=2.5 * max(v, 0.0))


def anim_canaliza(t):
    # EL CIRCULO (todo el turno de carga): la vara en alto, la otra mano abierta al cielo, la capa sube con el alma
    s = math.sin(TAU * t)
    return _rey(agacha=-0.3 + 0.2 * s, inclina=-0.10, cabeza=0.28 + 0.05 * s, brazo_d=(1.15, 0.35, 0.95), brazo_i=(1.35 + 0.06 * s, 0.75, 0.75),
                vara=(0.0, 0.0), vara_z=3.0 + 0.5 * s, pies=PIES, fase=t, vuelo=1.1, atras=3.8)


def anim_suelta(t):
    # SUELTA EL CIRCULO: de la vara en alto, la CLAVA en el suelo en el 4o y la onda le levanta la capa
    h = tramos(t, [(M[0], 1.0), (M[1], 1.25), (M[2], 0.7), (M[3], 0.0), (M[7], 0.0)])
    g = tramos(t, [(M[0], 0.0), (M[2], 0.3), (M[3], 1.0), (M[4], 0.95), (M[7], 0.0)])
    return _rey(agacha=-0.3 * h + 2.0 * g, inclina=-0.1 * h + 0.24 * g, cabeza=0.28 * h - 0.15 * g, brazo_d=(1.15 * h + 0.35 * g, 0.35 * h + 0.1, 0.95 * h + 0.2 * g),
                brazo_i=(1.35 * h + 0.2 * g, 0.75 * max(h, 0.8 * g), 0.75 * h + 0.2 * g), vara_z=3.0 * h + 0.6 * g, vara=(0.12 * g, 0.0), pies=PIES, fase=t, vuelo=0.9, atras=3.8 * h + 5.5 * g)


def anim_encaje(t):
    g = tramos(t, [(0.0, 0.9), (0.33, 1.0), (1.0, 0.0)])
    return _rey(inclina=-0.22 * g, cabeza=0.3 * g, agacha=0.5 * g, brazo_i=(0.4 * g, 0.4 * g, 0.4 * g), brazo_d=(0.15 * g, 0.15 * g, 0.2), vara=(-0.12 * g, 0.0),
                pies=PIES, fase=0.3 + 0.4 * t, vuelo=0.7, atras=-1.5 * g)


def anim_desmorona(t):
    # MUERE CON ALMA: los huesos se sueltan y caen a un monton; el baston queda clavado y la LLAMA flota encima
    return _rey(cae=min(t * 1.12, 1.0), cabeza=0.2 * t, pies=PIES, fase=t, vuelo=0.4 * (1 - t))


def anim_montado(t):
    # EL TURNO DE ESPERA: solo el monton, el baston y la llama latiendo (aqui es cuando no se le puede parar)
    return _rey(cae=1.0, cabeza=0.2, pies=PIES, fase=t, vuelo=0.0)


def anim_recompone(t):
    # SE LEVANTA: los huesos vuelven a su sitio, la llama entra en el pecho
    f = tramos(t, [(M[0], 1.0), (M[1], 0.93), (M[6], 0.06), (M[7], 0.0)])
    return _rey(cae=f, cabeza=0.35 * math.sin(math.pi * t), inclina=-0.12 * math.sin(math.pi * t), pies=PIES, fase=t, vuelo=0.6, atras=3.0 * math.sin(math.pi * t))


def anim_muerte(t):
    # LA DE VERDAD: se le apaga todo, se desmorona y el baston cae con el
    return _rey(cae=min(t * 1.12, 1.0), alma=max(0.0, 1.0 - t * 3.0), apaga_vara=t > 0.2, vara_cae=tramos(t, [(0.0, 0.0), (0.45, 0.0), (0.95, 1.0)]),
                cabeza=-0.3 * t, pies=PIES, fase=t, vuelo=0.3 * (1 - t))


def _rodilla(k, w=0.0, t=0.0):
    # DERRIBADO: hinca las rodillas AGARRADO AL BASTON (no lo suelta), la cabeza gacha; resopla mientras dura
    r = w * math.sin(TAU * t)
    return _rey(agacha=9.6 * k, pierna_d=(0.25 * k, 1.65 * k), pierna_i=(0.05 * k, 1.5 * k), inclina=0.42 * k + 0.04 * r, cabeza=-0.4 * k + 0.12 * r,
                brazo_d=(1.15 * k, 0.1, 0.7 * k), brazo_i=(0.5 * k + 0.05 * r, 0.2 * k, 0.2), vara_z=3.6 * k, vara=(0.10 * k, 0.0), fase=t, vuelo=0.4, atras=1.5 * k)


def anim_derribar(t):
    return _rodilla(min(1.0, t * 1.15) ** 1.6)


def anim_derribado(t):
    return _rodilla(1.0, 1.0, t)


def anim_levantarse(t):
    f = 1.0 - t
    return _rodilla(f * f * (3 - 2 * f))


ANIMS = {
    'idle': (8, 4.0, True, 8, anim_idle), 'walk': (8, 6.0, True, 8, anim_walk),
    'rey_vara': (8, 12.0, False, 8, anim_vara), 'rey_canaliza': (8, 7.0, True, 8, anim_canaliza), 'rey_suelta': (8, 12.0, False, 8, anim_suelta),
    'encaje': (4, 18.0, False, 8, anim_encaje), 'rey_desmorona': (8, 9.0, False, 8, anim_desmorona), 'rey_monton': (8, 6.0, True, 8, anim_montado),
    'rey_recompone': (8, 9.0, False, 8, anim_recompone), 'muerte': (8, 9.0, False, 8, anim_muerte),
    'derribar': (6, 14.0, False, 8, anim_derribar), 'derribado': (6, 7.0, True, 8, anim_derribado), 'levantarse': (6, 11.0, False, 8, anim_levantarse),
}

TITULOS = {'idle': 'QUIETO', 'walk': 'ANDAR', 'rey_vara': 'BASTÓN (básico): dispara en el 5', 'rey_canaliza': 'CÍRCULO MÁGICO: todo el turno de carga',
           'rey_suelta': 'SUELTA EL HECHIZO: clava el bastón en el 4', 'encaje': 'LE PEGAN', 'rey_desmorona': 'MUERE CON ALMA: se desmorona, el alma queda flotando',
           'rey_monton': 'SU TURNO DE ESPERA', 'rey_recompone': 'SE RECOMPONE', 'derribar': 'LO DERRIBAN', 'derribado': 'EN EL SUELO', 'levantarse': 'SE LEVANTA', 'muerte': 'MUERTE DE VERDAD (alma rota): todo se apaga'}


def lamina(nombres, d=1):
    import sdf_gpu
    from PIL import Image, ImageDraw, ImageFont
    tiras = {}
    for nm in nombres:
        n, _f, loop, _d, fn = ANIMS[nm]
        tr = [(MODELO, escena(fn(i / n if loop else i / (n - 1))), d) for i in range(n)]
        tiras[nm] = sdf_gpu.render_lote(tr)
        for i, f in enumerate(tiras[nm]):
            b = f.getbbox()
            if b and (b[0] <= 0 or b[1] <= 0 or b[2] >= MODELO.W or b[3] >= MODELO.H): print('!! toca el borde', nm, i, b)
    cs = [f.getbbox() for t in tiras.values() for f in t]
    x0, x1 = min(c[0] for c in cs) - 2, max(c[2] for c in cs) + 2
    filas = [(nm, t, min(f.getbbox()[1] for f in t) - 2, max(f.getbbox()[3] for f in t) + 2) for nm, t in tiras.items()]
    K = 2; cw = (x1 - x0) * K
    lam = Image.new('RGB', (cw * 8 + 20, 60 + sum((b - a) * K + 34 for _n, _t, a, b in filas)), (44, 42, 50)); dr = ImageDraw.Draw(lam)
    f1, f2 = ImageFont.truetype('arial.ttf', 30), ImageFont.truetype('arialbd.ttf', 20)
    dr.text((16, 10), 'REY INMORTAL: SUS ANIMACIONES', fill=(240, 200, 110), font=f1); y = 56
    for nm, t, a, b in filas:
        dr.text((16, y + 4), TITULOS[nm], fill=(120, 255, 205), font=f2); y += 30
        for i, f in enumerate(t):
            g = f.crop((x0, a, x1, b)); g = g.resize((g.width * K, g.height * K), Image.NEAREST); lam.paste(g, (10 + i * cw, y), g)
        y += (b - a) * K + 4
    sal = 'material/enemigos/minotauro_rey_animaciones%s.png' % ('' if d == 1 else '_d%d' % d); lam.save(sal); print(sal, lam.size)


if __name__ == '__main__':
    import warnings; warnings.filterwarnings('ignore')
    if sys.argv[1:2] == ['lamina']:
        lamina([a for a in sys.argv[2:] if a in ANIMS] or list(ANIMS), int(os.environ.get('DIR', 1)))
    else:
        # con el alma ROTA ya no se recompone: esas hojas no las lleva
        todas = [a for a in ANIMS if ALMA > 0.0 or a not in ('rey_desmorona', 'rey_monton', 'rey_recompone')]
        sc.hornear('minotauro_rey_sdf', sys.argv[1:] or todas, SALIDA, VISTAS)

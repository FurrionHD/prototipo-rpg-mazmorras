# ============================================================
#  minotauro_rey_efectos_horno.py -- HORNEA LOS EFECTOS DEL REY INMORTAL (14/12/2026), los de su lamina aprobada ("ha quedado muy
#  epico": minotauro_rey_efectos.py), con las MISMAS funciones. Como esas pintan sobre un fondo, aqui se pinta cada marco sobre
#  negro y sobre blanco y de la diferencia sale la transparencia de verdad. Origen de cada hoja = su punto del suelo.
#  SUELO (s): circulo_centro / circulo_anillo / circulo_toros / circulo_caida (en bucle, mientras carga) y suelta_centro / suelta_anillo
#  ENCIMA (a): llama, llama_c, cuerno_i, cuerno_d, toro_0..5 (30 + 60k grados), calavera (cae en el 6o y arde), bala, estela, chispa, rotura
#    python tools/sprites_sdf/minotauro_rey_efectos_horno.py [nombre ...]  -> assets/sprites/efectos/minotauro_rey/
# ============================================================
import math, os, random, sys, warnings
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import minotauro_rey_efectos as F
import horno_efectos as ho
warnings.filterwarnings('ignore')
LA = 'minotauro_rey'
U, AL, pon, llama, cuerno, circulo, motas, suma_img = F.U, F.AL, F.pon, F.llama, F.cuerno, F.circulo, F.motas, F.suma_img
TAU = 2 * math.pi


def marco(w, h, pinta):
    """RGBA de lo que pinta 'pinta(a)'."""
    F.W, F.H = w, h; F.YY, F.XX = np.mgrid[0:h, 0:w].astype(float)
    n = np.zeros((h, w, 3)); b = np.full((h, w, 3), 255.0)
    pinta(n); pinta(b)
    al = np.clip(1.0 - (b - n).mean(axis=2) / 255.0, 0, 1)
    rgb = np.where(al[..., None] > 0.02, n / np.maximum(al[..., None], 0.02), 0)
    out = np.zeros((h, w, 4), np.uint8); out[..., :3] = np.clip(rgb, 0, 255); out[..., 3] = np.round(al * 8) / 8 * 255
    return out


def nada(w, h):
    return np.zeros((h, w, 4), np.uint8)


def en_suelo(w, h, n, f):
    return [(marco(w, h, lambda a, i=i: f(a, i)), nada(w, h)) for i in range(n)]


def encima(w, h, n, f):
    return [(nada(w, h), marco(w, h, lambda a, i=i: f(a, i))) for i in range(n)]


def vida(i, sube, queda, baja):
    """Cuanto asoma en el marco i: sube, aguanta y baja."""
    if i < sube: return (i + 1) / sube
    if i < sube + queda: return 1.0
    return max(0.0, 1.0 - (i - sube - queda + 1) / baja)


def g_llama(alto, ancho, n=12):
    w, h = int(ancho * 4) + 4, int(alto * 1.4) + 8
    def f(a, i):
        v = vida(i, 3, n - 7, 4)
        if v > 0: llama(a, w / 2, h - 6, max(3.0, alto * v * (1 + 0.08 * math.sin(i * 1.9))), ancho * (0.55 + 0.45 * v), i * 0.95, min(1.0, 0.35 + v))
    return encima(w, h, n, f), (w // 2, h - 6)


def g_cuerno(lado):
    w, h = 44, 44
    def f(a, i):
        v = vida(i, 2, 8, 4)
        if v > 0: cuerno(a, w / 2, h - 5, 31 * v, 8 * lado * v, 4.4)
    return encima(w, h, 14, f), (w // 2, h - 5)


# LOS CIRCULOS: gira la greca (un periodo entero por vuelta, para que el bucle case) y laten.
def g_circulo(r, r_in, calaveras, n=12, relleno=0.42, dentro=None):
    r, r_in = r / U, r_in / U; L = int(2 * r) + 16
    al = min(8.0, (r - r_in) * 0.28); per = max(8, int(round(TAU * (r - al / 2) / 11.0)))
    def f(a, i):
        late = 0.5 + 0.5 * math.sin(TAU * i / n)
        circulo(a, L / 2, L / 2, r, 0.0, 0.86 + 0.14 * late, r_in, calaveras, relleno * (0.8 + 0.35 * late), giro_greca=TAU / per * i / n)
        if dentro: dentro(a, L / 2, i, n)
    return en_suelo(L, L, n, f), (L // 2, L // 2)


def cuernos_caida(a, c, i, n):
    for k in range(4):
        q = k * math.pi / 2 + 0.6 + (math.pi / 2) * i / n; x, y = c + 13 * math.cos(q), c + 13 * math.sin(q)
        pon(a, (np.hypot(F.XX - x, F.YY - y) <= 6) & (np.hypot(F.XX - x - 3.4 * math.cos(q), F.YY - y - 3.4 * math.sin(q)) > 5.2), AL[3], 0.9)


def g_circulo_toros(n=11):
    R = 150 / U; L = int(2 * R) + 12; c = L / 2
    def f(a, i):
        for k in range(6):
            an = math.radians(30 + 60 * k); u = (F.XX - c) * math.cos(an) + (F.YY - c) * math.sin(an); v = -(F.XX - c) * math.sin(an) + (F.YY - c) * math.cos(an)
            m = (u > 24) & (u < R) & (np.abs(v) < 13)
            pon(a, m, AL[1], 0.42 * (1 - 0.5 * np.clip(u / R, 0, 1)))
            z = (u + np.abs(v) * 0.9 - 22.0 * i / n) % 22; pon(a, m & (np.abs(v) < 10) & (z < 5), AL[3], 0.8)
        per = max(8, int(round(TAU * 34 / 11.0)))
        circulo(a, c, c, 38, 0.2, 1.0, 0, 6, 0.4, giro_greca=TAU / per * i / n)
    return en_suelo(L, L, n, f), (L // 2, L // 2)


def g_suelta(r, r_in, n=14):
    r, r_in = r / U, r_in / U; L = int(2 * r) + 12; c = L / 2
    def f(a, i):
        d = np.hypot(F.XX - c, F.YY - c); m = (d <= r) & (d >= r_in); v = 1 - i / n
        pon(a, m, (13, 18, 20), 0.55 * min(1.0, v * 1.6)); pon(a, m, AL[2], 0.75 * v ** 1.4)
        fr = r_in + (r - r_in) * min(1.0, (i + 1) / 4)
        if i < 5: pon(a, m & (np.abs(d - fr) < 6), AL[3], 0.8 * (1 - i / 5))
    return en_suelo(L, L, n, f), (L // 2, L // 2)


def g_toro(k, n=6):
    ims = [F.toro(math.radians(30 + 60 * k), TAU * i / n) for i in range(n)]
    return encima(110, 110, n, lambda a, i: suma_img(a, ims[i], 0, 0, 0.92)), (55, 62)


def g_calavera(n=24, cae=6):
    w, h = 150, 178; x, y = w / 2, h - 44; c = F.calavera(3.1)
    def f(a, i):
        if i < cae:
            t = (i + 1) / cae; alt = 92 * (1 - t * t); yy = y - alt
            for k in range(7): llama(a, x - 27 + 9 * k, yy - 4 - 3 * abs(k - 3), 46 - 7 * abs(k - 3), 7, k * 1.1 + i, 0.85)
            suma_img(a, c, x - c.width / 2, yy + 10 - c.height / 2, 0.95); return
        v = max(0.0, 1 - max(0, i - cae - 7) / 9.0)
        def corro(detras):
            for k in range(15):
                q = k / 15 * TAU
                if (math.sin(q) < 0) == detras and v > 0.05:
                    llama(a, x + 31 * math.cos(q), y + 27 * math.sin(q), ((30 if detras else 18) + (k * 7) % 15) * v * (1 + 0.1 * math.sin(i * 1.7 + k)), 6.5 * (0.5 + 0.5 * v), k + i * 0.9, min(1, 0.3 + v))
        corro(True)
        vc = max(0.0, 1 - max(0, i - cae - 4) / 7.0)
        if vc > 0: suma_img(a, c, x - c.width / 2, y - c.height + 18 + 10 * (1 - vc), vc)
        corro(False)
        if i >= cae + 3: motas(a, lambda q: (x + q.gauss(0, 24), y - 14 - 2.0 * (i - cae) + q.gauss(0, 20)), 9, int(46 * v) + 6 if i < n - 2 else 5, 0)
    return encima(w, h, n, f), (int(x), int(y))


def g_bala(n=6):
    c = F.calavera(1.15); w, h = 44, 56
    def f(a, i):
        llama(a, w / 2, h / 2 + 14, 32 + 3 * math.sin(i * 1.5), 12, i * 1.05, 0.9); suma_img(a, c, w / 2 - c.width / 2, h / 2 - c.height / 2)
    return encima(w, h, n, f), (w // 2, h // 2)


def g_chispa(n=12):
    w, h = 84, 84; x, y = w / 2, 50
    def f(a, i):
        v = vida(i, 2, 3, 7)
        if v > 0:
            for k in range(9): q = k / 9 * TAU; r = 0.6 + 0.4 * min(1, i / 3); llama(a, x + 17 * r * math.cos(q), y + 13 * r * math.sin(q), (13 + (k * 5) % 11) * v, 4.5, k + i, 0.9 * min(1, 0.3 + v))
        motas(a, lambda q: (x + q.gauss(0, 7 + 2.2 * i), y - 8 - i + q.gauss(0, 6 + 1.8 * i)), 2, max(0, 34 - 3 * i), 0)
    return encima(w, h, n, f), (int(x), int(y) - 0)


def g_rotura(n=18):
    # EL ALMA SE PARTE: un fogonazo en el pecho y los jirones que se van hacia arriba
    w, h = 130, 170; x, y = w / 2, 112
    def f(a, i):
        if i < 4:
            r = 10 + 12 * i; d = np.hypot(F.XX - x, F.YY - y); pon(a, d <= r, AL[3], 0.85 * (1 - i / 5) * np.clip(1.15 - d / r, 0, 1))
        for k in range(12):
            q = k / 12 * TAU + 0.3; r = 6 + 4.2 * i; v = max(0.0, 1 - i / 13)
            if v > 0: llama(a, x + r * math.cos(q), y + 0.7 * r * math.sin(q) - 0.16 * i * i, (16 + (k * 5) % 12) * v, 5.5 * v + 1.5, k + i * 0.8, min(1, v + 0.2))
        motas(a, lambda q: (x + q.gauss(0, 6 + 2.6 * i), y - 2.2 * i + q.gauss(0, 5 + 2 * i)), 7, max(0, 60 - 3 * i), 0)
    return encima(w, h, n, f), (int(x), int(y))


HOJAS = {'llama': (lambda: g_llama(34, 7.5), 13.0, False), 'llama_c': (lambda: g_llama(22, 5.5), 13.0, False), 'estela': (lambda: g_llama(13, 4.2, 9), 18.0, False),
         'cuerno_d': (lambda: g_cuerno(1), 14.0, False), 'cuerno_i': (lambda: g_cuerno(-1), 14.0, False),
         'circulo_centro': (lambda: g_circulo(60, 0, 6), 10.0, True), 'circulo_anillo': (lambda: g_circulo(130, 60, 8), 10.0, True),
         'circulo_toros': (g_circulo_toros, 14.0, True), 'circulo_caida': (lambda: g_circulo(35, 0, 0, 12, 0.5, cuernos_caida), 12.0, True),
         'suelta_centro': (lambda: g_suelta(60, 0), 14.0, False), 'suelta_anillo': (lambda: g_suelta(130, 60), 14.0, False),
         'calavera': (g_calavera, 16.0, False), 'bala': (g_bala, 12.0, True), 'chispa': (g_chispa, 14.0, False), 'rotura': (g_rotura, 14.0, False)}
for _k in range(6):
    HOJAS['toro_%d' % _k] = (lambda k=_k: g_toro(k), 12.0, True)


# EL TORO DEL SET ESTAMPIDA (la runa del Minotauro): el mismo, en ORO (es del jugador) y en 16 direcciones (0 = derecha, en pantalla).
ORO = [(66, 34, 8), (150, 84, 18), (232, 152, 40), (255, 212, 104), (255, 247, 214)]


def en_oro(fn):
    def otra():
        al = list(F.AL); mats = {k: F.B.MAT[k] for k in ('esp0', 'esp1', 'esp2', 'espo')}; borde = F.BORDE_A
        F.AL[:] = ORO; c = [tuple(v / 255 for v in x) for x in ORO]
        F.B.MAT.update({'esp0': c[0:3], 'esp1': c[1:4], 'esp2': c[2:5], 'espo': [(1.0, 0.99, 0.94)] * 3}); F.BORDE_A = (0.20, 0.09, 0.02)
        try: return fn()
        finally: F.AL[:] = al; F.B.MAT.update(mats); F.BORDE_A = borde
    return otra


def g_oro(k, n=6):
    ims = [F.toro(TAU * k / 16, TAU * i / n) for i in range(n)]
    return encima(110, 110, n, lambda a, i: suma_img(a, ims[i], 0, 0, 0.92)), (55, 62)


for _k in range(16):
    HOJAS['oro_%d' % _k] = (en_oro(lambda k=_k: g_oro(k)), 12.0, True)
HOJAS['llama_oro'] = (en_oro(lambda: g_llama(22, 5.5)), 13.0, False)
HOJAS['estela_oro'] = (en_oro(lambda: g_llama(13, 4.2, 9)), 18.0, False)


def principal():
    d = {}
    for nm in sys.argv[1:] or HOJAS:
        fn, fps, bucle = HOJAS[nm]; marcos, origen = fn()
        d[nm] = ho.guardar_efecto(LA, nm, [marcos], [origen], fps, bucle); print(nm, len(marcos), marcos[0][0].shape)
    (ho.sumar if sys.argv[1:] else ho.apuntar)(LA, d)     # (con nombres sueltos, SUMA a los que ya hay)


if __name__ == '__main__':
    principal()

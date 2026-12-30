# ============================================================
#  personaje_cuerpo_mujer.py -- EL CUERPO DE MUJER (30/12, el jefe: "cuerpo de mujer y las armaduras adaptadas a el,
#  no las del hombre puestas encima").
#
#  EL MISMO ESQUELETO que el del hombre: valen todas las animaciones, los gestos, los choques del arma y los efectos.
#  Lo que cambia es la FORMA, y se cambia en TODAS las capas a la vez (la piel, la ropa y la armadura que van sobre
#  el mismo hueso), asi lo de encima se ciñe al cuerpo nuevo solo:
#    - la cintura y el pecho del tronco, un poco mas estrechos de lado (los hombros siguen donde estan: si se
#      movieran, las manos no llegarian al arma);
#    - la cadera mas ancha;
#    - el pecho: dos bultos delante, en la piel y en cada capa que cubre el tronco (camisa, peto...);
#    - brazos y piernas algo mas finos.
#  Se elige con la pose (p['cuerpo'] = 'mujer') o con CUERPO=mujer.
# ============================================================
import os
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono, SONDA

V = np.array
POR_DEFECTO = os.environ.get('CUERPO', 'hombre')
# LO ANCHO DE LADO segun la altura (z del reposo): la cadera mas ancha, la cintura marcada, el pecho algo mas estrecho
# y los hombros casi igual (si se movieran, las manos no llegarian al arma).
ALTOS = (6.4, 7.6, 8.5, 9.3, 10.4, 11.6, 13.0)
ANCHO = (1.24, 1.28, 1.06, 0.74, 0.84, 0.92, 0.96)
PECHO = (1.08, 11.15, 0.72, 0.95, 1.05)   # x de cada bulto, z, ancho, alto, cuanto sale hacia delante
CORRIGE = 0.72                            # la distancia deformada, corta (el rayo no se salta nada)
FINO = 0.93                               # el grueso de brazos y piernas
_FINOS = ('brazo_i', 'brazo_d', 'antebrazo_i', 'antebrazo_d', 'muslo_i', 'muslo_d', 'pierna_i', 'pierna_d')
_TRONCO = ('torso', 'raiz')


def es(p):
    return p.get('cuerpo', POR_DEFECTO) == 'mujer'


def _deformado(fn):
    """La pieza en el cuerpo de mujer: se mira el punto en el cuerpo del hombre (la deformacion al reves)."""
    def g(P, fn=fn, altos=V(ALTOS), ancho=V(ANCHO), pecho=V(PECHO), corrige=CORRIGE):
        if P is SONDA:
            raise TypeError('deformada')   # a la rejilla (sdf_gpu_rejilla): la grafica no sabe leerla tal cual
        P = np.asarray(P, dtype=float)
        Q = P.copy()
        sx = np.interp(P[:, 2], altos, ancho)
        Q[:, 0] = P[:, 0] / sx
        bx, bz, rx, rz, sale = pecho
        u = ((np.abs(Q[:, 0]) - bx) / rx) ** 2 + ((P[:, 2] - bz) / rz) ** 2
        delante = np.clip((P[:, 1] + 0.5) / 2.0, 0.0, 1.0)
        Q[:, 1] = P[:, 1] - sale * np.exp(-u) * delante
        return fn(Q) * corrige
    return g


# LA CARA: la mandibula y el menton mas estrechos (de los ojos para abajo); los ojos y la frente, igual.
CARA_ALTOS = (14.2, 15.6, 16.6, 17.5, 18.2)
CARA_ANCHO = (0.9, 0.92, 0.95, 0.99, 1.0)


def _cara_fina(fn):
    def g(P, fn=fn, altos=V(CARA_ALTOS), ancho=V(CARA_ANCHO)):
        if P is SONDA:
            raise TypeError('deformada')
        P = np.asarray(P, dtype=float)
        Q = P.copy()
        Q[:, 0] = P[:, 0] / np.interp(P[:, 2], altos, ancho)
        return fn(Q) * 0.74
    return g


def _pieza(L, i, fn):
    _fn, m, g, k, Xh, nh = L[i]
    L[i] = (fn, m, g, k, Xh, nh)


def _elip(c, r):
    return lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r)


def _cono(a, b, ra, rb):
    return lambda P, a=V(a, dtype=float), b=V(b, dtype=float), ra=float(ra), rb=float(rb): sd_cono(P, a, b, ra, rb)


def _leer(fn):
    try:
        r = fn(SONDA)
    except Exception:
        return None
    return r if isinstance(r, tuple) else None


def adaptar(L, p):
    """Cambia la forma de las piezas ya puestas (escena entera: piel, ropa, armadura). Devuelve L."""
    if not es(p):
        return L
    for i in range(len(L)):
        fn, m, g, k, Xh, nh = L[i]
        if nh == 'cabeza' and g == 'cabeza' and m == 'piel':
            _pieza(L, i, _cara_fina(fn))
            continue
        if nh in _TRONCO:
            _pieza(L, i, _deformado(fn))
            continue
        if nh not in _FINOS:
            continue
        r = _leer(fn)
        if r is None:
            continue
        if r[0] == 'elipsoide':
            _pieza(L, i, _elip(r[1], V(r[2], dtype=float) * FINO))
        elif r[0] == 'cono':
            _pieza(L, i, _cono(r[1], r[2], r[3] * FINO, r[4] * FINO))
    return L


# ---------- LA CARA DE MUJER (30/12, el jefe: "version de mujer de cada uno") ----------
# Los mismos ojos y bocas que el hombre, en su version: cada ojo con UNA PESTAÑA (un pixel oscuro arriba en la esquina de
# fuera; el ojo no se mueve ni cambia) y la boca en rosa. Se hace sobre el dibujo ya estampado: se mira que pixeles
# ha puesto la cara (antes/despues) y se separan los dos ojos y la boca.
LABIOS = (0.74, 0.34, 0.40)
PESTANA = (0.13, 0.09, 0.11)


def cara(antes, p, pon, boca):
    """pon(boca) estampa la cara sobre 'antes'. Ojos y boca, separados de verdad: la cara sin boca y la de con boca
    (de medio lado el ojo cercano y la boca casi se tocan: por filas, un trozo del ojo salia rosa)."""
    entera = pon(boca)
    if not es(p):
        return entera
    from PIL import Image
    a = np.asarray(antes.convert('RGBA')).astype(int)
    so = pon('')
    o = np.asarray(so.convert('RGBA')).astype(int)
    d = np.array(entera.convert('RGBA'))
    ojos = np.abs(a - o).sum(axis=2) > 12
    boca_m = (np.abs(o - d.astype(int)).sum(axis=2) > 12) & ~ojos
    for y, x in zip(*np.nonzero(boca_m)):
        c = d[y, x, :3].astype(float) / 255.0
        if c.sum() < 1.4:   # lo oscuro de la boca (la raya, el borde): a labios; lo claro (dientes, lengua) se queda
            d[y, x, :3] = (np.array(LABIOS) * 255).astype(np.uint8)
    oy, ox = np.nonzero(ojos)
    if len(oy):
        centro = (ox.min() + ox.max()) / 2.0
        grupos = [(ox < centro), (ox >= centro)] if ox.max() - ox.min() > 4 else [np.ones(len(ox), bool)]
        for gi, gsel in enumerate(grupos):
            if not gsel.any():
                continue
            gy, gx = oy[gsel], ox[gsel]
            fuera = -1 if (len(grupos) == 2 and gi == 0) else 1
            if len(grupos) == 1:
                fuera = 1 if gx.mean() >= d.shape[1] / 2.0 else -1
            arriba = gy.min()
            borde = gx[gy == arriba].min() if fuera < 0 else gx[gy == arriba].max()
            y, x = arriba - 1, borde + fuera
            if 0 <= y < d.shape[0] and 0 <= x < d.shape[1] and d[y, x, 3] > 0:
                d[y, x, :3] = (np.array(PESTANA) * 255).astype(np.uint8)
    return Image.fromarray(d, 'RGBA')

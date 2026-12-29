# ============================================================
#  personaje_hacha_lanza.py -- EL HACHA QUE VUELA EN EL DESGARRO, CON SU CUERDA (21/12, el jefe: "que lance el hacha con una
#  cuerda atada y luego tire de la cuerda para traerla de vuelta con los enemigos"). Llega mucho mas lejos que el lienzo del
#  personaje (149 del juego; 190 con Tiron largo), asi que va aparte, en la foto grande de personaje_efectos.py.
#  Vuela RECTA, la cabeza delante y la hoja de lado; engancha, se queda y vuelve tirada por la cuerda (que esta atada bajo el
#  pomo): el pomo por delante. La cuerda va de la mano derecha al pomo: floja en el suelo mientras espera, tensa al tirar.
# ============================================================
import math
import numpy as np
from PIL import Image, ImageDraw
from sdf_comun import Escena, render, a_pantalla, aplica, tramos
import personaje_hacha as hacha
import personaje_hacha_hab as hh

V = np.array
ALCANCE = {'desgarro': 149.0, 'desgarro_largo': 190.0}   # los radios de su ficha (desgarro.tres y el nodo Tiron largo)
ANIMS = tuple(ALCANCE)
ALTO = 2.6       # a la altura de un cuerpo
CUERDA = (115, 92, 56, 255)
CUERDA_LUZ = (170, 142, 94, 255)
DETRAS = (3, 4, 5)   # de espaldas a la camara: lo que va delante de el queda detras del dibujo


def _mano(pj, anim, f):
    X = pj.huesos(pj.ANIMS[anim][1](pj.instante(anim, int(f))))
    return aplica(X['antebrazo_d'], pj.MANO(-1))


def donde(pj, anim, f):
    """(el puño del hacha, la mano, cuanto vuelve 0-1, tensa) en el mundo; None si va en las manos."""
    s0, s1, s2, s3, tiro = hh.VUELO[anim]
    if not s0 < f < s3:
        return None
    mano = _mano(pj, anim, f)
    lejos = V((0.0, ALCANCE[anim] / 1.15 / pj.MODELO.ppu, ALTO))
    if f <= s1:   # vuela: rapida al salir, frena al llegar, con un poco de parabola
        u = (f - s0) / (s1 - s0); u = 1 - (1 - u) ** 2
        p = _mano(pj, anim, s0) * (1 - u) + lejos * u + V((0.0, 0.0, 3.0 * math.sin(math.pi * u)))
        return p, mano, 0.0, True
    if f <= s2:   # clavada en lo que ha pillado
        return lejos + V((0.25 * math.sin(f * 3.1), 0.0, 0.0)), mano, 0.0, False
    u = tramos(f, tiro)
    p = lejos * (1 - u) + mano * u
    p[2] = ALTO * (1 - u) + mano[2] * u ** 3   # arrastrada, casi por el suelo
    return p, mano, u, True


def capa(a):
    """La foto (lado x lado, los pies en el centro) con el hacha volando y su cuerda. Y si va detras del personaje."""
    arma, anim, d, i, lado = a
    import personaje_prueba_sdf as pj
    if pj.ARMA != arma:
        pj.elegir(arma)
    o = Image.new('RGBA', (lado, lado), (0, 0, 0, 0))
    q = donde(pj, anim, i)
    if q is None:
        return o
    p, mano, u, tensa = q
    mo = pj.MODELO
    off = V((lado / 2 - mo.OX, lado / 2 - mo.OY))
    pant = lambda w: V(a_pantalla(mo, w, d)) + off
    va = p - mano; va[2] = 0.0
    mango = va / max(np.linalg.norm(va), 1e-3)                 # la cabeza, lejos de el: al ir y al volver
    filo = np.cross(mango, V((0.0, 0.0, 1.0)))
    m = pj.MANO(-1)
    pomo = p - mango * 5.6
    # LA CUERDA: de la mano al pomo; floja (en el suelo) mientras espera, casi recta al tirar
    floja = 0.0 if tensa else 1.0
    pts = []
    for k in np.linspace(0.0, 1.0, 28):
        w = mano * (1 - k) + pomo * k
        w[2] = max(0.2, w[2] - (0.8 + 2.5 * floja) * math.sin(math.pi * k) - floja * w[2] * math.sin(math.pi * k) ** 0.5)
        pts.append(tuple(pant(w)))
    dib = ImageDraw.Draw(o)
    dib.line(pts, fill=CUERDA, width=2)
    dib.line([(x, y - 1) for x, y in pts], fill=CUERDA_LUZ, width=1)
    # EL HACHA, pintada con el motor (con la cuerda atada y todo) en su sitio
    cerca = V((0.0, 0.0, 9.0))
    e = Escena({'espada': hacha.transformada_filo(cerca, mango, filo, m)})
    hacha.hacha(e, m, 'espada')
    img = render(mo, e.L, d)
    dx, dy = pant(p) - pant(cerca)
    o.alpha_composite(img, (int(round(off[0] + dx)), int(round(off[1] + dy))))
    return o

# ============================================================
#  (29/12) EL HACHA SUELTA PARA EL JUEGO: una animacion 'vuelo' de 1 fotograma con el hacha sola en el aire, por encima de
#  la cabeza, el mango hacia delante (como vuela: la cabeza lejos de el). El horno la saca en la capa del arma (con su
#  rampa de colores, asi el juego la tiñe como la de la mano) y scripts/fx/desgarro_cuerda.gd la lleva hasta su sitio.
# ============================================================
VUELO_PUNO = (0.0, -4.0, 22.0)   # donde va el puño en la foto (encima de la cabeza: nada la tapa)


def registrar(arma, anims):
    if arma == 'hacha':
        anims['vuelo'] = (1, anim_vuelo)
    else:
        anims.pop('vuelo', None)


def anim_vuelo(t):
    import personaje_prueba_sdf as pj
    p = pj.ANIMS['guardia'][1](0.0)
    mango = V((0.0, 1.0, 0.0))
    p['arma_mundo'] = hacha.transformada_filo(V(VUELO_PUNO), mango, np.cross(mango, V((0.0, 0.0, 1.0))), pj.MANO(pj.DERECHA))
    return p

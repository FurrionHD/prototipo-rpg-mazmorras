# ============================================================
#  personaje_escudo.py -- LOS ESCUDOS del personaje 3D (21/12, el jefe: "no tenemos ejemplos con escudo"). Los tres del
#  juego, con las siluetas de escudo_sprites.gd (GEO) y de sus iconos:
#    pequeno  LA RODELA: disco, casi todo aro y un umbo gordo
#    normal   EL DE CABALLERO: arriba recto, cierra en punta; aro y franja de metal por el medio
#    grande   LA PUERTA: del hombro a la rodilla, arriba en arco; aro, dos bandas y la arista del medio
#  Tablas de MADERA y metal con el color de SU material (paleta_equipo.gd: LEÑO y METAL por tier).
#  Un arma con escudo se llama 'una_pequeno', 'una_normal' o 'una_grande'.
#  EN PELEA manda el escudo (como el mandoble): se coloca en el tronco y la mano izquierda va a su asa por la IK.
#  ANDANDO cuelga del antebrazo, de cara hacia fuera.
#  En reposo: el centro en (0,0,0), la cara hacia +Y, alto en Z.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, sd_elipsoide, comp, aplica, rx, rz
import personaje_paleta as paleta

V = np.array
TAMANOS = ('pequeno', 'normal', 'grande')
MAT = {k: [(0.5, 0.5, 0.5)] * n for k, n in (('esc_madera', 3), ('esc_junta', 3), ('esc_metal', 4))}
ASA = V((0.0, -1.35, 0.0))   # donde agarra la mano, por detras


def tam(arma):
    r = arma.split('_')
    return r[1] if len(r) > 1 and r[1] in TAMANOS else ''


def base(arma):
    # la maza, la daga y el estoque se llevan y se guardan como la espada de una mano
    a = arma.split('_')[0]
    if a in ('dagas', 'mazas'):   # una en cada mano (23/12: y las dos mazas)
        return 'dual'
    if a in ('hacha', 'martillo', 'baston') or (a == 'larga' and not tam(arma)):   # a dos manos, como el mandoble (la larga SIN escudo)
        return 'dos'
    return 'una' if a in ('maza', 'daga', 'estoque', 'larga') else a   # (la larga con escudo, a una mano)


def es_maza(arma):
    return arma.split('_')[0] in ('maza', 'mazas')


# ---------- LAS FORMAS ----------
def _silueta(t):
    if t == 'pequeno':
        a = np.linspace(0, 2 * math.pi, 28, endpoint=False)
        return np.stack([2.75 * np.cos(a), 2.75 * np.sin(a)], 1)
    if t == 'normal':
        der = [(3.4, 3.6), (3.4, 0.2), (3.1, -1.7), (2.4, -3.3), (1.3, -4.5), (0.0, -5.2)]
    else:
        der = [(0.0, 6.9), (1.6, 6.7), (3.0, 6.0), (3.9, 4.9), (3.9, -5.6)]
    izq = [(-x, z) for x, z in reversed(der) if x > 0]
    return V(der + izq, dtype=float)


def _borde(pol, x, z):
    """Distancia al contorno de la silueta en el plano (negativa por dentro)."""
    p = np.stack([x, z], 1)
    d2, dentro = np.full(len(p), 1e9), np.zeros(len(p), dtype=bool)
    for a, b in zip(pol, np.roll(pol, -1, 0)):
        ab, ap = b - a, p - a
        k = np.clip(ap @ ab / (ab @ ab), 0, 1)
        d2 = np.minimum(d2, ((ap - k[:, None] * ab) ** 2).sum(1))
        if a[1] != b[1]:
            cruza = (a[1] > p[:, 1]) != (b[1] > p[:, 1])
            dentro ^= cruza & (p[:, 0] < a[0] + (p[:, 1] - a[1]) * ab[0] / ab[1])
    return np.where(dentro, -1, 1) * np.sqrt(d2)


def _plancha(pol, grueso, y0=0.0, zona=None, curva=0.035):
    """La lamina con esa silueta, algo abombada. zona(x, z, borde) recorta (negativo = se queda)."""
    def f(P):
        x, z = P[:, 0], P[:, 2]
        b = _borde(pol, x, z)
        n = P[:, 1] - y0 + curva * x * x
        d = np.maximum(b, np.abs(n) - grueso)
        return (np.maximum(d, zona(x, z, b)) if zona else d) * 0.85
    return f


def poner(e, t, tier=2, mejoras=0):
    pol = _silueta(t)
    pon = lambda f, mat: e.add(f, mat, 0.0, 'escudo', 'escudo')
    pon(_plancha(pol, 0.36), 'esc_madera')
    # las juntas de las tablas
    pon(_plancha(pol, 0.36, 0.05, lambda x, z, b: np.abs(np.abs(np.abs(x) - 1.45)) - 0.17), 'esc_junta')
    aro = 0.72 if t == 'grande' else 0.62
    pon(_plancha(pol, 0.48, 0.12, lambda x, z, b: -b - aro), 'esc_metal')
    if t == 'pequeno':
        e.add(lambda P: sd_elipsoide(P, V((0.0, 0.35, 0.0)), V((1.05, 0.95, 1.05))), 'esc_metal', 0.0, 'escudo', 'escudo')
    else:
        pon(_plancha(pol, 0.45, 0.16, lambda x, z, b: np.abs(x) - (0.55 if t == 'normal' else 0.42)), 'esc_metal')
    if t == 'grande':
        pon(_plancha(pol, 0.42, 0.14, lambda x, z, b: np.minimum(np.abs(z - 3.5), np.abs(z + 3.0)) - 0.4), 'esc_metal')


def pintar(modelo, tier=2, mejoras=0):
    i, b = min(max(tier - 1, 0), 2), paleta.banda(mejoras)
    leno = paleta.TABLA['LEÑO'][i][b]
    modelo.mat['esc_madera'] = paleta._tonos(leno)
    modelo.mat['esc_junta'] = paleta._tonos(paleta._derivar(leno, 0.6, 1.1))
    metal = paleta.TABLA['METAL'][i][b]   # con el brillo a medias: el aro entero en blanco se comia el dibujo
    modelo.mat['esc_metal'] = paleta._tonos(metal, brillo=True)[:3] + [paleta._derivar(metal, 1.3, 0.6)]


# ---------- DONDE VA ----------
def colocar(centro, gira=0.0, tumba=0.0):
    """gira: hacia la izquierda del personaje; tumba: la cara mira algo hacia arriba (la camara lo ve de frente)."""
    return (rz(-gira) @ rx(-tumba), V(centro, dtype=float))


#            centro (x, y, z), gira, tumba.   El grande va mas bajo: tapa del hombro a la rodilla, no la cara
GUARDIA = {'pequeno': ((2.5, 4.0, 10.4), 0.3, 0.12), 'normal': ((2.4, 4.1, 9.9), 0.3, 0.12), 'grande': ((2.9, 4.2, 8.4), 0.3, 0.06)}
DEFENDER = {'pequeno': ((0.7, 4.9, 11.6), 0.0, 0.15), 'normal': ((0.6, 4.8, 10.8), 0.0, 0.12), 'grande': ((0.6, 4.8, 8.8), 0.0, 0.05)}
GOLPE = {'pequeno': ((3.8, 3.8, 9.8), 0.6, 0.1), 'normal': ((3.8, 3.8, 9.5), 0.6, 0.1), 'grande': ((3.8, 3.9, 8.6), 0.6, 0.04)}   # mas apartado, la mano no llegaba al asa


# defendiendo, la espada ATRAS, al costado y lista: por delante la mano pisaba el escudo
ESPADA_DEFENSA = dict(brazo_d=0.25, codo_d=-1.2, abre_d=0.25, gira_d=0.7, muneca=-0.05)


def _mezcla(a, b, k):
    return colocar(V(a[0]) * (1 - k) + V(b[0]) * k, a[1] * (1 - k) + b[1] * k, a[2] * (1 - k) + b[2] * k)


def en_guardia(t):
    return dict(escudo_T=_mezcla(GUARDIA[t], GUARDIA[t], 0), adelanta_i=1.0)


def en_ataque(t, f):
    # se aparta a su lado mientras pasa el tajo y vuelve a taparle
    k = tramos(f, [(0.0, 0.0), (0.28, 0.6), (0.45, 1.0), (0.66, 1.0), (1.0, 0.0)])
    return dict(escudo_T=_mezcla(GUARDIA[t], GOLPE[t], k), adelanta_i=1.0)


def en_defensa(t, f):
    # delante del todo; al respirar el escudo va un fotograma por detras del pecho, como el arma en defender
    baja = lambda u: 0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * u))
    c, g, i = DEFENDER[t]
    return dict(escudo_T=colocar(V(c) + V((0, 0, baja(f) - baja(f - 0.125))), g, i), adelanta_i=1.0)


def hueso(X, p, mano):
    if p.get('escudo_T') is not None:
        return comp(X['torso'], p['escudo_T'])
    # colgado: pegado al antebrazo por fuera, la cara hacia la izquierda del personaje
    return comp(X['antebrazo_i'], (rz(-math.pi / 2), mano(1) + V((1.45, 0.0, 1.0 if tam(p['arma']) != 'grande' else 1.9))))


_REF = {}


def agarrar(p, huesos, mano, puntos_brazo, no_pisar, resolver):
    """La mano izquierda al asa. Parte siempre de la postura de guardia (sin espasmos en el codo)."""
    t = tam(p['arma'])
    asa = lambda X: aplica(X['escudo'], ASA)
    lam = lambda X: aplica(X['antebrazo_i'], mano(1))
    pts = lambda X: puntos_brazo(X, 1)
    if t not in _REF:
        q = dict(p, giro=0.0, inclina=0.0, respira=0.0, **en_guardia(t))
        resolver(q, huesos, asa, lam, pts, no_pisar, lado='i')
        _REF[t] = tuple(q[c + '_i'] for c in ('brazo', 'abre', 'codo', 'gira'))
    resolver(p, huesos, asa, lam, pts, no_pisar, lado='i', preferido=_REF[t], extra=lambda X: _detras(X, pts(X), t))


# (24/12, el jefe: "el brazo atraviesa un poco el escudo") con el escudo bajo o apartado, el codo quedaba pegado por detras de
# la chapa y asomaba por delante. El codo y el antebrazo (no la mano, que va al asa), por DETRAS de la chapa con su grueso.
DETRAS = -1.2


def _dentro(pol, x, z):
    dentro = False
    j = len(pol) - 1
    for i in range(len(pol)):
        (xi, zi), (xj, zj) = pol[i], pol[j]
        if (zi > z) != (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi + 1e-12) + xi:
            dentro = not dentro
        j = i
    return dentro


def _detras(X, pts, t):
    R, o = X['escudo']
    pol = _silueta(t) * 1.05
    k = 0.0
    for q in pts[:3]:   # el codo y el antebrazo; la muñeca, junto al asa
        v = R.T @ (q - o)
        if v[1] > DETRAS and _dentro(pol, v[0], v[2]):
            k += (v[1] - DETRAS) ** 2
    return 30.0 * k

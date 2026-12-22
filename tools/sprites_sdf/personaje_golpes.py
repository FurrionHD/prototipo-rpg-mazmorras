# ============================================================
#  personaje_golpes.py -- LOS GOLPES DE LAS HABILIDADES del personaje 3D (21/12, pedidos por el jefe): los TAJOS HORIZONTALES
#  (de derecha a izquierda y el reves) y las ESTOCADAS (el estoque, casi todo; la puñalada de la daga, que es pinchar y no
#  cortar). Manda el arma, como en el mandoble: cada clave dice donde esta el puño y hacia donde apunta la hoja, con el cuerpo
#  SIN girar (+Y = el blanco), y las manos la siguen por la IK. La cabeza no deja de mirar al blanco aunque el tronco se tuerza.
#  Clave: (t, puño, angulo de la hoja (0 = al frente, + = a su izquierda), alto de la hoja, giro, inclina, paso (0 guardia, 1 fondo))
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica
from personaje_mandoble import transformada, ADELANTA
from personaje_arco import _al_tronco
import personaje_escudo as escudos
import personaje_piernas as piernas

V = np.array
FONDO = dict(muslo_i=-0.85, rodilla_i=0.75, muslo_d=0.62, rodilla_d=0.12, piernas=0.03)
CARGA = piernas.CARGA


def _espejo_piernas(d):
    return {k[:-1] + {'i': 'd', 'd': 'i'}[k[-1]] if k[-2:] in ('_i', '_d') else k: v for k, v in d.items()}


# ---------- LAS GUARDIAS PROPIAS ----------
ESTOQUE = ((-1.8, 4.9, 10.9), 0.05, 0.16, -0.55)      # de perfil, el brazo del arma delante y la hoja al frente
DAGA = ((-1.3, 4.5, 10.8), 0.75, 0.3, -0.12)
ATRAS_I = dict(brazo_i=0.75, abre_i=0.75, codo_i=-1.0)   # la izquierda, atras y en alto: el equilibrio del esgrimista

_G1 = ((-1.8, 4.6, 10.9), 0.3, 0.6)                      # la espada de una mano
_G2 = ((-0.2, 4.2, 11.0), -0.95, 1.1)                    # el mandoble


def _tajo(g, carga, medio, fin, giros):
    return [(0.0, *g, 0.0, 0.0, 0.0), (0.3, *carga, giros[0], -0.05, -1.0), (0.42, *medio[0], giros[0] * 0.4, 0.08, 0.4),
            (0.5, *medio[1], giros[1] * 0.35, 0.14, 1.0), (0.6, *fin, giros[1], 0.16, 1.0), (0.72, *fin, giros[1] * 0.95, 0.14, 1.0), (1.0, *g, 0.0, 0.0, 0.0)]


def _estocada(g, giro, atras, delante, hondo=1.0, t=(0.3, 0.5, 0.72)):
    return [(0.0, *g, giro, 0.0, 0.0), (t[0], *atras, giro + 0.6, -0.08, -1.0), (t[1], *delante, giro - 0.5, 0.2 * hondo, hondo),
            (t[2], *delante, giro - 0.5, 0.2 * hondo, hondo), (1.0, *g, giro, 0.0, 0.0)]


HORIZONTAL = _tajo(_G1, ((-4.7, 1.6, 11.8), -2.2, 0.25), (((-4.0, 4.3, 11.4), -1.2, 0.1), ((-1.6, 5.7, 11.0), -0.1, 0.0)), ((1.3, 4.7, 10.7), 1.45, -0.05), (0.6, -0.5))
REVES = _tajo(_G1, ((1.0, 4.5, 11.6), 2.0, 0.3), (((0.0, 5.0, 11.3), 1.1, 0.1), ((-1.8, 5.6, 11.0), 0.1, 0.0)), ((-4.6, 3.6, 10.8), -1.4, -0.05), (-0.5, 0.45))
HORIZONTAL_2 = _tajo(_G2, ((-2.2, 3.7, 11.6), -2.0, 0.25), (((-1.5, 4.6, 11.4), -1.1, 0.1), ((-0.1, 5.0, 11.0), -0.05, 0.0)), ((1.5, 4.2, 10.7), 1.5, -0.05), (0.6, -0.6))
REVES_2 = _tajo(_G2, ((1.4, 4.2, 11.6), 2.0, 0.3), (((0.9, 4.7, 11.3), 1.1, 0.1), ((-0.2, 5.0, 11.0), 0.0, 0.0)), ((-2.0, 4.0, 10.8), -1.5, -0.05), (-0.6, 0.6))
CLAVES = {
    # las dos espadas a la vez, de fuera a dentro, en tijera: cada una a su altura
    'horizontal': {'una': HORIZONTAL, 'dos': HORIZONTAL_2,
                   'dual': _tajo(((-2.0, 4.4, 11.2), 0.0, 0.7), ((-4.7, 1.6, 12.0), -2.2, 0.3), (((-4.0, 4.3, 11.8), -1.2, 0.1), ((-2.6, 5.2, 11.6), -0.2, 0.0)), ((-1.6, 4.9, 11.6), 0.95, 0.0), (0.0, 0.0))},
    'reves': {'una': REVES, 'dos': REVES_2},
    'estocada': {'una': _estocada(_G1, 0.0, ((-3.7, 0.9, 10.6), 0.05, 0.05), ((-1.6, 7.0, 11.4), 0.0, 0.0)),
                 'daga': _estocada(DAGA[:3], DAGA[3], ((-3.7, 0.9, 10.2), 0.05, 0.0), ((-1.4, 7.0, 11.2), 0.0, 0.06)),
                 'estoque': _estocada(ESTOQUE[:3], ESTOQUE[3], ((-3.4, 2.2, 11.3), 0.03, 0.03), ((-1.6, 7.7, 11.7), 0.0, 0.0)),
                 'dos': _estocada(_G2, 0.0, ((-2.0, 3.0, 10.9), 0.0, 0.05), ((-0.4, 5.6, 11.4), 0.0, 0.0))},
    'honda': {'estoque': _estocada(ESTOQUE[:3], ESTOQUE[3], ((-3.7, 0.9, 11.4), 0.03, 0.03), ((-1.5, 8.0, 11.6), 0.0, -0.02), 1.35, (0.36, 0.54, 0.84))},
    'pinchazo': {'estoque': [(0.0, *ESTOQUE, 0.0, 0.0), (0.25, (-2.4, 3.9, 11.1), 0.03, 0.08, -0.4, 0.0, 0.0), (0.45, (-1.6, 7.0, 11.4), 0.0, 0.0, -0.85, 0.12, 0.25),
                             (0.6, (-1.6, 7.0, 11.4), 0.0, 0.0, -0.85, 0.1, 0.25), (1.0, *ESTOQUE, 0.0, 0.0)]},
}
_e = CLAVES['estocada']['estoque']
# la finta: amaga a medio camino, se recoge, y la de verdad
CLAVES['finta'] = {'estoque': [(0.0, *ESTOQUE, 0.0, 0.0), (0.16, (-1.7, 6.1, 11.2), 0.25, 0.1, -0.8, 0.1, 0.45), (0.24, (-1.7, 6.1, 11.2), 0.25, 0.1, -0.8, 0.1, 0.45)]
                   + [(0.38 + 0.62 * (k[0] - 0.3) / 0.7, *k[1:]) for k in _e[1:]]}
FOTOGRAMAS = {'horizontal': 12, 'reves': 12, 'estocada': 10, 'honda': 12, 'pinchazo': 8, 'finta': 14}


def familia(arma):
    a = arma.split('_')[0]
    return a if a in ('daga', 'estoque') else escudos.base(arma)


def tiene(nombre, arma):
    return _claves(nombre, arma) is not None


def _claves(nombre, arma):
    d = CLAVES[nombre]
    f = familia(arma)
    return d.get(f, d.get('una') if f in ('daga', 'dual') and nombre != 'horizontal' else HORIZONTAL if nombre == 'horizontal' and f == 'daga' else None)


def _hoja(a, z):
    return (math.sin(a), math.cos(a), z)


def _coloca(p, puno, a, z, m):
    return _al_tronco(p, transformada(puno, _hoja(a, z), m))


def _agarra(p, n, s, hueso, ik, preferido=(-0.75, 0.1, -0.7, 0.0)):
    huesos, mano, puntos, no_pisar, resolver = ik
    resolver(p, huesos, lambda Y: aplica(Y[hueso], mano(s)), lambda Y: aplica(Y['antebrazo_' + n], mano(s)), lambda Y: puntos(Y, s),
             no_pisar, lado=n, preferido=preferido)


def _pose(arma, v, POSE, ik):
    """v = (puño, angulo, alto, giro, inclina, paso)."""
    puno, a, z, giro, inclina, k = v
    esgrima = familia(arma) == 'estoque'
    base = {c: piernas.GUARDIA[c] + (((FONDO if k > 0 else CARGA)[c]) - piernas.GUARDIA[c]) * abs(k) for c in piernas.GUARDIA}
    if esgrima:   # el esgrimista lleva delante el pie del arma
        base = _espejo_piernas(base)
    p = POSE(giro=giro, mira=giro, inclina=inclina, **base)
    mano = ik[1]
    p['espada_T'] = _coloca(p, puno, a, z, mano(-1))
    t, f = escudos.tam(arma), familia(arma)
    if f == 'dos':
        p.update(ADELANTA)
        return p   # las dos manos, las pone huesos() (personaje_mandoble.agarrar)
    p['adelanta_d'] = 1.0
    p['_ik'] = True
    p['_codo_abajo_d'] = familia(arma) == 'estoque'   # (22/12) el codo abajo (personaje_brazo_ik)
    _agarra(p, 'd', -1, 'espada', ik)
    if f == 'dual':
        p['adelanta_i'] = 1.0
        q = (-puno[0], puno[1], puno[2] - 1.5 * min(1.0, max(0.0, k)))   # la izquierda, mas baja: que no se crucen
        p['espada_i_T'] = _coloca(p, q, -a, z, mano(1))
        _agarra(p, 'i', 1, 'espada_i', ik)
    elif esgrima:
        w = min(max(k, 0.0), 1.0)
        fin = dict(brazo_i=1.0, abre_i=0.6, codo_i=-0.15)   # al tirarse a fondo se estira atras
        p.update({c: ATRAS_I[c] * (1 - w) + fin[c] * w for c in fin})
    elif not t:
        p.update(brazo_i=-0.35 + 0.9 * max(k, 0.0) * 0.8, abre_i=0.25 + 0.15 * abs(k), codo_i=-0.7 + 0.3 * max(k, 0.0))
    return p


def _en(claves, t):
    c = lambda f: tramos(t, [(k[0], f(k)) for k in claves])
    return (V([c(lambda k, j=j: k[1][j]) for j in range(3)]),) + tuple(c(lambda k, j=j: k[j]) for j in (2, 3, 4, 5, 6))


def _de_la_guardia(X, m):
    """El puño y la hoja de la guardia de verdad: el golpe sale de ella y vuelve a ella (si no, da un salto)."""
    q = X['raiz'][0].T @ (aplica(X['espada'], m) - X['raiz'][1])
    h = X['raiz'][0].T @ X['espada'][0] @ V((0.0, 1.0, 0.0))
    return q, math.atan2(h[0], h[1]), float(h[2] / max(math.hypot(h[0], h[1]), 0.15))


def golpe(nombre, arma, t, POSE, ik, X_guardia=None):
    c = _claves(nombre, arma)
    if X_guardia is not None and familia(arma) in ('una', 'dual', 'dos'):
        g = _de_la_guardia(X_guardia, ik[1](-1))
        c = [(k[0], *g, *k[4:]) if k[0] in (0.0, 1.0) else k for k in c]
    v = _en(c, t)
    if escudos.tam(arma):   # con escudo el tajo no cruza al otro lado (lo atravesaria): acaba delante y el tronco gira menos
        q = V((min(v[0][0], -1.9), v[0][1], v[0][2]))
        v = (q, min(v[1], 0.55), v[2], v[3] * 0.4, *v[4:])
    p = _pose(arma, v, POSE, ik)
    if escudos.tam(arma):
        p.update(escudos.en_ataque(escudos.tam(arma), t))
    return p


def guardia(arma, t, POSE, ik):
    g = ESTOQUE if familia(arma) == 'estoque' else DAGA
    p = _pose(arma, (*g, 0.0, 0.0), POSE, ik)
    p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    if escudos.tam(arma):
        p.update(escudos.en_guardia(escudos.tam(arma)))
    return p

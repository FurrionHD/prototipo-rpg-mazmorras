# ============================================================
#  personaje_punos.py -- LOS PUÑOS (24/12): sin arma, solo lo basico (no tiene habilidades propias). Lo llama
#  personaje_prueba_sdf.py en la guardia, el ataque, defender y sacar el arma. Hablado con el jefe:
#    guardia    los dos puños en alto delante de la cara, como en boxeo, un poco de lado y botando suave
#    atacar     un uno-dos: directo corto con la izquierda y otro fuerte con la derecha girando la cadera
#               (con escudo, solo el de la derecha, con el escudo delante)
#    defender   los antebrazos juntos delante de la cara, encogido
#    desenvainar  no hay arma: se pone en guardia haciendo crujir los nudillos
#  Las manos van por IK a cada puño (como los golpes de personaje_golpes.py): 'espada' y 'espada_i' son solo el sitio del
#  puño, no se pinta nada. Puño: (x, y, z) en unidades del modelo, -x la derecha del muñeco, +y delante.
# ============================================================
import math
import numpy as np
import personaje_golpes as golpes
import personaje_piernas as piernas
import personaje_escudo as escudos
import personaje_vida as vida
from sdf_comun import tramos, aplica

V = lambda *a: np.array(a, dtype=float)
ARMAS = ('punos', 'punos_pequeno', 'punos_normal', 'punos_grande')

G_D = V(-1.7, 4.4, 14.4)   # la guardia: la derecha atras, junto a la barbilla
G_I = V(1.6, 5.0, 14.6)    # la izquierda un poco mas adelante
PUNO_A, PUNO_Z = 0.0, 0.5  # el puño mirando adelante y un poco arriba


def es(arma):
    return arma in ARMAS


def _pon(p, puno, s, ik, a=PUNO_A, z=PUNO_Z):
    n, hueso = ('d', 'espada') if s < 0 else ('i', 'espada_i')
    p[hueso + '_T'] = golpes._coloca(p, tuple(puno), a, z, ik[1](s))
    p['adelanta_' + n] = 1.0
    golpes._agarra(p, n, s, hueso, ik)


def _cuerpo(POSE, giro, inclina, k, sube=0.0):
    base = {c: piernas.GUARDIA[c] + ((golpes.FONDO if k > 0 else golpes.CARGA)[c] - piernas.GUARDIA[c]) * abs(k) for c in piernas.GUARDIA}
    p = POSE(giro=giro, mira=giro, inclina=inclina, **base)
    p['sube'] = p.get('sube', 0.0) + sube
    p['_ik'] = True
    return p


def _manos(p, arma, d, i, ik, a_i=PUNO_A, z_i=PUNO_Z, a_d=PUNO_A, z_d=PUNO_Z):
    _pon(p, d, -1, ik, a_d, z_d)
    if escudos.tam(arma):
        return
    _pon(p, i, 1, ik, a_i, z_i)


def guardia(arma, t, POSE, ik):
    bota = math.sin(2 * math.pi * t)
    p = _cuerpo(POSE, 0.12, 0.05, 0.0, sube=-0.12 * abs(bota))
    _manos(p, arma, G_D + V(0, 0, 0.15 * bota), G_I + V(0, 0, 0.15 * bota), ik)
    if escudos.tam(arma):
        p.update(escudos.en_guardia(escudos.tam(arma)))
    return p


# EL UNO-DOS: (t, derecha, izquierda, (giro, inclina, paso))
UNO_DOS = [(0.0, G_D, G_I, (0.12, 0.05, 0.0)),
           (0.12, G_D, G_I + V(0.0, -0.4, -0.2), (0.18, 0.05, -0.2)),          # se carga un poco
           (0.22, G_D, V(1.3, 7.5, 14.2), (0.25, 0.1, 0.4)),                    # el directo de la izquierda (brazo casi estirado)
           (0.32, G_D, G_I, (0.12, 0.05, 0.1)),
           (0.4, G_D + V(0.0, -0.5, -0.2), G_I, (0.25, 0.05, -0.2)),          # carga la derecha
           (0.52, V(-0.4, 7.8, 14.2), G_I + V(0.3, 0.2, 0.2), (-0.35, 0.18, 0.8)),   # la derecha fuerte, girando la cadera
           (0.64, V(-0.4, 7.8, 14.2), G_I + V(0.3, 0.2, 0.2), (-0.35, 0.18, 0.8)),
           (0.88, G_D, G_I, (0.12, 0.05, 0.0)), (1.0, G_D, G_I, (0.12, 0.05, 0.0))]
# CON ESCUDO: solo el de la derecha
SOLO_D = [(0.0, G_D, G_I, (0.12, 0.05, 0.0)), (0.22, G_D + V(0.0, -0.6, -0.2), G_I, (0.25, 0.05, -0.2)),
          (0.4, V(-0.4, 7.8, 14.2), G_I, (-0.35, 0.18, 0.8)), (0.56, V(-0.4, 7.8, 14.2), G_I, (-0.35, 0.18, 0.8)),
          (0.84, G_D, G_I, (0.12, 0.05, 0.0)), (1.0, G_D, G_I, (0.12, 0.05, 0.0))]


def _en(claves, t):
    v = lambda f: tramos(t, [(k[0], f(k)) for k in claves])
    d = V(*[v(lambda k, j=j: k[1][j]) for j in range(3)])
    i = V(*[v(lambda k, j=j: k[2][j]) for j in range(3)])
    return d, i, tuple(v(lambda k, j=j: k[3][j]) for j in range(3))


def atacar(arma, t, POSE, ik):
    d, i, (giro, inclina, k) = _en(SOLO_D if escudos.tam(arma) else UNO_DOS, t)
    p = _cuerpo(POSE, giro, inclina, k)
    _manos(p, arma, d, i, ik)
    if escudos.tam(arma):
        p.update(escudos.en_ataque(escudos.tam(arma), t))
    return p


def defender(arma, t, POSE, ik):
    resp = 0.5 - 0.5 * math.cos(2 * math.pi * t)
    p = _cuerpo(POSE, 0.0, 0.16, -0.3, sube=-0.25)
    p['respira'] = -0.36 * resp
    # los antebrazos juntos delante de la cara: los puños arriba, mirando al cielo
    _manos(p, arma, V(-1.2, 6.0, 15.6), V(1.2, 6.0, 15.6), ik, z_i=2.5, z_d=2.5)
    return p


# SACAR EL ARMA: de estar quieto, junta las manos delante del pecho, cruje los nudillos y sube a la guardia
def desenvainar(arma, t, POSE, ik, huesos):
    q = POSE(**vida.quieto(0.0))
    X = huesos(q)
    R, o = X['raiz']
    rd = R.T @ (aplica(X['antebrazo_d'], ik[1](-1)) - o)
    ri = R.T @ (aplica(X['antebrazo_i'], ik[1](1)) - o)
    junta_d, junta_i = V(-0.5, 3.6, 11.4), V(0.5, 3.6, 11.4)
    cruje = 0.25 * math.sin(2 * math.pi * 3.0 * max(0.0, min(1.0, (t - 0.3) / 0.3)))   # tres crujidos
    claves = [(0.0, rd, ri), (0.3, junta_d, junta_i), (0.6, junta_d, junta_i), (0.9, G_D, G_I), (1.0, G_D, G_I)]
    v = lambda f: tramos(t, [(k[0], f(k)) for k in claves])
    d = V(*[v(lambda k, j=j: k[1][j]) for j in range(3)])
    i = V(*[v(lambda k, j=j: k[2][j]) for j in range(3)])
    w = max(0.0, min(1.0, (t - 0.55) / 0.35))
    p = _cuerpo(POSE, 0.12 * w, 0.05 * w, 0.0)
    for c in vida.QUIETO:
        p[c] = vida.QUIETO[c] * (1 - w) + p.get(c, 0.0) * w
    if 0.3 < t < 0.6:
        d = d + V(0.0, 0.0, cruje)
        i = i - V(0.0, 0.0, cruje)
    _manos(p, arma, d, i, ik, z_i=0.5 + 1.5 * (1 - w), z_d=0.5 + 1.5 * (1 - w))
    if escudos.tam(arma):
        p.update(escudos.en_guardia(escudos.tam(arma)))
    return p

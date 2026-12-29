# ============================================================
#  personaje_imbuir_tiro.py -- EL GESTO DE ACTIVAR LAS IMBUICIONES CON EL ARCO Y LA BALLESTA (25/12)
#  (las de una y dos manos, en personaje_imbuir.py). Mientras dura, recita (la boca).
#  - 'imbuir' (los FILOS): ARCO, la mano de la cuerda va al puño del arco y se desliza por la pala de arriba hasta la punta;
#    BALLESTA, la mano va al canal y se desliza por el virote montado hasta la punta.
#  - 'manto' (los MANTOS): el arma baja con la otra mano, el puño libre al pecho y el brazo se abre sacando pecho.
# ============================================================
import numpy as np
import personaje_arco as arco
import personaje_arco_hab as arco_hab
import personaje_ballesta as bal
import personaje_cargar_untar as cu
from personaje_imbuir import FOTOGRAMAS, MS, HABLA

V = np.array
ARMAS = ('arco', 'ballesta')


def _recita(p, nombre, t):
    if 0.15 < t < 0.85:
        p['boca'] = HABLA[int(t * (FOTOGRAMAS[nombre] - 1) / 1.5) % len(HABLA)]
        if nombre == 'manto':
            p['respira'] = p.get('respira', 0.0) - 0.4
    return p


def _pose_arco(nombre, t, POSE, ik):
    arco.guardia(0.0, POSE, *ik)
    p = arco._base(POSE, 0.12)
    baja = nombre == 'manto'
    arco._arco_en(p, [cu._kv(t, (0.0, 0.16, 0.86, 1.0), (g, b, b, g)) for g, b in zip(arco_hab.G, arco_hab.BAJA if baja else arco_hab.G)])
    R, o = p['arco_T']
    en_arco = lambda q: R @ V(q, dtype=float) + o
    cuerda = en_arco((0.0, -arco.CURVA, 0.0))
    p['flecha'] = False
    if nombre == 'imbuir':   # la palma por la pala de arriba, del puño a la punta (por fuera del arco)
        puno = en_arco((0.0, -0.9, 0.9))
        pala = en_arco((0.0, -0.95 * arco.CURVA - 0.5, 1.0 * arco.MEDIO))   # hasta la punta de la pala
        der = cu._kv(t, (0.0, 0.2, 0.3, 0.7, 0.82, 1.0), (cuerda, puno, puno, pala, pala, cuerda))
    else:
        pecho, abre = cu._al(p, (-1.0, 3.0, 11.6)), cu._al(p, (-4.8, 3.6, 13.0))
        der = cu._kv(t, (0.0, 0.25, 0.42, 0.6, 0.85, 1.0), (cuerda, pecho, pecho, abre, abre, cuerda))
    arco._manos(p, *ik, derecha=der)
    return _recita(p, nombre, t)


def _pose_ballesta(nombre, t, POSE, ik):
    bal.referencia(POSE, *ik)
    p = bal.base(POSE, 0.2)
    bal._en(p, bal.G)
    p['tensa'] = 1.0
    p['virotes'] = 1; p['cabeza'] = 'punta'; p['grueso'] = 1.0; p['cargada'] = True
    grip = bal.en_tronco(p, bal.GRIP_D)
    if nombre == 'imbuir':   # la palma por el virote montado, del canal a la punta (por encima)
        canal = bal.en_tronco(p, bal.NUEZ + V((0.0, 0.8, 1.2)))
        punta = bal.en_tronco(p, bal.NUEZ + V((0.0, bal.LARGO_V - 0.6, 1.2)))
        der = cu._kv(t, (0.0, 0.2, 0.3, 0.7, 0.82, 1.0), (grip, canal, canal, punta, punta, grip))
    else:
        pecho, abre = cu._al(p, (-1.0, 3.0, 11.6)), cu._al(p, (-4.8, 3.6, 13.0))
        der = cu._kv(t, (0.0, 0.25, 0.42, 0.6, 0.85, 1.0), (grip, pecho, pecho, abre, abre, grip))
    bal.manos(p, *ik, derecha=der)
    return _recita(p, nombre, t)


def registrar(arma, ANIMS, hacer_arco, hacer_ballesta):
    if arma in ARMAS:
        hacer = hacer_arco if arma == 'arco' else hacer_ballesta
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))


def pose(arma, nombre, t, POSE, *ik):
    return (_pose_arco if arma == 'arco' else _pose_ballesta)(nombre, t, POSE, ik)

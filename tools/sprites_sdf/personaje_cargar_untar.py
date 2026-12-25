# ============================================================
#  personaje_cargar_untar.py -- CARGAR y UNTAR con el ARCO y la BALLESTA (25/12, el jefe: "no tenemos animacion de activar
#  los pernos ni las flechas especiales ni las de poner los viales"). Las dos son preparaciones (no gastan energia ni
#  acaban el turno). La mano IZQUIERDA sigue con el arma; todo lo hace la DERECHA.
#    cargar  ARCO: baja el arco, saca de la bolsa del cinto un puñado de flechas (punta abajo), las lleva por fuera de la
#            cabeza al carcaj, las mete y les da dos palmadas. BALLESTA: saca el virote del canal, lo guarda en la bolsa,
#            saca el especial, lo pone en el canal y le da dos palmadas al tablero.
#    untar   saca el frasco del cinto, lo destapa con el pulgar y lo vierte: con el arco DENTRO del carcaj (el veneno baja a
#            las puntas), con la ballesta sobre la punta del virote montado. Lo guarda y vuelve a la guardia.
#  La bolsa (cuero, delante a la derecha del cinto) y el frasco solo salen en estas dos.
#  Lo que brilla (el material, el frasco) es efecto: va aparte, con los efectos del arco y la ballesta.
# ============================================================
import numpy as np
import personaje_arco as arco
import personaje_arco_hab as arco_hab
import personaje_ballesta as bal
from sdf_comun import tramos, aplica, comp, sd_elipsoide, sd_cono, sd_caja

V = np.array
FOTOGRAMAS = {'cargar': 34, 'untar': 34}
MS = {n: 70 for n in FOTOGRAMAS}
BOLSA = V((-2.9, 1.7, 8.5))          # la bolsa, en el cuerpo sin girar: delante a la derecha del cinto
ARMAS = ('arco', 'ballesta')


def _k(t, T, v):
    return tramos(t, list(zip(T, v)))


def _kv(t, T, v):
    return V([_k(t, T, [V(q, dtype=float)[j] for q in v]) for j in range(3)])


def _al(p, q):
    return arco._al_tronco(p, (np.eye(3), V(q, dtype=float)))[1]


def _mano_en_tronco(p, ik):
    huesos_, mano = ik[0], ik[1]
    X = huesos_(p)
    return X['torso'][0].T @ (aplica(X['antebrazo_d'], mano(-1)) - X['torso'][1])


def _frasco(p, ik, arriba, tapon):
    """El frasco en la mano derecha: su cuello hacia 'arriba' (en el tronco)."""
    o = _mano_en_tronco(p, ik)
    p['frasco_dT'] = arco._marco(o, arriba, (0.0, 1.0, 0.0) if abs(arco._u(arriba)[1]) < 0.9 else (1.0, 0.0, 0.0))
    p['frasco_tapon'] = tapon


def _vierte(t, t0, t1):
    """0 derecho, 1 boca abajo: se inclina, sacude dos veces y se endereza."""
    if t < t0 or t > t1:
        return 0.0
    u = (t - t0) / (t1 - t0)
    return min(u / 0.2, 1.0, (1.0 - u) / 0.2) * (0.85 + 0.15 * np.sin(4 * np.pi * u))


# ---------- EL ARCO ----------
def _pose_arco(nombre, t, POSE, ik):
    arco.guardia(0.0, POSE, *ik)   # la referencia de los brazos
    p = arco._base(POSE, 0.12)
    arco._arco_en(p, [_kv(t, (0.0, 0.14, 0.88, 1.0), (g, b, b, g)) for g, b in zip(arco_hab.G, arco_hab.BAJA)])
    p['bolsa'] = True
    a, d = arco.CARCAJ
    boca = a - d * 1.3
    encima = boca + V((-0.7, 0.5, 1.2))
    rodea = arco_hab.RODEA
    cuerda = p['arco_T'][0] @ V((0.0, -arco.CURVA, 0.0)) + p['arco_T'][1]
    bolsa = _al(p, BOLSA)
    pecho = _al(p, (-1.4, 3.2, 11.2))
    if nombre == 'cargar':
        T = (0.0, 0.16, 0.24, 0.36, 0.48, 0.58, 0.64, 0.7, 0.75, 0.8, 0.84, 0.92, 1.0)
        der = _kv(t, T, (cuerda, bolsa, bolsa, _al(p, (-3.4, 1.4, 11.5)), rodea, encima, boca,
                         boca + V((-0.4, 0.3, 0.9)), boca, boca + V((-0.4, 0.3, 0.9)), boca, rodea, cuerda))
        arco._manos(p, *ik, derecha=der)
        if 0.2 <= t < 0.66:   # el puñado, punta abajo: de la bolsa al carcaj
            o = _mano_en_tronco(p, ik)
            f = arco._u(_kv(t, (0.2, 0.36, 0.58, 0.66), ((0.1, 0.3, -0.95), (0.3, -0.2, -0.9), d, d)))
            p['flecha'] = True
            p['manojo'] = 5
            p['flecha_T'] = arco._marco(o, f, (0.0, 0.3, 1.0) if abs(f[2]) < 0.9 else (0.0, 1.0, 0.0))
        else:
            p['flecha'] = False
        return p
    # untar
    fuera = _al(p, (-4.6, 1.6, 12.0))   # (a la bolsa por fuera: por dentro el brazo se metia en el cuerpo)
    T = (0.0, 0.08, 0.14, 0.28, 0.42, 0.52, 0.6, 0.78, 0.84, 0.94, 1.0)
    der = _kv(t, T, (cuerda, fuera, bolsa, pecho, pecho, rodea, encima, encima, rodea, bolsa, cuerda))
    if 0.34 < t < 0.42:   # destapa con el pulgar: un tironcito
        der = der + V((0.0, 0.0, 0.25 * np.sin(np.pi * (t - 0.34) / 0.08)))
    arco._manos(p, *ik, derecha=der)
    p['flecha'] = False
    if 0.16 <= t < 0.93:
        k = _vierte(t, 0.6, 0.8)
        _frasco(p, ik, arco._u(V((0.0, 0.0, 1.0)) * (1 - k) + d * k), t < 0.4)
    return p


# ---------- LA BALLESTA ----------
def _pose_ballesta(nombre, t, POSE, ik):
    bal.referencia(POSE, *ik)
    p = bal.base(POSE, 0.2)
    bal._en(p, bal.G)
    p['tensa'] = 1.0
    p['bolsa'] = True
    p['virotes'] = 1; p['cabeza'] = 'punta'; p['grueso'] = 1.0
    grip = bal.en_tronco(p, bal.GRIP_D)
    canal = bal.en_tronco(p, bal.NUEZ + V((0.0, 1.5, 0.6)))
    punta = bal.en_tronco(p, bal.NUEZ + V((0.0, bal.LARGO_V, 0.4)))
    tablero = bal.en_tronco(p, (0.0, 2.8, 1.2))
    bolsa = _al(p, BOLSA)
    pecho = _al(p, (-1.4, 3.2, 11.2))
    apunta = bal.arco._u(V(bal.G[1]))
    if nombre == 'cargar':
        T = (0.0, 0.14, 0.18, 0.34, 0.42, 0.46, 0.64, 0.68, 0.74, 0.79, 0.84, 0.92, 1.0)
        der = _kv(t, T, (grip, canal, canal, bolsa, bolsa, bolsa, canal, canal,
                         tablero, tablero + V((0.0, 0.0, 0.9)), tablero, tablero + V((0.0, 0.0, 0.6)), grip))
        bal.manos(p, *ik, derecha=der)
        p['cargada'] = t < 0.17 or t >= 0.66
        if 0.17 <= t < 0.36:   # el del canal, a la bolsa
            bal.lleva_virote(p, 1.0 - 0.6 * (t - 0.17) / 0.19, ik[0], ik[1], apunta)
        elif 0.44 <= t < 0.66:   # el especial, de la bolsa al canal
            bal.lleva_virote(p, 0.4 + 0.6 * (t - 0.44) / 0.22, ik[0], ik[1], apunta)
        return p
    # untar
    p['cargada'] = True
    encima = punta + V((0.0, -0.4, 2.4))
    T = (0.0, 0.14, 0.28, 0.42, 0.54, 0.76, 0.84, 0.94, 1.0)
    der = _kv(t, T, (grip, bolsa, pecho, pecho, encima, encima, pecho, bolsa, grip))
    if 0.34 < t < 0.42:
        der = der + V((0.0, 0.0, 0.25 * np.sin(np.pi * (t - 0.34) / 0.08)))
    bal.manos(p, *ik, derecha=der)
    if 0.16 <= t < 0.93:
        k = _vierte(t, 0.56, 0.76)
        _frasco(p, ik, arco._u(V((0.0, 0.0, 1.0)) * (1 - k) + V((0.0, 0.35, -1.0)) * k), t < 0.4)
    return p


# ---------- LOS HUESOS Y LAS PIEZAS ----------
def huesos(X, p):
    if p.get('frasco_dT') is not None:
        X['frasco_d'] = comp(X['torso'], p['frasco_dT'])


def poner(e, p):
    if p.get('bolsa'):
        e.add(lambda P: sd_caja(P, BOLSA, (V((1.0, 0, 0)), V((0, 1.0, 0)), V((0, 0, 1.0))), V((0.75, 0.5, 0.85)), 0.25),
              'cuero', 0.0, 'bolsa', 'raiz')   # en las caderas (el cinto no gira con el pecho)
    if p.get('frasco_dT') is None:
        return
    e.add(lambda P: sd_elipsoide(P, V((0.0, 0.3, 0.0)), V((1.0, 1.15, 1.0))), 'frasco_veneno', 0.0, 'frasco', 'frasco_d')
    e.add(lambda P: sd_cono(P, V((0.0, 1.2, 0.0)), V((0.0, 1.95, 0.0)), 0.45, 0.34), 'frasco_cuello', 0.0, 'frasco', 'frasco_d')
    if p.get('frasco_tapon'):
        e.add(lambda P: sd_elipsoide(P, V((0.0, 2.05, 0.0)), V((0.42, 0.28, 0.42))), 'mango', 0.0, 'frasco', 'frasco_d')


def registrar(arma, ANIMS, hacer_arco, hacer_ballesta):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        hacer = hacer_arco if arma == 'arco' else hacer_ballesta
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))


def pose(arma, nombre, t, POSE, *ik):
    return (_pose_arco if arma == 'arco' else _pose_ballesta)(nombre, t, POSE, ik)

# ============================================================
#  personaje_ballesta_hab.py -- LOS DISPAROS DE LA BALLESTA (25/12, hablado con el jefe):
#    atacar     apunta, dispara (retroceso) y recarga: la punta al suelo, tira de la cuerda, coge un virote y lo pone
#    pesado     Virote pesado: un virote gordo; aguanta temblando y el retroceso le echa MUY atras
#    perno      Perno de impacto: el perno de cabeza roma, retroceso fuerte
#    clavo      Virote de clavo: apunta bajo, a la pierna; el virote con garfios
#    andanada   Andanada: tres virotes a la vez en abanico; retroceso grande
#    recarga    Recarga rapida (25/12, el jefe: "ya recargas al terminar el disparo"): NO recarga; se PLANTA con un pisoton
#               (levanta el pie, lo clava abierto y bajo, polvo del suelo), se encaja la culata de golpe y apunta firme
#  EL RETROCESO (el jefe: "que sea real y te empuje para atras; el pesado y la andanada mas"): 'retro' = lo que se va el
#  cuerpo entero atras al disparar (1 = 3,45 px; el jefe: el pesado unos 25 px, = 7,2), y vuelve al final (el GIF da la vuelta).
# ============================================================
import math
import numpy as np
import personaje_ballesta as bal
import personaje_piernas as piernas

V = np.array
# disparo: 'apunta' (llega al blanco), 'suelta'; recarga: de 'rec' a 1; 'mira' el marco al apuntar
_B = dict(apunta=0.2, suelta=0.3, rec=0.42, mira=bal.A, retro=1.6, kick=0.25, tiembla=0.0, virotes=1, cabeza='punta', grueso=1.0,
          tira=1.0, inclina=0.0)
HAB = {'atacar': dict(_B),
       'pesado': dict(_B, apunta=0.22, suelta=0.42, rec=0.55, retro=7.2, kick=0.5, tiembla=0.25, grueso=1.6, tira=1.4, inclina=0.08),
       'perno': dict(_B, suelta=0.34, rec=0.48, retro=4.0, kick=0.4, cabeza='roma'),
       'clavo': dict(_B, suelta=0.34, rec=0.48, mira=bal.BAJO, retro=2.0, kick=0.25, cabeza='garfio'),
       'andanada': dict(_B, apunta=0.22, suelta=0.36, rec=0.5, retro=6.0, kick=0.45, virotes=7),   # (25/12, el jefe: "como los perdigones de una escopeta, pum")
       'recarga': dict(_B, apunta=0.0, suelta=0.0, rec=0.0, mira=bal.G)}
FOTOGRAMAS = {'atacar': 24, 'pesado': 34, 'perno': 26, 'clavo': 26, 'andanada': 30, 'recarga': 26}
MS = {n: 70 for n in FOTOGRAMAS if n != 'atacar'}   # (el atacar va con lo basico)
MS['recarga'] = 60
SE_QUEDAN = ()


def _s(u):
    u = min(max(u, 0.0), 1.0)
    return u * u * (3 - 2 * u)


def avance(s, t):
    """El retroceso del cuerpo entero: atras de golpe al soltar, y vuelve al final."""
    if not s['suelta'] or t < s['suelta']:
        return 0.0
    q = t - s['suelta']
    ida = -s['retro'] * (1.0 - math.exp(-q / 0.035))
    return ida * (1.0 - _s((t - 0.86) / 0.14))


# EL PISOTON de la Recarga rapida: momentos y piernas (guardia, sube el pie, clavado abierto y bajo, aguanta, guardia)
PISA_T = (0.0, 0.2, 0.3, 0.36, 0.84, 1.0)
PISA = (piernas.GUARDIA,
        dict(muslo_i=-0.5, rodilla_i=0.42, muslo_d=-0.35, rodilla_d=1.25, piernas=0.06),
        dict(muslo_i=-0.66, rodilla_i=0.62, muslo_d=0.46, rodilla_d=0.6, piernas=0.2),
        dict(muslo_i=-0.62, rodilla_i=0.58, muslo_d=0.42, rodilla_d=0.56, piernas=0.2),
        dict(muslo_i=-0.62, rodilla_i=0.58, muslo_d=0.42, rodilla_d=0.56, piernas=0.2),
        piernas.GUARDIA)
PISA_GOLPE = 0.3   # el pie toca el suelo (el polvo sale aqui)


def _plantarse(t, POSE, ik):
    pier = {c: bal.arco._k(t, PISA_T, [d.get(c, piernas.GUARDIA[c]) for d in PISA]) for c in piernas.GUARDIA}
    p = bal.base(POSE, 0.2, **pier)
    # el arma: quieta al subir el pie, de golpe al hombro con el pisoton, aguanta firme, a la guardia
    m = [bal._kv(t, (0.0, 0.2, 0.32, 0.84, 1.0), v) for v in zip(bal.G, bal.G, bal.A, bal.A, bal.G)]
    q = t - PISA_GOLPE
    k = math.exp(-q / 0.05) if q > 0 else 0.0   # el golpe del pisoton sacude todo hacia abajo
    m[0] = m[0] + V((0.0, 0.0, -0.35 * k))
    bal._en(p, m)
    p['inclina'] = bal.arco._k(t, (0.0, 0.2, 0.32, 0.84, 1.0), (0.0, -0.06, 0.12, 0.08, 0.0)) + 0.06 * k
    p['tensa'] = 1.0; p['cargada'] = True
    p['virotes'] = 1; p['cabeza'] = 'punta'; p['grueso'] = 1.0
    bal.manos(p, *ik)
    return p


def pose(nombre, t, POSE, *ik):
    s = HAB[nombre]
    bal.referencia(POSE, *ik)
    if nombre == 'recarga':
        return _plantarse(t, POSE, ik)
    ap, su, rec = s['apunta'], s['suelta'], s['rec']
    giro = 0.2 if t < 0.02 or t > 0.98 else (0.2 + 0.25 * _s(t / max(ap, 0.01)) if t < rec else 0.45 - 0.25 * _s((t - rec) / (1 - rec)))
    if nombre == 'recarga':
        giro = 0.2
    p = bal.base(POSE, giro)
    p['inclina'] = s['inclina'] * _s(t / max(ap, 0.01)) if t < su else 0.0
    p['avance'] = avance(s, t)
    p['virotes'] = s['virotes']; p['cabeza'] = s['cabeza']; p['grueso'] = s['grueso']
    # EL ARMA: de la guardia al blanco, aguanta, el culatazo al soltar; luego a recargar y vuelta a la guardia
    if t < rec:
        m = [bal._kv(t, (0.0, max(ap, 0.001), max(su, 0.002), max(rec, 0.003)), v) for v in zip(bal.G, s['mira'], s['mira'], s['mira'])]
        if su and t >= su:   # el culatazo: la punta sube y la culata se clava en el hombro
            q = t - su
            k = s['kick'] * math.exp(-q / 0.06)
            m[1] = m[1] + V((0.0, 0.0, 1.6 * k)); m[0] = m[0] + V((0.0, -1.4 * k, 0.4 * k))
            p['inclina'] -= 0.5 * k
        elif s['tiembla'] and ap < t < su:   # aguanta el tiro gordo: tiembla
            m[0] = m[0] + V((0.0, 0.0, 0.12 * s['tiembla'] * math.sin(2 * math.pi * 11.0 * t)))
        bal._en(p, m)
        p['tensa'] = 1.0 if t < su or not su else 0.0
        p['cargada'] = t < su or not su
        bal.manos(p, *ik)
        return p
    # LA RECARGA (u de 0 a 1): a recargar, la derecha a la cuerda, tira hasta la nuez, al carcaj, pone el virote, a la guardia
    u = (t - rec) / (1.0 - rec)
    m = [bal._kv(u, (0.0, 0.18, 0.8, 1.0), v) for v in zip(s['mira'], bal.RECARGA, bal.RECARGA, bal.G)]
    bal._en(p, m)
    p['inclina'] = 0.1 * s['tira'] * math.sin(math.pi * min(max((u - 0.2) / 0.3, 0.0), 1.0))   # se echa sobre ella al tirar
    tensa = _s((u - 0.28) / 0.22)
    p['tensa'] = tensa
    p['cargada'] = u >= 0.8
    frente = bal.en_tronco(p, (0.0, bal.ARCO_Y - bal.CURVA_SUELTA, 0.6))
    nuez = bal.en_tronco(p, bal.NUEZ + V((0.0, 0.0, 0.3)))
    canal = bal.en_tronco(p, bal.NUEZ + V((0.0, 1.5, 0.6)))
    boca = bal.CARCAJ_V[0] + V((0.0, 0.0, 0.6))
    grip = bal.en_tronco(p, bal.GRIP_D)
    if u >= 0.92:
        bal.manos(p, *ik)
        return p
    der = bal._kv(u, (0.0, 0.2, 0.28, 0.5, 0.56, 0.64, 0.8, 0.92),
                  (grip, frente, frente, nuez, nuez + V((-0.8, -0.5, 0.6)), boca, canal, grip))
    bal.manos(p, *ik, derecha=der)
    if 0.64 <= u < 0.8:
        bal.lleva_virote(p, (u - 0.64) / 0.16, ik[0], ik[1], bal.arco._u(V(bal.RECARGA[1])))
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        if n != 'atacar':
            ANIMS.pop(n, None)
    if arma == 'ballesta':
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))

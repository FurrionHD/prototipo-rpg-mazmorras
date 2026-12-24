# ============================================================
#  personaje_arco_hab.py -- LAS HABILIDADES DEL ARCO del personaje 3D (24/12). Hablado con el jefe:
#    cargado     tensa despacio, el arco se dobla mas que en el basico, aguanta la respiracion (tiembla) y suelta; el
#                retroceso le echa el cuerpo atras
#    perforante  apunta recto y bajo, de perfil, y suelta seco
#    clavadora   rodilla en tierra, apunta al suelo (a los pies del que viene) y suelta
#    lluvia      coge UN PUÑADO de flechas del carcaj y las suelta todas al cielo de una vez (el jefe: que caigan por todo
#                el circulo aunque no den a nadie; eso es del efecto)
#    salto       salta hacia atras y en el aire tensa y dispara antes de caer; salto_dos, con Dos cuerdas: dos flechas
#  Todo como el disparo basico (personaje_arco.py): la izquierda lleva el arco ('arco_T', en el cuerpo SIN girar) y la
#  derecha la cuerda; tras soltar, la derecha va al carcaj y vuelve con la siguiente flecha (en guardia siempre la tiene puesta).
# ============================================================
import math
import numpy as np
import personaje_arco as arco
import personaje_piernas as piernas
from personaje_mandoble_hab import PIERNAS
from sdf_comun import tramos, aplica, rx, rz

V = np.array
G, TIRO, BAJA = arco.G, arco.TIRO, arco.BAJA
TIRON = float(TIRO[0][1] - arco.CARA[1])   # lo que la cuerda va hacia atras, tensa
TIRO_BAJO = ((-1.8, 7.0, 12.0), (0.0, 1.0, -0.1), (-0.16, 0.0, 1.0))
SUELO = ((-2.7, 7.8, 12.8), (0.0, 1.0, -0.62), (-0.16, 0.6, 1.0))
CIELO = ((-1.4, 5.4, 14.2), (0.0, 0.55, 0.84), (-0.16, -0.84, 0.55))
RODEA = V((-3.9, 2.6, 13.0))   # de vuelta del carcaj, por fuera de la cabeza (como el basico)
PASO = dict(muslo_i=-0.62, muslo_d=0.38)   # el de tirar (personaje_arco.disparo)
QUIETO = dict(muslo_i=-0.45, muslo_d=0.18)
AIRE = dict(muslo_i=-0.9, rodilla_i=1.1, muslo_d=-0.3, rodilla_d=1.2)

# Cada una: T (tiempos), arco (marco en cada T), giro, inclina, piernas (en cada T), rodilla (0-1), salto (alto, avance);
# pre (a por el puñado: ida, la saca, en la cuerda), carga (empieza, tensa), suelta, tras (sigue, carcaj, la saca, en la cuerda),
# tensa (cuanto se dobla el arco), tiron, tiembla, manojo (flechas a la vez), recula (el retroceso).
_B = dict(rodilla=None, salto=None, pre=None, tensa=1.0, tiron=TIRON, tiembla=0.0, manojo=1, recula=0.0)
HAB = {
    'cargado': dict(_B, T=(0.0, 0.12, 0.38, 0.62, 0.68, 0.8, 0.86, 0.95, 1.0),
                    arco=(G, G, TIRO, TIRO, TIRO, BAJA, BAJA, G, G),
                    giro=(0.12, 0.4, 1.05, 1.05, 1.0, 0.4, 0.35, 0.15, 0.12), inclina=(0.0, 0.0, -0.06, -0.06, -0.16, 0.02, 0.02, 0.0, 0.0),
                    piernas=(QUIETO, PASO, PASO, PASO, PASO, QUIETO, QUIETO, QUIETO, QUIETO),
                    carga=(0.12, 0.38), suelta=0.62, tras=(0.68, 0.8, 0.86, 0.95), tensa=1.3, tiron=arco.CURVA + (TIRON + 0.1 - arco.CURVA) / 1.3, tiembla=0.06, recula=1.0),
    'perforante': dict(_B, T=(0.0, 0.24, 0.36, 0.44, 0.62, 0.7, 0.88, 1.0),
                       arco=(G, TIRO_BAJO, TIRO_BAJO, TIRO_BAJO, BAJA, BAJA, G, G),
                       giro=(0.12, 1.3, 1.3, 1.25, 0.4, 0.35, 0.15, 0.12), inclina=(0.0, 0.04, 0.04, 0.04, 0.02, 0.02, 0.0, 0.0),
                       piernas=(QUIETO, PASO, PASO, PASO, QUIETO, QUIETO, QUIETO, QUIETO),
                       carga=(0.06, 0.24), suelta=0.36, tras=(0.44, 0.62, 0.7, 0.88)),
    'clavadora': dict(_B, T=(0.0, 0.18, 0.36, 0.46, 0.54, 0.7, 0.78, 0.92, 1.0),
                      arco=(G, G, SUELO, SUELO, SUELO, BAJA, BAJA, G, G),
                      giro=(0.12, 0.5, 1.05, 1.05, 1.0, 0.4, 0.35, 0.15, 0.12), inclina=(0.0, 0.1, 0.18, 0.18, 0.16, 0.06, 0.02, 0.0, 0.0),
                      piernas=(QUIETO,) * 9, rodilla=(0.0, 0.8, 1.0, 1.0, 1.0, 1.0, 0.7, 0.15, 0.0),
                      carga=(0.26, 0.38), suelta=0.48, tras=(0.56, 0.7, 0.78, 0.92)),
    'lluvia': dict(_B, T=(0.0, 0.1, 0.2, 0.3, 0.48, 0.58, 0.66, 0.78, 0.84, 0.94, 1.0),
                   arco=(G, BAJA, BAJA, G, CIELO, CIELO, CIELO, BAJA, BAJA, G, G),
                   giro=(0.12, 0.35, 0.4, 0.3, 0.9, 0.9, 0.85, 0.4, 0.35, 0.15, 0.12), inclina=(0.0, 0.02, 0.02, 0.0, -0.18, -0.18, -0.2, 0.02, 0.02, 0.0, 0.0),
                   piernas=(QUIETO, QUIETO, QUIETO, QUIETO, PASO, PASO, PASO, QUIETO, QUIETO, QUIETO, QUIETO),
                   pre=(0.1, 0.2, 0.3), carga=(0.32, 0.48), suelta=0.58, tras=(0.66, 0.78, 0.84, 0.94), manojo=9),
    'salto': dict(_B, T=(0.0, 0.14, 0.3, 0.44, 0.52, 0.64, 0.72, 0.8, 0.92, 1.0),
                  arco=(G, G, TIRO_BAJO, TIRO_BAJO, TIRO_BAJO, BAJA, BAJA, G, G, G),
                  giro=(0.12, 0.3, 1.0, 1.0, 0.95, 0.4, 0.35, 0.2, 0.12, 0.12), inclina=(0.0, 0.1, -0.12, -0.12, -0.1, 0.02, 0.02, 0.04, 0.0, 0.0),
                  piernas=(QUIETO, QUIETO, AIRE, AIRE, AIRE, AIRE, QUIETO, QUIETO, QUIETO, QUIETO),
                  salto=((0.0, 0.0, 3.0, 4.6, 4.6, 3.0, 0.0, 0.0, 0.0, 0.0), (0.0, 0.0, -2.6, -4.4, -5.2, -6.2, -6.8, -6.8, -3.4, 0.0)),   # (al final vuelve a su sitio: el GIF da la vuelta, como la danza)
                  carga=(0.16, 0.36), suelta=0.44, tras=(0.52, 0.64, 0.72, 0.84)),
}
HAB['salto_dos'] = dict(HAB['salto'], manojo=2)
HAB['lluvia_sigue'] = HAB['lluvia']   # (24/12) el mismo gesto; lo distinto es el efecto (Sigue lloviendo: el remolino)
FOTOGRAMAS = {'cargado': 34, 'perforante': 22, 'clavadora': 28, 'lluvia': 38, 'lluvia_sigue': 38, 'salto': 28, 'salto_dos': 28}   # (el jefe: si hace falta para que se entiendan, mas largas)
MS = {n: 70 for n in FOTOGRAMAS}
SE_QUEDAN = ()


def _k(t, T, v):
    return tramos(t, list(zip(T, v)))


def _kv(t, T, v):
    return V([_k(t, T, [q[j] for q in v]) for j in range(3)])


def _marco_en(t, s):
    return [_kv(t, s['T'], [m[j] for m in s['arco']]) for j in range(3)]


def _piernas(t, s):
    claves = sorted({c for d in s['piernas'] for c in d})
    d = {c: piernas.GUARDIA.get(c, 0.0) for c in piernas.GUARDIA}
    for c in claves:
        d[c] = _k(t, s['T'], [q.get(c, piernas.GUARDIA.get(c, 0.0)) for q in s['piernas']])
    if s['rodilla']:
        r = _k(t, s['T'], s['rodilla'])
        d = {c: d.get(c, 0.0) * (1 - r) + PIERNAS['rodilla'].get(c, d.get(c, 0.0)) * r for c in set(d) | set(PIERNAS['rodilla'])}
        return d, r
    return d, 0.0


def _lleva(p, u, huesos_, mano, apunta):
    """La flecha (o el puñado) en la mano derecha, del carcaj (u = 0) a la cuerda (u = 1)."""
    a, d = arco.CARCAJ
    R = arco._al_tronco(p, (np.eye(3), V((0.0, 0.0, 0.0))))[0]
    f = arco._u(_kv(u, (0.0, 0.3, 0.6, 1.0), (d, arco._u((-0.1, -0.25, -0.95)), arco._u((-0.3, 0.75, -0.6)), R @ arco._u(apunta))))
    X = huesos_(p)
    o = X['torso'][0].T @ (aplica(X['antebrazo_d'], mano(-1)) - X['torso'][1])
    p['flecha_T'] = arco._marco(o, f, (0.0, 0.3, 1.0) if abs(f[2]) < 0.9 else (0.0, 1.0, 0.0))


def pose(nombre, t, POSE, *ik):
    s = HAB[nombre]
    arco.guardia(0.0, POSE, *ik)   # deja hecha la referencia de los brazos
    T = s['T']
    pier, r = _piernas(t, s)
    p = arco._base(POSE, _k(t, T, s['giro']), **pier)
    p['inclina'] = _k(t, T, s['inclina'])
    ts = s['suelta']
    if s['recula'] and t > ts:   # el retroceso: el cuerpo atras, y vuelve
        p['inclina'] -= 0.12 * s['recula'] * math.exp(-(t - ts) / 0.08)
    if s['salto']:
        p['_salto'] = _k(t, T, s['salto'][0]); p['avance'] = _k(t, T, s['salto'][1])
    p['_rodilla'] = r > 0.05
    m = _marco_en(t, s)
    c0, c1 = s['carga']
    if s['tiembla'] and c1 < t < ts:   # aguanta la respiracion: el arco tiembla
        m[0] = m[0] + V((0.0, 0.0, s['tiembla'] * math.sin(2 * math.pi * 9.0 * t)))
    arco._arco_en(p, m)
    p['manojo'] = s['manojo']
    apunta = s['arco'][list(T).index(c1) if c1 in T else 2][1]
    a, d = arco.CARCAJ
    boca = a - d * 1.3
    al = lambda q: arco._al_tronco(p, (np.eye(3), V(q, dtype=float)))[1]
    cuerda = p['arco_T'][0] @ V((0.0, -arco.CURVA, 0.0)) + p['arco_T'][1]
    if s['pre'] and s['pre'][0] <= t < s['pre'][2]:   # a por el puñado de flechas
        ida, saca, pone = s['pre']
        der = _kv(t, (ida, (ida + saca) / 2, saca, saca + 0.03, (saca + pone) / 2 + 0.02, pone), (cuerda, RODEA, boca, boca + V((-0.7, 0.5, 1.2)), RODEA, cuerda))
        # (24/12, el jefe: parecia que cogia una sola) la de la cuerda se va CON la mano al carcaj, y vuelve con el puñado
        p['flecha'] = True
        arco._manos(p, *ik, derecha=der)
        if t < saca:
            p['manojo'] = 1
            _lleva(p, 1.0 - (t - ida) / (saca - ida), ik[0], ik[1], G[1])
        else:
            _lleva(p, (t - saca) / (pone - saca), ik[0], ik[1], apunta)
        return p
    if t <= ts + 0.001:   # tensar y aguantar: la cuerda va con la mano
        p['tensa'] = _k(t, (0.0, c0, c1), (0.0, 0.0, s['tensa']))
        p['tiron'] = s['tiron']
        p['flecha'] = not s['pre'] or t >= s['pre'][2]
        arco._manos(p, *ik)
        return p
    sigue, carcaj, saca, pone = s['tras']
    der = _kv(t, (ts, sigue, carcaj, carcaj + 0.03, (carcaj + pone) / 2 + 0.02, pone), (al((-2.6, 0.2, 12.7)), al((-3.6, -1.2, 12.6)), boca, boca + V((-0.7, 0.5, 1.2)), RODEA, cuerda))
    p['flecha'] = t >= carcaj - 0.01
    p['manojo'] = 1   # la de despues, una sola
    if t >= pone:
        arco._manos(p, *ik)
        return p
    arco._manos(p, *ik, derecha=der)
    if p['flecha']:
        _lleva(p, (t - carcaj) / (pone - carcaj), ik[0], ik[1], G[1])
    return p


def apoyar(p, huesos_base, vida, piernas_):
    """De rodilla, posar; si no, de pie. En el salto, despues se sube lo que vuela."""
    q = vida.posar(p, huesos_base) if p.get('_rodilla') else piernas_.apoyar(p, huesos_base)
    q['sube'] = q.get('sube', 0.0) + p.get('_salto', 0.0)
    return q


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma == 'arco':
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))


def manojo(e, p):
    """Las flechas de mas del puñado (lluvia, dos cuerdas): en abanico, en el mismo hueso que la flecha."""
    n = int(p.get('manojo', 1))
    if n <= 1 or not p.get('flecha', True) or p.get('guardada'):
        return
    paso = 0.11 if n <= 3 else 0.055   # (el puñado de la lluvia, 9: mas juntas)
    angs = [(-1) ** k * paso * ((k + 1) // 2) for k in range(1, n)]
    for a in angs:
        R = rz(a) @ rx(0.04 * a / paso)
        e.add(lambda P, R=R: arco.sd_cono(P @ R, V((0, 0.0, 0)), V((0, arco.LARGO - 0.8, 0)), 0.46, 0.46), 'asta', 0.0, 'flecha', 'flecha')
        e.add(lambda P, R=R: arco.sd_cono(P @ R, V((0, arco.LARGO - 1.0, 0)), V((0, arco.LARGO + 0.3, 0)), 0.75, 0.15), 'acero', 0.0, 'flecha', 'flecha')
        e.add(lambda P, R=R: arco.sd_elipsoide(P @ R, V((0, 1.0, 0)), V((0.8, 1.1, 0.8))), 'pluma', 0.0, 'flecha', 'flecha')

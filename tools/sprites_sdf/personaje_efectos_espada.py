# ============================================================
#  personaje_efectos_espada.py -- LOS EFECTOS DE LA ESPADA CORTA en los GIF (22/12). Lo llama personaje_efectos.py, como la
#  daga (personaje_efectos_daga.py): las estelas de la punta de SU espada, sacadas de la pose de verdad (efectos_daga.hoja).
#  Cada corte: (fotograma de salida, de llegada, el del golpe[, 'i' = la espada de la izquierda]); los fotogramas salen de las
#  claves de personaje_espada_hab.py (t * fotogramas).
# ============================================================
import personaje_espada_hab as hab
import personaje_armas as armas

R = 26          # hasta donde llega la estela (mas larga que la daga, 22)
R_CORTA = 20    # señalar: la X pequeña, de muñeca (R y R_CORTA ya no miden: la estela va a la PUNTA de verdad, punta())
PUNTA = 1.35 + armas.largo('una') - 0.4   # del puño a la punta, unidades del modelo (personaje_armas: la hoja de y0 a y0 + largo)
# (22/12, el jefe) SEÑALAR: la X se queda en el aire hasta que la ATRAVIESA la estocada al señalar; ahi se rompe y la marca se
# queda donde llega la punta (en el enemigo). (t de la estocada: del encogido a señalar, personaje_espada_hab.py)
ESTOCADA = {'una': (0.52, 0.56), 'dual': (0.42, 0.48)}


def _c(n, t0, t1, mano=None):
    """Un corte entre dos claves (en t) de un gesto de n fotogramas; el golpe, al llegar."""
    c = (round(t0 * n, 2), round(t1 * n, 2), round(t1 * n, 2))
    return c + (mano,) if mano else c


def _tajos(dual):
    F = hab.FOTOGRAMAS_DUAL if dual else hab.FOTOGRAMAS
    n = F.get
    if not dual:
        return {'quebrantador': ([_c(n('quebrantador'), 0.28, 0.54)], R),
                'doble': ([_c(n('doble'), 0.14, 0.3), _c(n('doble'), 0.48, 0.64)], R),        # la X
                'doble_3': ([_c(n('doble_3'), 0.1, 0.22), _c(n('doble_3'), 0.35, 0.47), (16.5, 20.5, 20.5)], R),
                'doble_4': ([_c(n('doble_4'), 0.09, 0.18), _c(n('doble_4'), 0.29, 0.39), (16.5, 20.5, 20.5), (21.5, 25.5, 25.5)], R),
                'cambio': ([_c(n('cambio'), 0.64, 0.76)], R),                                   # el amago no corta: solo el de arriba
                'senalar': ([_c(n('senalar'), 0.1, 0.17), _c(n('senalar'), 0.3, 0.37), _c(n('senalar'), *ESTOCADA['una'])], R_CORTA),
                'tendones': ([_c(n('tendones'), 0.25, 0.5)], R)}
    return {'quebrantador': ([_c(n('quebrantador'), 0.22, 0.44), _c(n('quebrantador'), 0.36, 0.54, 'i')], R),
            'doble': ([_c(n('doble'), 0.14, 0.34), _c(n('doble'), 0.26, 0.42, 'i')], R),
            'doble_3': ([(3.08, 7.48, 7.48), (5.72, 9.24, 9.24, 'i'), (11, 15, 15)], R),
            'doble_4': ([(3.08, 7.48, 7.48), (5.72, 9.24, 9.24, 'i'), (11, 15, 15), (13.5, 17.5, 17.5, 'i')], R),
            'cambio': ([_c(n('cambio'), 0.64, 0.76), _c(n('cambio'), 0.76, 0.88, 'i')], R),
            'senalar': ([_c(n('senalar'), 0.1, 0.17), _c(n('senalar'), 0.17, 0.24, 'i'), _c(n('senalar'), *ESTOCADA['dual'])], R_CORTA),
            'tendones': ([_c(n('tendones'), 0.22, 0.46), _c(n('tendones'), 0.46, 0.62, 'i')], R)}


TAJOS = {'una': _tajos(False), 'dual': _tajos(True)}
SUELO = {}


def punta(p, h, esc):
    """El final de la estela: la punta de verdad (p, el puño en px; h, la hoja unitaria)."""
    return p + h * PUNTA * esc


def anadir(arma, anim, g, ms, esc, alto):
    """Señalar: la X (todos los cortes menos la estocada) se queda hasta la estocada, y la marca donde acaba la punta."""
    if arma not in TAJOS or anim != 'senalar':
        return
    import numpy as np
    import personaje_efectos_daga as efectos_daga
    f = ESTOCADA[arma][1] * hab.FOTOGRAMAS_DUAL['senalar'] if arma == 'dual' else ESTOCADA[arma][1] * hab.FOTOGRAMAS['senalar']
    for c in g['cortes'][:-1]:
        c['queda'] = round(f * ms / 1000, 4)
    p, h = efectos_daga.hoja(arma, anim, f)
    q = punta(p * esc, h / np.linalg.norm(h), esc)
    g['marca'] = dict(t=round(f * ms / 1000, 4), p=[round(float(q[0]), 2), round(float(q[1]), 2), round(float(q[2]) * alto, 2)])

# ============================================================
#  personaje_tajos.py -- LOS TAJOS de la espada a una mano y de las dos espadas (18/12 noche). El jefe: "literal se
#  teletransporta desde atras hasta el golpe" y "que ningun golpe sea recto hacia abajo, sino ligeramente en diagonal".
#  Antes iban de la carga al golpe en una sola clave: con 8 fotogramas cabia uno en medio y saltaba. Ahora cada tajo
#  tiene su clave de EN MEDIO (la espada pasa por el lado, en arco) y va en DIAGONAL: se carga arriba y por fuera
#  (abre +) y acaba abajo y por dentro (abre -), cruzando por delante.
#  Cada clave: (t, brazo, codo, abre, muneca). Devuelven angulos; el muñeco pone el paso y lo demas.
# ============================================================
from sdf_comun import tramos


def _brazo(t, claves, n, muneca='muneca'):
    return {'brazo_' + n: tramos(t, [(k[0], k[1]) for k in claves]), 'codo_' + n: tramos(t, [(k[0], k[2]) for k in claves]),
            'abre_' + n: tramos(t, [(k[0], k[3]) for k in claves]), muneca: tramos(t, [(k[0], k[4]) for k in claves])}


UNA_PASO = [0.0, 0.28, 0.5, 0.62, 1.0]
UNA = [(0.00, -0.75, -0.9, -0.3, 0.6),
       (0.28, -2.95, -0.55, 0.45, -0.55),   # cargada arriba y por fuera (por el lado de la cabeza, no por dentro)
       (0.40, -2.0, -0.3, 0.4, 0.3),        # en medio: baja por el lado
       (0.50, -0.85, -0.15, 0.0, 1.05),    # el golpe, por delante
       (0.62, -0.55, -0.3, -0.2, 1.2),      # acaba abajo y hacia dentro (la diagonal: el giro y la muneca)
       (1.00, -0.75, -0.9, -0.3, 0.6)]
UNA_IZQ = [(0.00, -0.3, -0.5, 0.15, 0), (0.28, -0.7, -0.7, 0.35, 0), (0.40, -0.2, -0.5, 0.3, 0), (0.50, 0.45, -0.2, 0.2, 0),
           (0.62, 0.5, -0.2, 0.15, 0), (1.00, -0.3, -0.5, 0.15, 0)]


def una(t):
    d = _brazo(t, UNA, 'd')
    d.update({k: v for k, v in _brazo(t, UNA_IZQ, 'i', '_nada').items() if k != '_nada'})
    d.update(giro=tramos(t, [(0, 0.0), (0.28, 0.4), (0.4, 0.15), (0.5, -0.35), (0.62, -0.45), (1.0, 0.0)]),
             inclina=tramos(t, [(0, 0.0), (0.28, -0.12), (0.4, 0.05), (0.5, 0.22), (0.62, 0.25), (1.0, 0.0)]),
             sube=tramos(t, [(0, -0.35), (0.28, 0.0), (0.4, -0.3), (0.5, -0.6), (0.62, -0.55), (1.0, -0.35)]))
    return d


REPOSO_DUAL = (-0.6, -0.8, 0.2, 0.3)
_TAJO_DUAL = [(0.00, (-2.5, -0.9, 0.55, -0.5)),    # cargada arriba y por fuera
              (0.10, (-1.7, -0.4, 0.35, 0.4)),     # en medio, por el lado
              (0.18, (-0.6, -0.2, 0.0, 1.05)),     # el golpe
              (0.28, (-0.45, -0.3, -0.1, 0.8))]    # acaba abajo y por dentro


def _tajo_dual(t0, vuelta):
    # la carga empieza en t0 - 0.12 desde el reposo; despues del tajo vuelve al reposo en 'vuelta'
    c = [(0.0, *REPOSO_DUAL), (max(0.0, t0 - 0.12), *REPOSO_DUAL)] if t0 > 0.12 else [(0.0, *REPOSO_DUAL)]
    c += [(t0 + dt, *v) for dt, v in _TAJO_DUAL] + [(vuelta, *REPOSO_DUAL), (1.0, *REPOSO_DUAL)]
    return c


def dual(t):
    # dos tajos seguidos, primero la derecha y despues la izquierda, girando el cuerpo de un lado a otro
    d = _brazo(t, _tajo_dual(0.12, 0.62), 'd')
    d.update(_brazo(t, _tajo_dual(0.54, 0.96), 'i', 'muneca_i'))
    d.update(giro=tramos(t, [(0.0, 0.0), (0.12, 0.25), (0.30, -0.3), (0.54, -0.3), (0.72, 0.3), (1.0, 0.0)]),
             sube=tramos(t, [(0.0, -0.35), (0.30, -0.55), (0.46, -0.35), (0.72, -0.55), (1.0, -0.35)]))
    return d

# ============================================================
#  personaje_varita_hab.py -- LAS HABILIDADES DE LA VARITA y sus GESTOS DE LANZAR (25/12, hablados con el jefe). Solo con el
#  BRAZO DE LA VARITA (la izquierda): la derecha se queda en la guardia de su arma, asi valen con cualquier arma de una mano.
#  Con el motor de la espada (personaje_espada_hab.pose): claves (t, derecha, izquierda, cuerpo); None = la guardia. La
#  izquierda = (sitio de la mano, angulo, alto): la varita apunta a (sin a, cos a, alto) -- a > 0 hacia su izquierda.
#    v_foco     Foco arcano: se la lleva al pecho, punta arriba, y la hace girar entre los dedos
#    chispa     Chispa vinculada: apunta al aliado con el brazo estirado (el hilo sale de la punta)
#    egida      Egida menor: un giro de muñeca que traza un circulo pequeño y lo empuja hacia el aliado
#    purificar  Purificar: el brazo estirado, la varita encima del aliado, quieta un rato (tarda)
#  Los gestos de lanzar, como los del baston pero de una mano, rapidos y de muñeca (v_toque en vez de clavar):
#    v_apuntar, v_alzar, v_toque, v_propio, v_curar (con v_: los del baston se llaman igual)
# ============================================================
import math
import personaje_espada_hab as espada_hab

PECHO = ((1.2, 3.4, 11.4), 0.0, 4.0)
ESTIRA = ((2.6, 5.6, 11.6), 0.25, 0.1)


def _w(t, sitio, a, alto, cuerpo=None):
    return (t, None, (sitio, a, alto), cuerpo)


def _foco():
    k = [(0.0, None, None, None), (0.2, None, PECHO, None)]
    for i, t in enumerate((0.3, 0.38, 0.46, 0.54, 0.62, 0.7)):
        k.append(_w(t, PECHO[0], 0.9 * (-1) ** i, 4.0))   # gira entre los dedos
    return k + [(0.8, None, PECHO, None), (1.0, None, None, None)]


def _egida():
    c = (2.4, 5.0, 11.4)
    k = [(0.0, None, None, None), _w(0.15, c, 0.2, 0.6)]
    for i in range(5):
        g = 2 * math.pi * i / 4
        k.append(_w(0.2 + 0.08 * i, (c[0] + 0.8 * math.cos(g), c[1], c[2] + 0.8 * math.sin(g)), 0.2, 0.6))
    return k + [_w(0.64, (2.4, 6.2, 11.4), 0.2, 0.3, (0.0, 0.06, 0.4, 0.0)), _w(0.84, (2.4, 6.1, 11.4), 0.2, 0.3, (0.0, 0.06, 0.4, 0.0)),
                (1.0, None, None, None)]


def _alzar():
    k = [(0.0, None, None, None), _w(0.2, (2.6, 3.0, 14.6), 0.0, 4.0)]
    for i in range(5):
        k.append(_w(0.26 + 0.07 * i, (2.6, 3.0, 14.6), 0.6 * math.cos(2 * math.pi * i / 4), 4.0 + 1.5 * math.sin(2 * math.pi * i / 4)))
    return k + [_w(0.68, (2.4, 5.6, 11.2), 0.1, -0.4, (0.0, 0.08, 0.4, 0.0)), _w(0.86, (2.4, 5.5, 11.2), 0.1, -0.4, (0.0, 0.08, 0.4, 0.0)),
                (1.0, None, None, None)]


CLAVES = {
    'v_foco': _foco(),
    'chispa': [(0.0, None, None, None), _w(0.25, *ESTIRA, (0.0, 0.04, 0.3, 0.0)), _w(0.82, *ESTIRA, (0.0, 0.04, 0.3, 0.0)), (1.0, None, None, None)],
    'egida': _egida(),
    'purificar': [(0.0, None, None, None), _w(0.2, (2.2, 5.6, 12.4), 0.2, -0.6, (0.0, 0.08, 0.3, 0.0)),
                  _w(0.86, (2.2, 5.6, 12.2), 0.2, -0.6, (0.0, 0.1, 0.3, 0.0)), (1.0, None, None, None)],
    'v_apuntar': [(0.0, None, None, None), _w(0.2, (2.2, 3.4, 11.4), 0.1, 0.3), _w(0.32, (2.4, 6.0, 11.6), 0.1, 0.15, (0.0, 0.06, 0.4, 0.0)),
                  _w(0.38, (2.4, 5.6, 11.8), 0.1, 0.3, (0.0, 0.04, 0.3, 0.0)), _w(0.8, (2.4, 5.7, 11.6), 0.1, 0.15, (0.0, 0.05, 0.3, 0.0)),
                  (1.0, None, None, None)],
    'v_alzar': _alzar(),
    'v_toque': [(0.0, None, None, None), _w(0.25, (2.4, 4.2, 13.6), 0.1, 2.0), _w(0.38, (2.4, 5.4, 10.2), 0.1, -1.2, (0.0, 0.1, 0.4, 0.0)),
                _w(0.75, (2.4, 5.3, 10.4), 0.1, -1.2, (0.0, 0.08, 0.4, 0.0)), (1.0, None, None, None)],
    'v_propio': [(0.0, None, None, None), _w(0.25, (1.4, 3.2, 12.4), 0.0, 4.0), _w(0.4, (1.4, 3.2, 12.4), 0.0, 4.0),
                 _w(0.8, (1.6, 3.4, 9.2), 0.0, 4.0), (1.0, None, None, None)],
    'v_curar': [(0.0, None, None, None), _w(0.25, (2.4, 5.4, 12.6), 0.15, 0.6), _w(0.82, (2.4, 5.4, 12.8), 0.15, 0.6), (1.0, None, None, None)]}
FOTOGRAMAS = {'v_foco': 22, 'chispa': 20, 'egida': 20, 'purificar': 26, 'v_apuntar': 16, 'v_alzar': 20, 'v_toque': 14, 'v_propio': 16, 'v_curar': 18}
MS = {n: 66 for n in FOTOGRAMAS}
SE_QUEDAN = ()
RECITA = tuple(FOTOGRAMAS)
HABLA = ('o', 'abierta', 'recta', 'abierta', 'o', 'recta')


# (25/12, el jefe) el brazo de la espada no puede quedarse muerto: acompaña. Mientras la varita trabaja, la espada se
# recoge un poco hacia el cuerpo y baja la punta (equilibrio), y vuelve a la guardia al acabar. (dx, dy, dz, da, dalto)
ACOMPANA = {'v_foco': (-0.5, -0.9, -0.7, -0.25, -0.5), 'chispa': (-0.8, -1.0, -0.9, -0.35, -0.7), 'egida': (-0.6, -0.8, -0.6, -0.3, -0.5),
            'purificar': (-0.7, -1.1, -1.0, -0.35, -0.8), 'v_apuntar': (-0.8, -1.2, -0.8, -0.4, -0.6), 'v_alzar': (-0.4, -0.6, -1.2, -0.2, -0.9),
            'v_toque': (-0.6, -0.8, 0.4, -0.3, 0.3), 'v_propio': (-0.4, -0.7, -0.6, -0.2, -0.4), 'v_curar': (-0.6, -0.9, -0.8, -0.3, -0.6)}


def _con_espada(claves, g, dlt):
    """la derecha de cada clave con varita: la guardia movida por dlt (la de los extremos, guardia pura)."""
    (q, a, alto) = g
    mov = ((q[0] + dlt[0], q[1] + dlt[1], q[2] + dlt[2]), a + dlt[3], alto + dlt[4])
    return [(k[0], k[1] if (k[2] is None or k[1] is not None) else mov, k[2], k[3]) for k in claves]


def pose(nombre, arma, t, POSE, ik, X_guardia):
    g = espada_hab._guardias('una', X_guardia, ik[1])[0]
    claves = _con_espada(CLAVES[nombre], (tuple(float(v) for v in g[0]), g[1], g[2]), ACOMPANA[nombre])
    p = espada_hab.pose(nombre, 'una', t, POSE, ik, X_guardia, claves=claves)
    f = t * (FOTOGRAMAS[nombre] - 1)
    if nombre in RECITA and 0.15 < t < 0.85:   # recita: la boca se abre y se cierra
        p['boca'] = HABLA[int(f / 1.5) % len(HABLA)]
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma.endswith('_varita'):
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = (f, hacer(n))

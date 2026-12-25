# ============================================================
#  personaje_escudo_hab.py -- LAS HABILIDADES DE LOS ESCUDOS (25/12, habladas con el jefe). Solo con el brazo del escudo y el
#  cuerpo: valen con cualquier arma de una mano (pruebas con la espada corta: una_pequeno, una_normal, una_grande). El brazo
#  del arma acompaña (se recoge un poco), salvo en la provocacion, que golpea el escudo con el arma.
#  Comunes a los tres: e_golpe (Golpe de escudo), e_embestida (Embestida), e_carne (Guardia de carne).
#  Propias: e_rodela (pequeño, Postura de rodela), e_cobertura y e_escolta (normal), e_muro y e_provoca (grande).
#  Con e_: la maza tiene un 'muro' y un 'grito' propios.
#  El escudo por sitios (personaje_con_escudo: G guardia, D delante, P empuja, + los de aqui: O abierto, R rodela alta,
#  C cobertura, M plantado en el suelo).
# ============================================================
from sdf_comun import tramos
import personaje_espada_hab as espada_hab
import personaje_con_escudo as con_escudo

TAMS = ('pequeno', 'normal', 'grande')
ARMAS = tuple('una_' + t for t in TAMS)
con_escudo.EXTRA.update({
    'O': {t: ((6.0, 2.4, 10.4 - (1.2 if t == 'grande' else 0.0)), 1.45, 0.1) for t in TAMS},        # abierto a su lado (se ofrece)
    'R': {t: ((1.4, 4.9, 12.8), 0.05, 0.3) for t in TAMS},                                          # rodela alta, a la cara
    'C': {t: ((3.4, 6.4, 10.0 - (1.0 if t == 'grande' else 0.0)), 0.75, 0.1) for t in TAMS},       # adelantado y abierto: sitio detras
    'M': {t: ((1.0, 6.0, 6.4 + (0.0 if t == 'grande' else 1.2)), 0.0, -0.04) for t in TAMS},
    'K': {t: ((3.6, 5.0, 8.6), -0.55, 0.06) for t in TAMS}})   # la cara vuelta hacia el arma, para que le de (provocacion)      # plantado en el suelo, delante

G = None
CLAVES = {
    'e_golpe': [(0.0, G, G, G), (0.25, G, G, (-0.25, 0.04, -0.4, 0.0)), (0.45, G, G, (0.3, 0.1, 0.8, 0.0)),
                (0.6, G, G, (0.3, 0.1, 0.8, 0.0)), (0.82, G, G, (0.0, 0.0, 0.0, 0.0)), (1.0, G, G, G)],
    'e_embestida': [(0.0, G, G, G), (0.15, G, G, (0.25, 0.22, -0.4, 0.0)), (0.5, G, G, (0.3, 0.25, 0.7, 0.0)),
                    (0.6, G, G, (0.35, 0.18, 0.9, 0.0)), (0.82, G, G, (0.2, 0.1, 0.5, 0.0)), (1.0, G, G, G)],
    'e_carne': [(0.0, G, G, G), (0.25, ((-5.2, 2.8, 11.4), -1.3, 0.7), G, (0.0, -0.06, -0.2, 0.0)),
                (0.4, ((-5.4, 2.6, 11.6), -1.35, 0.8), G, (0.0, -0.1, -0.7, 0.0)),
                (0.85, ((-5.4, 2.6, 11.6), -1.35, 0.8), G, (0.0, -0.1, -0.7, 0.0)), (1.0, G, G, G)],
    'e_rodela': [(0.0, G, G, G), (0.2, G, G, (0.1, 0.06, -0.6, 0.0)), (0.85, G, G, (0.1, 0.06, -0.6, 0.0)), (1.0, G, G, G)],
    'e_cobertura': [(0.0, G, G, G), (0.3, G, G, (0.35, 0.06, 0.5, 0.0)), (0.85, G, G, (0.35, 0.06, 0.5, 0.0)), (1.0, G, G, G)],
    'e_escolta': [(0.0, G, G, G), (0.2, G, G, (0.15, 0.05, -0.3, 0.0)), (0.85, G, G, (0.15, 0.05, -0.3, 0.0)), (1.0, G, G, G)],
    'e_muro': [(0.0, G, G, G), (0.2, G, G, (0.0, 0.06, -0.3, 0.0)), (0.36, G, G, (0.0, 0.16, -0.9, 0.0)),
               (0.88, G, G, (0.0, 0.16, -0.9, 0.0)), (1.0, G, G, G)],
    'e_provoca': [(0.0, G, G, G), (0.14, ((-2.8, 3.8, 13.2), 0.4, 1.4), G, (0.2, 0.0, 0.0, 0.0)),
                  (0.22, ((0.4, 8.6, 10.8), 1.3, -0.2), G, (0.35, 0.04, 0.2, 0.0)),
                  (0.3, ((-2.8, 3.8, 13.2), 0.4, 1.4), G, (0.2, 0.0, 0.0, 0.0)),
                  (0.38, ((0.4, 8.6, 10.8), 1.3, -0.2), G, (0.35, 0.04, 0.2, 0.0)),
                  (0.5, ((-3.6, 2.4, 11.0), -0.6, 0.6), G, (0.0, -0.12, -0.5, 0.0)),
                  (0.86, ((-3.6, 2.4, 11.0), -0.6, 0.6), G, (0.0, -0.12, -0.5, 0.0)), (1.0, G, G, G)]}
con_escudo.PISTAS.update({
    ('espada', 'e_golpe'): [(0.0, 'G'), (0.25, 'D'), (0.45, 'P'), (0.6, 'P'), (0.8, 'D'), (1.0, 'G')],
    ('espada', 'e_embestida'): [(0.0, 'G'), (0.08, 'G'), (0.22, 'D'), (0.5, 'D'), (0.6, 'P'), (0.82, 'D'), (1.0, 'G')],
    ('espada', 'e_carne'): [(0.0, 'G'), (0.3, 'O'), (0.85, 'O'), (1.0, 'G')],
    ('espada', 'e_rodela'): [(0.0, 'G'), (0.2, 'R'), (0.85, 'R'), (1.0, 'G')],
    ('espada', 'e_cobertura'): [(0.0, 'G'), (0.3, 'C'), (0.85, 'C'), (1.0, 'G')],
    ('espada', 'e_escolta'): [(0.0, 'G'), (0.15, 'D'), (0.85, 'D'), (1.0, 'G')],
    ('espada', 'e_muro'): [(0.0, 'G'), (0.2, 'D'), (0.36, 'M'), (0.88, 'M'), (1.0, 'G')],
    ('espada', 'e_provoca'): [(0.0, 'G'), (0.12, 'K'), (0.42, 'K'), (0.52, 'G'), (1.0, 'G')]})
# el cuerpo entero: adelante en la embestida (carrera corta), de lado en la escolta y el vaiven de la rodela
AVANCE = {'e_embestida': [(0.0, 0.0), (0.15, 0.0), (0.55, 7.0), (0.85, 7.0), (1.0, 0.0)]}
LADO = {'e_escolta': [(0.0, 0.0), (0.15, 0.0), (0.4, 4.0), (0.85, 4.0), (1.0, 0.0)],
        'e_rodela': [(0.0, 0.0), (0.2, 0.0), (0.36, 0.9), (0.52, -0.9), (0.68, 0.9), (0.84, -0.4), (1.0, 0.0)]}
# el arma acompaña: se recoge y baja la punta mientras trabaja el escudo (dx, dy, dz, da, dalto)
# (medido) con el escudo delante el brazo del arma lo pisaba: se va mas a su lado y atras
ACOMPANA = {'e_golpe': (-2.0, -2.6, -0.8, -0.6, -0.6), 'e_embestida': (-2.7, -3.2, -1.0, -0.8, -0.8),
            'e_rodela': (-1.0, -0.8, 0.4, -0.2, 0.4), 'e_cobertura': (-0.8, -1.0, -0.6, -0.3, -0.5),
            'e_escolta': (-2.7, -3.0, -0.8, -0.8, -0.6), 'e_muro': (-2.4, -2.8, -1.4, -0.7, -0.7),
            'e_carne': (0.0, 0.0, 0.0, 0.0, 0.0), 'e_provoca': (0.0, 0.0, 0.0, 0.0, 0.0)}
PROPIAS = {'pequeno': ('e_rodela',), 'normal': ('e_cobertura', 'e_escolta'), 'grande': ('e_muro', 'e_provoca')}
COMUNES = ('e_golpe', 'e_embestida', 'e_carne')
FOTOGRAMAS = {'e_golpe': 16, 'e_embestida': 22, 'e_carne': 22, 'e_rodela': 26, 'e_cobertura': 18, 'e_escolta': 20,
              'e_muro': 22, 'e_provoca': 28}
MS = {n: 60 for n in FOTOGRAMAS}
SE_QUEDAN = ()


def _con_arma(claves, g, dlt):
    q, a, alto = g
    mov = ((q[0] + dlt[0], q[1] + dlt[1], q[2] + dlt[2]), a + dlt[3], alto + dlt[4])
    return [(k[0], k[1] if (k[1] is not None or k[0] in (0.0, 1.0)) else mov, k[2], k[3]) for k in claves]


def pose(nombre, arma, t, POSE, ik, X_guardia):
    g = espada_hab._guardias('una', X_guardia, ik[1])[0]
    claves = _con_arma(CLAVES[nombre], (tuple(float(v) for v in g[0]), g[1], g[2]), ACOMPANA[nombre])
    p = espada_hab.pose(nombre, arma, t, POSE, ik, X_guardia, claves=claves)
    if nombre in AVANCE:
        p['avance'] = tramos(t, AVANCE[nombre])
    if nombre in LADO:
        p['lado'] = tramos(t, LADO[nombre])
    if nombre == 'e_provoca' and 0.46 < t < 0.86:   # ruge: la boca abierta, como los gritos
        p['boca'] = 'grito'
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        for n in COMUNES + PROPIAS[arma[4:]]:
            ANIMS[n] = (FOTOGRAMAS[n], hacer(n))

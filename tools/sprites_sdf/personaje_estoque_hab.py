# ============================================================
#  personaje_estoque_hab.py -- LAS HABILIDADES DEL ESTOQUE (22/12, hablado con el jefe). De perfil, la otra mano LIBRE y alzada
#  atras como en la esgrima (con escudo, lo lleva: personaje_con_escudo.py). El motor es el de la espada (personaje_espada_hab.pose).
#    fintas        tres amagos cortos de muñeca (a un lado, al otro, arriba) y la cuarta entra de verdad
#    estocada      Estocada penetrante: se recoge y se tira a fondo, la pierna delante y el brazo entero; _doble: el nodo
#                  Estocada doble (saca y vuelve a entrar)
#    punzada       Punzada al nervio: pinchazo corto y preciso, bajo, casi sin moverse
#    danza         Danza de acero: tres estocadas encadenadas sin bajar la punta, cada una a un sitio; _4: el Cuarto tiempo
#    paso          Paso ligero: amago al frente y dos pasos rapidos de lado
#    guardia_entra En guardia: se coloca, punta alta al enemigo; 'guardia_espera', la espera en bucle
#    avance        Avance cubierto (solo con rodela, el escudo pequeño): corre con la rodela delante, le da con ella y por el hueco
#                  la estocada; _doble: Estocada doble
#  Claves como personaje_espada_hab.py: (t, derecha, izquierda, cuerpo); cuerpo = (giro, inclina, paso, rodilla). None = su guardia.
#  AVANCE/LADO: el cuerpo entero adelante / de lado (raiz), en las que se mueven.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos
import personaje_espada_hab as espada_hab
import personaje_con_escudo as con_escudo
import personaje_escudo as escudos

V = np.array
ARMAS = ('estoque', 'estoque_pequeno', 'estoque_normal', 'estoque_grande')
GIRO = -0.55                                   # su guardia, de perfil (personaje_golpes.ESTOQUE)
C0 = (GIRO, 0.0, 0.0, 0.0)
ALZADA = ((3.6, -1.2, 14.8), 0.0, 3.0)         # la izquierda alzada atras, como en la esgrima
RECOGE = ((-2.6, 4.8, 10.6), 0.03, 0.05)       # el brazo recogido antes de tirarse (22/12, el jefe: mas atras el codo se doblaba raro)
FONDO = ((-1.4, 8.6, 11.5), 0.0, -0.02)        # a fondo: el brazo entero
FONDO_C = (GIRO, 0.22, 1.6, 0.0)
EN_PIE = (GIRO, 0.0, 0.2, 0.0)
AMAGO = lambda a, z: ((-1.7, 6.2, 11.3 + z), a, 0.1 + 0.3 * z)
VUELVE = ((-1.9, 5.0, 11.0), 0.05, 0.12)
ALTA = ((-1.6, 5.0, 13.2), 0.0, 0.9)           # En guardia: la punta alta al enemigo


def _k(*filas):
    return [(0.0, None, None, None)] + list(filas) + [(1.0, None, None, None)]


_EST = [(0.26, RECOGE, ALZADA, (GIRO - 0.2, -0.05, -0.8, 0.0)), (0.36, RECOGE, ALZADA, (GIRO - 0.2, -0.05, -0.8, 0.0)),
        (0.48, FONDO, ((3.0, -2.0, 12.4), 0.0, 3.0), FONDO_C)]
_DANZA = lambda n: [x for j, p in enumerate([FONDO, ((-0.6, 8.2, 10.8), 0.08, -0.05), ((-2.4, 8.0, 12.4), -0.08, 0.06),
                                             ((-1.2, 8.4, 11.8), 0.0, 0.0)][:n])
                    for x in ((0.08 + 0.8 * j / n, ((-2.6, 4.8, 10.6), 0.03, 0.05), ALZADA, (GIRO - 0.15, 0.0, 0.1 + 0.3 * j, 0.0)),
                              (0.08 + 0.8 * (j + 0.55) / n, p, ALZADA, (GIRO, 0.2, 1.4, 0.0)))]
CLAVES = {
    'fintas': _k((0.1, AMAGO(0.3, 0.0), ALZADA, EN_PIE), (0.18, VUELVE, ALZADA, C0), (0.27, AMAGO(-0.3, 0.0), ALZADA, EN_PIE),
                 (0.35, VUELVE, ALZADA, C0), (0.44, AMAGO(0.0, 0.8), ALZADA, EN_PIE), (0.52, RECOGE, ALZADA, (GIRO - 0.15, -0.04, -0.6, 0.0)),
                 (0.64, FONDO, ALZADA, FONDO_C), (0.8, FONDO, ALZADA, FONDO_C)),
    'estocada': _k(*_EST, (0.72, FONDO, ((3.0, -2.0, 12.4), 0.0, 3.0), FONDO_C)),
    'estocada_doble': _k(*_EST, (0.58, ((-2.2, 4.4, 11.3), 0.03, 0.04), ALZADA, (GIRO, 0.12, 1.0, 0.0)),
                         (0.68, FONDO, ((3.0, -2.0, 12.4), 0.0, 3.0), FONDO_C), (0.82, FONDO, ((3.0, -2.0, 12.4), 0.0, 3.0), FONDO_C)),
    'punzada': _k((0.28, ((-2.6, 4.8, 10.2), 0.06, 0.05), None, (GIRO, 0.02, 0.0, 0.0)),   # (el jefe: la libre hacia cosas raras:
                  (0.42, ((-1.4, 7.0, 9.4), 0.0, -0.3), None, (GIRO, 0.12, 0.5, 0.0)),               #  en este, quieta en su guardia)
                  (0.62, ((-1.4, 7.0, 9.4), 0.0, -0.3), None, (GIRO, 0.12, 0.5, 0.0))),
    'danza': _k(*_DANZA(3)),
    'danza_4': _k(*_DANZA(4)),
    'paso': _k((0.14, AMAGO(0.0, 0.2), ALZADA, (GIRO, 0.1, 0.8, 0.0)), (0.26, VUELVE, ALZADA, (GIRO, 0.0, -0.3, 0.0)),
               (0.46, VUELVE, ALZADA, (GIRO, 0.0, 0.3, 0.0)), (0.66, VUELVE, ALZADA, (GIRO, 0.0, -0.2, 0.0)), (0.86, VUELVE, ALZADA, C0)),
    'guardia_entra': [(0.0, None, None, None), (0.4, ((-1.9, 4.0, 11.4), 0.02, 0.3), ALZADA, (GIRO - 0.1, -0.04, 0.2, 0.0)),
                      (1.0, ALTA, ALZADA, (GIRO, -0.04, 0.5, 0.0))],
    'guardia_espera': [(0.0, ALTA, ALZADA, (GIRO, -0.04, 0.5, 0.0)), (1.0, ALTA, ALZADA, (GIRO, -0.04, 0.5, 0.0))],
}
_AV = [(0.12, ((-2.6, 4.8, 10.6), 0.03, 0.05), None, (GIRO + 0.25, 0.15, 0.3, 0.0)),
       (0.4, ((-2.6, 4.8, 10.6), 0.03, 0.05), None, (GIRO + 0.3, 0.2, 0.6, 0.0)),
       (0.5, ((-2.8, 4.2, 10.8), 0.03, 0.05), None, (GIRO + 0.4, 0.2, 1.2, 0.0)),
       (0.62, FONDO, None, FONDO_C)]
CLAVES['avance'] = _k(*_AV, (0.8, FONDO, None, FONDO_C))
CLAVES['avance_doble'] = _k(*_AV, (0.7, ((-2.2, 4.4, 11.3), 0.03, 0.04), None, (GIRO, 0.12, 1.0, 0.0)), (0.8, FONDO, None, FONDO_C),
                            (0.88, FONDO, None, FONDO_C))
# el cuerpo entero: hacia delante en el avance (corre) y de lado en el paso (dos pasitos a su izquierda y vuelve)
AVANCE = {'avance': [(0.0, 0.0), (0.12, 0.0), (0.45, 6.0), (0.62, 7.0), (0.9, 7.0), (1.0, 0.0)]}
AVANCE['avance_doble'] = AVANCE['avance']
# (23/12, el jefe) la Danza de acero AVANZA como en el juego (alli corre 119 px por la linea): un paso en cada estocada, 9 en
# total (lo que cabe en el recuadro), y al acabar vuelve a su sitio para que el GIF de la vuelta
def _avanza_danza(n, total=9.0):
    out = [(0.0, 0.0)]
    for j in range(n):
        out += [(0.08 + 0.8 * (j + 0.2) / n, total * j / n), (0.08 + 0.8 * (j + 0.55) / n, total * (j + 1) / n)]
    return out + [(0.92, total), (1.0, 0.0)]


AVANCE['danza'] = _avanza_danza(3)
AVANCE['danza_4'] = _avanza_danza(4)
LADO = {'paso': [(0.0, 0.0), (0.26, 0.0), (0.42, 2.6), (0.5, 2.6), (0.62, 5.0), (0.86, 5.0), (1.0, 0.0)]}
# la rodela en el avance: delante al correr, el golpe adelante, y apartada para que entre la punta
con_escudo.PISTAS[('estoque', 'avance')] = [(0.0, 'G'), (0.12, 'D'), (0.4, 'D'), (0.5, 'P'), (0.56, 'P'), (0.64, 'A'), (0.9, 'A'), (1.0, 'G')]
con_escudo.PISTAS[('estoque', 'avance_doble')] = con_escudo.PISTAS[('estoque', 'avance')]
SOLO_RODELA = ('avance', 'avance_doble')
FOTOGRAMAS = {'fintas': 24, 'estocada': 18, 'estocada_doble': 24, 'punzada': 12, 'danza': 26, 'danza_4': 32, 'paso': 20,
              'guardia_entra': 10, 'guardia_espera': 8, 'avance': 24, 'avance_doble': 28}
_MS = {'fintas': 55, 'estocada': 60, 'estocada_doble': 55, 'punzada': 55, 'danza': 55, 'danza_4': 55, 'paso': 55, 'guardia_entra': 65,
       'guardia_espera': 160, 'avance': 55, 'avance_doble': 55}
MS = dict(_MS, **{a + ':' + n: v for a in ARMAS for n, v in _MS.items()})
SE_QUEDAN = ('guardia_entra',)


# (22/12, el jefe: "el codo se dobla para el lado que no es") el brazo parte de esta postura: con la del resto de espadas el
# calculo daba la vuelta al codo y lo sacaba hacia arriba
CODO_ABAJO = (-1.0, 0.5, -1.4, 0.0)


def pose(nombre, arma, t, POSE, ik, X_guardia):
    p = espada_hab.pose(nombre, arma, t, POSE, ik, X_guardia, claves=CLAVES[nombre], fam='estoque', cuerpo0=C0, preferido=CODO_ABAJO)
    if nombre in AVANCE:
        p['avance'] = tramos(t, AVANCE[nombre])
    if nombre in LADO:
        p['lado'] = tramos(t, LADO[nombre])
    if nombre == 'guardia_espera':   # respira, y la punta no se mueve del otro
        p['respira'] = -0.36 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        for n, f in FOTOGRAMAS.items():
            if n not in SOLO_RODELA or arma == 'estoque_pequeno':
                ANIMS[n] = (f, hacer(n))

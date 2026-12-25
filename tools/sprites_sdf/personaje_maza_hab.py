# ============================================================
#  personaje_maza_hab.py -- LAS HABILIDADES DE LA MAZA PEQUEÑA (23/12, hablado con el jefe). Una mano: sola y con los tres
#  escudos (personaje_con_escudo.py). El motor es el de la espada (personaje_espada_hab.pose); la cabeza de la maza va donde
#  iria la hoja.
#    demoledor     Golpe demoledor: la sube por encima de la cabeza, aguanta y la deja caer vertical con todo el peso; rebota
#    rompepiernas  se agacha y barre BAJO a la altura de las rodillas
#    culatazo      corto y seco, con el MANGO a la cara (la cabeza atras); _2: Mango y cabeza, y despues un mazazo corto
#    aplastamiento (solo escudo normal y grande) mazazo que rompe la guardia y escudazo; queda cubierto. _3: Tres tiempos
#                  (maza, escudo y otra vez maza)
#    grito         Grito de aliento: alza la maza al cielo y saca pecho, sin atacar
#    muro          Muro de aliados: golpea la maza contra el escudo (contra el pecho si no lleva) y abre los brazos: a formar
#  Claves como personaje_espada_hab.py: (t, derecha, izquierda, cuerpo); mano = (puño, angulo, alto), cuerpo = (giro, inclina,
#  paso, rodilla). None = su guardia.
# ============================================================
import personaje_espada_hab as espada_hab
import personaje_con_escudo as con_escudo

ARMAS = ('maza', 'maza_pequeno', 'maza_normal', 'maza_grande', 'mazas')   # mazas: una en cada mano (23/12)
LIBRE = espada_hab.LIBRE
G = (None, None, None)
# demoledor
ALZA = ((-3.4, 2.4, 14.8), -2.7, 1.8)          # arriba y la cabeza ATRAS por encima del hombro (23/12: delante de la cara no se leia)
CAE = ((-1.0, 5.6, 8.6), 0.0, -2.4)             # abajo y delante, la cabeza al suelo con todo el peso
APARTA = ((-3.6, 2.0, 8.0), -0.6, -0.4)        # aplastamiento: la maza a su lado, baja y con el codo doblado, mientras empuja el escudo (24/12: estirada del todo se deformaba el brazo)
REBOTA = ((-1.0, 5.6, 9.4), 0.0, -1.4)
C_ALZA = (0.25, -0.1, -0.8, 0.0)
C_CAE = (-0.15, 0.28, 1.3, 0.0)
# rompepiernas
B_C = ((-4.0, 1.4, 11.0), -1.9, -0.2)           # armada atras a su derecha
B_M = ((-2.6, 5.0, 7.8), -0.6, -0.3)            # baja
B_F = ((1.2, 5.0, 7.6), 1.3, -0.3)              # barre a la altura de las rodillas hasta su izquierda
# culatazo: la cabeza atras, el mango (y su lazada) al frente
CU_R = ((-3.4, 2.6, 12.2), -2.4, 1.4)
CU_G = ((-2.0, 6.6, 12.4), -2.75, 0.8)
C_CU = (-0.2, 0.18, 1.0, 0.0)
CORTO = ((-2.4, 3.4, 13.8), -0.3, 2.0)          # el mazazo corto despues del mango
CORTO_G = ((-1.2, 6.0, 10.0), 0.0, -0.8)
# grito
CIELO = ((-2.6, 2.0, 15.0), -0.2, 3.0)
ABRE_I = ((4.4, 1.6, 10.6), 0.0, 3.0)
# muro
PECHO = ((-0.6, 3.4, 12.2), 1.3, 0.4)          # sin escudo: contra el pecho
CONTRA = ((-2.0, 4.8, 13.8), 1.64, -0.18)       # con escudo: la cabeza contra el canto de arriba del escudo, que esta bajo a su lado
ABIERTA = ((-5.2, 1.8, 12.0), -1.7, 0.5)        # los brazos abiertos


def _k(*filas):
    return [(0.0, *G)] + list(filas) + [(1.0, *G)]


def _demoledor(t0, t1, cuerpo=C_ALZA):
    """Un mazazo de arriba entre t0 y t1 (sube, aguanta, cae, rebota)."""
    d = t1 - t0
    return [(t0 + 0.35 * d, ALZA, LIBRE, cuerpo), (t0 + 0.55 * d, ALZA, LIBRE, cuerpo),
            (t0 + 0.75 * d, CAE, LIBRE, C_CAE), (t0 + 0.85 * d, REBOTA, LIBRE, C_CAE), (t1, CAE, LIBRE, C_CAE)]


CLAVES = {
    'demoledor': _k(*_demoledor(0.0, 0.72), (0.82, CAE, LIBRE, C_CAE)),
    'rompepiernas': _k((0.25, B_C, LIBRE, (0.6, 0.05, -0.5, 0.3)), (0.42, B_M, LIBRE, (0.1, 0.3, 0.4, 0.5)),
                       (0.52, B_F, LIBRE, (-0.5, 0.32, 0.4, 0.5)), (0.68, B_F, LIBRE, (-0.5, 0.32, 0.4, 0.5)),
                       (0.84, ((-1.6, 4.4, 10.4), 0.5, 0.3), LIBRE, (-0.1, 0.1, 0.0, 0.1))),
    'culatazo': _k((0.22, CU_R, LIBRE, (0.3, -0.05, -0.4, 0.0)), (0.36, CU_G, LIBRE, C_CU), (0.62, CU_G, LIBRE, C_CU)),
    'culatazo_2': _k((0.14, CU_R, LIBRE, (0.3, -0.05, -0.4, 0.0)), (0.24, CU_G, LIBRE, C_CU), (0.36, CU_G, LIBRE, C_CU),
                     (0.5, CORTO, LIBRE, (0.2, -0.05, 0.2, 0.0)), (0.6, CORTO_G, LIBRE, C_CAE), (0.78, CORTO_G, LIBRE, C_CAE)),
    'aplastamiento': _k(*_demoledor(0.0, 0.4), (0.5, APARTA, LIBRE, (0.1, 0.15, 0.6, 0.0)),
                        (0.6, APARTA, LIBRE, (-0.2, 0.2, 1.2, 0.0)), (0.9, APARTA, LIBRE, (0.0, 0.05, 0.3, 0.0))),
    'aplastamiento_3': _k(*_demoledor(0.0, 0.3), (0.38, APARTA, LIBRE, (0.1, 0.15, 0.6, 0.0)),
                          (0.46, APARTA, LIBRE, (-0.2, 0.2, 1.2, 0.0)), (0.58, CORTO, LIBRE, (0.2, -0.05, 0.2, 0.0)),
                          (0.68, CORTO_G, LIBRE, C_CAE), (0.86, CORTO_G, LIBRE, C_CAE)),
    'grito': _k((0.3, CIELO, ABRE_I, (0.0, -0.15, 0.3, 0.0)), (0.45, ((-2.4, 2.2, 15.2), -0.1, 3.0), ABRE_I, (0.0, -0.18, 0.3, 0.0)),
                (0.6, CIELO, ABRE_I, (0.0, -0.15, 0.3, 0.0)), (0.78, CIELO, ABRE_I, (0.0, -0.15, 0.3, 0.0))),
    'muro': _k((0.18, PECHO, LIBRE, (0.2, 0.0, 0.0, 0.0)), (0.26, ((-0.8, 3.0, 12.4), 1.1, 0.6), LIBRE, (0.2, 0.0, 0.0, 0.0)),
               (0.34, PECHO, LIBRE, (0.2, 0.0, 0.0, 0.0)), (0.42, ((-0.8, 3.0, 12.4), 1.1, 0.6), LIBRE, (0.2, 0.0, 0.0, 0.0)),
               (0.58, ABIERTA, ABRE_I, (0.0, -0.1, 0.0, 0.0)), (0.82, ABIERTA, ABRE_I, (0.0, -0.1, 0.0, 0.0))),
}
# CON DOS MAZAS (23/12): la izquierda, en espejo (espada_hab._es). Demoledor: las dos a la vez. Rompepiernas: un barrido con
# cada una (ida y vuelta). Culatazo: el mango de una y la cabeza de la otra. Grito: las dos al cielo. Muro: las choca delante.
E = espada_hab._es
CHOCA = ((-0.9, 5.4, 12.6), 1.2, 0.5)           # las dos cabezas se encuentran delante del pecho
DUAL = {
    'demoledor': _k((0.25, ALZA, E(ALZA), C_ALZA), (0.4, ALZA, E(ALZA), C_ALZA), (0.54, CAE, E(CAE), C_CAE),
                    (0.61, REBOTA, E(REBOTA), C_CAE), (0.72, CAE, E(CAE), C_CAE), (0.82, CAE, E(CAE), C_CAE)),
    'rompepiernas': _k((0.18, B_C, None, (0.6, 0.05, -0.5, 0.3)), (0.3, B_M, None, (0.1, 0.3, 0.4, 0.5)),
                       (0.38, B_F, E(B_C), (-0.5, 0.32, 0.4, 0.5)), (0.5, ((-2.4, 3.6, 9.6), 0.4, 0.2), E(B_M), (-0.1, 0.3, 0.4, 0.5)),
                       (0.58, ((-3.0, 3.0, 10.0), 0.0, 0.3), E(B_F), (0.5, 0.32, 0.4, 0.5)),
                       (0.72, ((-3.0, 3.0, 10.0), 0.0, 0.3), E(B_F), (0.5, 0.32, 0.4, 0.5)),
                       (0.86, None, ((1.6, 4.4, 10.4), -0.5, 0.3), (0.1, 0.1, 0.0, 0.1))),
    'culatazo': _k((0.16, CU_R, None, (0.3, -0.05, -0.4, 0.0)), (0.28, CU_G, None, C_CU),
                   (0.42, ((-2.6, 3.4, 12.0), -2.5, 1.0), E(CORTO), (-0.2, -0.05, 0.2, 0.0)),
                   (0.54, ((-2.6, 3.4, 12.0), -2.5, 1.0), E(CORTO_G), (0.2, 0.2, 0.9, 0.0)),
                   (0.72, ((-2.6, 3.4, 12.0), -2.5, 1.0), E(CORTO_G), (0.2, 0.2, 0.9, 0.0))),
    'culatazo_2': _k((0.12, CU_R, None, (0.3, -0.05, -0.4, 0.0)), (0.22, CU_G, None, C_CU),
                     (0.34, ((-2.6, 3.4, 12.0), -2.5, 1.0), E(CORTO), (-0.2, -0.05, 0.2, 0.0)),
                     (0.44, ((-2.6, 3.4, 12.0), -2.5, 1.0), E(CORTO_G), (0.2, 0.2, 0.9, 0.0)),
                     (0.56, CORTO, E(CORTO_G), (0.2, -0.05, 0.2, 0.0)), (0.66, CORTO_G, E(CORTO_G), C_CAE),
                     (0.8, CORTO_G, E(CORTO_G), C_CAE)),
    'grito': _k((0.3, CIELO, E(CIELO), (0.0, -0.15, 0.3, 0.0)), (0.45, ((-2.4, 2.2, 15.2), -0.1, 3.0), E(CIELO), (0.0, -0.18, 0.3, 0.0)),
                (0.6, CIELO, E(((-2.4, 2.2, 15.2), -0.1, 3.0)), (0.0, -0.15, 0.3, 0.0)), (0.78, CIELO, E(CIELO), (0.0, -0.15, 0.3, 0.0))),
    'muro': _k((0.18, CHOCA, E(CHOCA), (0.0, 0.0, 0.2, 0.0)), (0.26, ((-2.6, 4.4, 12.8), 0.6, 0.6), E(((-2.6, 4.4, 12.8), 0.6, 0.6)), (0.0, 0.0, 0.2, 0.0)),
               (0.34, CHOCA, E(CHOCA), (0.0, 0.0, 0.2, 0.0)), (0.42, ((-2.6, 4.4, 12.8), 0.6, 0.6), E(((-2.6, 4.4, 12.8), 0.6, 0.6)), (0.0, 0.0, 0.2, 0.0)),
               (0.58, ABIERTA, E(ABIERTA), (0.0, -0.1, 0.0, 0.0)), (0.82, ABIERTA, E(ABIERTA), (0.0, -0.1, 0.0, 0.0))),
}
FOTOGRAMAS_DUAL = {'rompepiernas': 20, 'culatazo': 16, 'culatazo_2': 22}
# con escudo, el muro da contra el escudo (y lo abre con el brazo)
MURO_ESCUDO = _k((0.18, CONTRA, LIBRE, (0.2, 0.0, 0.0, 0.0)), (0.26, ((-2.4, 4.4, 14.8), 1.3, 0.5), LIBRE, (0.2, 0.0, 0.0, 0.0)),
                 (0.34, CONTRA, LIBRE, (0.2, 0.0, 0.0, 0.0)), (0.42, ((-2.4, 4.4, 14.8), 1.3, 0.5), LIBRE, (0.2, 0.0, 0.0, 0.0)),
                 (0.58, ABIERTA, LIBRE, (0.0, -0.1, 0.0, 0.0)), (0.82, ABIERTA, LIBRE, (0.0, -0.1, 0.0, 0.0)))
# el escudo en cada una (personaje_con_escudo: G guardia, B bajo, D cubre, P empuja, L al lado)
con_escudo.PISTAS[('maza', 'aplastamiento')] = [(0.0, 'G'), (0.1, 'B'), (0.4, 'B'), (0.5, 'D'), (0.6, 'P'), (0.66, 'P'), (0.76, 'D'), (0.86, 'G'), (1.0, 'G')]
con_escudo.PISTAS[('maza', 'aplastamiento_3')] = [(0.0, 'G'), (0.08, 'B'), (0.3, 'B'), (0.38, 'D'), (0.46, 'P'), (0.5, 'P'), (0.58, 'B'), (0.86, 'B'), (1.0, 'G')]
con_escudo.PISTAS[('maza', 'muro')] = [(0.0, 'G'), (0.12, 'B'), (0.46, 'B'), (0.58, 'F'), (0.82, 'F'), (1.0, 'G')]
con_escudo.PISTAS[('maza', 'grito')] = [(0.0, 'G'), (0.3, 'F'), (0.78, 'F'), (1.0, 'G')]
SOLO_ESCUDO = ('aplastamiento', 'aplastamiento_3')   # (el juego: escudos_tamanos [1, 2], el normal y el grande)
FOTOGRAMAS = {'demoledor': 18, 'rompepiernas': 16, 'culatazo': 12, 'culatazo_2': 20, 'aplastamiento': 24, 'aplastamiento_3': 30,
              'grito': 20, 'muro': 22}
_MS = {n: 60 for n in FOTOGRAMAS}
MS = dict(_MS, **{a + ':' + n: v for a in ARMAS for n, v in _MS.items()})


def pose(nombre, arma, t, POSE, ik, X_guardia):
    if arma == 'mazas':   # el motor de la espada lleva la izquierda a su arma con 'dual'
        p = espada_hab.pose(nombre, 'dual', t, POSE, ik, X_guardia, claves=DUAL[nombre], fam='maza')
    else:
        k = MURO_ESCUDO if nombre == 'muro' and con_escudo.lleva(arma) else CLAVES[nombre]
        p = espada_hab.pose(nombre, arma, t, POSE, ik, X_guardia, claves=k, fam='maza')
    if nombre == 'grito' and 0.3 < t < 0.78:   # (25/12, el jefe) la boca abierta mientras grita, como el del mandoble
        p['boca'] = 'grito'
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        for n, f in FOTOGRAMAS.items():
            if n not in SOLO_ESCUDO or arma in ('maza_normal', 'maza_grande'):
                ANIMS[n] = ((FOTOGRAMAS_DUAL.get(n, f) if arma == 'mazas' else f), hacer(n))
